// lib/pages/home_flow/sections_page_widget.dart
// منصة بيتي - فتح الأقسام فوراً دون انتظار GPS.
// GPS تلقائي تقريبي سريع هو الخيار الأساسي، والخريطة بديل عند تعذره.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:version/version.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:facebook_app_events/facebook_app_events.dart';

import '../../beytei_re/re.dart';
import '../../beytei_growth/growth_panel.dart';
import '../../services/verified_delivery_location.dart';
import '../../chat/chatsupport.dart';
import '../../doctore/medical_home_screen.dart';
import '../../taxi/lib/main.dart';
import '../../zone.dart';
import '../webview_flow/webview_page.dart';

// =======================================================================
// --- ثوابت التخزين ومدير العروض ---
// =======================================================================
class CacheConstants {
  static const String CACHE_KEY_BANNERS = 'cached_banner_data';
  static const String CACHE_KEY_BANNER_TIME = 'cached_banner_time';
  static const int CACHE_DURATION_HOURS = 6;
}

class PromoManager {
  static const String PROMO_TITLE = '🏆 كل ما تطلب أكثر تربح أكثر!';
  static const String PROMO_MESSAGE =
      'تطبيق منصة بيتي يقدم لك هدايا وجوائز يومية\n\n'
      '🎁 الهدية الاسبوعية توزع يوم الجمعة الساعة 8 مساءً\n'
      '💰 كل طلب يؤهلك للفوز\n📱 اطلب الآن قبل انتهاء الوقت!';
  static Future<bool> shouldShowPromo() async => true;
}

class BannerItem {
  final String imageUrl, targetType, targetUrl;
  BannerItem({required this.imageUrl, required this.targetType, required this.targetUrl});
  factory BannerItem.fromJson(Map<String, dynamic> json) => BannerItem(
    imageUrl: json['imageUrl'],
    targetType: json['targetType'],
    targetUrl: json['targetUrl'],
  );
}

// =======================================================================
// 📍 خدمة GPS التقريبي السريع - لا تؤخر فتح الأقسام
// =======================================================================
class LocationService {
  static const String LAT_KEY = 'shared_user_latitude';
  static const String LNG_KEY = 'shared_user_longitude';
  static const String LOCATION_SOURCE_KEY = 'shared_location_source';
  static const String LOCATION_TIMESTAMP_KEY = 'shared_location_timestamp';
  static const int LOCATION_MAX_AGE_HOURS = 24;
  static bool isManualSource(String source) => source.contains('manual');
  static bool validCoordinates(double lat, double lng) =>
      VerifiedDeliveryLocation.validCoordinates(lat, lng);

  static Future<({double lat, double lng, String source, bool isExpired})?>
  getSavedLocation() async {
    await DeliveryLocationSession.load();
    final fix = DeliveryLocationSession.selected;
    if (fix == null) return null;
    return (lat: fix.latitude, lng: fix.longitude, source: fix.source,
      isExpired: !fix.isUsableAt(DateTime.now()));
  }

  // Compatibility for legacy callers. Never restore or invent an automatic fix.
  static Future<bool> saveLocation(double lat, double lng, {
    String source = 'auto', bool replaceManual = true, DateTime? capturedAt,
  }) async {
    if (isManualSource(source)) {
      final pin = VerifiedDeliveryLocation.confirmedPin(lat, lng);
      if (pin == null) return false;
      await DeliveryLocationSession.select(pin);
      return true;
    }
    await DeliveryLocationSession.load();
    if (!replaceManual && DeliveryLocationSession.selected?.isManual == true) return true;
    final fix = DeliveryLocationSession.lastDevice;
    if (fix == null || !fix.isUsableAt(DateTime.now()) ||
        fix.latitude != lat || fix.longitude != lng) return false;
    await DeliveryLocationSession.select(fix);
    return true;
  }

