import UIKit
import AVFoundation
import Flutter
import Firebase
import FirebaseMessaging
import PushKit
import CallKit
import flutter_callkit_incoming
import SystemConfiguration
import Network
import UserNotifications

// Do not forward a per-call capability header through an HTTP redirect.
private final class CosmeticCallNoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

@main
@objc class AppDelegate: FlutterAppDelegate, CallkitIncomingAppDelegate {

    var voipRegistry: PKPushRegistry?

    // One process-owned engine: PushKit can start Runner without a UI scene.
    // Register the CallKit plugin before PushKit delivers the first incoming call.
    // The same engine is attached to the UIWindowScene when the user opens the app.
    let beyteiEngine = FlutterEngine(name: "beytei.customer", project: nil, allowHeadlessExecution: true)
    private var engineStarted = false
    private var nativeCallChannel: FlutterMethodChannel?
    private var diagnosticChannel: FlutterMethodChannel?
    private var flutterListenerReady = false
    private var pendingFlutterEvents: [[String: Any]] = []

    private func startFlutterEngine() -> Bool {
        if engineStarted { return true }
        guard beyteiEngine.run() else {
            writeLog("❌ Flutter engine could not start")
            return false
        }
        GeneratedPluginRegistrant.register(with: beyteiEngine)
        installFlutterChannels(messenger: beyteiEngine.binaryMessenger)
        engineStarted = true
        return true
    }

    func makeFlutterController() -> FlutterViewController? {
        guard startFlutterEngine() else { return nil }
        return FlutterViewController(engine: beyteiEngine, nibName: nil, bundle: nil)
    }

    // Scene startup may precede Dart's listener. Preserve events until Dart
    // explicitly acknowledges that its handler is installed.
    private func emitFlutterEvent(_ event: String, data: [String: Any]) {
        let message: [String: Any] = ["event": event, "payload": data]
        guard flutterListenerReady, let channel = nativeCallChannel else {
            pendingFlutterEvents.append(message)
            return
        }
        channel.invokeMethod("onCallEvent", arguments: message)
    }

    private func flushFlutterEvents() {
        guard flutterListenerReady, let channel = nativeCallChannel else { return }
        let pending = pendingFlutterEvents
        pendingFlutterEvents.removeAll()
        for message in pending {
            channel.invokeMethod("onCallEvent", arguments: message)
        }
    }

    // Older Firebase Messaging versions may not read UIScene connectionOptions
    // when a push opens a terminated app. Dart deduplicates against FCM callbacks.
    func captureSceneNotification(_ response: UNNotificationResponse?) {
        guard let response = response,
              response.actionIdentifier != UNNotificationDismissActionIdentifier else { return }
        let payload = response.notification.request.content.userInfo
        guard payload["gcm.message_id"] != nil || payload["google.message_id"] != nil else { return }
        var data: [String: Any] = [:]
        for (key, value) in payload {
            if let key = key as? String { data[key] = value }
        }
        emitFlutterEvent("notification_open", data: data)
    }

    private var pushKitReceivedCount = 0
    private var lastPushKitPayload: [String: Any]?
    private var callKitShownCount = 0
    private var lastError: String?
    private var activeCallMap: [UUID: [String: Any]] = [:]

    // Best-effort native cancellation watcher while CallKit is ringing.
    // A suspended app may pause timers; FCM and CallKit's own timeout remain
    // fallbacks. The backend state is always authoritative.
    private var ringStatusTimers: [String: Timer] = [:]
    private lazy var cosmeticCallSession = URLSession(configuration: .ephemeral, delegate: CosmeticCallNoRedirect(), delegateQueue: nil)

    private func stopRingStatusWatch(uuid: String) {
        let key = uuid.uppercased()
        ringStatusTimers[key]?.invalidate()
        ringStatusTimers.removeValue(forKey: key)
    }

    @discardableResult
    private func endSpecificCall(uuid: String, reason: String) -> Bool {
        let normalized = UUID(uuidString: uuid)?.uuidString ?? uuid
        stopRingStatusWatch(uuid: normalized)
        guard let plugin = SwiftFlutterCallkitIncomingPlugin.sharedInstance else {
            writeLog("⚠️ لا يوجد CallKit plugin عند إغلاق \(normalized)")
            return false
        }
        let callData = flutter_callkit_incoming.Data(
            id: normalized, nameCaller: "", handle: "", type: 0
        )
        plugin.endCall(callData)
        writeLog("📴 Closing CallKit \(normalized) | \(reason)")
        return true
    }

    private func cosmeticInfo(_ payload: [String: Any]) -> [String: Any]? {
        var data = payload
        if let extra = payload["extra"] as? [String: Any] {
            data.merge(extra) { _, new in new }
        } else if let extra = payload["extra"] as? String,
                  let bytes = extra.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any] {
            data.merge(object) { _, new in new }
        }
        guard data["call_scope"] as? String == "cosmetic",
              let raw = (data["uuid"] ?? data["id"]) as? String,
              let id = UUID(uuidString: raw),
              let key = data["call_key"] as? String,
              key.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil else { return nil }
        data["id"] = id.uuidString.lowercased()
        data["uuid"] = id.uuidString.lowercased()
        return data
    }

    private func cosmeticRequest(_ data: [String: Any], action: String? = nil, completion: ((String?, Int) -> Void)? = nil) {
        guard let p = cosmeticInfo(data), let id = p["uuid"] as? String,
              let key = p["call_key"] as? String,
              let url = URL(string: "https://cosmetic.beytei.com/wp-json/beytei-cosmetic/v1/native-calls/" + id) else {
            completion?(nil, 0)
            return
        }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 5
        request.setValue(key, forHTTPHeaderField: "X-Beytei-Call-Key")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        if let action = action {
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try? JSONSerialization.data(withJSONObject: ["action": action])
        }
        cosmeticCallSession.dataTask(with: request) { bytes, response, error in
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard error == nil, code == 200, let bytes = bytes,
                  let json = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any] else {
                completion?(nil, code)
                return
            }
            completion?(json["state"] as? String, code)
        }.resume()
    }

    private func startCosmeticRingWatch(_ data: [String: Any], uuid: String) {
        let key = uuid.uppercased()
        stopRingStatusWatch(uuid: key)
        let expiry = TimeInterval(String(describing: data["expires_at"] ?? "")) ?? (Date().timeIntervalSince1970 + 60)
        var checking = false
        func check() {
            guard self.ringStatusTimers[key] != nil else { return }
            if Date().timeIntervalSince1970 >= expiry {
                self.endSpecificCall(uuid: key, reason: "cosmetic ringing deadline")
                self.cosmeticRequest(data, action: "timeout")
                return
            }
            if checking { return }
            checking = true
            self.cosmeticRequest(data) { [weak self] state, code in
                DispatchQueue.main.async {
                    checking = false
                    guard let self = self, self.ringStatusTimers[key] != nil else { return }
                    if code == 404 || code == 403 || ["ended", "declined", "missed"].contains(state ?? "") {
                        self.endSpecificCall(uuid: key, reason: "cosmetic remote call ended")
                    }
                }
            }
        }
        let timer = Timer(timeInterval: 2, repeats: true) { _ in check() }
        ringStatusTimers[key] = timer
        RunLoop.main.add(timer, forMode: .common)
        check()
    }

    private func checkServerCallStatus(orderId: String, uuid: String) {
        guard !orderId.isEmpty, !uuid.isEmpty else { return }
        var components = URLComponents(string:
            "https://re.beytei.com/wp-json/beytei-calls/v1/status")!
        components.queryItems = [
            URLQueryItem(name: "order_id", value: orderId),
            URLQueryItem(name: "uuid", value: uuid)
        ]
        guard let url = components.url else { return }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 5
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard error == nil,
                  let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  let data = data,
                  let object = try? JSONSerialization.jsonObject(with: data)
                    as? [String: Any],
                  let state = object["state"] as? String else { return }
            if ["cancelled", "declined", "missed"].contains(state) {
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    guard self.ringStatusTimers[uuid.uppercased()] != nil else { return }
                    self.endSpecificCall(uuid: uuid, reason: "server status: \(state)")
                    self.notifyFlutterCallEnded(data: ["id": uuid, "order_id": orderId])
                }
            }
        }.resume()
    }

    private func startRingStatusWatch(orderId: String, uuid: String) {
        guard !orderId.isEmpty, !uuid.isEmpty else { return }
        let key = uuid.uppercased()
        stopRingStatusWatch(uuid: key)
        var attempts = 0
        let timer = Timer(timeInterval: 3, repeats: true) { [weak self] timer in
            attempts += 1
            if attempts > 20 { timer.invalidate(); self?.ringStatusTimers.removeValue(forKey: key); return }
            self?.checkServerCallStatus(orderId: orderId, uuid: key)
        }
        ringStatusTimers[key] = timer
        RunLoop.main.add(timer, forMode: .common)
        checkServerCallStatus(orderId: orderId, uuid: key)
    }

    // =======================================================================
    // 📝 نظام التسجيل
    // =======================================================================
    func writeLog(_ message: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        let timeString = formatter.string(from: Date())
        let logMessage = "[\(timeString)] 🍏 \(message)"

        var logs = UserDefaults.standard.stringArray(forKey: "ios_debug_logs") ?? []
        logs.append(logMessage)
        if logs.count > 100 { logs.removeFirst() }
        UserDefaults.standard.set(logs, forKey: "ios_debug_logs")
        print(logMessage)
    }

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {

        // Firebase is process-level, not scene-level. Avoid configuring twice.
        if FirebaseApp.app() == nil { FirebaseApp.configure() }

        // Set the delegate before launch returns. FlutterAppDelegate forwards
        // notification callbacks to the registered plugins.
        UNUserNotificationCenter.current().delegate = self

        guard startFlutterEngine() else { return false }

        // Keep exactly one CallKit provider (the plugin's shared instance).
        // PushKit must be registered at process launch, including background launches.
        let registry = PKPushRegistry(queue: .main)
        registry.delegate = self
        self.voipRegistry = registry
        registry.desiredPushTypes = [.voIP]

        writeLog("🚀 UIScene-ready Flutter engine and PushKit initialized")
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    // Register channels on the engine messenger, never on AppDelegate.window.
    private func installFlutterChannels(messenger: FlutterBinaryMessenger) {
        let callChannel = FlutterMethodChannel(
            name: "beytei_native_call",
            binaryMessenger: messenger
        )
        nativeCallChannel = callChannel
        callChannel.setMethodCallHandler { [weak self] call, result in
            guard let self = self else {
                result(FlutterError(code: "unavailable", message: "App delegate unavailable", details: nil))
                return
            }
            switch call.method {
            case "callListenerReady":
                self.flutterListenerReady = true
                result(true)
                self.flushFlutterEvents()
            case "endNativeCall":
                self.handleEndNativeCall(call, result: result)
            default:
                result(FlutterMethodNotImplemented)
            }
        }

        let debugChannel = FlutterMethodChannel(
            name: "beytei_deep_debugger",
            binaryMessenger: messenger
        )
        diagnosticChannel = debugChannel
        debugChannel.setMethodCallHandler { [weak self] call, result in
            guard let self = self else {
                result(FlutterError(code: "unavailable", message: "App delegate unavailable", details: nil))
                return
            }
            switch call.method {
            case "getLogs":
                let logs = UserDefaults.standard.stringArray(forKey: "ios_debug_logs") ?? []
                let token = UserDefaults.standard.string(forKey: "flutter.voip_token") ?? "❌ لا يوجد"
                result(["logs": logs.joined(separator: "\n\n"), "token": token])
            case "runFullDiagnostics":
                let serverUrl = call.arguments as? String ?? ""
                let report = self.collectFullDiagnosticReport()
                self.sendDiagnosticToServer(report: report, serverUrl: serverUrl) { success, response in
                    DispatchQueue.main.async {
                        result(["success": success, "report": report, "serverResponse": response ?? ""])
                    }
                }
            case "testLocalCallKit":
                self.testLocalCallKit(result: result)
            case "checkPermissions":
                result(self.checkAllPermissions())
            case "getPushKitStatus":
                result([
                    "receivedCount": self.pushKitReceivedCount,
                    "callKitShownCount": self.callKitShownCount,
                    "lastPayload": self.lastPushKitPayload ?? [:],
                    "lastError": self.lastError ?? "لا يوجد خطأ",
                    "voipToken": UserDefaults.standard.string(forKey: "flutter.voip_token") ?? "❌ مفقود"
                ] as [String: Any])
            case "endNativeCall":
                // Backward compatibility with existing diagnostic callers.
                self.handleEndNativeCall(call, result: result)
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }

    private func handleEndNativeCall(_ call: FlutterMethodCall, result: FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let callId = args["callId"] as? String,
              !callId.isEmpty else {
            result(FlutterError(code: "missing_call_id", message: "callId required", details: nil))
            return
        }
        result(endSpecificCall(uuid: callId, reason: "Flutter hangup or cancel"))
    }

    // FCM/APNs delegate methods intentionally use FlutterAppDelegate's
    // implementations. Firebase swizzling is enabled in Info.plist; manually
    // completing remote notifications here would bypass the FlutterFire plugin.

    // =======================================================================
    // 🔬 التقرير التشخيصي
    // =======================================================================
    func collectFullDiagnosticReport() -> [String: Any] {
        var report: [String: Any] = [:]

        #if targetEnvironment(simulator)
        let isPhysicalDeviceText = "لا (محاكي)"
        #else
        let isPhysicalDeviceText = "نعم (جهاز حقيقي)"
        #endif

        report["deviceInfo"] = [
            "model": UIDevice.current.model,
            "systemName": UIDevice.current.systemName,
            "systemVersion": UIDevice.current.systemVersion,
            "name": UIDevice.current.name,
            "identifierForVendor": UIDevice.current.identifierForVendor?.uuidString ?? "مفقود",
            "isPhysicalDevice": isPhysicalDeviceText
        ]

        let voipToken = UserDefaults.standard.string(forKey: "flutter.voip_token") ?? ""
        report["tokens"] = [
            "voipToken": voipToken,
            "voipTokenLength": voipToken.count,
            "voipTokenValid": voipToken.count == 64,
            "fcmToken": UserDefaults.standard.string(forKey: "flutter.fcm_token") ?? "❌ مفقود"
        ]

        report["pushKit"] = [
            "isRegistered": voipRegistry != nil,
            "receivedCount": pushKitReceivedCount,
            "callKitShownCount": callKitShownCount, // Callback completed; not an independent UI-visibility signal
            "lastError": lastError ?? "لا يوجد"
        ]

        report["permissions"] = checkAllPermissions()
        report["network"] = checkNetworkStatus()

        let bgModes = Bundle.main.infoDictionary?["UIBackgroundModes"] as? [String] ?? []
        report["backgroundModes"] = [
            "configured": bgModes,
            "hasVoIP": bgModes.contains("voip"),
            "hasRemoteNotification": bgModes.contains("remote-notification"),
            "hasAudio": bgModes.contains("audio")
        ]

        report["recentLogs"] = UserDefaults.standard.stringArray(forKey: "ios_debug_logs") ?? []

        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "غير معروف"
        let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] ?? "غير معروف"
        report["appInfo"] = [
            "version": appVersion,
            "build": buildNumber,
            "bundleId": Bundle.main.bundleIdentifier ?? "❌ مفقود"
        ]

        report["callKitPlugin"] = [
            "isAvailable": SwiftFlutterCallkitIncomingPlugin.sharedInstance != nil
        ]

        report["timestamp"] = ISO8601DateFormatter().string(from: Date())
        return report
    }

    func checkAllPermissions() -> [String: Any] {
        let center = UNUserNotificationCenter.current()
        var result: [String: Any] = [:]
        let semaphore = DispatchSemaphore(value: 0)

        center.getNotificationSettings { settings in
            result["notifications"] = [
                "authorizationStatus": settings.authorizationStatus.rawValue,
                "statusText": self.getNotificationStatusText(settings.authorizationStatus),
                "soundSetting": settings.soundSetting.rawValue,
                "badgeSetting": settings.badgeSetting.rawValue,
                "alertSetting": settings.alertSetting.rawValue
            ]
            semaphore.signal()
        }

        semaphore.wait()
        return result
    }

    func getNotificationStatusText(_ status: UNAuthorizationStatus) -> String {
        switch status {
        case .notDetermined: return "لم تُحدد بعد"
        case .denied: return "مرفوضة"
        case .authorized: return "مسموحة ✅"
        case .provisional: return "مؤقتة"
        case .ephemeral: return "مؤقتة (App Clip)"
        @unknown default: return "غير معروف"
        }
    }

    func checkNetworkStatus() -> [String: Any] {
        var result: [String: Any] = [:]
        guard let url = URL(string: "https://api.push.apple.com") else {
            result["internet"] = "❌ URL غير صالح"
            return result
        }

        let semaphore = DispatchSemaphore(value: 0)
        let task = URLSession.shared.dataTask(with: url) { _, response, error in
            if let error = error {
                result["internet"] = "❌ فشل: \(error.localizedDescription)"
            } else if let httpResponse = response as? HTTPURLResponse {
                result["internet"] = "✅ متصل - Status: \(httpResponse.statusCode)"
            } else {
                result["internet"] = "⚠️ استجابة غير معروفة"
            }
            semaphore.signal()
        }
        task.resume()
        _ = semaphore.wait(timeout: .now() + 5.0)

        if result["internet"] == nil {
            result["internet"] = "⏱️ انتهت مهلة الاتصال"
        }
        result["applePushServer"] = "تم الفحص"
        return result
    }

    func sendDiagnosticToServer(report: [String: Any], serverUrl: String, completion: @escaping (Bool, String?) -> Void) {
        guard let url = URL(string: serverUrl) else {
            completion(false, "URL غير صالح")
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            let jsonData = try JSONSerialization.data(withJSONObject: report, options: .prettyPrinted)
            request.httpBody = jsonData

            let task = URLSession.shared.dataTask(with: request) { data, response, error in
                if let error = error {
                    completion(false, error.localizedDescription)
                    return
                }
                if let httpResponse = response as? HTTPURLResponse {
                    let statusCode = httpResponse.statusCode
                    if let data = data, let responseBody = String(data: data, encoding: .utf8) {
                        completion(statusCode == 200, "HTTP \(statusCode): \(responseBody)")
                    } else {
                        completion(statusCode == 200, "HTTP \(statusCode)")
                    }
                } else {
                    completion(false, "لا استجابة من السيرفر")
                }
            }
            task.resume()
        } catch {
            completion(false, "فشل تحويل JSON: \(error.localizedDescription)")
        }
    }

    func testLocalCallKit(result: @escaping FlutterResult) {
        writeLog("🧪 اختبار CallKit محلياً...")
        let testUUID = UUID().uuidString
        let callData = flutter_callkit_incoming.Data(
            id: testUUID,
            nameCaller: "اختبار تشخيصي",
            handle: "07700000000",
            type: 0
        )
        callData.appName = "منصة بيتي - تشخيص"
        callData.duration = 30000
        callData.extra = [
            "test": true,
            "room_name": "test_diagnostic_\(Int(Date().timeIntervalSince1970))",
            "livekit_url": "wss://call.beytei.com",
            "token": "test_token_\(testUUID)"
        ] as NSDictionary

        SwiftFlutterCallkitIncomingPlugin.sharedInstance?.showCallkitIncoming(callData, fromPushKit: false)
        callKitShownCount += 1

        result(["success": true, "message": "تم إرسال أمر CallKit بنجاح.", "uuid": testUUID])
    }

    // =======================================================================
    // 📢 إعلام Flutter
    // =======================================================================
    func notifyFlutterIncomingCall(data: [String: Any]) {
        emitFlutterEvent("incoming", data: data)
    }

    func notifyFlutterCallAccepted(data: [String: Any]) {
        emitFlutterEvent("accept", data: data)
    }

    func notifyFlutterCallEnded(data: [String: Any]) {
        emitFlutterEvent("end", data: data)
    }

    // MARK: - CallkitIncomingAppDelegate callbacks
    // These callbacks connect the native CallKit answer/end actions to Flutter.
    func onAccept(_ call: Call, _ action: CXAnswerCallAction) {
        stopRingStatusWatch(uuid: String(describing: call.data.uuid))
        writeLog("📞 CallKit: قبول المكالمة \(call.data.uuid)")
        action.fulfill()
        let callData = call.data.toJSON()
        if let p = cosmeticInfo(callData), !flutterListenerReady {
            // Native Answer is authoritative even while the Flutter listener is starting.
            cosmeticRequest(p, action: "accept")
        }
        DispatchQueue.main.async {
            self.notifyFlutterCallAccepted(data: callData)
        }
    }

    func onDecline(_ call: Call, _ action: CXEndCallAction) {
        stopRingStatusWatch(uuid: String(describing: call.data.uuid))
        writeLog("📵 CallKit: رفض المكالمة \(call.data.uuid)")
        action.fulfill()
        let callData = call.data.toJSON()
        if let p = cosmeticInfo(callData) {
            cosmeticRequest(p, action: "decline")
            DispatchQueue.main.async { self.emitFlutterEvent("decline", data: p) }
            return
        }
        DispatchQueue.main.async {
            self.notifyFlutterCallEnded(data: callData)
        }
    }

    func onEnd(_ call: Call, _ action: CXEndCallAction) {
        stopRingStatusWatch(uuid: String(describing: call.data.uuid))
        writeLog("📴 CallKit: إنهاء المكالمة \(call.data.uuid)")
        action.fulfill()
        let callData = call.data.toJSON()
        if let p = cosmeticInfo(callData) {
            cosmeticRequest(p, action: "end")
            DispatchQueue.main.async { self.emitFlutterEvent("end", data: p) }
            return
        }
        DispatchQueue.main.async {
            self.notifyFlutterCallEnded(data: callData)
        }
    }

    func onTimeOut(_ call: Call) {
        stopRingStatusWatch(uuid: String(describing: call.data.uuid))
        writeLog("⌛ CallKit: انتهت مهلة الرنين للمكالمة \(call.data.uuid)")
        let callData = call.data.toJSON()
        if let p = cosmeticInfo(callData) {
            cosmeticRequest(p, action: "timeout")
            DispatchQueue.main.async { self.emitFlutterEvent("timeout", data: p) }
            return
        }
        DispatchQueue.main.async {
            self.notifyFlutterCallEnded(data: callData)
        }
    }

    func didActivateAudioSession(_ audioSession: AVAudioSession) {
        writeLog("🔊 CallKit activated the audio session")
    }

    func didDeactivateAudioSession(_ audioSession: AVAudioSession) {
        writeLog("🔇 CallKit deactivated the audio session")
    }

    func providerDidReset() {
        writeLog("⚠️ CallKit provider was reset")
    }
}

// ===========================================================================
// 📞 PushKit Delegate - النسخة النهائية المُصحّحة حسب توثيق المكتبة الرسمي
// ===========================================================================
extension AppDelegate: PKPushRegistryDelegate {

    func pushRegistry(_ registry: PKPushRegistry, didUpdate credentials: PKPushCredentials, for type: PKPushType) {
        guard type == .voIP else { return }

        let deviceToken = credentials.token.map { String(format: "%02x", $0) }.joined()
        UserDefaults.standard.set(deviceToken, forKey: "flutter.voip_token")
        SwiftFlutterCallkitIncomingPlugin.sharedInstance?.setDevicePushTokenVoIP(deviceToken)
        emitFlutterEvent("cosmetic_voip_token_changed", data: [:])
        writeLog("🔑 تم استلام توكن VoIP: \(deviceToken.prefix(15))... (الطول: \(deviceToken.count))")
    }

    // ===========================================================================
    // 🚀 دالة استقبال VoIP Push - النسخة المُصحّحة حسب توثيق المكتبة الرسمي
    // ⚠️ التوثيق الرسمي يقول: يجب تأخير completion() بـ 1.5 ثانية
    // ===========================================================================
    // Apple's Swift protocol name is `completion:` (not `withCompletionHandler:`).
    // This exact selector is required for PushKit to invoke this delegate method.
    func pushRegistry(
        _ registry: PKPushRegistry,
        didReceiveIncomingPushWith payload: PKPushPayload,
        for type: PKPushType,
        completion: @escaping () -> Void
    ) {
        guard type == .voIP else {
            completion()
            return
        }

        // Keep this log before any other work so it is visible as early as possible.
        writeLog("📥 دخلت دالة استقبال PushKit")

        let dict = payload.dictionaryPayload as? [String: Any] ?? [:]
        let nestedExtra = dict["extra"] as? [String: Any] ?? [:]

        let rawId = (dict["id"] as? String) ?? UUID().uuidString
        let callUUID = UUID(uuidString: rawId)?.uuidString ?? UUID().uuidString

        // Read from top level first, then from `extra`; ignore blank top-level values.
        func payloadString(_ key: String, fallback: String = "") -> String {
            if let value = dict[key] as? String, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return value
            }
            if let value = nestedExtra[key] as? String, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return value
            }
            return fallback
        }

        let callerName = payloadString(
            "nameCaller",
            fallback: payloadString("driver_name", fallback: "مندوب بيتي")
        )
        let handle = payloadString(
            "handle",
            fallback: payloadString("driver_phone", fallback: "مكالمة واردة")
        )

        var avatar = payloadString(
            "avatar",
            fallback: payloadString("driver_image", fallback: "")
        )
        if avatar.hasPrefix("http://") {
            avatar = avatar.replacingOccurrences(of: "http://", with: "https://")
        }

        // Cancellation messages must end the existing call, not create a new call.
        let typeValue = dict["type"] as? String
        let actionValue = dict["action"] as? String
        let isCancel = typeValue == "cancel_call" ||
            actionValue == "cancel_call" ||
            typeValue == "cancel" ||
            actionValue == "cancel"

        if isCancel {
            let cancelData = flutter_callkit_incoming.Data(
                id: callUUID,
                nameCaller: "",
                handle: "",
                type: 0
            )

            if let plugin = SwiftFlutterCallkitIncomingPlugin.sharedInstance {
                plugin.endCall(cancelData)
                writeLog("🚫 أُرسل طلب إنهاء المكالمة إلى CallKit (UUID: \(callUUID))")
            } else {
                lastError = "CallKit plugin instance is nil while cancelling a call"
                writeLog("❌ لا توجد نسخة من مكتبة CallKit عند طلب الإلغاء")
            }

            completion()
            return
        }

        let callData = flutter_callkit_incoming.Data(
            id: callUUID,
            nameCaller: callerName,
            handle: handle,
            type: 0
        )
        callData.appName = "منصة بيتي"
        callData.avatar = avatar
        let scopedCosmetic = payloadString("call_scope") == "cosmetic"
        if scopedCosmetic, let expires = TimeInterval(payloadString("expires_at")) {
            callData.duration = Int(max(1, min(60, expires - Date().timeIntervalSince1970)) * 1000)
        } else {
            callData.duration = 60000
        }

        // Preserve all nested extra values (for example `test`) and normalize
        // connection fields from either the top level or nested `extra`.
        var extraDict = nestedExtra
        extraDict["id"] = callUUID
        extraDict["nameCaller"] = callerName
        extraDict["handle"] = handle
        extraDict["avatar"] = avatar
        extraDict["room_name"] = payloadString(
            "room_name",
            fallback: payloadString("channel_name", fallback: "")
        )
        extraDict["livekit_url"] = payloadString(
            "livekit_url",
            fallback: "wss://call.beytei.com"
        )
        extraDict["token"] = payloadString(
            "token",
            fallback: payloadString("livekit_token", fallback: "")
        )
        extraDict["order_id"] = payloadString("order_id", fallback: "")
        callData.extra = extraDict as NSDictionary

        guard let plugin = SwiftFlutterCallkitIncomingPlugin.sharedInstance else {
            lastError = "CallKit plugin instance is nil"
            writeLog("❌ CallKit plugin instance is nil; incoming call could not be reported")
            // Do not claim the call was displayed. Without the plugin/provider there
            // is no successful CallKit report in this path.
            completion()
            return
        }

        writeLog("📞 إرسال طلب عرض المكالمة إلى CallKit: \(callUUID)")

        // Use the library's completion overload. It is called after the library's
        // reportNewIncomingCall completion handler, unlike an arbitrary fixed delay.
        plugin.showCallkitIncoming(callData, fromPushKit: true) {
            // Call PushKit's completion exactly once, after the CallKit reporting path
            // has completed. The library overload does not expose the CallKit error,
            // so this log means callback completed, not that the UI is guaranteed shown.
            completion()

            DispatchQueue.main.async {
                self.pushKitReceivedCount += 1
                // Do not expose a cosmetic call capability in diagnostic reports.
                self.lastPushKitPayload = scopedCosmetic ? ["id": callUUID, "call_scope": "cosmetic"] : dict
                self.callKitShownCount += 1
                self.activeCallMap[UUID(uuidString: callUUID) ?? UUID()] = extraDict
                if !scopedCosmetic { UserDefaults.standard.set(extraDict, forKey: "call_\(callUUID)") }

                self.writeLog("✅ اكتمل callback الخاص ببلاغ CallKit (UUID: \(callUUID))")
                self.writeLog("ℹ️ عداد CallKit يعبّر عن اكتمال callback، وليس تأكيداً مستقلاً لظهور الواجهة")

                let markerKey = scopedCosmetic ? "flutter.bc108_cancel_\(callUUID.lowercased())" : "flutter.beytei_cancel_\(callUUID.uppercased())"
                let cancelledAt = UserDefaults.standard.object(forKey: markerKey) as? Int ?? 0
                let ageMillis = Int(Date().timeIntervalSince1970 * 1000) - cancelledAt
                if cancelledAt > 0 && ageMillis >= 0 && ageMillis < 120000 {
                    self.endSpecificCall(uuid: callUUID, reason: "FCM cancellation arrived before PushKit")
                    UserDefaults.standard.removeObject(forKey: markerKey)
                } else {
                    if scopedCosmetic {
                        self.startCosmeticRingWatch(extraDict, uuid: callUUID)
                    } else {
                        self.startRingStatusWatch(orderId: extraDict["order_id"] as? String ?? "", uuid: callUUID)
                    }
                    self.notifyFlutterIncomingCall(data: extraDict)
                }
            }
        }
    }

    func pushRegistry(_ registry: PKPushRegistry, didInvalidatePushTokenFor type: PKPushType) {
        guard type == .voIP else { return }
        UserDefaults.standard.removeObject(forKey: "flutter.voip_token")
        SwiftFlutterCallkitIncomingPlugin.sharedInstance?.setDevicePushTokenVoIP("")
        emitFlutterEvent("cosmetic_voip_token_changed", data: [:])
        writeLog("⚠️ تم إبطال توكن VoIP")
    }
}