  static Future<Position?> tryAutoDetectSilent({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    final fix = await DeliveryLocationSession.measure(force: true);
    final hint = DeliveryLocationSession.lastMapHint;
    return fix != null && hint?.timestamp == fix.capturedAt ? hint : null;
  }

  // Legacy symbol retained; no disk/OS last-known fix is used for delivery.
  static Future<Position?> recentLastKnownLocation() async => null;
}

// =======================================================================
// ⭐ مدير التقييم
// =======================================================================
class AppReviewManager {
  final InAppReview _inAppReview = InAppReview.instance;
  Future<void> requestReviewIfAppropriate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      int appOpenCount = prefs.getInt('appOpenCount') ?? 0;
      bool hasRequestedReview = prefs.getBool('hasRequestedReview') ?? false;
      if (hasRequestedReview) return;
      appOpenCount++;
      await prefs.setInt('appOpenCount', appOpenCount);
      if (appOpenCount >= 5 && await _inAppReview.isAvailable()) {
        await _inAppReview.requestReview();
        await prefs.setBool('hasRequestedReview', true);
      }
    } catch (e) {}
  }
}

// =======================================================================
// 📱 واجهة التطبيق الرئيسية
// =======================================================================
class SectionsPageWidget extends StatefulWidget {
  const SectionsPageWidget({Key? key}) : super(key: key);
  @override
  State<SectionsPageWidget> createState() => _SectionsPageWidgetState();
}