// MARK: - UIScene lifecycle
// UIKit owns the window. Keep FlutterSceneDelegate's forwarding for plugin
// lifecycle, URL schemes (Google/Facebook), universal links and notifications.
// No second engine or storyboard-created FlutterViewController is needed.
final class BeyteiSceneDelegate: FlutterSceneDelegate {
    override func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene,
              let appDelegate = UIApplication.shared.delegate as? AppDelegate,
              let controller = appDelegate.makeFlutterController() else {
            return
        }

        let sceneWindow = UIWindow(windowScene: windowScene)
        sceneWindow.rootViewController = controller
        window = sceneWindow

        // Capture the notification before the first Flutter frame. The normal
        // plugin callbacks are still forwarded by super.
        appDelegate.captureSceneNotification(connectionOptions.notificationResponse)
        super.scene(scene, willConnectTo: session, options: connectionOptions)

        // Compatibility alias for older plugins that still read delegate.window.
        // The scene remains the owner; do not set this before super.scene().
        appDelegate.window = sceneWindow
        sceneWindow.makeKeyAndVisible()
    }

    override func sceneDidDisconnect(_ scene: UIScene) {
        super.sceneDidDisconnect(scene)
        if let appDelegate = UIApplication.shared.delegate as? AppDelegate,
           appDelegate.window === window {
            appDelegate.window = nil
        }
        // Release only the scene UI. The process-owned engine and CallKit
        // continue to run for background notifications and calls.
        window?.rootViewController = nil
        window = nil
    }
}