class _SectionsPageWidgetState extends State<SectionsPageWidget>
    with WidgetsBindingObserver {
  List<BannerItem> banners = [];
  bool showBanners = false;

  bool _isCheckingLocation = false;
  bool _openedAnySection = false;
  bool _autoLocationPromptShown = false;
  bool _locationDialogOpen = false;
  bool _isLocationTimerBusy = false;
  ({double lat, double lng, String source, bool isExpired})? _savedLocation;
  Timer? _backgroundLocationTimer;
  Timer? _firstPermissionWatcher;
  int _firstPermissionChecks = 0;
  bool _permissionWatcherTickBusy = false;
  bool _resumeExplicitGps = false;
  bool _explicitGpsBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DeliveryLocationSession.changes.addListener(_syncLocationIndicator);
    _initializeApp();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // يشمل العودة من نافذة صلاحيات Android أو من إعدادات التطبيق.
      if (_resumeExplicitGps) {
        _resumeExplicitGps = false;
        unawaited(_resumeGpsFromSettings());
      } else {
        _checkLocationSilently();
      }
      _watchInitialLocationPermission();
    } else {
      // هذه ليست خدمة GPS تعمل بعد مغادرة التطبيق.
      _backgroundLocationTimer?.cancel();
      _firstPermissionWatcher?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    DeliveryLocationSession.changes.removeListener(_syncLocationIndicator);
    _backgroundLocationTimer?.cancel();
    _firstPermissionWatcher?.cancel();
    super.dispose();
  }

  void _initializeApp() {
    _startBackgroundTasks();
    _checkLocationSilently();
    // إذن الموقع يمكن أن يُمنح بعد بناء الصفحة؛ نكتشفه بدون إعادة تشغيل.
    _watchInitialLocationPermission();
    // إذا لم توجد إحداثيات إطلاقاً: أعطِ الزبون خيار GPS أو الخريطة.
    // هذه النافذة لا تؤخر فتح أي قسم ولا تنتظر GPS.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_showMissingLocationPromptOnce());
    });
  }

  /// يظهر في الواجهة الرئيسية مرة واحدة فقط إذا لا توجد إحداثيات محفوظة.
  /// لا يفرض الموقع عند دخول أي قسم؛ يستطيع الزبون اختيار «لاحقاً».
  Future<void> _showMissingLocationPromptOnce() async {
    await Future.delayed(const Duration(milliseconds: 1800));
    if (!mounted || _openedAnySection || _autoLocationPromptShown ||
        _locationDialogOpen) return;
    if (WidgetsBinding.instance.lifecycleState != null &&
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    final stored = await LocationService.getSavedLocation();
    if (!mounted || _openedAnySection || _autoLocationPromptShown ||
        _locationDialogOpen || stored != null) return;
    // A permitted phone is still acquiring GPS in parallel. Do not interrupt
    // the user with a location dialog during that measurement.
    try {
      if (DeliveryLocationSession.hasPermission(await Geolocator.checkPermission())) return;
    } catch (_) {}
    if (!mounted || _openedAnySection || _locationDialogOpen) return;
    _autoLocationPromptShown = true;
    _showLocationPickerDialog(null);
  }

  // =======================================================================
  // ⚙️ مهام الصفحة غير المتعلقة بصلاحية GPS
  // =======================================================================
  void _startBackgroundTasks() {
    _loginFirebaseSilently();
    _loadBannersWithCache();
    _checkForUpdate();
    AppReviewManager().requestReviewIfAppropriate();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(const Duration(seconds: 12));
      if (!mounted) return;
      // main.dart هو المسؤول عن إذن الإشعارات والميكروفون.
      // لا نطلب الإشعارات هنا مرة ثانية كي لا تتداخل النوافذ.
      await _requestSafePermissions();

      // لا تغطِّ نوافذ أول تشغيل بالمكافآت قبل اختيار موقع التوصيل.
      final current = await LocationService.getSavedLocation();
      if (!mounted || current == null || current.isExpired ||
          _isCheckingLocation || _openedAnySection) return;
      if (await PromoManager.shouldShowPromo() && mounted) {
        _showPromoDialog();
      }
    });
  }

  Future<void> _loginFirebaseSilently() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        await FirebaseAuth.instance.signInAnonymously();
        print('✅ Firebase anonymous sign-in');
      } else {
        print('✅ Firebase user already signed in: ${user.uid}');
      }
    } catch (e) {
      print('❌ Firebase auth error: $e');
    }
  }

  Future<void> _requestSafePermissions() async {
    try {
      final facebookAppEvents = FacebookAppEvents();
      await facebookAppEvents.setAdvertiserTracking(enabled: true);
      await facebookAppEvents.logEvent(
        name: 'fb_mobile_activate_app',
        parameters: {'platform': 'flutter_home_screen'},
      );
    } catch (e) {
      print('❌ Facebook initialization error: $e');
    }
  }

  // =======================================================================
  // 📍 الموقع: التحديث الصامت مستقل تماماً عن فتح أي قسم
  // =======================================================================

  void _syncLocationIndicator() {
    if (!mounted) return;
    final fix = DeliveryLocationSession.selected;
    setState(() {
      _savedLocation = fix == null ? null : (
        lat: fix.latitude, lng: fix.longitude, source: fix.source,
        isExpired: !fix.isUsableAt(DateTime.now()),
      );
    });
  }

  Future<void> _checkLocationSilently() async {
    try {
      await DeliveryLocationSession.load();
      if (!mounted) return;
      _syncLocationIndicator();
      _startSilentBackgroundLocationUpdates();
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed ||
          WidgetsBinding.instance.lifecycleState == null) {
        unawaited(DeliveryLocationSession.warmUp(
          follow: ModalRoute.of(context)?.isCurrent == true, force: true,
        ));
      }
    } catch (_) {}
  }

  // main.dart can grant the first permission after this page has appeared.
  // Observe it without reopening permission prompts or blocking navigation.
  void _watchInitialLocationPermission() {
    _firstPermissionWatcher?.cancel();
    _firstPermissionChecks = 0;
    _firstPermissionWatcher = Timer.periodic(const Duration(seconds: 2), (timer) async {
      if (!mounted || ++_firstPermissionChecks >= 45) {
        timer.cancel();
        return;
      }
      if (_permissionWatcherTickBusy || _explicitGpsBusy ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
      _permissionWatcherTickBusy = true;
      try {
        if (!DeliveryLocationSession.hasPermission(await Geolocator.checkPermission())) return;
        if (!mounted) return;
        final fix = await DeliveryLocationSession.warmUp(
          follow: ModalRoute.of(context)?.isCurrent == true,
        );
        if (fix != null) timer.cancel();
      } catch (_) {
      } finally {
        _permissionWatcherTickBusy = false;
      }
    });
  }

  /// لا GPS ولا فحص أذونات ولا انتظار SharedPreferences عند الضغط.
  /// requireRestaurantArea للتوافق مع الاستدعاءات السابقة فقط؛
  /// صفحة المطاعم تعرض اختيار المنطقة داخلها عند الحاجة.
  void _navigateWithLocationCheck(VoidCallback onNavigate,
      {bool requireRestaurantArea = false}) {
    if (!mounted) return;
    _openedAnySection = true;
    try {
      onNavigate(); // التنفيذ فوري في نفس ضغطة الزبون.
    } catch (e) {
      debugPrint('⚠️ Cannot open selected section: $e');
      _showSnackBar('تعذر فتح القسم. حاول مجدداً.');
    }
  }

  /// تحديث GPS في الواجهة فقط وبصمت، من دون إجبار أي قسم على الانتظار.
  /// لا يستبدل GPS عنواناً يدوياً أو عنواناً حُسبت عليه تسعيرة.
  void _startSilentBackgroundLocationUpdates() {
    _backgroundLocationTimer?.cancel();
    if (WidgetsBinding.instance.lifecycleState != null &&
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    _backgroundLocationTimer = Timer.periodic(const Duration(minutes: 2), (_) async {
      if (!mounted || _isLocationTimerBusy || _explicitGpsBusy ||
          ModalRoute.of(context)?.isCurrent != true ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
      _isLocationTimerBusy = true;
      try {
        await DeliveryLocationSession.warmUp(follow: true, force: true);
      } finally {
        _isLocationTimerBusy = false;
        _syncLocationIndicator();
      }
    });
  }

  Future<void> _showLocationPickerDialog(VoidCallback? onSuccessNavigation) async {
    if (!mounted || _locationDialogOpen || _explicitGpsBusy) return;
    _locationDialogOpen = true;
    String? action;
    try {
      action = await DeliveryLocationUi.chooseAddress(context);
    } finally {
      _locationDialogOpen = false;
    }
    if (!mounted || action == null) return;
    if (action == 'gps') {
      await _requestLocationWithPermission(onSuccessNavigation);
      return;
    }
    bool ok = false;
    if (action == 'map') {
      ok = await _handleManualLocationPick();
    } else if (action.startsWith('saved:')) {
      ok = await DeliveryLocationSession.chooseSaved(action.substring(6)) != null;
    } else if (action.startsWith('name:')) {
      ok = await DeliveryLocationSession.saveSelectedAs(action.substring(5)) != null;
    }
    if (mounted && ok) {
      _syncLocationIndicator();
      onSuccessNavigation?.call();
    }
  }

  Future<void> _requestLocationWithPermission(VoidCallback? onSuccessNavigation) async {
    if (!mounted || _explicitGpsBusy) return;
    _explicitGpsBusy = true;
    setState(() => _isCheckingLocation = true);
    DeliveryGpsResult? result;
    try {
      result = await DeliveryLocationUi.requestCurrent(context,
        onSettings: () => _resumeExplicitGps = true,
      );
      if (result.fix != null) {
        await DeliveryLocationSession.select(result.fix!);
      }
    } catch (_) {
      if (mounted) _showSnackBar('تعذّر تحديد الموقع. يمكنك استخدام الخريطة.');
    } finally {
      _explicitGpsBusy = false;
      if (mounted) setState(() => _isCheckingLocation = false);
    }
    if (!mounted || result == null) return;
    if (result.action != DeliveryGpsAction.settings) _resumeExplicitGps = false;
    if (result.action == DeliveryGpsAction.map) {
      if (await _handleManualLocationPick() && mounted) onSuccessNavigation?.call();
    } else if (result.fix != null) {
      _syncLocationIndicator();
      onSuccessNavigation?.call();
    }
  }

  Future<void> _resumeGpsFromSettings() async {
    await Future.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    final fix = await DeliveryLocationSession.measure(force: true);
    if (!mounted) return;
    if (fix != null) {
      await DeliveryLocationSession.select(fix);
      _syncLocationIndicator();
      if (mounted) _showSnackBar('تم تحديث موقع التوصيل بنجاح.');
    } else {
      _showSnackBar('الموقع غير متاح بعد. يمكنك استخدام الخريطة ومتابعة التصفح.');
    }
    _startSilentBackgroundLocationUpdates();
  }

  void _showSnackBar(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(text), backgroundColor: Colors.orange),
      );
    }
  }

  Future<bool> _handleManualLocationPick() async {
    try {
      final hint = DeliveryLocationSession.lastMapHint;
      final result = await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => MapLocationPicker(
          mapStyleUrl: 'https://tiles.openfreemap.org/styles/liberty',
          initialLat: _savedLocation?.lat ?? hint?.latitude,
          initialLng: _savedLocation?.lng ?? hint?.longitude,
        )),
      );
      if (!mounted || result is! Map || result['lat'] == null ||
          result['lng'] == null) return false;
      _syncLocationIndicator();
      return DeliveryLocationSession.selected != null;
    } catch (_) {
      if (mounted) _showSnackBar('تعذر فتح الخريطة. حاول مرة أخرى.');
      return false;
    }
  }

  // =======================================================================
  // 🌐 إدارة البانرات والمهام الأخرى (بدون تغيير الوظائف)
  // =======================================================================
  Future<void> _loadBannersWithCache() async {
    final prefs = await SharedPreferences.getInstance();
    final cachedData = prefs.getString(CacheConstants.CACHE_KEY_BANNERS);
    final lastFetchTime = prefs.getInt(CacheConstants.CACHE_KEY_BANNER_TIME);

    if (cachedData != null && lastFetchTime != null) {
      final cacheAge = DateTime.now().difference(
          DateTime.fromMillisecondsSinceEpoch(lastFetchTime));
      if (cacheAge < const Duration(hours: CacheConstants.CACHE_DURATION_HOURS)) {
        _processBannerData(cachedData);
        _fetchBannersSilently();
        return;
      }
    }
    _fetchBannersSilently();
  }

  Future<void> _fetchBannersSilently() async {
    try {
      final url = Uri.parse('https://banner.beytei.com/images/banners.json');
      final response = await http.get(url).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(CacheConstants.CACHE_KEY_BANNERS, response.body);
        await prefs.setInt(CacheConstants.CACHE_KEY_BANNER_TIME,
            DateTime.now().millisecondsSinceEpoch);
        _processBannerData(response.body);
      }
    } catch (e) {
      print('Banner fetch error: $e');
    }
  }

  void _processBannerData(String jsonData) {
    try {
      final jsonMap = json.decode(jsonData);
      if (mounted) {
        setState(() {
          showBanners = jsonMap['showBanners'] ?? false;
          final bannerList =
          List<Map<String, dynamic>>.from(jsonMap['banners'] ?? []);
          banners = bannerList.map((item) => BannerItem.fromJson(item)).toList();
        });
      }
    } catch (e) {}
  }

  void _onBannerTapped(BannerItem banner) {
    if (banner.targetType == 'route') {
      if (banner.targetUrl.contains('restaurants-store')) {
        _navigateWithLocationCheck(() {
          GoRouter.of(context).push(banner.targetUrl);
        }, requireRestaurantArea: true);
        return;
      }
      _openedAnySection = true;
      GoRouter.of(context).push(banner.targetUrl);
    } else if (banner.targetType == 'webview') {
      _openedAnySection = true;
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => WebViewPage(url: banner.targetUrl)));
    }
  }

  Future<void> _checkForUpdate() async {
    try {
      final remoteConfig = FirebaseRemoteConfig.instance;
      await remoteConfig.fetchAndActivate();
      final configString = remoteConfig.getString('app_update_config');
      if (configString.isEmpty) return;
      final config = jsonDecode(configString);
      final platformConfig = Platform.isIOS ? config['ios'] : config['android'];
      final minVer = platformConfig['minimum_version'];
      final url = platformConfig['store_url'];
      if (minVer != null && url != null) {
        final current = Version.parse((await PackageInfo.fromPlatform()).version);
        if (current < Version.parse(minVer) && mounted) {
          _showUpdateDialog(url);
        }
      }
    } catch (e) {}
  }

  void _showUpdateDialog(String updateUrl) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('تحديث إجباري'),
        content: const Text('يرجى تحديث التطبيق للمتابعة.'),
        actions: [
          TextButton(
            child: const Text('تحديث'),
            onPressed: () async {
              final uri = Uri.parse(updateUrl);
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showPromoDialog() async {
    if (!mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Stack(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Colors.deepPurple, Colors.purpleAccent],
                    begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(25),
              ),
              child: Container(
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(23)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      decoration: const BoxDecoration(
                        color: Colors.deepPurple,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(23),
                          topRight: Radius.circular(23),
                        ),
                      ),
                      child: Center(
                        child: Column(children: [
                          Icon(Icons.card_giftcard_rounded,
                              color: Colors.yellow.shade300, size: 60),
                          const SizedBox(height: 10),
                          const Text(PromoManager.PROMO_TITLE,
                              style: TextStyle(color: Colors.white,
                                  fontSize: 18, fontWeight: FontWeight.bold),
                              textAlign: TextAlign.center),
                        ]),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(25),
                      child: Column(children: [
                        Text(PromoManager.PROMO_MESSAGE,
                            style: TextStyle(fontSize: 16, height: 1.6,
                                color: Colors.grey.shade800),
                            textAlign: TextAlign.center),
                        const SizedBox(height: 25),
                        Container(
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: Colors.orange.shade200),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.access_time_filled_rounded,
                                  color: Colors.orange.shade700),
                              const SizedBox(width: 10),
                              Text('موعد التوزيع: 8:00 مساءً',
                                  style: TextStyle(fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.orange.shade800)),
                            ],
                          ),
                        ),
                      ]),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(
                          left: 25, right: 25, bottom: 25),
                      child: Row(children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              side: BorderSide(color: Colors.grey.shade400),
                            ),
                            child: Text('لاحقاً', style: TextStyle(
                                color: Colors.grey.shade700, fontSize: 15,
                                fontWeight: FontWeight.w600)),
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(context);
                              Navigator.push(context, MaterialPageRoute(
                                  builder: (_) => const BeyteiZoneScreen()));
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.deepPurple,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              elevation: 3,
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.rocket_launch_rounded, size: 20),
                                SizedBox(width: 8),
                                Text('ابدأ الفوز', style: TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 10, left: 10,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(
                        color: Colors.black.withOpacity(0.1), blurRadius: 5)],
                  ),
                  child: Icon(Icons.close_rounded,
                      color: Colors.grey.shade600, size: 20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSmartSupportChat() async {
    String tName = '', tPhone = '', oName = '', oPhone = '', oId = '';
    try {
      final prefs = await SharedPreferences.getInstance();
      tName = prefs.getString('firstname') ?? '';
      tPhone = prefs.getString('mobile') ?? '';
    } catch (e) {}
    if (mounted) {
      Navigator.push(context, MaterialPageRoute(
        builder: (_) => SupportUserChatScreen(
          taxiName: tName, taxiPhone: tPhone,
          orderName: oName, orderPhone: oPhone, orderId: oId,
        ),
      ));
    }
  }

  Widget? _buildLocationIndicator() {
    if (_isCheckingLocation) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        child: Row(children: [
          SizedBox(width: 16, height: 16,
              child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 8),
          Text('جاري تحديد موقعك...',
              style: TextStyle(fontSize: 13, color: Colors.grey)),
        ]),
      );
    }
    if (_savedLocation != null) {
      final sourceText = LocationService.isManualSource(_savedLocation!.source)
          ? '(يدوي)' : '(تلقائي)';
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        child: Row(children: [
          const Icon(Icons.check_circle_rounded,
              color: Colors.green, size: 16),
          const SizedBox(width: 6),
          Expanded(child: Text(
            _savedLocation!.isExpired
                ? 'سيتم التحقق من الموقع عند الطلب'
                : 'تم تحديد موقع التوصيل ✓ $sourceText',
            style: TextStyle(fontSize: 13, color: Colors.green[700],
                fontWeight: FontWeight.w500),
          )),
          TextButton.icon(
            onPressed: () => _showLocationPickerDialog(null),
            icon: const Icon(Icons.edit, size: 14),
            label: const Text('تعديل', style: TextStyle(fontSize: 12)),
            style: TextButton.styleFrom(
                padding: EdgeInsets.zero, minimumSize: Size.zero),
          ),
        ]),
      );
    }
    // إذا لم يوجد موقع، يبقى زر تحديد الموقع واضحاً حتى لو أُغلقت النافذة.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
      child: Row(
        children: [
          const Icon(Icons.location_off_outlined, color: Colors.deepOrange, size: 17),
          const SizedBox(width: 6),
          const Expanded(
            child: Text('لم يتم تحديد موقع التوصيل بعد',
                style: TextStyle(fontSize: 13, color: Colors.deepOrange)),
          ),
          TextButton.icon(
            onPressed: () => _showLocationPickerDialog(null),
            icon: const Icon(Icons.add_location_alt_outlined, size: 16),
            label: const Text('تحديد الموقع'),
          ),
        ],
      ),
    );
  }

  // =======================================================================
  // 🖼️ واجهة المستخدم - تصميم المنصة الأصلي
  // =======================================================================
  @override
  Widget build(BuildContext context) {
    final locationIndicator = _buildLocationIndicator();
    return Scaffold(
      appBar: AppBar(
        title: const Text('منصة بيتي',
            style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: false,
        backgroundColor: Colors.white,
        elevation: 0.5,
        actions: [
          Padding(
            padding: const EdgeInsets.only(
                right: 12.0, top: 10.0, bottom: 10.0, left: 10.0),
            child: InkWell(
              onTap: _openSmartSupportChat,
              borderRadius: BorderRadius.circular(25),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00B4DB), Color(0xFF0083B0)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(25),
                  boxShadow: [BoxShadow(
                    color: const Color(0xFF0083B0).withOpacity(0.4),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  )],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.headset_mic_rounded,
                        color: Colors.white, size: 20),
                    SizedBox(width: 6),
                    Text('الدعم الفني',
                        style: TextStyle(color: Colors.white,
                            fontWeight: FontWeight.bold, fontSize: 13)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => _loadBannersWithCache(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (locationIndicator != null) locationIndicator,
              const BeyteiGrowthTile(),
              if (showBanners && banners.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(15, 10, 15, 10),
                  child: Text('العروض المميزة',
                      style: TextStyle(fontSize: 18,
                          fontWeight: FontWeight.bold)),
                ),
                CarouselSlider(
                  options: CarouselOptions(
                    height: 180.0,
                    autoPlay: true,
                    enlargeCenterPage: true,
                  ),
                  items: banners.map((banner) {
                    return Builder(builder: (BuildContext context) => GestureDetector(
                      onTap: () => _onBannerTapped(banner),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(15),
                        child: Image.network(
                          banner.imageUrl,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          loadingBuilder: (context, child, loadingProgress) =>
                          loadingProgress == null
                              ? child
                              : const Center(child: CircularProgressIndicator()),
                          errorBuilder: (context, error, stackTrace) =>
                          const Center(child: Icon(Icons.error)),
                        ),
                      ),
                    ));
                  }).toList(),
                ),
              ],
              const SizedBox(height: 20),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 15),
                child: Text('خدماتنا',
                    style: TextStyle(fontSize: 18,
                        fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: GridView.count(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    _buildGridCard(
                      context: context,
                      title: 'مطاعم وماركت ',
                      imagePath: 'assets/images/re.jpg',
                      onTap: () => _navigateWithLocationCheck(() {
                        GoRouter.of(context).push('/restaurants-store');
                      }, requireRestaurantArea: true),
                    ),
                    _buildGridCard(
                      context: context,
                      title: 'تكسي بيتي',
                      imagePath: 'assets/images/taxi.png',
                      onTap: () => _navigateWithLocationCheck(() {
                        Navigator.push(context, MaterialPageRoute(
                            builder: (_) => const TaxiAppEntry()));
                      }),
                    ),
                    _buildGridCard(
                      context: context,
                      title: 'الصيدليات',
                      imagePath: 'assets/images/ph.png',
                      onTap: () => _navigateWithLocationCheck(() {
                        context.push('/pharmacy-store');
                      }),
                    ),
                    _buildGridCard(
                      context: context,
                      title: 'بوتيك وكوزمتك بيتي',
                      imagePath: 'assets/images/cosmetics.png',
                      onTap: () { _openedAnySection = true; context.push('/cosmetic-v1'); },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
        selectedItemColor: Colors.deepPurple,
        unselectedItemColor: Colors.grey,
        onTap: (index) {
          if (index == 1) {
            _openedAnySection = true;
            Navigator.push(context, MaterialPageRoute(
                builder: (_) => const BeyteiZoneScreen()));
          }
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'),
          BottomNavigationBarItem(icon: Icon(Icons.stars), label: 'بيتي زون'),
        ],
      ),
    );
  }

  Widget _buildGridCard({
    required BuildContext context,
    required String title,
    required String imagePath,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        elevation: 3,
        shadowColor: Colors.black.withOpacity(0.1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(15)),
                child: Image.asset(imagePath,
                    width: double.infinity, fit: BoxFit.cover),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                  horizontal: 8.0, vertical: 10.0),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.05),
                borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(15)),
              ),
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15,
                    fontWeight: FontWeight.bold, color: Color(0xFF0083B0)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
