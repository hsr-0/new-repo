import '../beytei_growth/growth_tracking.dart';
import '../beytei_growth/growth_panel.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:io';








import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart' hide TextDirection;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:firebase_messaging/firebase_messaging.dart';












import 'dart:ui';
import 'package:mobile_scanner/mobile_scanner.dart'; // ✅ مهم جداً
import 'dart:ui' as ui; // ✅ لحل مشكلة Path
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/rendering.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter/services.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:geolocator/geolocator.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geolocator/geolocator.dart' as geolocator;
import 'package:provider/provider.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart' hide TextDirection;

import 'package:shimmer/shimmer.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:image_picker/image_picker.dart';
import '../main.dart';
import 'OrderTracking.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'customer_order_edits_panel.dart';
import '../services/verified_delivery_location.dart';
import 'package:uuid/uuid.dart'; // أضف هذه المكتبة في pubspec.yaml
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;


// =======================================================================
// --- إعدادات وثوابت عامة للوحدة ---
// =======================================================================
const String BEYTEI_URL = 'https://re.beytei.com';

const String baseUrl = "https://de.beytei.com/api";
const String CONSUMER_KEY = 'ck_d22c789681c4610838f1d39a05dbedcb73a2c810';
const String CONSUMER_SECRET = 'cs_78b90e397bbc2a8f5f5092cca36dc86e55c01c07';
const Duration API_TIMEOUT = Duration(seconds: 30);
const String CACHE_HOME_DATA_KEY = 'cache_home_data_area_'; // سنضيف رقم المنطقة
const String CACHE_RESTAURANTS_KEY = 'cache_all_restaurants_area_';
const String MISWAK_URL = BEYTEI_URL; // المسواك والمطاعم على خادم WordPress نفسه
const String TAXI_URL = 'https://de.beytei.com/api'; // 🚕 تكسي )
const int AD_PRODUCT_ID = 9999; // ⚠️ استبدل هذا الرقم بـ ID منتج "خدمة إعلان" من ووكومرس
const double AD_COST = 3000.0; // تكلفة الإعلان

// =======================================================================
// 📍 خدمة إدارة الموقع المحفوظ (متاحة لجميع الشاشات)
// =======================================================================
// =======================================================================
// 🔄 خدمة التحديث الصامت للموقع عند الدخول/العودة
// =======================================================================
class LocationService {
  static const String LAT_KEY = 'shared_user_latitude';
  static const String LNG_KEY = 'shared_user_longitude';
  static const String LOCATION_SOURCE_KEY = 'shared_location_source';
  static const String LOCATION_TIMESTAMP_KEY = 'shared_location_timestamp';
  static const String AREA_ID_KEY = 'shared_area_id';
  static const String AREA_NAME_KEY = 'shared_area_name';
  static const int LOCATION_MAX_AGE_HOURS = 24;

  static Future<bool> saveLocation(double lat, double lng, {
    String source = 'auto', int? areaId, String? areaName, DateTime? capturedAt,
  }) async {
    final manual = source.contains('manual') || source.contains('map');
    final fix = manual
        ? VerifiedDeliveryLocation.confirmedPin(lat, lng)
        : DeliveryLocationSession.lastDevice;
    if (fix == null || fix.latitude != lat || fix.longitude != lng ||
        !fix.isUsableAt(DateTime.now())) return false;
    await DeliveryLocationSession.select(fix);
    return true;
  }

  static Future<({double lat, double lng, String source, bool isExpired})?>
  getSavedLocation() async {
    await DeliveryLocationSession.load();
    final fix = DeliveryLocationSession.selected;
    return fix == null ? null : (lat: fix.latitude, lng: fix.longitude,
      source: fix.source, isExpired: !fix.isUsableAt(DateTime.now()));
  }

  static Future<({double lat, double lng})?> getSavedLocationSimple() async {
    final fix = await getSavedLocation();
    return fix == null || fix.isExpired ? null : (lat: fix.lat, lng: fix.lng);
  }

  static Future<bool> hasSavedLocation() async => await getSavedLocationSimple() != null;
  static Future<void> clearSavedLocation() => DeliveryLocationSession.clearSelection();

  static Future<geolocator.Position?> tryAutoDetectSilent({
    Duration timeout = const Duration(seconds: 40),
  }) async {
    final fix = await DeliveryLocationSession.measure(force: true);
    final hint = DeliveryLocationSession.lastMapHint;
    return fix != null && hint?.timestamp == fix.capturedAt ? hint : null;
  }

  static Future<geolocator.Position?> tryAutoDetectWithPermission({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final fix = await VerifiedDeliveryLocation.capture(requestPermission: true);
    final hint = DeliveryLocationSession.lastMapHint;
    return fix != null && hint?.timestamp == fix.capturedAt ? hint : null;
  }

  static double calculateDistance(double lat1, double lng1, double lat2, double lng2) =>
      geolocator.Geolocator.distanceBetween(lat1, lng1, lat2, lng2);
}
class AppConstants {

  // مفاتيح الكاش (للزبون فقط)
  static const String CACHE_KEY_RESTAURANTS_PREFIX = 'cache_restaurants_area_';
  static const String CACHE_KEY_MENU_PREFIX = 'cache_menu_restaurant_';
  static const String CACHE_TIMESTAMP_PREFIX = 'cache_time_';
  static const Duration menuCacheLifetime = Duration(hours: 8);
  static const Duration restaurantsCacheLifetime = Duration(hours: 4);
  // Only restaurant state, NOT the catalog, is revalidated frequently.
  static const Duration restaurantStatusFreshness = Duration(seconds: 75);
}

// FCM data payload: {type: "refresh_menu" | "refresh_status", restaurant_id: "123"}.
// Only invalidate the changed restaurant; fallback cache expiration guarantees eventual updates.
class BeyteiMenuCacheEvents {
  static final ValueNotifier<int> changedRestaurant = ValueNotifier<int>(-1);
  // A sequence is necessary: ValueNotifier<int> does not notify when a
  // second refresh_menu arrives for the very same restaurant ID.
  static final ValueNotifier<int> menuChangeSequence = ValueNotifier<int>(0);
  static const Set<String> eventTypes = {
    'refresh_menu', 'refresh_status', 'restaurant_menu_updated',
    'restaurant_updated', 'menu_updated', 'restaurant_status_updated',
  };
  static const Set<String> menuContentEventTypes = {
    'refresh_menu', 'restaurant_menu_updated',
    'restaurant_updated', 'menu_updated',
  };
  static bool isMenuEvent(Map<String, dynamic> data) =>
      eventTypes.contains(data['type']?.toString() ?? '');
  static bool isMenuContentEvent(Map<String, dynamic> data) =>
      menuContentEventTypes.contains(data['type']?.toString() ?? '');

  static void announceMenuChange(int restaurantId) {
    changedRestaurant.value = restaurantId;
    // Repeated events for the same restaurant must still be delivered to UI.
    menuChangeSequence.value = menuChangeSequence.value + 1;
  }

  static Future<int> invalidate(Map<String, dynamic> data) async {
    if (!isMenuEvent(data)) return -1;
    final id = int.tryParse(data['restaurant_id']?.toString() ?? '') ?? 0;
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final menuContentChanged = isMenuContentEvent(data);
    // A change of opening hours must refresh live STATUS, not download the
    // entire menu again. Content edits, in contrast, invalidate the affected
    // menu and its category list, but leave the old snapshot available offline.
    if (menuContentChanged && id > 0) {
      await prefs.setBool('beytei_menu_dirty_$id', true);
      await prefs.setInt('beytei_menu_event_$id',
          (prefs.getInt('beytei_menu_event_$id') ?? 0) + 1);
      await prefs.setInt('cats_cache_time_$id', 0);
    } else if (menuContentChanged) {
      // Area-wide menu change with no specific restaurant ID.
      for (final key in prefs.getKeys().where((x) =>
          x.startsWith(AppConstants.CACHE_KEY_MENU_PREFIX))) {
        final restaurantId = key.substring(AppConstants.CACHE_KEY_MENU_PREFIX.length);
        await prefs.setBool('beytei_menu_dirty_$restaurantId', true);
        await prefs.setInt('beytei_menu_event_$restaurantId',
            (prefs.getInt('beytei_menu_event_$restaurantId') ?? 0) + 1);
        await prefs.setInt('cats_cache_time_$restaurantId', 0);
      }
    }
    if (menuContentChanged) {
      // Keep the old home snapshot for instant painting; revalidate its catalog
      // next entry. A status-only push never invalidates the 4-hour catalog.
      for (final key in prefs.getKeys().where((x) =>
          x.startsWith('${AppConstants.CACHE_TIMESTAMP_PREFIX}home_'))) {
        await prefs.setInt(key, 0);
      }
    }
    return id;
  }

  static Future<void> handleForeground(RemoteMessage message) async {
    final id = await invalidate(message.data);
    if (id == -1) return;
    if (isMenuContentEvent(message.data)) announceMenuChange(id);
    final context = navigatorKey.currentContext;
    if (context == null) return;
    try {
      final provider = Provider.of<CustomerProvider>(context, listen: false);
      // One status batch ONLY in response to an actual update notification.
      await provider.refreshStatusesAfterPush();
    } catch (_) { /* Root widget may not be mounted yet. */ }
  }
}

// 🔥 أضف هذا السطر في البداية لتعريف المفتاح عالمياً
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();

  final messageType = message.data['type'];
  if (BeyteiMenuCacheEvents.isMenuEvent(message.data)) {
    await BeyteiMenuCacheEvents.invalidate(message.data);
    return;
  }

  // 📞 مكالمات VoIP
  if (messageType == 'voip_call') {
    final channelName = message.data['channel_name'];
    final driverName = message.data['driver_name'] ?? 'الكابتن';
    final orderId = message.data['order_id'];

    await SharedPreferences.getInstance().then((prefs) async {
      await prefs.setString('pending_call_channel', channelName ?? '');
      await prefs.setString('pending_call_driver', driverName);
      await prefs.setString('pending_call_order', orderId ?? '');
      await prefs.setBool('pending_call_available', true);
    });

    await NotificationService.display(message);
    return;
  }

  // 🔄 تحديث ملف التسعير
  if (messageType == 'refresh_delivery_config') {
    print("📡 [SilentPush] استلام إشارة تحديث ملف التسعير...");
    final configProvider = DeliveryConfigProvider();
    await configProvider.fetchAndCacheConfig();
    return;
  }

  // ❌ إشعار إلغاء الطلب من السائق (في الخلفية)
  if (messageType == 'driver_cancelled_order') {
    final orderId = message.data['order_id'] ?? 'غير معروف';
    print("🚨 [Background] تم إلغاء الطلب #$orderId من قبل السائق");

    // عرض إشعار محلي فوري للتيم ليدر
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'high_importance_channel',
        'إشعارات الطلبات العاجلة',
        channelDescription: 'تنبيه عند إلغاء طلب من السائق',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound('woo_sound'),
        enableVibration: true,
      ),
    );

    await FlutterLocalNotificationsPlugin().show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      '⚠️ إلغاء طلب!',
      'المندوب قام بإلغاء الطلب #$orderId. راجع لوحة تحكم الطلبات.',
      details,
      payload: orderId,
    );
    return;
  }

  // 📬 باقي الإشعارات العادية
  await NotificationService.display(message);
}

// =======================================================================
// --- PROVIDERS ---
// =======================================================================

class NotificationProvider with ChangeNotifier {
  void triggerRefresh() {
    notifyListeners();
  }
}

class NavigationProvider with ChangeNotifier {
  int _currentIndex = 0;
  int get currentIndex => _currentIndex;

  void changeTab(int index) {
    if (_currentIndex == index) return;
    _currentIndex = index;
    notifyListeners();
  }
}


class ZoneRide {
  final int id;
  final String pickupLocation;
  final String destination;
  final double amount;
  final int status;
  final String customerName;
  final String customerPhone;
  final String? driverName;
  final String? driverPhone;
  final String? createdAt; // 🔥 الحقل الجديد لوقت الرحلة

  // الإحداثيات
  final String? pickupLat;
  final String? pickupLng;
  final String? destLat;
  final String? destLng;

  ZoneRide({
    required this.id,
    required this.pickupLocation,
    required this.destination,
    required this.amount,
    required this.status,
    required this.customerName,
    required this.customerPhone,
    this.driverName,
    this.driverPhone,
    this.createdAt, // 🔥
    this.pickupLat,
    this.pickupLng,
    this.destLat,
    this.destLng,
  });

  factory ZoneRide.fromJson(Map<String, dynamic> json) {
    // قراءة بيانات الزبون
    final user = json['user'] ?? {};
    final customerName = "${user['firstname'] ?? ''} ${user['lastname'] ?? ''}".trim();

    // قراءة بيانات السائق (إن وجد)
    final driver = json['driver'];

    return ZoneRide(
      id: json['id'] ?? 0,
      pickupLocation: json['pickup_location'] ?? json['pickup_address'] ?? 'غير محدد',
      destination: json['destination'] ?? json['destination_address'] ?? 'غير محدد',
      amount: double.tryParse(json['amount'].toString()) ?? 0.0,
      status: int.tryParse(json['status'].toString()) ?? 0,
      customerName: customerName.isNotEmpty ? customerName : 'زبون',
      customerPhone: user['mobile'] ?? 'لا يوجد رقم',
      driverName: driver != null ? "${driver['firstname'] ?? ''} ${driver['lastname'] ?? ''}".trim() : null,
      driverPhone: driver != null ? driver['mobile'] : null,

      // 🔥 قراءة وقت إنشاء الرحلة من السيرفر
      createdAt: json['created_at'],

      // قراءة الإحداثيات
      pickupLat: json['pickup_latitude']?.toString(),
      pickupLng: json['pickup_longitude']?.toString(),
      destLat: json['destination_latitude']?.toString(),
      destLng: json['destination_longitude']?.toString(),
    );
  }
}

class TeamLeaderZoneRidesScreen extends StatefulWidget {
  const TeamLeaderZoneRidesScreen({super.key});

  @override
  State<TeamLeaderZoneRidesScreen> createState() => _TeamLeaderZoneRidesScreenState();
}

class _TeamLeaderZoneRidesScreenState extends State<TeamLeaderZoneRidesScreen> {
  late Future<List<ZoneRide>> _ridesFuture;
  final ApiService _apiService = ApiService();
  String _zoneName = "منطقتي";

  @override
  void initState() {
    super.initState();
    // إعداد اللغة العربية لمكتبة timeago لمرة واحدة عند تشغيل الشاشة
    timeago.setLocaleMessages('ar', timeago.ArMessages());
    _loadData();
  }

  void _loadData() {
    setState(() {
      _ridesFuture = _fetchRides();
    });
  }

  // 🔥 دالة ذكية لتنسيق الوقت (منذ 5 دقائق + الساعة الفعلية)
  String _formatRideTime(String? createdAt) {
    if (createdAt == null || createdAt.isEmpty) return "وقت غير محدد";

    try {
      // تحويل النص إلى DateTime (السيرفر يرسل UTC عادةً لذا نحوله لـ Local)
      DateTime dateTime = DateTime.parse(createdAt).toLocal();

      // الحصول على صيغة "منذ..."
      String ago = timeago.format(dateTime, locale: 'ar');

      // الحصول على الساعة الفعلية
      String clock = DateFormat('hh:mm a', 'ar').format(dateTime);

      return "$ago ($clock)";
    } catch (e) {
      return "خطأ في الوقت";
    }
  }

  Future<List<ZoneRide>> _fetchRides() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('taxi_monitoring_token');
    final zoneId = prefs.getInt('leader_zone_id');
    final zName = prefs.getString('leader_zone_name');

    if (zName != null) {
      setState(() => _zoneName = zName);
    }

    if (token == null || zoneId == null) {
      throw Exception("بيانات الدخول غير مكتملة، يرجى تسجيل الدخول مجدداً.");
    }

    return await _apiService.getTeamLeaderZoneRides(token, zoneId);
  }

  Future<void> _makePhoneCall(String phone) async {
    if (phone.isEmpty || phone == 'لا يوجد رقم') return;
    final Uri launchUri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    }
  }

  Future<void> _openMapRoute(String? pLat, String? pLng, String? dLat, String? dLng) async {
    if (pLat == null || pLng == null || dLat == null || dLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الإحداثيات غير متوفرة لهذه الرحلة.')),
      );
      return;
    }
    final String url = 'https://www.google.com/maps/dir/?api=1&origin=$pLat,$pLng&destination=$dLat,$dLng&travelmode=driving';
    final Uri launchUri = Uri.parse(url);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri, mode: LaunchMode.externalApplication);
    }
  }

  void _notifyDriver(int rideId, String? driverName) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم إرسال تنبيه للسائق $driverName (قيد الربط مع السيرفر)'),
        backgroundColor: Colors.green,
      ),
    );
  }

  Widget _buildStatusBadge(int status) {
    switch (status) {
      case 0: return _badge("معلقة", Colors.orange);
      case 1:
      case 2: return _badge("مقبولة", Colors.blue);
      case 9: return _badge("ملغاة", Colors.red);
      default: return _badge("مكتملة", Colors.green);
    }
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("مراقبة رحلات التكسي", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(_zoneName, style: const TextStyle(fontSize: 12, color: Colors.white70)),
          ],
        ),
        backgroundColor: const Color(0xFF1E3C72),
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadData),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => _loadData(),
        child: FutureBuilder<List<ZoneRide>>(
          future: _ridesFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text("خطأ: ${snapshot.error}", style: const TextStyle(color: Colors.red)));
            }

            final rides = snapshot.data ?? [];
            if (rides.isEmpty) {
              return const Center(child: Text("لا توجد رحلات في منطقتك حالياً.", style: TextStyle(fontSize: 16)));
            }

            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: rides.length,
              itemBuilder: (context, index) {
                final ride = rides[index];
                final hasDriver = ride.driverName != null;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // الرأس: الحالة والسعر + الوقت المنقضي
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text("#${ride.id}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                                const SizedBox(height: 2),
                                // 🔥 عرض الوقت (منذ X دقيقة)
                                Text(
                                  _formatRideTime(ride.createdAt),
                                  style: const TextStyle(fontSize: 11, color: Colors.blueGrey, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                            _buildStatusBadge(ride.status),
                            Text("${ride.amount} د.ع", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 16)),
                          ],
                        ),
                        const Divider(height: 20),

                        // معلومات الزبون
                        Row(
                          children: [
                            const Icon(Icons.person, color: Colors.blueGrey, size: 20),
                            const SizedBox(width: 8),
                            Expanded(child: Text("${ride.customerName} - ${ride.customerPhone}", style: const TextStyle(fontWeight: FontWeight.bold))),
                            IconButton(
                              icon: const Icon(Icons.call, color: Colors.green),
                              onPressed: () => _makePhoneCall(ride.customerPhone),
                            )
                          ],
                        ),

                        // معلومات السائق
                        Row(
                          children: [
                            const Icon(Icons.local_taxi, color: Colors.orange, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                hasDriver ? "الكابتن: ${ride.driverName} - ${ride.driverPhone}" : "لا يوجد سائق حتى الآن",
                                style: TextStyle(fontWeight: FontWeight.bold, color: hasDriver ? Colors.indigo : Colors.grey),
                              ),
                            ),
                            if (hasDriver && ride.driverPhone != null)
                              IconButton(
                                icon: const Icon(Icons.call, color: Colors.green),
                                onPressed: () => _makePhoneCall(ride.driverPhone!),
                              )
                          ],
                        ),
                        const Divider(height: 20),

                        // أزرار العمليات
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.map, size: 18),
                                label: const Text("المسار", style: TextStyle(fontSize: 12)),
                                onPressed: () => _openMapRoute(ride.pickupLat, ride.pickupLng, ride.destLat, ride.destLng),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton.icon(
                                icon: const Icon(Icons.notifications_active, size: 18),
                                label: const Text("تنبيه الكابتن", style: TextStyle(fontSize: 12)),
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
                                onPressed: hasDriver ? () => _notifyDriver(ride.id, ride.driverName) : null,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}


class AuthProvider with ChangeNotifier {
  String? _token;       // توكن سيرفر المطاعم (re.beytei.com)
  String? _miswakToken; // مسواك: نفس توكن re.beytei.com
  String? _taxiToken;   // 🚕 توكن سيرفر التاكسي (banner.beytei.com)
  String? _userRole;    // 'owner' أو 'leader'
  bool _isLoading = true;

  // Getters
  String? get token => _token;
  String? get miswakToken => _miswakToken;
  String? get taxiToken => _taxiToken; // Getter جديد للتاكسي
  String? get userRole => _userRole;
  bool get isLoading => _isLoading;

  // يعتبر مسجل دخول إذا نجح الدخول للسيرفر الرئيسي (المطاعم) على الأقل
  bool get isLoggedIn => _token != null;

  AuthProvider() {
    _checkLoginStatus();
  }

  // استرجاع البيانات عند فتح التطبيق
  Future<void> _checkLoginStatus() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('jwt_token');
    _miswakToken = _token; // لا نستخدم توكن قديم من سيرفر منفصل
    _taxiToken = prefs.getString('taxi_jwt_token'); // 🔥 استرجاع توكن التاكسي
    _userRole = prefs.getString('user_role');
    _isLoading = false;
    notifyListeners();
  }

  // 🔥 دالة تسجيل الدخول الموحدة (المطورة)
// 🔥 دالة تسجيل الدخول الموحدة (مطاعم + مسواك + سائقين Banner)
// 🔥 دالة تسجيل الدخول الموحدة (مطاعم + مسواك + سائقين Banner)
  Future<bool> login(String username, String password, String role, {String? restaurantLat, String? restaurantLng}) async {
    final authService = AuthService();
    _token = await authService.loginToServer(BEYTEI_URL, username, password);

    if (role == 'leader') {
      // خادم واحد وتسجيل دخول واحد للمطاعم والمسواك.
      _miswakToken = _token;

      // 🔥 تسجيل دخول Banner لكي تعمل شاشة "فريقي"
      try {
        _taxiToken = await authService.loginToTaxiServer(username, password);
      } catch (e) {}
    }

    if (_token != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('jwt_token', _token!);
      await prefs.setString('user_role', role);

      if (_miswakToken != null) await prefs.setString('miswak_jwt_token', _miswakToken!);
      if (_taxiToken != null) await prefs.setString('taxi_jwt_token', _taxiToken!); // هذا للـ Banner

// 🔥 الحل الجذري: عدم انتظار تسجيل التوكن لمنع تعليق شاشة الدخول
      authService.registerDeviceTokenTriple(_token, _miswakToken, _taxiToken).catchError((e) {
        print("⚠️ [Auth] فشل تسجيل التوكن في الخلفية: $e");
      });
      // 💡 التعديل هنا: تحديث الرتبة في الذاكرة الحية للمزود (Provider)
      _userRole = role;

      notifyListeners();
      return true;
    }
    return false;
  }

  // تسجيل الخروج
  Future<void> logout(BuildContext context) async {
    final authService = AuthService();

    // إرسال طلب الخروج للسيرفر
    await authService.logout();

    // تصفير المتغيرات
    _token = null;
    _miswakToken = null;
    _taxiToken = null; // تصفير التاكسي
    _userRole = null;

    // مسح البيانات من الذاكرة المحلية
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('jwt_token');
    await prefs.remove('miswak_jwt_token');
    await prefs.remove('taxi_jwt_token'); // 🔥 حذف توكن التاكسي من الذاكرة
    await prefs.remove('user_role');

    // تنظيف البيانات من البروفايدرات الأخرى إذا كان السياق متاحاً
    if (context.mounted) {
      // تنظيف بيانات المطاعم والزبائن (اختياري حسب هيكلة تطبيقك)
      try {
        Provider.of<CustomerProvider>(context, listen: false).clearData();
        Provider.of<RestaurantSettingsProvider>(context, listen: false).clearData();
      } catch (e) {
        print("Note: Could not clear other providers (safe to ignore on logout).");
      }
    }

    notifyListeners();
  }


// 🔥 دالة تسجيل الدخول المخصصة للتيم ليدر (مراقبة التكسي)
// 🔥 دالة مخصصة فقط لسيرفر المراقبة الحية (taxi.beytei.com)
// 🔥 دالة مخصصة فقط لسيرفر المراقبة الحية (taxi.beytei.com)
  Future<bool> loginTeamLeader(String username, String password) async {
    final url = 'https://taxi.beytei.com/team-leader-login';
    _isLoading = true;
    // نستخدم microtask لتجنب تضارب التحديث مع بناء الواجهة
    Future.microtask(() => notifyListeners());

    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
        body: json.encode({'username': username, 'password': password}),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        print("📥 [رد السيرفر عند تسجيل الدخول]: ${response.body}");

        final data = json.decode(response.body);
        if (data['status'] == 'success' || data['token'] != null) {
          final prefs = await SharedPreferences.getInstance();

          await prefs.setString('taxi_monitoring_token', data['token']);

          // حماية آمنة لقراءة الـ zone_id سواء كان نص أو رقم
          int zoneId = 0;
          if (data['user'] != null && data['user']['zone_id'] != null) {
            zoneId = int.tryParse(data['user']['zone_id'].toString()) ?? 0;
          }
          await prefs.setInt('leader_zone_id', zoneId);

          String zoneName = data['user'] != null ? (data['user']['name'] ?? 'منطقتي') : 'منطقتي';
          await prefs.setString('leader_zone_name', zoneName);

          // 🔥🔥🔥 التعديل الجديد: الاشتراك في إشعارات المنطقة 🔥🔥🔥
          try {
            if (zoneId != 0) { // نتأكد أن المنطقة صحيحة وليست 0
              await FirebaseMessaging.instance.subscribeToTopic('taxi_zone_$zoneId');
              print("🔔 [FCM] تم الاشتراك بنجاح في إشعارات المنطقة: taxi_zone_$zoneId");
            }
          } catch (e) {
            print("⚠️ [FCM] فشل الاشتراك في الإشعارات: $e");
          }
          // 🔥🔥🔥 نهاية التعديل 🔥🔥🔥

          _isLoading = false;
          notifyListeners();
          return true;
        }
      }

      print("⚠️ فشل الدخول للسيرفر: ${response.body}");
      _isLoading = false;
      notifyListeners();
      return false;

    } catch (e) {
      print("❌ خطأ في الاتصال بسيرفر التكسي: $e");
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

}


class TeamLeaderHomeScreen extends StatefulWidget {
  final String token;
  const TeamLeaderHomeScreen({super.key, required this.token});

  @override
  State<TeamLeaderHomeScreen> createState() => _TeamLeaderHomeScreenState();
}

class _TeamLeaderHomeScreenState extends State<TeamLeaderHomeScreen> {
  bool _isLoading = true;
  double _walletBalance = 0;
  double _liability = 0;
  double _totalEarnings = 0;
  List<dynamic> _transactions = [];

  @override
  void initState() {
    super.initState();
    _loadWalletData();
  }

  Future<void> _loadWalletData() async {
    setState(() => _isLoading = true);
    final res = await ApiService.getLeaderWallet(widget.token);
    if (mounted) {
      setState(() {
        _isLoading = false;
        if (res['success'] == true) {
          _walletBalance = (res['wallet_balance'] ?? 0).toDouble();
          _liability = (res['liability'] ?? 0).toDouble();
          _totalEarnings = (res['total_earnings'] ?? 0).toDouble();
          _transactions = res['transactions'] ?? [];
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'لوحة تحكم التيم ليدر',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          // 1️⃣ أيقونة فريقي (كما طلبت)
          IconButton(
            icon: const Icon(Icons.people, color: Colors.white),
            tooltip: 'فريقي',
            onPressed: () {
              // يمكنك استبدال هذا بالتنقل الفعلي لشاشة الفريق
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('جاري فتح شاشة فريقي...')),
              );
              // Navigator.push(context, MaterialPageRoute(builder: (_) => TeamScreen(token: widget.token)));
            },
          ),

          // 2️⃣ أيقونة التصفية (بجانب فريقي)
          IconButton(
            icon: const Icon(Icons.qr_code_scanner, color: Colors.white),
            tooltip: 'تصفية الحسابات',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TeamLeaderSettlementScreen(token: widget.token),
                ),
              ).then((_) => _loadWalletData()); // تحديث البيانات عند العودة
            },
          ),

          // 3️⃣ أيقونة التحديث
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'تحديث البيانات',
            onPressed: _loadWalletData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: _loadWalletData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              children: [
                // 💰 بطاقة المحفظة
                _buildWalletCard(),
                const SizedBox(height: 20),

                // 📊 الإحصائيات
                _buildStatsRow(),
                const SizedBox(height: 20),

                // 🔘 زر التصفية السريع (في الوسط أيضاً لسهولة الوصول)
                _buildSettlementButton(),
                const SizedBox(height: 25),

                // 📜 سجل المعاملات
                _buildTransactionsSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWalletCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E3C72), Color(0xFF2A5298)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.indigo.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          const Icon(Icons.account_balance_wallet, size: 50, color: Colors.white),
          const SizedBox(height: 10),
          const Text(
            'رصيد المحفظة',
            style: TextStyle(color: Colors.white70, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            '${NumberFormat('#,###').format(_walletBalance)} د.ع',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 36,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _walletBalance >= 0 ? 'متاح للسحب' : 'عليك للمنصة',
            style: TextStyle(
              color: _walletBalance >= 0 ? Colors.green.shade300 : Colors.red.shade300,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            icon: Icons.trending_up,
            title: 'إجمالي الأرباح',
            value: NumberFormat('#,###').format(_totalEarnings),
            color: Colors.green,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            icon: Icons.arrow_downward,
            title: 'الديون',
            value: NumberFormat('#,###').format(_liability),
            color: Colors.red,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String title,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 30),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
          const SizedBox(height: 5),
          Text(
            '$value د.ع',
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettlementButton() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10),
        ],
      ),
      child: Column(
        children: [
          const Icon(Icons.qr_code_scanner, size: 50, color: Colors.indigo),
          const SizedBox(height: 10),
          const Text(
            'بدء عملية التصفية',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo),
          ),
          const SizedBox(height: 5),
          const Text(
            'امسح باركود المندوب لمراجعة التعويضات وإتمام التصفية',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.qr_code_scanner, color: Colors.white),
              label: const Text('مسح الباركود', style: TextStyle(fontSize: 16, color: Colors.white)),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TeamLeaderSettlementScreen(token: widget.token),
                  ),
                ).then((_) => _loadWalletData());
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.history, color: Colors.indigo),
              SizedBox(width: 8),
              Text('سجل المعاملات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 15),
          if (_transactions.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('لا توجد معاملات', style: TextStyle(color: Colors.grey)),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _transactions.length > 10 ? 10 : _transactions.length,
              itemBuilder: (context, index) {
                final tx = _transactions[index];
                return _buildTransactionItem(tx);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildTransactionItem(dynamic tx) {
    final bool isIncome = (tx['type'] == 'settlement_received');
    final double amount = (tx['amount'] ?? 0).toDouble();
    final String driverName = tx['driver_name'] ?? 'غير معروف';
    final String timestamp = tx['timestamp'] ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isIncome ? Colors.green.shade50 : Colors.red.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isIncome ? Colors.green.shade200 : Colors.red.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  driverName,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  timestamp,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
                ),
              ],
            ),
          ),
          Text(
            '${isIncome ? '+' : '-'}${NumberFormat('#,###').format(amount)} د.ع',
            style: TextStyle(
              color: isIncome ? Colors.green.shade700 : Colors.red.shade700,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
class TeamLeaderSettlementScreen extends StatefulWidget {
  final String token;
  const TeamLeaderSettlementScreen({super.key, required this.token});

  @override
  State<TeamLeaderSettlementScreen> createState() => _TeamLeaderSettlementScreenState();
}

class _TeamLeaderSettlementScreenState extends State<TeamLeaderSettlementScreen> {
  bool _isScanning = true;
  bool _isLoadingDetails = false;
  String? _barcodeToken;

  // بيانات المندوب
  String _driverName = '';
  double _liability = 0;
  double _pendingCompensation = 0;
  double _lockedCashback = 0;
  double _unlockedCashback = 0;

  // الطلبات
  List<dynamic> _orders = [];
  Set<int> _approvedOrders = {};
  Set<int> _rejectedOrders = {};

  // مبلغ الكاش المستلم
  final TextEditingController _cashController = TextEditingController();

  @override
  void dispose() {
    _cashController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('تصفية حساب المندوب', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: _isScanning ? _buildScannerView() : _buildDetailsView(),
    );
  }

  Widget _buildScannerView() {
    return Container(
      color: Colors.black,
      child: Stack(
        children: [
          MobileScanner(
            onDetect: (capture) {
              final String? code = capture.barcodes.first.rawValue;
              if (code != null && !_isLoadingDetails) {
                _handleBarcodeScanned(code);
              }
            },
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: ScannerOverlayPainter(),
            ),
          ),
          Positioned(
            top: 50,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.9),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Text(
                'وجّه الكاميرا نحو باركود المندوب',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
            ),
          ),
          Positioned(
            bottom: 50,
            left: 20,
            right: 20,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.close, color: Colors.white),
              label: const Text('إلغاء', style: TextStyle(color: Colors.white, fontSize: 16)),
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsView() {
    if (_isLoadingDetails) {
      return const Center(child: CircularProgressIndicator());
    }

    final double totalCompensation = _pendingCompensation + _lockedCashback + _unlockedCashback;
    final double netAmount = totalCompensation - _liability;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // معلومات المندوب
          _buildDriverInfoCard(),
          const SizedBox(height: 20),

          // الملخص المالي
          _buildFinancialSummaryCard(netAmount),
          const SizedBox(height: 20),

          // قائمة الطلبات
          const Text('الطلبات التي تحتوي على خصم', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          if (_orders.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text('لا توجد طلبات بخصم', textAlign: TextAlign.center),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _orders.length,
              itemBuilder: (context, index) {
                return _buildOrderCard(_orders[index]);
              },
            ),

          const SizedBox(height: 25),

          // إدخال المبلغ المستلم
          _buildCashInputSection(),
          const SizedBox(height: 20),

          // زر التأكيد
          _buildConfirmButton(),
        ],
      ),
    );
  }

  Widget _buildDriverInfoCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
      ),
      child: Column(
        children: [
          const Icon(Icons.person, size: 50, color: Colors.indigo),
          const SizedBox(height: 10),
          Text(
            _driverName,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 5),
          const Text('مندوب', style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildFinancialSummaryCard(double netAmount) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: netAmount >= 0 ? [Colors.green.shade400, Colors.green.shade600] : [Colors.red.shade400, Colors.red.shade600],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: (netAmount >= 0 ? Colors.green : Colors.red).withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSummaryItem('الديون', _liability, Colors.white),
              _buildSummaryItem('التعويضات', _pendingCompensation + _lockedCashback + _unlockedCashback, Colors.white),
            ],
          ),
          const Divider(color: Colors.white54, height: 30),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('الصافي: ', style: TextStyle(fontSize: 18, color: Colors.white)),
              Text(
                '${NumberFormat('#,###').format(netAmount.abs())} د.ع',
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ],
          ),
          Text(
            netAmount >= 0 ? '(المنصة تدفع للمندوب)' : '(المندوب يدفع للمنصة)',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(String label, double value, Color color) {
    return Column(
      children: [
        Text(label, style: TextStyle(color: color.withOpacity(0.9), fontSize: 14)),
        const SizedBox(height: 5),
        Text(
          '${NumberFormat('#,###').format(value)} د.ع',
          style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final int orderId = order['order_id'] ?? 0;
    final double discount = (order['discount_amount'] ?? 0).toDouble();
    final String receiptUrl = order['receipt_url'] ?? '';
    final String customerPhone = order['customer_phone'] ?? '';
    final String orderDate = order['order_date'] ?? '';

    final bool isApproved = _approvedOrders.contains(orderId);
    final bool isRejected = _rejectedOrders.contains(orderId);

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isApproved ? Colors.green : (isRejected ? Colors.red : Colors.grey.shade300),
          width: 2,
        ),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('طلب #$orderId', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isApproved ? Colors.green.shade100 : (isRejected ? Colors.red.shade100 : Colors.orange.shade100),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isApproved ? '✅ معتمد' : (isRejected ? '❌ مرفوض' : ' معلق'),
                  style: TextStyle(
                    color: isApproved ? Colors.green.shade700 : (isRejected ? Colors.red.shade700 : Colors.orange.shade700),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.account_balance_wallet, color: Colors.green, size: 18),
              const SizedBox(width: 8),
              const Text('قيمة الخصم:', style: TextStyle(color: Colors.grey)),
              const Spacer(),
              Text('${NumberFormat('#,###').format(discount)} د.ع', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 16)),
            ],
          ),
          if (customerPhone.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.phone, color: Colors.blue, size: 18),
                const SizedBox(width: 8),
                const Text('الزبون:', style: TextStyle(color: Colors.grey)),
                const SizedBox(width: 8),
                Text(customerPhone, style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ],
          if (receiptUrl.isNotEmpty) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => _showReceiptImage(receiptUrl),
              child: Container(
                height: 100,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    receiptUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => const Center(child: Icon(Icons.broken_image, color: Colors.grey)),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: isApproved || isRejected ? null : () => _approveOrder(orderId),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('✅ اعتماد', style: TextStyle(color: Colors.white)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: isApproved || isRejected ? null : () => _rejectOrder(orderId),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('❌ رفض', style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCashInputSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('المبلغ النقدي المستلم من المندوب', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(
            controller: _cashController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              hintText: 'أدخل المبلغ',
              prefixIcon: const Icon(Icons.money),
              suffixText: 'د.ع',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              filled: true,
              fillColor: Colors.grey.shade50,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        icon: const Icon(Icons.check_circle, color: Colors.white),
        label: const Text('تأكيد التصفية', style: TextStyle(fontSize: 18, color: Colors.white)),
        onPressed: _confirmSettlement,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.indigo,
          padding: const EdgeInsets.symmetric(vertical: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  void _handleBarcodeScanned(String code) async {
    if (!code.startsWith('SETTLE_')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الباركود غير صالح! يجب أن يكون SETTLE_...'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() {
      _isScanning = false;
      _isLoadingDetails = true;
      _barcodeToken = code;
    });

    final res = await ApiService.getSettlementDetails(widget.token, code);

    setState(() {
      _isLoadingDetails = false;
      if (res['success'] == true) {
        _driverName = res['driver_name'] ?? '';
        _liability = (res['liability'] ?? 0).toDouble();
        _pendingCompensation = (res['pending_compensation'] ?? 0).toDouble();
        _lockedCashback = (res['locked_cashback'] ?? 0).toDouble();
        _unlockedCashback = (res['unlocked_cashback'] ?? 0).toDouble();
        _orders = res['orders'] ?? [];
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message'] ?? 'فشل جلب البيانات'), backgroundColor: Colors.red),
        );
      }
    });
  }

  void _approveOrder(int orderId) {
    setState(() {
      _approvedOrders.add(orderId);
      _rejectedOrders.remove(orderId);
    });
  }

  void _rejectOrder(int orderId) {
    setState(() {
      _rejectedOrders.add(orderId);
      _approvedOrders.remove(orderId);
    });
  }

  Future<void> _confirmSettlement() async {
    if (_barcodeToken == null) return;

    final double cashReceived = double.tryParse(_cashController.text) ?? 0;
    if (cashReceived <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إدخال المبلغ المستلم'), backgroundColor: Colors.orange),
      );
      return;
    }

    if (_approvedOrders.isEmpty && _rejectedOrders.isEmpty && _orders.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى مراجعة الطلبات (اعتماد أو رفض)'), backgroundColor: Colors.orange),
      );
      return;
    }

    final List<int> reviewedOrders = _approvedOrders.union(_rejectedOrders).toList();

    final res = await ApiService.confirmSettlement(
      widget.token,
      _barcodeToken!,
      cashReceived,
      reviewedOrders,
    );

    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ تم تأكيد التصفية بنجاح!'), backgroundColor: Colors.green),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['message'] ?? 'فشل التصفية'), backgroundColor: Colors.red),
      );
    }
  }

  void _showReceiptImage(String url) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        child: InteractiveViewer(
          child: Image.network(url),
        ),
      ),
    );
  }
}

// رسم إطار المسح
// ✅ كلاس رسم الإطار المصحح
class ScannerOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withOpacity(0.7)
      ..style = PaintingStyle.fill;

    final rect = Rect.fromLTWH(50, size.height * 0.3, size.width - 100, 250);

    // ✅ استخدام Path العادي من dart:ui
    final path = ui.Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRect(rect)
      ..fillType = ui.PathFillType.evenOdd;

    canvas.drawPath(path, paint);

    // رسم الإطار
    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    canvas.drawRect(rect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
class CustomerProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();

  Map<String, List<dynamic>> _homeData = {};
  List<Restaurant> _allRestaurants = [];
  Map<int, List<FoodItem>> _menuItems = {};
  final Map<int, List<dynamic>> _menuSections = {};
  final Map<int, bool> _menuAcceptingOrders = {};
  // Separate live status from the 8h menu cache and 4h catalog cache.
  final Map<int, bool> _liveAcceptingOrders = {};
  final Map<int, DateTime> _liveStatusFetchedAt = {};
  final Map<int, String> _menuOperationMode = {};
  final Map<int, DateTime?> _menuPausedUntil = {};
  final Map<int, String> _menuAutoOpen = {};
  final Map<int, String> _menuAutoClose = {};
  final Map<int, Map<String, dynamic>> _menuWeeklySchedule = {};
  final Set<int> _modernMenuIds = {};
  bool hasBundledMenuFor(int restaurantId) => _modernMenuIds.contains(restaurantId);
  List<dynamic> sectionsFor(int restaurantId) => _menuSections[restaurantId] ?? [];
  static const _beyteiWeekKeys=['sun','mon','tue','wed','thu','fri','sat'];
  List<Map<String,dynamic>> _weeklyWindows(int restaurantId,int weekday) {
    final week=_menuWeeklySchedule[restaurantId];
    if(week==null)return [];
    final raw=week[_beyteiWeekKeys[weekday%7]];
    return raw is List?raw.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():[];
  }
  int? _toMinutes(dynamic raw){
    final value=raw?.toString()??'';
    if(!RegExp(r'^\d{2}:\d{2}$').hasMatch(value))return null;
    final hour=int.parse(value.substring(0,2)),minute=int.parse(value.substring(3));
    return hour>23||minute>59?null:hour*60+minute;
  }
  bool _isWeeklyOpen(int id,DateTime now){
    final dow=now.weekday%7; // Sunday=0
    final minute=now.hour*60+now.minute;
    for(final window in _weeklyWindows(id,dow)){
      final start=_toMinutes(window['start']),end=_toMinutes(window['end']);
      if(start==null||end==null||start==end)continue;
      if(start<end && minute>=start && minute<end)return true;
      if(start>end && minute>=start)return true;
    }
    for(final window in _weeklyWindows(id,(dow+6)%7)){
      final start=_toMinutes(window['start']),end=_toMinutes(window['end']);
      if(start!=null&&end!=null&&start>end&&minute<end)return true;
    }
    return false;
  }
  bool hasFreshLiveStatus(int restaurantId) {
    final fetchedAt = _liveStatusFetchedAt[restaurantId];
    return fetchedAt != null &&
        DateTime.now().difference(fetchedAt) < AppConstants.restaurantStatusFreshness;
  }

  bool? acceptingOrdersFor(int restaurantId) {
    // Live server status (including manual closures and temporary pauses) wins.
    final fetchedAt = _liveStatusFetchedAt[restaurantId];
    if (fetchedAt != null &&
        DateTime.now().difference(fetchedAt) < AppConstants.restaurantStatusFreshness) {
      return _liveAcceptingOrders[restaurantId];
    }
    final lastStatus = _menuAcceptingOrders[restaurantId];
    if (lastStatus == null) return null;
    final pausedUntil = _menuPausedUntil[restaurantId];
    if (pausedUntil != null && pausedUntil.isAfter(DateTime.now())) return false;
    if (_menuOperationMode[restaurantId] == 'auto') {
      if(_menuWeeklySchedule.containsKey(restaurantId))return _isWeeklyOpen(restaurantId,DateTime.now());
      final open = _menuAutoOpen[restaurantId];
      final close = _menuAutoClose[restaurantId];
      if (open != null && close != null &&
          RegExp(r'^\d{2}:\d{2}$').hasMatch(open) &&
          RegExp(r'^\d{2}:\d{2}$').hasMatch(close)) {
        final now = DateTime.now();
        final minute = now.hour * 60 + now.minute;
        final op = int.parse(open.substring(0, 2)) * 60 + int.parse(open.substring(3));
        final cl = int.parse(close.substring(0, 2)) * 60 + int.parse(close.substring(3));
        // Preserves overnight schedules; actual server checks still govern checkout.
        if (op != cl) return op < cl ? minute >= op && minute < cl : (minute >= op || minute < cl);
      }
    }
    return lastStatus;
  }

  Duration? timeUntilLocalAvailabilityChange(int restaurantId) {
    if (_menuOperationMode[restaurantId] != 'auto') return null;
    if(_menuWeeklySchedule.containsKey(restaurantId)){
      final now=DateTime.now();
      final midnight=DateTime(now.year,now.month,now.day);
      Duration? nearest;
      for(var day=0;day<8;day++){
        final date=midnight.add(Duration(days:day));
        for(final w in _weeklyWindows(restaurantId,date.weekday%7)){
          final start=_toMinutes(w['start']),end=_toMinutes(w['end']);
          if(start==null||end==null||start==end)continue;
          for(final point in [date.add(Duration(minutes:start)),
            date.add(Duration(minutes:end+(start>end?1440:0)))] ){
            if(!point.isAfter(now))continue;
            final delta=point.difference(now);
            if(nearest==null||delta<nearest)nearest=delta;
          }
        }
      }
      return nearest;
    }
    final open = _menuAutoOpen[restaurantId];
    final close = _menuAutoClose[restaurantId];
    final valid = RegExp(r'^\d{2}:\d{2}$');
    if (open == null || close == null || !valid.hasMatch(open) || !valid.hasMatch(close)) return null;
    final now = DateTime.now();
    final times = [open, close];
    final delays = <Duration>[];
    for (final value in times) {
      var next = DateTime(now.year, now.month, now.day,
          int.parse(value.substring(0, 2)), int.parse(value.substring(3)));
      if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
      delays.add(next.difference(now));
    }
    delays.sort((a,b) => a.compareTo(b));
    return delays.first;
  }

  Duration? timeUntilProductAvailabilityChange(int restaurantId) {
    final now=DateTime.now();
    final today=DateTime(now.year,now.month,now.day);
    Duration? best;
    for(final item in _menuItems[restaurantId]??<FoodItem>[]){
      for(final time in [item.availabilityStart,item.availabilityEnd]){
        if(!RegExp(r'^\d{2}:\d{2}$').hasMatch(time))continue;
        final h=int.tryParse(time.substring(0,2)),m=int.tryParse(time.substring(3));
        if(h==null||m==null||h>23||m>59)continue;
        var next=today.add(Duration(hours:h,minutes:m));
        if(!next.isAfter(now))next=next.add(const Duration(days:1));
        final delta=next.difference(now);
        if(best==null||delta<best)best=delta;
      }
    }
    return best;
  }

  void reapplyCachedAvailability(int restaurantId) {
    final accepting = acceptingOrdersFor(restaurantId) ?? false;
    final eligible = _allRestaurants.any((r) => r.id == restaurantId && r.isDeliverable);
    for (final product in _menuItems[restaurantId] ?? <FoodItem>[]) {
      product.isDeliverable = accepting && eligible && product.canBuyAtThisTime;
    }
    notifyListeners();
  }

  String openingLabelFor(int restaurantId, Restaurant fallback) {
    final value = _menuAutoOpen[restaurantId] ?? fallback.autoOpenTime;
    if (!fallback.isOpen && fallback.nextOpenLabel.isNotEmpty) return fallback.nextOpenLabel;
    return RegExp(r'^\d{2}:\d{2}$').hasMatch(value)
        ? beyteiTime12(value) : 'الوقت الذي يحدده المطعم';
  }

  Future<void> refreshVisibleStatuses({bool force = false}) async {
    if (_allRestaurants.isEmpty || _lastLoadedAreaId <= 0) return;
    await _refreshRestaurantStatusesSilently(_lastLoadedAreaId, force: force);
  }

  Future<void> refreshStatusesAfterPush() async {
    if (_allRestaurants.isEmpty || _lastLoadedAreaId <= 0) return;
    await _refreshRestaurantStatusesSilently(_lastLoadedAreaId, force: true);
  }

  // Refresh exactly one store on entering a menu / when its opening boundary passes.
  Future<bool> refreshRestaurantStatusNow(int restaurantId) async {
    if (restaurantId <= 0) return false;
    try {
      final statuses = await _apiService.checkRestaurantsStatusLight([restaurantId]);
      if (statuses.isEmpty) return false;
      final changed = _applyRestaurantStatuses(statuses);
      if (changed) {
        notifyListeners();
        if (_lastLoadedAreaId > 0) await _persistCurrentRestaurantStatuses(_lastLoadedAreaId);
      }
      return changed;
    } catch (error) {
      debugPrint('Restaurant live status refresh failed: $error');
      return false; // Preserve last good state; never invent an OPEN response.
    }
  }

  // قائمة العروض النشطة
  List<Offer> _activeOffers = [];
  // BEYTEI V47: separate live joint promotions feed; old on_sale offers remain untouched.
  List<BeyteiJointRestaurantOffer> _jointRestaurantOffers = [];
  int _jointRequestedAreaId = -1;
  int _jointOfferRequestSequence = 0;
  Timer? _jointOfferExpiryTimer;

  int _lastLoadedAreaId = -1;
  bool _isRefreshingStatuses = false;
  DateTime? _lastStatusRefresh;
  bool _isLoadingHome = false;
  bool _isLoadingMenu = false;
  bool _hasError = false;

  // --- Getters ---
  Map<String, List<dynamic>> get homeData => _homeData;
  List<Restaurant> get allRestaurants => _allRestaurants;

  // V13: available restaurants first, closed stores at the bottom.
  // Sort a copy to preserve the server's original order within each status group.
  List<Restaurant> get orderedRestaurants {
    final result = List<Restaurant>.of(_allRestaurants);
    final originalOrder = <int, int>{
      for (var i = 0; i < result.length; i++) result[i].id: i,
    };
    int rank(Restaurant r) => r.isOpen && r.isDeliverable ? 0 :
    r.isOpen ? 1 : 2;
    result.sort((a, b) {
      final priority = rank(a).compareTo(rank(b));
      return priority != 0 ? priority :
      (originalOrder[a.id] ?? 0).compareTo(originalOrder[b.id] ?? 0);
    });
    return result;
  }
  Map<int, List<FoodItem>> get menuItems => _menuItems;
  List<Offer> get activeOffers => _activeOffers;
  List<BeyteiJointRestaurantOffer> get jointRestaurantOffers =>
      _jointRestaurantOffers.where((o) => o.isCurrent).toList(growable: false);

  void _scheduleJointOfferExpiry() {
    _jointOfferExpiryTimer?.cancel();
    final dates = _jointRestaurantOffers.map((o) => o.expiresAt)
        .whereType<DateTime>().where((d) => d.isAfter(DateTime.now())).toList()..sort();
    if (dates.isEmpty) return;
    _jointOfferExpiryTimer = Timer(dates.first.difference(DateTime.now()), () {
      _jointRestaurantOffers = jointRestaurantOffers;
      notifyListeners();
      _scheduleJointOfferExpiry();
    });
  }

  bool get isLoadingHome => _isLoadingHome;
  bool get isLoadingRestaurants => _isLoadingHome;
  bool get isLoadingMenu => _isLoadingMenu;
  bool get hasError => _hasError;

  // --- Clear Data ---
  void clearData() {
    _homeData = {};
    _allRestaurants = [];
    _menuItems = {};
    _menuSections.clear();
    _menuAcceptingOrders.clear();
    _liveAcceptingOrders.clear();
    _liveStatusFetchedAt.clear();
    _menuOperationMode.clear();
    _menuPausedUntil.clear();
    _menuAutoOpen.clear();
    _menuWeeklySchedule.clear();
    _menuAutoClose.clear();
    _modernMenuIds.clear();
    _activeOffers = [];
    _jointRestaurantOffers = [];
    _jointRequestedAreaId = -1;
    _jointOfferRequestSequence++;
    _jointOfferExpiryTimer?.cancel();
    _lastLoadedAreaId = -1;
    _lastStatusRefresh = null;
    _hasError = false;
    notifyListeners();
  }

  // BEYTEI V47: live promotion catalogue. Never calculate/authorize money from this feed.
  // If server/feature flag is unavailable, preserve existing on-sale offers.
  Future<void> fetchJointRestaurantOffers(int areaId) async {
    final request = ++_jointOfferRequestSequence;
    if (_jointRequestedAreaId != areaId) {
      _jointRestaurantOffers = [];
      _jointOfferExpiryTimer?.cancel();
    }
    _jointRequestedAreaId = areaId;
    try {
      final uri = Uri.parse(
          'https://de.beytei.com/api/beytei/promotions/v47/offers?area_id=$areaId');
      final response = await http.get(uri, headers: {'Accept':'application/json'})
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        if (_jointRequestedAreaId == areaId && request == _jointOfferRequestSequence) {
          _jointRestaurantOffers = [];
          _jointOfferExpiryTimer?.cancel();
          notifyListeners();
        }
        return;
      }
      final data = json.decode(response.body);
      if (data is! Map || data['success'] != true || data['checkout_ready'] != true ||
          data['offers'] is! List) {
        if (_jointRequestedAreaId == areaId && request == _jointOfferRequestSequence) {
          _jointRestaurantOffers = [];
          _jointOfferExpiryTimer?.cancel();
          notifyListeners();
        }
        return;
      }
      final rows = (data['offers'] as List)
          .whereType<Map>()
          .map((row) => BeyteiJointRestaurantOffer.fromJson(
          Map<String, dynamic>.from(row)))
          .where((o) => o.restaurantId > 0 && o.areaId == areaId && o.checkoutReady && o.isCurrent)
          .toList();
      // Area switch protection: never show Aziziyah offers in another zone.
      if (_jointRequestedAreaId != areaId || request != _jointOfferRequestSequence) return;
      _jointRestaurantOffers = rows;
      _scheduleJointOfferExpiry();
      notifyListeners();
    } catch (_) {
      if (_jointRequestedAreaId == areaId && request == _jointOfferRequestSequence) {
        _jointRestaurantOffers = [];
        _jointOfferExpiryTimer?.cancel();
        notifyListeners();
      }
    }
  }

  // ============================================================
  // 🔥 دالة جلب العروض (On Sale Items)
  // ============================================================
  Future<void> fetchOffers(int areaId) async {
    try {
      print("🔄 جاري جلب العروض وتصفيتها حسب المنطقة: $areaId...");

      final rawItems = await _apiService.getOnSaleItems();
      final Set<int> deliverableRestaurantIds = await _apiService.getDeliverableRestaurantIds(areaId);

      final filteredItems = rawItems.where((item) {
        final isAllowed = deliverableRestaurantIds.contains(item.categoryId);
        return isAllowed;
      }).toList();

      _activeOffers = filteredItems.map((item) {
        String cleanDesc = item.description.replaceAll(RegExp(r'<[^>]*>|&nbsp;'), '').trim();
        return Offer(
          id: item.id,
          restaurantId: item.categoryId,
          title: item.name,
          description: cleanDesc.isNotEmpty ? cleanDesc : '🔥 عرض مميز لفترة محدودة!',
          imageUrl: item.imageUrl,
          price: item.displayPrice,
        );
      }).toList();

      notifyListeners();
      print("✅ تم جلب وتصفية ${_activeOffers.length} عرض خاص بالمنطقة $areaId.");

    } catch (e) {
      print("⚠️ خطأ في جلب العروض: $e");
      _activeOffers = [];
      notifyListeners();
    }
  }

  // ============================================================
  // 1. جلب بيانات الصفحة الرئيسية (المطاعم) - 🔥 النظام الهجين الذكي
  // ============================================================
  // 1. جلب بيانات الصفحة الرئيسية (المطاعم) - 🔥 النظام الهجين الذكي
  // ============================================================
  Future<void> fetchHomeData(int areaId, {bool isRefresh = false}) async {
    if (_lastLoadedAreaId != areaId) {
      // Never display cached restaurants from a different delivery area.
      _homeData = {};
      _allRestaurants = [];
      _activeOffers = [];
      _lastStatusRefresh = null;
      _liveAcceptingOrders.clear();
      _liveStatusFetchedAt.clear();
    }
    final inMemory = _lastLoadedAreaId == areaId && _allRestaurants.isNotEmpty;
    _lastLoadedAreaId = areaId;
    _hasError = false;

    // Paint the previous snapshot immediately; status refresh never blocks the grid.
    if (!isRefresh) {
      final isValid = await _isCacheValid('${AppConstants.CACHE_TIMESTAMP_PREFIX}home_$areaId',
          minutes: AppConstants.restaurantsCacheLifetime.inMinutes);
      if (!inMemory) await _loadHomeFromCache(areaId);
      if (isValid && _allRestaurants.isNotEmpty) {
        _isLoadingHome = false;
        notifyListeners();
        unawaited(_refreshRestaurantStatusesSilently(areaId));
        return;
      }
      if (_allRestaurants.isNotEmpty) notifyListeners();
    }

    if (_homeData.isEmpty) {
      _isLoadingHome = true;
      notifyListeners();
    }

    try {
      // 🔥 جلب البيانات من الشبكة
      final results = await Future.wait([
        _apiService.getRawDeliverableIds(areaId),
        _apiService.getRawRestaurants(areaId, forceRefresh: isRefresh),
      ]);

      final deliverableJson = results[0];
      final restaurantsJson = results[1];
      _processAndSetHomeData(deliverableJson, restaurantsJson);

      await _saveHomeToCache(areaId, deliverableJson, restaurantsJson);
      // Keep fast catalog painting but always bypass stored opening flags on refresh.
      if (isRefresh) {
        await _refreshRestaurantStatusesSilently(areaId, force: true);
      } else {
        unawaited(_refreshRestaurantStatusesSilently(areaId));
      }
    } catch (e) {
      print("⚠️ فشل تحديث المطاعم من الشبكة: $e");
      if (_homeData.isEmpty) _hasError = true;
    } finally {
      _isLoadingHome = false;
      notifyListeners();
    }
  }

  // Catalog remains cached for 4 hours; opening flags are independent.
  // A short throttle avoids duplicate calls if several home widgets load together.
  Future<void> _refreshRestaurantStatusesSilently(int areaId,
      {bool force = false}) async {
    if (_lastLoadedAreaId != areaId || _allRestaurants.isEmpty ||
        _isRefreshingStatuses) return;
    final now = DateTime.now();
    if (!force && _lastStatusRefresh != null &&
        now.difference(_lastStatusRefresh!) < const Duration(seconds: 30)) return;
    _isRefreshingStatuses = true;
    try {
      final success = await _fetchAndApplyFreshStatuses();
      if (!success || _lastLoadedAreaId != areaId) return;
      _lastStatusRefresh = DateTime.now();
      notifyListeners();
      // Update cached flags without extending the 4-hour catalog TTL.
      await _persistCurrentRestaurantStatuses(areaId);
    } catch (error) {
      debugPrint('Background restaurant status sync skipped: $error');
      // Do not mark failure as fresh: next entry is allowed to retry.
    } finally {
      _isRefreshingStatuses = false;
    }
  }

  Future<void> _persistCurrentRestaurantStatuses(int areaId) async {
    if (areaId <= 0 || _lastLoadedAreaId != areaId) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      '${AppConstants.CACHE_KEY_RESTAURANTS_PREFIX}${areaId}_list',
      jsonEncode(_allRestaurants.map((r) => r.toJson()).toList()),
    );
  }

  // Only apply verified data returned from the server. One malformed row cannot
  // silently force a different restaurant to close.
  bool _applyRestaurantStatuses(List<dynamic> statuses) {
    if (statuses.isEmpty) return false;
    final now = DateTime.now();
    var updated = false;
    final indexById = <int, int>{
      for (var i = 0; i < _allRestaurants.length; i++) _allRestaurants[i].id: i,
    };
    for (final status in statuses) {
      if (status is! Map || !status.containsKey('is_open')) continue;
      final id = int.tryParse(status['id']?.toString() ?? '') ?? -1;
      final index = indexById[id];
      if (index == null) continue;
      final flag = status['is_open'];
      if (flag != true && flag != false && flag != 0 && flag != 1 &&
          flag?.toString().toLowerCase() != 'true' &&
          flag?.toString().toLowerCase() != 'false') continue;
      final serverIsOpen = flag == true || flag == 1 ||
          flag.toString().toLowerCase() == 'true';
      final old = _allRestaurants[index];
      _allRestaurants[index] = Restaurant(
        id: old.id,
        name: old.name,
        imageUrl: old.imageUrl,
        isDeliverable: old.isDeliverable,
        averageRating: old.averageRating,
        ratingCount: old.ratingCount,
        latitude: old.latitude,
        longitude: old.longitude,
        isOpen: serverIsOpen,
        autoOpenTime: status['auto_open']?.toString() ?? old.autoOpenTime,
        autoCloseTime: status['auto_close']?.toString() ?? old.autoCloseTime,
        nextOpenLabel: old.nextOpenLabel,
        storeType: old.storeType,
      );
      _liveAcceptingOrders[id] = serverIsOpen;
      _liveStatusFetchedAt[id] = now;
      for (final product in _menuItems[id] ?? <FoodItem>[]) {
        product.isDeliverable = serverIsOpen && old.isDeliverable &&
            product.canBuyAtThisTime;
      }
      updated = true;
    }
    if (updated) _homeData['restaurants'] = _allRestaurants;
    return updated;
  }

  Future<bool> _fetchAndApplyFreshStatuses() async {
    if (_allRestaurants.isEmpty) return false;
    final ids = _allRestaurants.map((r) => r.id).where((id) => id > 0).toList();
    final statuses = await _apiService.checkRestaurantsStatusLight(ids);
    return _applyRestaurantStatuses(statuses);
  }

  // Compatibility for callers still using the old name.
  Future<void> _syncStatusesSilently(int areaId) =>
      _refreshRestaurantStatusesSilently(areaId, force: true);

  // ============================================================
  // 🔥 [NEW] دالة تحديث حالة مطعم واحد (تستخدم للفحص الفوري)
  // ============================================================
  void updateSingleRestaurantStatus(int id, bool isOpen, String? autoOpen, String? autoClose) {
    final index = _allRestaurants.indexWhere((r) => r.id == id);

    if (index != -1) {
      _allRestaurants[index] = Restaurant(
        id: _allRestaurants[index].id,
        name: _allRestaurants[index].name,
        imageUrl: _allRestaurants[index].imageUrl,
        isDeliverable: _allRestaurants[index].isDeliverable,
        averageRating: _allRestaurants[index].averageRating,
        ratingCount: _allRestaurants[index].ratingCount,
        latitude: _allRestaurants[index].latitude,
        longitude: _allRestaurants[index].longitude,
        isOpen: isOpen,
        autoOpenTime: autoOpen ?? _allRestaurants[index].autoOpenTime,
        autoCloseTime: autoClose ?? _allRestaurants[index].autoCloseTime,
        nextOpenLabel:_allRestaurants[index].nextOpenLabel,
        storeType: _allRestaurants[index].storeType, // تمرير النوع
      );

      _homeData['restaurants'] = _allRestaurants;
      notifyListeners();
    }
  }

  // --- دالة لجلب كل المطاعم ---
  Future<void> fetchAllRestaurants(int areaId, {bool isRefresh = false}) async {
    await fetchHomeData(areaId, isRefresh: isRefresh);
  }

  // --- معالجة JSON المطاعم ---
  void _processAndSetHomeData(String deliverableJson, String restaurantsJson) {
    try {
      final deliverableList = json.decode(deliverableJson) as List;
      final Set<int> deliverableIds = deliverableList.map<int>((item) => item['id']).toSet();

      final restaurantsList = json.decode(restaurantsJson) as List;

      final parsedRestaurants = restaurantsList
          .map<Restaurant>((jsonObj) => Restaurant.fromJson(Map<String, dynamic>.from(jsonObj)))
          .toList();

      for (var r in parsedRestaurants) {
        r.isDeliverable = deliverableIds.contains(r.id);
      }

      _allRestaurants = parsedRestaurants;
      _homeData['restaurants'] = parsedRestaurants;

    } catch (e) {
      print("Error parsing home data: $e");
      throw Exception('Data parsing error');
    }
  }

  // --- تحميل المطاعم من الكاش ---
  Future<void> _loadHomeFromCache(int areaId) async {
    final prefs = await SharedPreferences.getInstance();
    final deliverableJson = prefs.getString('${AppConstants.CACHE_KEY_RESTAURANTS_PREFIX}${areaId}_ids');
    final restaurantsJson = prefs.getString('${AppConstants.CACHE_KEY_RESTAURANTS_PREFIX}${areaId}_list');

    if (deliverableJson != null && restaurantsJson != null) {
      try {
        _processAndSetHomeData(deliverableJson, restaurantsJson);
        notifyListeners();
      } catch (e) {
        print("خطأ في قراءة كاش المطاعم: $e");
      }
    }
  }

  // --- حفظ المطاعم في الكاش ---
  Future<void> _saveHomeToCache(int areaId, String deliverableJson, String restaurantsJson) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${AppConstants.CACHE_KEY_RESTAURANTS_PREFIX}${areaId}_ids', deliverableJson);
    await prefs.setString('${AppConstants.CACHE_KEY_RESTAURANTS_PREFIX}${areaId}_list', restaurantsJson);
    await prefs.setInt('${AppConstants.CACHE_TIMESTAMP_PREFIX}home_$areaId', DateTime.now().millisecondsSinceEpoch);
  }

  // ============================================================
  // 2. جلب قائمة الطعام (المنيو)
  // ============================================================
  final Set<int> _menuFetchesInFlight = {};
  final Map<int, Completer<void>> _menuFetchWaiters = {};
  Future<void> fetchMenuForRestaurant(int restaurantId,
      {bool isRefresh = false, bool throwOnError = false}) async {
    _hasError = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload(); // Receive dirty flags written by the background FCM isolate.
    final dirty = prefs.getBool('beytei_menu_dirty_$restaurantId') ?? false;
    final initialEvent = prefs.getInt('beytei_menu_event_$restaurantId') ?? 0;
    final valid = await _isCacheValid(
      '${AppConstants.CACHE_TIMESTAMP_PREFIX}menu_$restaurantId',
      minutes: AppConstants.menuCacheLifetime.inMinutes,
    );
    // Always display cached products and categories immediately, even if expired.
    if (!_menuItems.containsKey(restaurantId)) {
      await _loadMenuFromCache(restaurantId);
    }
    final hasCache = _menuItems.containsKey(restaurantId);
    if (!isRefresh && hasCache && valid && !dirty) {
      _isLoadingMenu = false;
      notifyListeners();
      return;
    }
    if (_menuFetchesInFlight.contains(restaurantId)) {
      await _menuFetchWaiters[restaurantId]?.future;
      if (!isRefresh) return;
      // Manual refresh is a new request even if an old load was in progress.
    }
    _menuFetchesInFlight.add(restaurantId);
    final waiter = Completer<void>();
    _menuFetchWaiters[restaurantId] = waiter;
    _isLoadingMenu = !hasCache;
    notifyListeners();
    try {
      final jsonStr = await _apiService.getRawMenu(restaurantId,
          forceRefresh: isRefresh);
      await _processAndSetMenu(restaurantId, jsonStr);
      await _saveMenuToCache(restaurantId, jsonStr);
      await prefs.reload();
      if ((prefs.getInt('beytei_menu_event_$restaurantId') ?? 0) == initialEvent) {
        await prefs.setBool('beytei_menu_dirty_$restaurantId', false);
      }
    } catch (e) {
      print('⚠️ فشل تحميل المنيو. سيبقى الكاش متاحاً: $e');
      if (!hasCache) {
        _hasError = true;
        _menuItems[restaurantId] = [];
      }
      // On failure keep dirty flag so next visit can retry, without polling.
      if (throwOnError) rethrow;
    } finally {
      _menuFetchesInFlight.remove(restaurantId);
      _menuFetchWaiters.remove(restaurantId);
      if (!waiter.isCompleted) waiter.complete();
      _isLoadingMenu = false;
      notifyListeners();
    }
  }

  Future<void> _processAndSetMenu(int restaurantId, String jsonStr) async {
    try {
      final request = <String, dynamic>{
        'restaurant_id': restaurantId, 'json': jsonStr,
      };
      // Long market menus are parsed on a separate isolate to prevent a UI freeze.
      // Smaller menus avoid isolate startup overhead for faster ordinary restaurants.
      final Map<String, dynamic> prepared = jsonStr.length >= 120000
          ? await compute(_beyteiPrepareMenuPayload, request)
          : _beyteiPrepareMenuPayload(request);
      final bool modern = prepared['modern'] == true;
      if (modern) _modernMenuIds.add(restaurantId);
      else _modernMenuIds.remove(restaurantId);
      _menuSections[restaurantId] = prepared['sections'] as List<dynamic>;
      final restaurantData = prepared['restaurant'] as Map<String, dynamic>;
      final availability = restaurantData['accepting_orders'];
      _menuAcceptingOrders[restaurantId] = availability == true || (availability == null &&
          _allRestaurants.any((r) => r.id == restaurantId && r.isOpen));
      _menuOperationMode[restaurantId] = restaurantData['operation_mode']?.toString() ?? '';
      _menuAutoOpen[restaurantId] = restaurantData['auto_open_time']?.toString() ?? '';
      if(restaurantData['weekly_schedule'] is Map){
        _menuWeeklySchedule[restaurantId]=Map<String,dynamic>.from(restaurantData['weekly_schedule']);
      }else{_menuWeeklySchedule.remove(restaurantId);}
      _menuAutoClose[restaurantId] = restaurantData['auto_close_time']?.toString() ?? '';
      _menuPausedUntil[restaurantId] = DateTime.tryParse(restaurantData['pause_until']?.toString() ?? '');
      final items = prepared['items'] as List<FoodItem>;

      Restaurant? restaurant = _allRestaurants.firstWhere(
              (r) => r.id == restaurantId,
          orElse: () => Restaurant(id: 0, name: '', imageUrl: '', isOpen: false, autoOpenTime: '', autoCloseTime: '', latitude: 0, longitude: 0)
      );

      // The server is authoritative about opening/pausing and hidden items.
      // The client only combines this status with area delivery eligibility.
      final bool isAvailable = restaurant.isDeliverable &&
          (acceptingOrdersFor(restaurantId) ?? restaurant.isOpen);
      for (var item in items) {
        item.isDeliverable = isAvailable && item.canBuyAtThisTime;
      }

      _menuItems[restaurantId] = items;
      if (modern && restaurantData['accepting_orders'] is bool &&
          !hasFreshLiveStatus(restaurantId)) {
        updateSingleRestaurantStatus(restaurantId,
            acceptingOrdersFor(restaurantId) ?? false,
            restaurantData['auto_open_time']?.toString(),
            restaurantData['auto_close_time']?.toString());
      }
    } catch (e) {
      print("Error parsing menu: $e");
      throw Exception('Menu parsing error');
    }
  }

  Future<void> _loadMenuFromCache(int restaurantId) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString('${AppConstants.CACHE_KEY_MENU_PREFIX}$restaurantId');
    if (jsonStr != null) {
      try {
        await _processAndSetMenu(restaurantId, jsonStr);
        notifyListeners();
      } catch (e) {
        print("خطأ في كاش المنيو: $e");
      }
    }
  }

  Future<void> _saveMenuToCache(int restaurantId, String jsonStr) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${AppConstants.CACHE_KEY_MENU_PREFIX}$restaurantId', jsonStr);
    await prefs.setInt('${AppConstants.CACHE_TIMESTAMP_PREFIX}menu_$restaurantId', DateTime.now().millisecondsSinceEpoch);
  }

  // ============================================================
  // 3. دوال مساعدة عامة
  // ============================================================
  Future<bool> _isCacheValid(String key, {required int minutes}) async {
    final prefs = await SharedPreferences.getInstance();
    final lastTime = prefs.getInt(key);
    if (lastTime == null) return false;

    final diff = DateTime.now().millisecondsSinceEpoch - lastTime;
    final minutesDiff = diff / 1000 / 60;

    return diff >= 0 && minutesDiff < minutes;
  }

  @override
  void dispose() {
    _jointOfferRequestSequence++;
    _jointOfferExpiryTimer?.cancel();
    super.dispose();
  }
}

class DashboardProvider with ChangeNotifier {
  Map<String, List<Order>> _orders = {};
  RestaurantRatingsDashboard? _ratingsDashboard;
  Map<int, String> _pickupCodes = {};
  bool _isLoading = false;
  Timer? _timer;
  Timer? _debounceTimer;

  Map<String, List<Order>> get orders => _orders;
  RestaurantRatingsDashboard? get ratingsDashboard => _ratingsDashboard;
  Map<int, String> get pickupCodes => _pickupCodes;
  bool get isLoading => _isLoading;

  void triggerSmartRefresh(String token) {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    _debounceTimer = Timer(const Duration(seconds: 3), () {
      fetchDashboardData(token, silent: true);
    });
  }

  void startAutoRefresh(String token) {
    _timer?.cancel();
    fetchDashboardData(token, silent: true);
  }

  void stopAutoRefresh() {
    _timer?.cancel();
    _debounceTimer?.cancel();
  }

  void setPickupCode(int orderId, String code) {
    _pickupCodes[orderId] = code;
    notifyListeners();
  }

  Future<void> fetchDashboardData(String? token, {bool silent = false}) async {
    if (token == null) return;
    if (!silent) {
      _isLoading = true;
      notifyListeners();
    }
    try {
      final ApiService api = ApiService();

      // 1. جلب الكل من سيرفر المطعم الأساسي
      final activeFromServer = await api.getRestaurantOrders(status: 'active', token: token);
      final completedFromServer = await api.getRestaurantOrders(status: 'completed', token: token);

      List<Order> allOrders = [...activeFromServer, ...completedFromServer];
      final ids = <int>{};
      allOrders.retainWhere((x) => ids.add(x.id));

      List<Order> finalActive = [];
      List<Order> finalCompleted = [];

      // 🔥 التعديل الجذري: هنا أضفنا حالات الاستلام والتوصيل لكي تنتقل للمكتملة وتختفي من النشطة 🔥
      final List<String> archiveStatuses = [
        'completed',
        'cancelled',
        'refunded',
        'failed',
        'trash',
        'picked_up',        // الكابتن استلم الطلب من المطعم
        'out-for-delivery', // في الطريق للزبون
        'delivered'         // تم التوصيل
      ];

      for (var order in allOrders) {
        if (!archiveStatuses.contains(order.status.toLowerCase())) {
          finalActive.add(order);
        } else {
          finalCompleted.add(order);
        }
      }

      // =================================================================
      // 🔥 الخدعة الذكية: جلب بيانات السائق من التكسي للطلبات النشطة 🔥
      // =================================================================
      List<Order> syncedActiveOrders = [];

      for (var order in finalActive) {
        try {
          // اتصال سريع ومفتوح بسيرفر التكسي لجلب الحالة الحية واسم السائق
          final response = await http.get(
              Uri.parse('https://banner.beytei.com/wp-json/taxi/v2/delivery/status-by-source/${order.id}')
          ).timeout(const Duration(seconds: 3));

          if (response.statusCode == 200) {
            final data = json.decode(response.body);

            // جلب الحالة من التكسي
            String currentStatus = data['status'] ?? order.status;

            // إنشاء نسخة جديدة من الطلب بالبيانات المدمجة
            Order syncedOrder = Order(
              id: order.id,
              status: currentStatus,
              dateCreated: order.dateCreated,
              total: order.total,
              customerName: order.customerName,
              address: order.address,
              phone: order.phone,
              lineItems: order.lineItems,
              destinationLat: order.destinationLat,
              destinationLng: order.destinationLng,
              shippingTotal: order.shippingTotal,
              driverName: data['driver_name'] ?? order.driverName,
              driverPhone: data['driver_phone'] ?? order.driverPhone,
            );

            // 🛑 فحص أخير: إذا أصبحت الحالة بعد جلبها من التكسي (تم الاستلام)، ننقلها للمكتملة
            if (archiveStatuses.contains(currentStatus.toLowerCase())) {
              finalCompleted.add(syncedOrder);
            } else {
              syncedActiveOrders.add(syncedOrder);
            }
            continue;
          }
        } catch (e) {
          print("⚠️ لم نتمكن من جلب بيانات التكسي للطلب ${order.id}");
        }

        // إذا فشل الاتصال بالتكسي، نعرض الطلب كما جاء من المطعم
        syncedActiveOrders.add(order);
      }
      // =================================================================

      finalCompleted.sort((a, b) => b.dateCreated.compareTo(a.dateCreated));
      syncedActiveOrders.sort((a, b) => b.dateCreated.compareTo(a.dateCreated));

      // استخدام القوائم المحدثة والمفلترة
      _orders['active'] = syncedActiveOrders;
      _orders['completed'] = finalCompleted;

      final ratings = await api.getDashboardRatings(token);
      _ratingsDashboard = ratings;

    } catch (e) {
      print("Error fetching dashboard: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _debounceTimer?.cancel();
    super.dispose();
  }
}







class DeliveryConfigProvider with ChangeNotifier {
  Map<String, dynamic>? _cachedConfig;
  bool _isLoading = false;
  String _errorMessage = "";

  bool get isLoading => _isLoading;
  String get errorMessage => _errorMessage;
  Map<String, dynamic>? get cachedConfig => _cachedConfig;

  Future<void> fetchAndCacheConfig() async {
    _isLoading = true;
    _errorMessage = "";
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastVersion = prefs.getInt('delivery_config_version') ?? 0;

      print("🚀 [Config] جاري جلب ملف التسعير من السيرفر...");
      final response = await http.get(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/delivery-config-geo'),
      ).timeout(const Duration(seconds: 19));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final serverVersion = data['version'] ?? 0;

        if (serverVersion > lastVersion || _cachedConfig == null) {
          _cachedConfig = data;
          await prefs.setString('delivery_config_json', json.encode(data));
          await prefs.setInt('delivery_config_version', serverVersion);
          print("✅ [Config] تم تحديث ملف التسعير بنجاح (نسخة: $serverVersion)");
        } else {
          print("⚡ [Config] الملف المحلي محدث مسبقاً (نسخة: $serverVersion)");
        }
      }
    } catch (e) {
      print("⚠️ [Config] فشل جلب الملف، سيتم استخدام الكاش: $e");
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('delivery_config_json');
      if (cached != null) _cachedConfig = json.decode(cached);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // 🔥 الدالة الأساسية: تحسب السعر محلياً وتُرجع رسوم الخدمة والكاش باك
  Map<String, dynamic> calculateFeeDetails({
    required double userLat,
    required double userLng,
    required int restaurantId,
    required int areaId,
    required String areaName,
  }) {
    print("==================================================");
    print("📍 [Calc Start] بدأ الحساب المحلي لتسعيرة التوصيل");
    print("📍 المطعم ID: $restaurantId");
    print("📍 المنطقة: $areaName (ID: $areaId)");
    print("📍 إحداثيات الزبون: Lat: $userLat, Lng: $userLng");

    // 1. تحديد المنطقة (الكوت 84 أو الصويرة 85)
    bool isKut = (areaId == 84);
    bool isSuwaira = (areaId == 85);
    double fallbackFee = isSuwaira ? 1000.0 : (isKut ? 1500.0 : 1000.0);

    print("📍 حالة المنطقة: هل هي الكوت؟ $isKut | هل هي الصويرة؟ $isSuwaira");

    // 🔥 1. قراءة رسوم الخدمة الحقيقية من السيرفر (التي أضفناها في PHP)
    double realServiceFeeFromServer = 0.0;
    if (_cachedConfig != null && _cachedConfig!['pricing'] != null) {
      realServiceFeeFromServer = double.tryParse(_cachedConfig!['pricing']['service_fee']?.toString() ?? '0.0') ?? 0.0;
    }

    // 🔥 2. القاعدة الذهبية: رسوم الخدمة تُطبق فقط في منطقة الكوت (84)
    double serviceFee = 0.0;
    double cashbackAmount = 0.0;

    if (isKut) {
      serviceFee = realServiceFeeFromServer; // يأخذ الـ 500 دينار من السيرفر تلقائياً
      cashbackAmount = 1000.0; // قيمة الكاش باك الهدية للمحفظة
    } else {
      serviceFee = 0.0; // الصويرة (85)، النعمانية، والمناطق الأخرى = 0
      cashbackAmount = 0.0;
    }

    // حماية: التأكد من وجود ملف التسعير
    if (_cachedConfig == null) {
      print("⚠️ [Calc Error] ملف التسعير غير موجود! سيتم تطبيق السعر الافتراضي: $fallbackFee");
      return {
        'fee': fallbackFee,
        'message': '📌 تسعيرة ($areaName) الموحدة (أوفلاين)',
        'service_fee': serviceFee,
        'cashback_amount': cashbackAmount
      };
    }

    // حماية: إذا كان الـ GPS مغلق أو لم يتم جلبه
    if (userLat == 0.0 || userLng == 0.0) {
      print("⚠️ [Calc Error] إحداثيات الزبون صفرية! سيتم تطبيق السعر الافتراضي: $fallbackFee");
      return {
        'fee': fallbackFee,
        'message': '📌 تم تطبيق تسعيرة ($areaName) الموحدة',
        'service_fee': serviceFee,
        'cashback_amount': cashbackAmount
      };
    }

    try {
      final zones = List<Map<String, dynamic>>.from(_cachedConfig!['geo_zones'] ?? []);
      final locations = List<Map<String, dynamic>>.from(_cachedConfig!['locations'] ?? []);

      // ========================================================
      // 2. فحص المناطق المرسومة (إذا لم تكن الكوت ولم تكن الصويرة)
      // ========================================================
      if (!isKut && !isSuwaira) {
        print("🗺️ [Calc Check] جاري فحص المناطق المرسومة...");
        for (var zone in zones) {
          List<Map<String, double>> parsedPoints = [];
          var rawPoints = zone['latlngs'];

          if (rawPoints is List && rawPoints.isNotEmpty) {
            List flatList = rawPoints;
            while (flatList.isNotEmpty && flatList.first is List) {
              flatList = flatList.first;
            }
            for (var pt in flatList) {
              if (pt is Map) {
                double plat = double.tryParse(pt['lat'].toString()) ?? 0.0;
                double plng = double.tryParse(pt['lng'].toString()) ?? 0.0;
                if (plat != 0 && plng != 0) parsedPoints.add({'lat': plat, 'lng': plng});
              }
            }
          }

          if (parsedPoints.isNotEmpty && _isPointInPolygon(userLat, userLng, parsedPoints)) {
            double zonePrice = double.tryParse(zone['price'].toString()) ?? fallbackFee;
            if (zonePrice < 1000.0) zonePrice = 1000.0;
            print("✅ [Calc Success] الزبون داخل منطقة مرسومة: ${zone['name']} | السعر: $zonePrice");

            // قراءة قيم الكاش باك والخدمة المخصصة للمنطقة المرسومة إذا أرسلها السيرفر
            // (بما أن القاعدة هي الكوت فقط، فالـ serviceFee هنا سيكون 0 ما لم يرسل السيرفر قيمة مخصصة للمنطقة)
            double zoneServiceFee = double.tryParse(zone['service_fee']?.toString() ?? '0.0') ?? serviceFee;
            double zoneCashback = double.tryParse(zone['cashback_amount']?.toString() ?? '0.0') ?? cashbackAmount;

            return {
              'fee': zonePrice,
              'message': '🎯 داخل المنطقة المرسومة: ${zone['name']}',
              'service_fee': zoneServiceFee,
              'cashback_amount': zoneCashback
            };
          }
        }
        print("ℹ️ [Calc Info] الزبون خارج جميع المناطق المرسومة، سيتم حساب المسافة...");
      }

      // ========================================================
      // 3. حساب المسافة (للكوت والصويرة أو الطوارئ)
      // ========================================================
      final restLoc = locations.firstWhere((l) => l['id'] == restaurantId, orElse: () => {});
      if (restLoc.isEmpty) {
        print("⚠️ [Calc Error] لم يتم العثور على إحداثيات للمطعم! سيتم تطبيق السعر الافتراضي: $fallbackFee");
        return {
          'fee': fallbackFee,
          'message': '📌 تسعيرة ($areaName) الموحدة',
          'service_fee': serviceFee,
          'cashback_amount': cashbackAmount
        };
      }

      double restLat = double.tryParse(restLoc['lat'].toString()) ?? 0.0;
      double restLng = double.tryParse(restLoc['lng'].toString()) ?? 0.0;

      print("📍 إحداثيات المطعم: Lat: $restLat, Lng: $restLng");

      // حساب المسافة بخوارزمية هافيرسين مع ضربها بمعامل انحراف الطرق (1.3)
      double rawDistance = _haversineDistance(userLat, userLng, restLat, restLng);
      double distanceKm = rawDistance * 1.3;
      print("📏 المسافة الجوية: ${rawDistance.toStringAsFixed(2)} كم | المسافة بعد معامل الطرق (1.3): ${distanceKm.toStringAsFixed(2)} كم");

      double finalPrice = 1000.0;

      // ========================================================
      // 4. تطبيق شرائح الأسعار المطابقة للسيرفر 100%
      // ========================================================
      // ========================================================
      // 4. تطبيق شرائح الأسعار المطابقة للسيرفر 100%
      // ========================================================
      if (isKut) {
        print("🔢 [Calc Logic] تطبيق تسعيرة الكوت الهجينة المخصصة...");

        if (distanceKm <= 1.0) {
          // 1. المسافة قريبة جداً (1 كم أو أقل)
          finalPrice = 1000.0;
        } else if (distanceKm <= 2.5) {
          // 2. المحافظة على التسعيرة المعتادة حتى 2.5 كم
          finalPrice = 1500.0;
        } else if (distanceKm <= 6.0) {
          // 3. المسافات المتوسطة (زيادة 250 دينار لكل كم)
          double rawPrice = 1000.0 + (distanceKm * 250.0);
          finalPrice = (rawPrice / 250.0).round() * 250.0;
        } else if (distanceKm <= 7.0) {
          // 4. تثبيت السعر المخصص لـ 7 كم
          finalPrice = 2500.0;
        } else if (distanceKm <= 8.0) {
          // 5. تثبيت السعر المخصص لـ 8 كم
          finalPrice = 2750.0;
        } else if (distanceKm <= 9.0) {
          // 6. تثبيت السعر المخصص لـ 9 كم
          finalPrice = 3500.0;
        } else if (distanceKm <= 10.0) {
          // 7. تثبيت السعر المخصص لـ 10 كم
          finalPrice = 4500.0;
        } else {
          // 8. مسافات أطول من 10 كم (زيادة 500 لكل كم إضافي)
          double extraDistance = distanceKm - 10.0;
          double rawPrice = 4500.0 + (extraDistance * 500.0);
          finalPrice = (rawPrice / 250.0).round() * 250.0;

          // حماية: وضع حد أقصى للسعر
          if (finalPrice > 7000.0) finalPrice = 7000.0;
        }

        print("✅ [Calc Success] السعر النهائي للكوت: $finalPrice د.ع");
        print("==================================================");
        return {
          'fee': finalPrice,
          'message': '📏 تسعيرة الكوت المخصصة (مسافة: ${distanceKm.toStringAsFixed(2)} كم)',
          'service_fee': serviceFee,
          'cashback_amount': cashbackAmount
        };

      } else if (isSuwaira) {
        // ✨ تسعيرة الصويرة المحدثة (أول 1.60 كم بـ 1000، ثم 400 لكل كم إضافي)
        print("🔢 [Calc Logic] تطبيق تسعيرة الصويرة المحدثة (أساس 1.60 كم)...");
        if (distanceKm <= 1.60) {
          finalPrice = 1000.0;
        } else {
          double extraDistance = distanceKm - 1.60;

          // المعادلة: السعر الأساسي (1000) + (المسافة الزائدة × 400)
          double rawPrice = 1250.0 + (extraDistance * 500.0);

          // التقريب لأقرب 250 دينار (Round to Nearest) مطابق للسيرفر تماماً
          finalPrice = (rawPrice / 250.0).round() * 250.0;

          // ضمان الحدود الدنيا والعليا
          if (finalPrice < 1000.0) finalPrice = 1000.0;
          if (finalPrice > 7000.0) finalPrice = 7000.0;
        }
        print("✅ [Calc Success] السعر النهائي للصويرة: $finalPrice د.ع");
        print("==================================================");
        return {
          'fee': finalPrice,
          'message': '📏 تسعيرة الصويرة الذكية (مسافة: ${distanceKm.toStringAsFixed(2)} كم)',
          'service_fee': serviceFee,
          'cashback_amount': cashbackAmount
        };

      } else {
        print("🔢 [Calc Logic] تطبيق تسعيرة الطوارئ للمسافات (خارج المناطق المرسومة)...");
        finalPrice = 1000.0;
        if (distanceKm > 5.0) {
          finalPrice += (distanceKm - 5.0) * 250.0;
        }
        // تقريب لأقرب 250
        finalPrice = (finalPrice / 250.0).ceil() * 250.0;
        if (finalPrice > 7000.0) finalPrice = 7000.0;

        print("✅ [Calc Success] السعر النهائي للطوارئ: $finalPrice د.ع");
        print("==================================================");
        return {
          'fee': finalPrice < 1000 ? 1000.0 : finalPrice,
          'message': '📏 تسعيرة المسافة الاحتياطية (${distanceKm.toStringAsFixed(2)} كم)',
          'service_fee': serviceFee,
          'cashback_amount': cashbackAmount
        };
      }

    } catch (e) {
      print("❌ [Calc Fatal Error] حدث خطأ أثناء الحساب: $e");
      print("==================================================");
      return {
        'fee': fallbackFee,
        'message': '⚠️ تم تطبيق السعر الافتراضي لـ ($areaName)',
        'service_fee': serviceFee,
        'cashback_amount': cashbackAmount
      };
    }
  }

  // خوارزمية فحص النقطة داخل المضلع (Ray Casting)
  bool _isPointInPolygon(double lat, double lng, List<Map<String, double>> polygon) {
    if (polygon.isEmpty) return false;
    bool inside = false;
    int j = polygon.length - 1;
    for (int i = 0; i < polygon.length; i++) {
      double xi = polygon[i]['lng']!, yi = polygon[i]['lat']!;
      double xj = polygon[j]['lng']!, yj = polygon[j]['lat']!;
      bool intersect = ((yi > lat) != (yj > lat)) && (lng < (xj - xi) * (lat - yi) / (yj - yi) + xi);
      if (intersect) inside = !inside;
      j = i;
    }
    return inside;
  }

  // خوارزمية حساب المسافة (Haversine)
  double _haversineDistance(double lat1, double lon1, double lat2, double lon2) {
    const double R = 6371.0; // نصف قطر الأرض بالكيلومتر
    double dLat = _deg2rad(lat2 - lat1);
    double dLon = _deg2rad(lon2 - lon1);
    double a = sin(dLat / 2) * sin(dLat / 2) + cos(_deg2rad(lat1)) * cos(_deg2rad(lat2)) * sin(dLon / 2) * sin(dLon / 2);
    return R * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  double _deg2rad(double deg) => deg * (3.141592653589793 / 180.0);
}

// لا ترسل مبالغ من التطبيق لتعديل المحافظ؛ التطبيق يعرض ما يحسبه السيرفر فقط.
class LeaderFinanceApi {
  static const String root = 'https://de.beytei.com/api/taxi/v3/leader';
  final String token;
  LeaderFinanceApi(this.token);

  Map<String, String> get headers => {
    'Authorization': 'Bearer $token',
    'Accept': 'application/json',
    'Cache-Control': 'no-store',
  };

  Future<Map<String, dynamic>> get(String path, [Map<String, String>? query]) async {
    final uri = Uri.parse('$root/$path').replace(queryParameters: query);
    final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
    return _decode(response);
  }

  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    final response = await http.post(Uri.parse('$root/$path'),
      headers: {...headers, 'Content-Type': 'application/json'},
      body: jsonEncode(body),
    ).timeout(const Duration(seconds: 30));
    return _decode(response);
  }

  Future<Map<String, dynamic>> upload(String path, Map<String, String> fields, XFile image) async {
    final request = http.MultipartRequest('POST', Uri.parse('$root/$path'));
    request.headers.addAll(headers);
    request.fields.addAll(fields);
    request.files.add(await http.MultipartFile.fromPath('proof', image.path));
    final streamed = await request.send().timeout(const Duration(seconds: 45));
    final response = await http.Response.fromStream(streamed);
    return _decode(response);
  }

  Future<void> exportCsv(String? month, {String? periodType}) async {
    final uri = Uri.parse('$root/finance/reports/export.csv')
        .replace(queryParameters: {if(month!=null) 'month':month,if(periodType!=null)'period_type':periodType});
    final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 60));
    if (response.statusCode != 200) throw Exception('تعذر تنزيل التقرير (${response.statusCode})');
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/beytei_restaurants_${month ?? 'all'}.csv');
    await file.writeAsBytes(response.bodyBytes, flush: true);
    // حفظ نسخة قابلة للمشاركة إلى الملفات/Drive/التطبيقات من دون رابط مكشوف.
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/csv')],
      text: 'تقرير مطاعم منصة بيتي',
      sharePositionOrigin: const Rect.fromLTWH(0, 0, 1, 1),
    );
  }

  // --------------- ملفات PDF: تنشأ من بيانات السيرفر المصرح بها فقط ---------------
  String _pdfMoney(dynamic x) {
    final n = (num.tryParse(x?.toString() ?? '') ?? 0).round();
    return '${NumberFormat('#,##0', 'en_US').format(n)} د.ع';
  }

  String _reportStatus(dynamic x) => x == 'received'
      ? 'تم استلام أجور المنصة' : 'بانتظار تحصيل أجور المنصة';

  Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  Future<List<Map<String, dynamic>>> _getAllReports(Map<String, String> filter) async {
    final rows = <Map<String, dynamic>>[];
    var page = 1;
    while (true) {
      final response = await get('finance/reports', {...filter, 'page': '$page'});
      final paging = _map(response['reports']);
      final current = paging['data'];
      if (current is List) {
        for (final item in current) {
          rows.add(_map(item));
        }
      }
      final last = (num.tryParse('${paging['last_page'] ?? 1}') ?? 1).toInt();
      if (page >= last) break;
      if (page >= 200) throw Exception('التقرير كبير جداً، استخدم فلترة بتاريخ أضيق');
      page++;
    }
    return rows;
  }

  Future<pw.Document> _pdfDocument() async {
    // الخط العربي يُحمَّل ويُخزَّن مؤقتاً عند أول استخدام فقط.
    final regular = await PdfGoogleFonts.almaraiRegular();
    final bold = await PdfGoogleFonts.almaraiBold();
    return pw.Document(
      title: 'تقارير مطاعم منصة بيتي',
      author: 'منصة بيتي',
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );
  }

  void _addPdfPage(pw.Document doc, String title, List<pw.Widget> children) {
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      maxPages: 350,
      margin: const pw.EdgeInsets.fromLTRB(29, 28, 29, 32),
      textDirection: pw.TextDirection.rtl,
      header: (ctx) => pw.Column(children: [
        pw.Text('منصة بيتي | التقارير المالية للمطاعم',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromInt(0xFF1762B8))),
        pw.Divider(color: PdfColor.fromInt(0xFF1762B8)),
      ]),
      footer: (ctx) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [pw.Text('مستخرج من بيانات السيرفر — لا يُعد سند قبض منفصلاً',
            style: const pw.TextStyle(fontSize: 8)),
          pw.Text('صفحة ${ctx.pageNumber} من ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 8))],
      ),
      build: (ctx) => [
        pw.Text(title, style: pw.TextStyle(fontSize: 17,
            fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 7),
        pw.Text('وقت استخراج النسخة: ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}',
            style: const pw.TextStyle(fontSize: 9)),
        pw.SizedBox(height: 10),
        ...children,
      ],
    ));
  }

  pw.Widget _pdfLine(String label, dynamic value) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(children: [
      pw.Expanded(child: pw.Text(label,
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold))),
      pw.Expanded(child: pw.Text('$value', style: const pw.TextStyle(fontSize: 10))),
    ]),
  );

  pw.Widget _pdfTable(List<String> columns, List<List<String>> rows) =>
      pw.Table.fromTextArray(
        headers: columns, data: rows,
        border: pw.TableBorder.all(color: PdfColor.fromInt(0xFFE1E8F1), width: 0.5),
        headerDecoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFDDEAFF)),
        cellPadding: const pw.EdgeInsets.all(5),
        headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
        cellStyle: const pw.TextStyle(fontSize: 8),
        cellAlignment: pw.Alignment.centerRight,
        headerAlignment: pw.Alignment.centerRight,
      );

  Future<void> _persistPdf(pw.Document doc, String filePrefix) async {
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/beytei-reports');
    await dir.create(recursive: true);
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final file = File('${dir.path}/${filePrefix}_$stamp.pdf');
    await file.writeAsBytes(await doc.save(), flush: true);
    // نسخة محفوظة داخل مستندات التطبيق؛ يمكن نقلها إلى Files/Downloads من لوحة المشاركة.
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      text: 'تقرير مطاعم منصة بيتي — اختر حفظ في الملفات للاحتفاظ بنسخة خارج التطبيق',
      sharePositionOrigin: const Rect.fromLTWH(0, 0, 1, 1),
    );
  }

  /// PDF مفصل لتقرير مطعم واحد في يوم معين، سواء تم التحصيل أم لا.
  Future<void> exportReportPdf(int reportId) async {
    final response = await get('finance/reports/$reportId');
    final report = _map(response['report']);
    if (report.isEmpty) throw Exception('التقرير غير موجود');
    final orders = (report['orders'] is List ? report['orders'] as List : [])
        .map((o) => _map(o)).toList();
    final doc = await _pdfDocument();
    _addPdfPage(doc, 'التقرير اليومي — ${report['restaurant_name'] ?? ''}', [
      _pdfLine('نوع التقرير', report['period_type']=='monthly'?'شهري':'يومي'),
      _pdfLine('من',report['period_start']??report['report_date']??''),
      _pdfLine('إلى',report['period_end']??report['report_date']??''),
      _pdfLine('تاريخ اعتماد الإدارة',report['approved_at']??''),
      _pdfLine('تاريخ التقرير', report['report_date'] ?? ''),
      _pdfLine('رقم التقرير', report['id'] ?? ''),
      _pdfLine('عدد الطلبات', report['order_count'] ?? 0),
      _pdfLine('قيمة الطلبات', _pdfMoney(report['order_total_iqd'])),
      _pdfLine('أجور المنصة قبل المراجعة',_pdfMoney(report['original_platform_fee_iqd']??report['platform_fee_iqd'])),
      _pdfLine('تعديل الإدارة',_pdfMoney(report['manual_adjustment_iqd']??0)),
      _pdfLine('أجور المنصة المعتمدة', _pdfMoney(report['platform_fee_iqd'])),
      _pdfLine('فرق تقريب مجموع الصفوف', _pdfMoney(
          (num.tryParse('${report['original_platform_fee_iqd'] ?? report['platform_fee_iqd'] ?? 0}') ?? 0).round() -
              orders.fold<int>(0, (sum,o) => sum + (num.tryParse('${o['platform_fee_iqd'] ?? 0}') ?? 0).round()))),
      _pdfLine('ملاحظة الإدارة',report['admin_note']??''),
      _pdfLine('الحالة', _reportStatus(report['status'])),
      _pdfLine('وقت استلام المبلغ', report['received_at'] ?? 'لم يتم الاستلام بعد'),
      pw.SizedBox(height: 12),
      pw.Text('تفاصيل الطلبات', style: pw.TextStyle(fontSize: 12,
          fontWeight: pw.FontWeight.bold)),
      if (orders.isEmpty) pw.Text('لا توجد تفاصيل طلبات في هذا التقرير'),
      if (orders.isNotEmpty) _pdfTable(
        ['رقم الطلب', 'التاريخ', 'السائق', 'قيمة الطلب', 'أجور المنصة'],
        orders.map((o) => [
          '${o['source_order_id'] ?? ''}',
          '${o['date'] ?? ''}',
          '${o['driver_name'] ?? '—'}',
          _pdfMoney(o['order_total_iqd']),
          _pdfMoney(o['platform_fee_iqd']),
        ]).toList(),
      ),
    ]);
    await _persistPdf(doc, 'beytei_daily_restaurant_$reportId');
  }

  /// ملف يوم واحد يضم المطاعم التي أرسلت تقاريرها فعلاً حتى وقت التحميل.
  Future<void> exportDayPdf(String date) async {
    final reports = await _getAllReports({'date': date, 'period_type':'daily'});
    if (reports.isEmpty) throw Exception('لم يصل أي تقرير مطعم إلى السيرفر لتاريخ $date');
    final totalFee = reports.fold<int>(0, (sum, r) => sum +
        (num.tryParse('${r['platform_fee_iqd'] ?? 0}') ?? 0).round());
    final totalOrders = reports.fold<int>(0, (sum, r) => sum +
        (num.tryParse('${r['order_count'] ?? 0}') ?? 0).round());
    final doc = await _pdfDocument();
    _addPdfPage(doc, 'ملخص التقارير اليومية — $date', [
      _pdfLine('عدد تقارير المطاعم الواصلة', reports.length),
      _pdfLine('الطلبات ضمن التقارير', totalOrders),
      _pdfLine('إجمالي أجور المنصة', _pdfMoney(totalFee)),
      pw.SizedBox(height: 6),
      pw.Text('ملخص للبيانات المستلمة حتى وقت التصدير، وليس إغلاقاً نهائياً ليوم لم ينتهِ.',
          style: const pw.TextStyle(fontSize: 9)),
      pw.SizedBox(height: 12),
      _pdfTable(['المطعم', 'الطلبات', 'أجور المنصة', 'الحالة', 'وقت الاستلام'],
          reports.map((r) => [
            '${r['restaurant_name'] ?? ''}', '${r['order_count'] ?? 0}',
            _pdfMoney(r['platform_fee_iqd']), _reportStatus(r['status']),
            '${r['received_at'] ?? '—'}',
          ]).toList()),
    ]);
    await _persistPdf(doc, 'beytei_day_$date');
  }

  /// التقرير الشهري عرض مجمع فقط؛ لا يغيّر الذمة ولا يسجل تحصيلاً جديداً.
  Future<void> exportMonthPdf(String month, {String periodType='daily'}) async {
    final results = await Future.wait([
      get('finance/monthly', {'month': month}),
      _getAllReports({'month': month,'period_type':periodType}).then((items) => {'items': items}),
    ]);
    final summary = _map(results[0]['summary']);
    final reports = (results[1]['items'] is List ? results[1]['items'] as List : [])
        .map((r) => _map(r)).toList();
    if (reports.isEmpty) throw Exception('لم تصل تقارير لهذا الشهر بعد');
    final doc = await _pdfDocument();
    _addPdfPage(doc, 'أرشيف ${periodType=='monthly'?'التقارير الشهرية':'التقارير اليومية'} — $month', [
      _pdfLine('نوع الأرشيف',periodType=='monthly'?'شهري':'يومي'),
      _pdfLine('تقارير المطاعم المعتمدة من الإدارة',reports.length),
      _pdfLine('عدد الطلبات في النوع المختار', reports.fold<int>(0,(sum,r)=>sum+(num.tryParse('${r['order_count'] ?? 0}')??0).round())),
      _pdfLine('إجمالي أسعار الطلبات للنوع المختار', _pdfMoney(reports.fold<int>(0,(sum,r)=>sum+(num.tryParse('${r['order_total_iqd'] ?? 0}')??0).round()))),
      _pdfLine('إجمالي أجور المنصة للنوع المختار', _pdfMoney(reports.fold<int>(0,(sum,r)=>sum+(num.tryParse('${r['platform_fee_iqd'] ?? 0}')??0).round()))),
      _pdfLine('أجور تم تحصيلها', _pdfMoney(reports.where((r)=>r['status']=='received').fold<int>(0,(sum,r)=>sum+(num.tryParse('${r['platform_fee_iqd'] ?? 0}')??0).round()))),
      _pdfLine('أجور بانتظار التحصيل', _pdfMoney(reports.where((r)=>r['status']=='pending_collection').fold<int>(0,(sum,r)=>sum+(num.tryParse('${r['platform_fee_iqd'] ?? 0}')??0).round()))),
      _pdfLine('التسديد المعتمد خلال الشهر', _pdfMoney(summary['settlements_approved_iqd'])),
      _pdfLine('المصاريف المعتمدة', _pdfMoney(summary['expenses_approved_iqd'])),
      pw.SizedBox(height: 12),
      _pdfTable(['التاريخ', 'المطعم', 'الطلبات', 'أجور المنصة', 'حالة التحصيل'],
          reports.map((r) => [
            '${r['report_date'] ?? ''}', '${r['restaurant_name'] ?? ''}',
            '${r['order_count'] ?? 0}', _pdfMoney(r['platform_fee_iqd']),
            _reportStatus(r['status']),
          ]).toList()),
    ]);
    await _persistPdf(doc, 'beytei_${periodType}_archive_$month');
  }

  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> data;
    try { data = Map<String, dynamic>.from(jsonDecode(response.body) as Map); }
    catch (_) { throw Exception('استجابة غير صالحة من السيرفر (${response.statusCode})'); }
    if (response.statusCode >= 400 || data['success'] == false) {
      final errors = data['errors'];
      final details = errors is Map && errors.isNotEmpty ? errors.values.first.toString() : '';
      throw Exception('${data['message'] ?? 'فشلت العملية'} ${details.isNotEmpty ? details : ''}');
    }
    return data;
  }
}

class TeamLeaderFinanceDashboard extends StatefulWidget {
  final String leaderToken;
  final void Function(BuildContext context) onOpenOperations;
  final void Function(BuildContext context) onOpenSettlement;
  final void Function(BuildContext context) onOpenRewards;

  const TeamLeaderFinanceDashboard({super.key, required this.leaderToken,
    required this.onOpenOperations, required this.onOpenSettlement,
    required this.onOpenRewards});

  @override
  State<TeamLeaderFinanceDashboard> createState() => _TeamLeaderFinanceDashboardState();
}

class _TeamLeaderFinanceDashboardState extends State<TeamLeaderFinanceDashboard> {
  static const primary = Color(0xFF1762B8);
  late final LeaderFinanceApi api = LeaderFinanceApi(widget.leaderToken);
  final money = NumberFormat('#,##0', 'en_US');
  StreamSubscription<RemoteMessage>? _reportPushListener;
  StreamSubscription<RemoteMessage>? _reportOpenListener;
  bool loading = true;
  String? error;
  int page = 0;
  Map<String, dynamic> summary = {};
  List<dynamic> reports = [];
  List<dynamic> expenses = [];
  int reportPage = 1, expensePage = 1;
  bool moreReports = false, moreExpenses = false;
  Map<String, dynamic> monthly = {};
  Map<String, dynamic> reportSummary = {};
  Map<String, dynamic> transactions = {};
  String month = DateFormat('yyyy-MM').format(DateTime.now());
  String reportPeriod = 'daily';
  List<dynamic> commissionEntries = [];
  Map<String, dynamic> commissionTotals = {};
  int commissionPage = 1;
  bool moreCommissions = false;
  String commissionMonth = DateFormat('yyyy-MM').format(DateTime.now());

  @override
  void initState() {
    super.initState();
    refresh();
    _reportPushListener = FirebaseMessaging.onMessage.listen((message) {
      if (message.data['type'] == 'leader_report_approved' ||
          message.data['type'] == 'leader_report_reminder') refresh();
    });
    _reportOpenListener = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      if (message.data['type'] == 'leader_report_approved' ||
          message.data['type'] == 'leader_report_reminder') {
        if (mounted) setState(() => page = 1);
        refresh();
      }
    });
  }

  @override
  void dispose() {
    _reportPushListener?.cancel();
    _reportOpenListener?.cancel();
    super.dispose();
  }

  int val(dynamic number) => (num.tryParse(number?.toString() ?? '') ?? 0).round();
  String cash(dynamic number) => '${money.format(val(number))} د.ع';
  Map<String, dynamic> obj(dynamic x) => x is Map ? Map<String, dynamic>.from(x) : {};
  List<dynamic> list(dynamic x) => x is List ? x : <dynamic>[];

  Future<void> refresh() async {
    if (!mounted) return;
    setState(() { loading = true; error = null; });
    try {
      final result = await Future.wait([
        api.get('finance/dashboard'), api.get('finance/reports', {'month': month, 'period_type': reportPeriod}),
        api.get('finance/expenses'), api.get('finance/monthly', {'month': month}),
        api.get('finance/transactions'),
        api.get('finance/commissions/ledger', {'month':commissionMonth}),
      ]);
      if (!mounted) return;
      setState(() {
        summary = obj(result[0]['data']);
        reports = list(obj(result[1]['reports'])['data']);
        expenses = list(obj(result[2]['expenses'])['data']);
        reportPage = 1; expensePage = 1;
        moreReports = val(obj(result[1]['reports'])['current_page']) < val(obj(result[1]['reports'])['last_page']);
        moreExpenses = val(obj(result[2]['expenses'])['current_page']) < val(obj(result[2]['expenses'])['last_page']);
        reportSummary = obj(result[1]['summary']);
        monthly = obj(result[3]['summary']);
        transactions = obj(result[4]['data']);
        commissionEntries = list(obj(result[5]['entries'])['data']);
        commissionTotals = obj(result[5]['totals']);
        commissionPage = 1;
        moreCommissions = val(obj(result[5]['entries'])['current_page']) < val(obj(result[5]['entries'])['last_page']);
      });
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> loadMoreReports() async {
    try {
      final data=await api.get('finance/reports',{'month':month,'period_type':reportPeriod,'page':'${reportPage+1}'});
      if(!mounted) return;
      final pageData=obj(data['reports']);
      setState(() {
        reports.addAll(list(pageData['data'])); reportPage++;
        moreReports=reportPage < val(pageData['last_page']);
      });
    } catch(e) { notify(e.toString(),bad:true); }
  }

  Future<void> loadMoreCommissions() async {
    try {
      final data=await api.get('finance/commissions/ledger',
          {'month':commissionMonth,'page':'${commissionPage+1}'});
      if(!mounted) return;
      final next=obj(data['entries']);
      setState(() {
        commissionEntries.addAll(list(next['data'])); commissionPage++;
        moreCommissions=commissionPage < val(next['last_page']);
      });
    } catch(e) { notify(e.toString(),bad:true); }
  }

  Future<void> loadMoreExpenses() async {
    try {
      final data=await api.get('finance/expenses',{'page':'${expensePage+1}'});
      if(!mounted) return;
      final pageData=obj(data['expenses']);
      setState(() {
        expenses.addAll(list(pageData['data'])); expensePage++;
        moreExpenses=expensePage < val(pageData['last_page']);
      });
    } catch(e) { notify(e.toString(),bad:true); }
  }

  void notify(String message, {bool bad = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message),
        backgroundColor: bad ? Colors.red.shade800 : Colors.green.shade700));
  }

  Future<void> run(Future<void> Function() action) async {
    try { await action(); if (!mounted) return; await refresh(); }
    catch (e) { notify(e.toString(), bad: true); }
  }

  Future<XFile?> pickProof() => ImagePicker().pickImage(source: ImageSource.gallery,
      imageQuality: 70, maxWidth: 1600);

  void amountDialog(String kind) {
    String settlementPeriod = 'daily';
    final amount = TextEditingController();
    final note = TextEditingController();
    XFile? proof;
    bool busy = false;
    final isSettlement = kind == 'settlement';
    showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModal) => AlertDialog(
        title: Text(isSettlement ? 'طلب تصفير ذمة التقارير' : 'طلب صرف عمولات السائقين'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: amount, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'المبلغ بالدينار العراقي')),
          if (isSettlement) ...[
            DropdownButtonFormField<String>(value:settlementPeriod,
                decoration:const InputDecoration(labelText:'محفظة التقرير المراد تصفيرها'),
                items:const [DropdownMenuItem(value:'daily',child:Text('التقارير اليومية')),
                  DropdownMenuItem(value:'monthly',child:Text('التقارير الشهرية'))],
                onChanged:busy?null:(v)=>setModal(()=>settlementPeriod=v!)),
            TextField(controller: note, decoration: const InputDecoration(labelText: 'ملاحظة أو رقم الوصل')),
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: busy ? null : () async {
              final image = await pickProof(); if (ctx.mounted) setModal(() => proof = image);
            }, icon: const Icon(Icons.camera_alt_outlined),
                label: Text(proof == null ? 'إرفاق صورة تسديد' : 'الصورة مرفقة ✓')),
          ],
          const SizedBox(height: 12),
          const Text('لا يتغير الرصيد إلا بعد موافقة الإدارة.', style: TextStyle(fontSize: 12)),
        ])),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: busy ? null : () async {
            final v = int.tryParse(amount.text.trim());
            if (v == null || v <= 0 || (isSettlement && proof == null)) {
              notify('أدخل مبلغاً صحيحاً وأرفق صورة الإثبات', bad: true); return;
            }
            setModal(() => busy = true);
            try {
              if (isSettlement) {
                await api.upload('finance/report-settlements', {
                  'amount_iqd': '$v', 'period_type':settlementPeriod, 'note': note.text.trim()}, proof!);
              } else {
                await api.post('finance/commission-payouts', {'amount_iqd': v});
              }
              if (ctx.mounted) Navigator.pop(ctx);
              notify('تم إرسال الطلب للموافقة');
              await refresh();
            } catch(e) { notify(e.toString(), bad: true); }
            finally { if (ctx.mounted) setModal(() => busy = false); }
          }, child: busy ? const SizedBox(width: 20,height: 20,child: CircularProgressIndicator(strokeWidth: 2)) : const Text('إرسال الطلب')),
        ],
      ),
    ));
  }

  Future<void> expenseDialog() async {
    final amount = TextEditingController();
    final details = TextEditingController();
    final beneficiary = TextEditingController();
    String category = 'posters_printing';
    String source = 'platform_cash';
    String expensePeriod = 'daily';
    int? driverId;
    final orderId = TextEditingController();
    XFile? proof;
    bool busy = false;
    List<dynamic> drivers = [];
    try {
      final result = await api.get('team-drivers');
      drivers = list(result['drivers'] ?? result['data']);
    } catch (_) { /* باقي الأصناف لا تحتاج لسائق */ }
    if (!mounted) return;
    showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, modal) => AlertDialog(
        title: const Text('إضافة مصروف جديد'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(value: category, isExpanded: true,
              decoration: const InputDecoration(labelText: 'نوع المصروف'),
              items: const [
                DropdownMenuItem(value: 'driver_compensation',child: Text('تعويض خصم مندوب')),
                DropdownMenuItem(value: 'posters_printing',child: Text('طباعة/شراء بوسترات')),
                DropdownMenuItem(value: 'posters_distribution',child: Text('لصق/توزيع بوسترات')),
                DropdownMenuItem(value: 'transport',child: Text('نقل ومواصلات')),
                DropdownMenuItem(value: 'other',child: Text('مصروف آخر')),
              ], onChanged: busy ? null : (v) => modal(() {category = v!; driverId = null;})),
          if (category == 'driver_compensation') DropdownButtonFormField<int>(value: driverId,
              isExpanded: true, decoration: const InputDecoration(labelText: 'اختر المندوب'),
              items: drivers.map((d) {final m = obj(d); return DropdownMenuItem<int>(
                  value: val(m['id']), child: Text('${m['name'] ?? 'مندوب'} (#${m['id']})',overflow:TextOverflow.ellipsis));}).toList(),
              onChanged: busy ? null : (v) => modal(() => driverId = v)),
          if (category == 'driver_compensation') TextField(controller: orderId,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'رقم الطلب الذي عليه الخصم')),
          DropdownButtonFormField<String>(value: source, isExpanded: true,
              decoration: const InputDecoration(labelText: 'المبلغ مدفوع من'),
              items: const [
                DropdownMenuItem(value:'platform_cash',child:Text('تحصيلات المنصة')),
                DropdownMenuItem(value:'leader_personal',child:Text('المال الشخصي للتيم ليدر')),
              ], onChanged: busy ? null : (v) => modal(() => source = v!)),
          if(source=='platform_cash') DropdownButtonFormField<String>(value:expensePeriod,
              decoration:const InputDecoration(labelText:'محفظة التقارير التي ستُخصم منها المصاريف بعد الموافقة'),
              items:const [DropdownMenuItem(value:'daily',child:Text('التقارير اليومية')),
                DropdownMenuItem(value:'monthly',child:Text('التقارير الشهرية'))],
              onChanged:busy?null:(v)=>modal(()=>expensePeriod=v!)),
          TextField(controller: amount, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'المبلغ بالدينار العراقي')),
          TextField(controller: details, maxLines: 2,
              decoration: const InputDecoration(labelText: 'التفاصيل: عدد بوسترات/سبب التعويض/موقع اللصق')),
          TextField(controller: beneficiary, decoration: const InputDecoration(labelText: 'الجهة أو المستفيد (اختياري)')),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: busy ? null : () async {
            final image = await pickProof(); if (ctx.mounted) modal(() => proof = image);
          }, icon: const Icon(Icons.receipt_long),
              label: Text(proof == null ? 'إرفاق صورة الوصل' : 'صورة الإثبات جاهزة ✓')),
          const Text('المصروف المعلّق لا يُخصم. الإدارة تراجع الإثبات ثم تعتمده.',
              style: TextStyle(fontSize: 12)),
        ])),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(ctx),child: const Text('إلغاء')),
          FilledButton(onPressed: busy ? null : () async {
            final v = int.tryParse(amount.text.trim());
            if (v == null || v <= 0 || details.text.trim().length < 5 || proof == null ||
                (category == 'driver_compensation' && (driverId == null || int.tryParse(orderId.text) == null))) {
              notify('أدخل المبلغ والتفاصيل والصورة والمندوب عند التعويض',bad:true); return;
            }
            modal(() => busy = true);
            try {
              await api.upload('finance/expenses', {
                'amount_iqd':'$v', 'category':category, 'funding_source':source,
                'period_type':expensePeriod,
                'description':details.text.trim(), 'beneficiary':beneficiary.text.trim(),
                'expense_date':DateFormat('yyyy-MM-dd').format(DateTime.now()),
                if (driverId != null) 'driver_id':'$driverId',
                if (category == 'driver_compensation') 'related_order_id':orderId.text.trim(),
              }, proof!);
              if (ctx.mounted) Navigator.pop(ctx);
              notify('تم تسجيل المصروف وإرساله إلى الإدارة');
              await refresh();
            } catch(e) { notify(e.toString(),bad:true); }
            finally { if(ctx.mounted) modal(() => busy=false); }
          },child: busy ? const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)) : const Text('إرسال المصروف')),
        ],
      ),
    ));
  }

  Future<void> receive(int id, String restaurantName, int amount, String period) async {
    // Modern explicit two-action sheet: no state change until YES + server success.
    final confirmed=await showModalBottomSheet<bool>(context:context,
        backgroundColor:Colors.transparent, isScrollControlled:true,
        builder:(sheetCtx)=>SafeArea(child:Container(
            decoration:const BoxDecoration(color:Colors.white,
                borderRadius:BorderRadius.vertical(top:Radius.circular(30))),
            padding:const EdgeInsets.fromLTRB(22,24,22,24),
            child:Column(mainAxisSize:MainAxisSize.min,children:[
              Container(width:70,height:70,decoration:BoxDecoration(
                  color:const Color(0xFFE7F3FC),borderRadius:BorderRadius.circular(22)),
                  child:const Icon(Icons.verified_user_outlined,size:42,color:Color(0xFF1565C0))),
              const SizedBox(height:15),
              const Text('هل أنت متأكد من استلام أجور المنصة؟',
                  textAlign:TextAlign.center,style:TextStyle(fontWeight:FontWeight.w800,fontSize:20)),
              const SizedBox(height:12),
              Text(restaurantName,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w600)),
              Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Text(cash(amount),
                  style:const TextStyle(fontSize:29,fontWeight:FontWeight.w900,color:Color(0xFF1762B8)))),
              Text('سيُضاف المبلغ إلى ذمة تقارير ${period=='monthly'?'الشهرية':'اليومية'} المستلمة.\n'
                  'هذا يؤكد أنك استلمت النقود فعلياً من المطعم، وليس أنك سددتها للإدارة.',
                  textAlign:TextAlign.center,style:const TextStyle(color:Colors.black54,fontSize:13)),
              const SizedBox(height:25),
              Row(children:[
                Expanded(child:OutlinedButton(onPressed:()=>Navigator.pop(sheetCtx,false),
                    child:const Text('لا، رجوع'))),
                const SizedBox(width:12),
                Expanded(child:FilledButton.icon(onPressed:()=>Navigator.pop(sheetCtx,true),
                    icon:const Icon(Icons.check_circle_outline),label:const Text('نعم، استلمت'))),
              ]),
            ]))));
    if(confirmed!=true) return;
    await run(() async {
      await api.post('finance/reports/$id/receive', {'confirmation':true});
      notify('تم استلام الأجور وتحديث محفظة ${period=='monthly'?'التقارير الشهرية':'التقارير اليومية'}');
    });
  }

  Widget card(String label, dynamic amount, IconData icon, {Color color = primary, VoidCallback? action}) {
    return Card(elevation: 0, color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
        child: InkWell(onTap: action, borderRadius: BorderRadius.circular(17), child: Padding(padding: const EdgeInsets.all(17),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon,color:color,size:25),const SizedBox(height:10),
              Text(label, style:const TextStyle(fontSize:12,color:Colors.black54)),
              const SizedBox(height:5),
              FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerRight,
                  child:Text(cash(amount),style:TextStyle(fontSize:21,color:color,fontWeight:FontWeight.w800))),
            ]))));
  }

  Widget section(String title, Widget child) => Column(crossAxisAlignment: CrossAxisAlignment.start,children:[
    Padding(padding:const EdgeInsets.only(top:18,bottom:10),child:Text(title,
        style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800,color:Color(0xFF173F70)))), child,
  ]);

  Widget quick(String label, IconData icon, VoidCallback onTap) => OutlinedButton.icon(
      onPressed:onTap,icon:Icon(icon,size:19),label:Text(label),
      style:OutlinedButton.styleFrom(padding:const EdgeInsets.symmetric(horizontal:13,vertical:12)));

  Widget home() {
    final o = obj(summary['orders']); final r = obj(summary['daily_reports']);
    final c = obj(summary['commissions']); final e = obj(summary['expenses']);
    return ListView(padding:const EdgeInsets.all(14),children:[
      if (error != null) Padding(padding:const EdgeInsets.all(8),
          child:Text('تعذر تحديث الأرقام؛ المعروض قد يكون قديماً: $error',
              style:const TextStyle(color:Colors.red,fontWeight:FontWeight.bold))),
      Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(
          gradient:const LinearGradient(colors:[Color(0xFF103C78),Color(0xFF1D78CE)]),
          borderRadius:BorderRadius.circular(20)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('أهلاً، ${summary['leader_name'] ?? 'قائد الفريق'}',style:const TextStyle(fontSize:19,fontWeight:FontWeight.bold,color:Colors.white)),
        const SizedBox(height:8),
        const Text('الذمة الواجب تسديدها للمنصة',style:TextStyle(color:Colors.white70)),
        Text(cash(r['leader_debt_iqd']),style:const TextStyle(fontSize:30,fontWeight:FontWeight.w900,color:Colors.white)),
        const SizedBox(height:10),
        Text('آخر تحديث: ${summary['as_of'] ?? '—'}',style:const TextStyle(color:Colors.white70,fontSize:11)),
      ])),
      section('مراقبة الطلبات', Row(children:[
        Expanded(child:card('المقبولة اليوم',o['accepted_today'],Icons.task_alt,color:Colors.green.shade700)),
        Expanded(child:card('بانتظار قبول سائق',o['pending_now'],Icons.hourglass_bottom,color:Colors.orange.shade800)),
      ])),
      section('التقارير اليومية — الأولوية',Column(children:[
        Row(children:[
          Expanded(child:card('تقارير اعتمدت اليوم',r['today_platform_fee_iqd'],Icons.receipt_long)),
          Expanded(child:card('بانتظار الاستلام',r['pending_collection_iqd'],Icons.pending_actions,color:Colors.deepOrange)),
        ]),
        Align(alignment:Alignment.centerRight,child:Text('تقارير متأخرة: ${r['overdue_count'] ?? 0} | تقارير اليوم: ${r['today_count'] ?? 0}',
            style:const TextStyle(color:Colors.redAccent,fontWeight:FontWeight.w600))),
      ])),
      section('رصيد ذمة التقارير حسب النوع',Row(children:[
        Expanded(child:card('التقارير اليومية',r['daily_debt_iqd'],Icons.today,color:Colors.deepOrange)),
        Expanded(child:card('التقارير الشهرية',r['monthly_debt_iqd'],Icons.date_range,color:Colors.indigo)),
      ])),
      if (c['review_required'] == true) Container(
          padding:const EdgeInsets.all(12),margin:const EdgeInsets.only(top:10),
          decoration:BoxDecoration(color:const Color(0xFFFFF3E0),borderRadius:BorderRadius.circular(12)),
          child:Text('تنبيه محاسبي: يوجد فرق غير مصنف في محفظة الأرباح بقيمة ${cash(c['unclassified_balance_iqd'])}. '
              'لا يدخل هذا الفرق في العمولات المتاحة للسحب حتى تتم مراجعته من الإدارة.',
              style:const TextStyle(color:Color(0xFF7B3F00)))),
      section('المحافظ المالية', Column(children:[
        Row(children:[
          Expanded(child:card('العمولات المتاحة',c['available_iqd'],Icons.account_balance_wallet,color:Colors.green.shade800)),
          Expanded(child:card('عمولات قيد الصرف',c['pending_withdrawal_iqd'],Icons.schedule,color:Colors.blueGrey)),
        ]),
        Row(children:[
          Expanded(child:card('مصاريف بانتظار الموافقة',e['pending_iqd'],Icons.receipt,color:Colors.orange.shade800)),
          Expanded(child:card('تعويضات مستحقة لك',e['reimbursement_due_iqd'],Icons.payments,color:Colors.purple)),
        ]),
      ])),
      section('العمليات السريعة',Wrap(spacing:6,runSpacing:6,children:[
        quick('تقارير المطاعم',Icons.description,()=>setState(()=>page=1)),
        quick('كشف العمولات',Icons.receipt_long,()=>setState(()=>page=2)),
        quick('رفع مصروف',Icons.add_card,expenseDialog),
        quick('تصفير التقارير',Icons.upload_file,()=>amountDialog('settlement')),
        quick('سحب العمولة',Icons.payments_outlined,()=>amountDialog('payout')),
        quick('غرفة العمليات',Icons.space_dashboard,()=>widget.onOpenOperations(context)),
        quick('تصفية المندوب',Icons.qr_code_scanner,()=>widget.onOpenSettlement(context)),
        quick('المكافآت',Icons.emoji_events_outlined,()=>widget.onOpenRewards(context)),
      ])),
    ]);
  }

  Future<void> pickDayAndExport() async {
    final now=DateTime.now();
    final day=await showDatePicker(context:context,firstDate:DateTime(2025),
        lastDate:now,initialDate:now,helpText:'اختر يوم التقرير المعتمد');
    if(day==null) return;
    await run(()=>api.exportDayPdf(DateFormat('yyyy-MM-dd').format(day)));
  }

  Future<void> showReportDetail(int id) async {
    try {
      final data = await api.get('finance/reports/$id');
      if (!mounted) return;
      final report = obj(data['report']);
      final orders = list(report['orders']);
      await showModalBottomSheet<void>(context: context, isScrollControlled: true,
          showDragHandle: true, builder: (sheetCtx) => SafeArea(child:FractionallySizedBox(
              heightFactor:0.75,child: Column(children:[
            Padding(padding:const EdgeInsets.all(12),child: Text(
                '${report['restaurant_name'] ?? 'تقرير المطعم'} — ${report['report_date'] ?? ''}',
                style:const TextStyle(fontWeight:FontWeight.bold,fontSize:18))),
            Text('${report['period_type']=='monthly'?'تقرير شهري':'تقرير يومي'} | أجور المنصة المعتمدة: ${cash(report['platform_fee_iqd'])}'),
            Text(report['received_at'] == null ? 'لم يتم تسجيل الاستلام' :
            'وقت الاستلام: ${report['received_at']}'),
            const Divider(),
            Expanded(child:ListView.builder(itemCount:orders.length,itemBuilder:(ctx,i){
              final o=obj(orders[i]);
              return ListTile(title:Text('طلب #${o['source_order_id'] ?? ''}'),
                  subtitle:Text('قيمة الطلب: ${cash(o['order_total_iqd'])}'),
                  trailing:Text('أجر المنصة: ${cash(o['platform_fee_iqd'])}'));
            })),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12,vertical: 8),
                child: FilledButton.icon(
                  onPressed: () => run(() => api.exportReportPdf(id)),
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text('حفظ تقرير هذا المطعم PDF'),
                )),
          ]))));
    } catch(e) { notify(e.toString(),bad:true); }
  }

  Widget reportsView() {
    return ListView(padding:const EdgeInsets.all(14),children:[
      section('تقارير المطاعم — $month',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Wrap(spacing:8,children:[
          ChoiceChip(label:const Text('التقارير اليومية'),selected:reportPeriod=='daily',onSelected:(_){setState(()=>reportPeriod='daily');refresh();}),
          ChoiceChip(label:const Text('التقارير الشهرية'),selected:reportPeriod=='monthly',onSelected:(_){setState(()=>reportPeriod='monthly');refresh();}),
        ]),
        Wrap(spacing:8,runSpacing:8,children:[
          quick('الشهر السابق',Icons.chevron_right,(){final d=DateFormat('yyyy-MM').parse('$month');
          setState(()=>month=DateFormat('yyyy-MM').format(DateTime(d.year,d.month-1)));refresh();}),
          quick('الشهر التالي',Icons.chevron_left,(){final d=DateFormat('yyyy-MM').parse('$month');
          setState(()=>month=DateFormat('yyyy-MM').format(DateTime(d.year,d.month+1)));refresh();}),
          quick('حفظ أرشيف النوع المختار PDF',Icons.picture_as_pdf,()=>run(() => api.exportMonthPdf(month,periodType:reportPeriod))),
          quick('حفظ يوم محدد PDF',Icons.today,pickDayAndExport),
          quick('تنزيل CSV',Icons.file_download_outlined,()=>run(() async => api.exportCsv(month,periodType:reportPeriod))),
        ]),])),
      Row(children:[
        Expanded(child:card('أجور المنصة للنوع المختار',reportSummary['total_platform_fee_iqd'],Icons.payments)),
        Expanded(child:card('المُستلمة من النوع المختار',reportSummary['received_iqd'],Icons.check,color:Colors.green)),
      ]),
      ...reports.map((item){final r=obj(item); final received=r['status']=='received';
      return Card(color:Colors.white,child:InkWell(onTap:()=>showReportDetail(val(r['id'])),child:Padding(padding:const EdgeInsets.all(13),child:Column(
          crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text('${r['restaurant_name'] ?? 'مطعم'} — ${r['report_date'] ?? ''}',
            style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16))),
          Icon(received?Icons.check_circle:Icons.access_time,color:received?Colors.green:Colors.orange)]),
        Text('معتمد من الإدارة • ${r['period_type']=='monthly'?'شهري':'يومي'} • عدد الطلبات: ${r['order_count']} | أجر المنصة: ${cash(r['platform_fee_iqd'])}'),
        Text(received ? 'تم الاستلام في: ${r['received_at']}' : 'لم يُؤكد الاستلام بعد'),
        if(!received)Align(alignment:Alignment.centerLeft,child:FilledButton.tonal(
            onPressed:()=>receive(val(r['id']), '${r['restaurant_name'] ?? 'مطعم'}',val(r['platform_fee_iqd']), '${r['period_type']??'daily'}'),
            child:const Text('تأكيد استلام أجور المنصة'))),
      ]))));
      }),
      if(moreReports)OutlinedButton(onPressed:loadMoreReports,child:const Text('تحميل تقارير إضافية')),
      if(reports.isEmpty)const Center(child:Padding(padding:EdgeInsets.all(25),child:Text('لا توجد تقارير معتمدة. تُنشأ المسودة في الوقت المخصص للمطعم، ولا تظهر إلا بعد موافقة الإدارة.'))),
    ]);
  }

  String expenseName(String? c) => switch(c){
    'driver_compensation'=>'تعويض مندوب', 'posters_printing'=>'شراء/طباعة بوسترات',
    'posters_distribution'=>'لصق وتوزيع', 'transport'=>'نقل', _=>'مصروف آخر',
  };

  Widget expensesView() => ListView(padding:const EdgeInsets.all(14),children:[
    section('محفظة المصاريف',Column(children:[
      Row(children:[
        Expanded(child:card('قيد المراجعة',obj(summary['expenses'])['pending_iqd'],Icons.pending,color:Colors.orange)),
        Expanded(child:card('المعتمدة',obj(summary['expenses'])['approved_iqd'],Icons.verified,color:Colors.green)),
      ]),
      SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:expenseDialog,
          icon:const Icon(Icons.add_photo_alternate),label:const Text('رفع مصروف مع صورة الإثبات'))),
    ])),
    ...expenses.map((item){final e=obj(item);return Card(color:Colors.white,child:ListTile(
      title:Text('${expenseName(e['category']?.toString())} — ${cash(e['amount_iqd'])}',
          style:const TextStyle(fontWeight:FontWeight.bold)),
      subtitle:Text('${e['description'] ?? ''}\n${e['funding_source']=='leader_personal'?'من المال الشخصي':'من تحصيلات المنصة'} | ${e['expense_date'] ?? ''}\nحالة: ${e['status'] ?? ''}${e['admin_note'] == null ? '' : '\nملاحظة الإدارة: ${e['admin_note']}'}'),
      isThreeLine:true,leading:const Icon(Icons.receipt_long,color:primary),
    ));}),
    if(moreExpenses)OutlinedButton(onPressed:loadMoreExpenses,child:const Text('تحميل مصاريف إضافية')),
  ]);

  Widget commissionsView() {
    final c=obj(summary['commissions']);
    return ListView(padding:const EdgeInsets.all(14),children:[
      section('كشف عمولات السائقين حسب الطلب',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('كل عمولة موثقة مرتبطة برقم الطلب واسم السائق والتاريخ. المبالغ تُحتسب من السيرفر فقط.',
            style:TextStyle(color:Colors.black54)),
        const SizedBox(height:8),
        Wrap(spacing:7,runSpacing:5,children:[
          quick('الشهر السابق',Icons.chevron_right,(){final d=DateFormat('yyyy-MM').parse(commissionMonth);
          setState(()=>commissionMonth=DateFormat('yyyy-MM').format(DateTime(d.year,d.month-1)));refresh();}),
          quick('الشهر التالي',Icons.chevron_left,(){final d=DateFormat('yyyy-MM').parse(commissionMonth);
          setState(()=>commissionMonth=DateFormat('yyyy-MM').format(DateTime(d.year,d.month+1)));refresh();}),
          quick('طلب سحب عمولة',Icons.payments,()=>amountDialog('payout')),
        ]),
        Text('الفترة: $commissionMonth',style:const TextStyle(fontWeight:FontWeight.bold)),
      ])),
      Row(children:[
        Expanded(child:card('عمولات الشهر الموثقة',commissionTotals['verified_earned_iqd'],Icons.price_check,color:Colors.green)),
        Expanded(child:card('الرصيد المتاح للسحب',c['available_iqd'],Icons.account_balance_wallet,color:Colors.green.shade800)),
      ]),
      Row(children:[
        Expanded(child:card('صُرف من العمولات',c['paid_verified_iqd'],Icons.check_circle_outline,color:Colors.blueGrey)),
        Expanded(child:card('بانتظار صرف',c['pending_withdrawal_iqd'],Icons.hourglass_top,color:Colors.orange)),
      ]),
      if(c['review_required']==true) Card(color:const Color(0xFFFFF3E0),
          child:Padding(padding:const EdgeInsets.all(12),child:Text(
              'فرق محاسبي غير مصنف: ${cash(c['unclassified_balance_iqd'])}. يرجى مراجعة الإدارة؛ لا يُسمح بصرفه كعمولة تلقائياً.'))),
      ...commissionEntries.map((item){final tx=obj(item);return Card(color:Colors.white,child:ListTile(
        leading:const Icon(Icons.receipt_long,color:primary),
        title:Text('طلب #${tx['source_order_id'] ?? tx['related_order_id'] ?? '—'} — ${cash(tx['amount'])}',
            style:const TextStyle(fontWeight:FontWeight.bold)),
        subtitle:Text('السائق: ${tx['driver_name'] ?? tx['related_driver_id'] ?? 'غير محدد'}\n'
            'تاريخ العمولة: ${tx['created_at'] ?? '—'} | حالة الطلب: ${tx['order_status'] ?? '—'}'),
        isThreeLine:true,
      ));}),
      if(commissionEntries.isEmpty) const Padding(padding:EdgeInsets.all(18),
          child:Text('لا توجد عمولات مرتبطة بطلبات في الفترة المحددة. حركات قديمة غير موثقة تحتاج مراجعة الإدارة.',textAlign:TextAlign.center)),
      if(moreCommissions) OutlinedButton(onPressed:loadMoreCommissions,child:const Text('عرض عمولات إضافية')),
    ]);
  }

  Widget accountsView() => ListView(padding:const EdgeInsets.all(14),children:[
    section('التصفير والسحوبات',Column(children:[
      Row(children:[Expanded(child:card('الذمة الحالية',obj(summary['daily_reports'])['leader_debt_iqd'],Icons.account_balance,color:Colors.red.shade800)),
        Expanded(child:card('عمولة متاحة',obj(summary['commissions'])['available_iqd'],Icons.wallet,color:Colors.green))]),
      Wrap(spacing:8,children:[
        quick('رفع صورة تصفير',Icons.upload_file,()=>amountDialog('settlement')),
        quick('طلب سحب عمولة',Icons.payments,()=>amountDialog('payout')),
      ]),
    ])),
    section('سجل التسويات',Column(children:list(transactions['report_settlements']).map((item){final r=obj(item);
    return ListTile(title:Text('تسديد تقارير: ${cash(r['amount_iqd'])}'),
        subtitle:Text('${r['status']} | ${r['created_at']}\n${r['admin_note'] ?? ''}'));}).toList())),
    section('سجل سحب العمولات',Column(children:list(transactions['commission_payouts']).map((item){final r=obj(item);
    return ListTile(title:Text('سحب عمولة: ${cash(r['amount_iqd'])}'),
        subtitle:Text('${r['status']} | ${r['created_at']}\n${r['admin_note'] ?? ''}'));}).toList())),
    section('حركة ذمة التقارير',Column(children:list(transactions['report_ledger']).map((item){final r=obj(item);
    return ListTile(title:Text(r['description']?.toString()??'حركة مالية'),
        trailing:Text(cash(r['signed_amount_iqd'])),subtitle:Text(r['created_at']?.toString()??''));}).toList())),
  ]);

  @override
  Widget build(BuildContext context) => Directionality(textDirection:TextDirection.rtl,child:Scaffold(
    backgroundColor:const Color(0xFFF4F7FA),
    appBar:AppBar(title:const Text('منصة بيتي | التيم ليدر'),foregroundColor:Colors.white,
        backgroundColor:primary,actions:[IconButton(onPressed:refresh,icon:const Icon(Icons.refresh),tooltip:'تحديث')]),
    body:loading && summary.isEmpty ? const Center(child:CircularProgressIndicator()) : error!=null && summary.isEmpty ?
    Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
      const Icon(Icons.cloud_off,size:44,color:Colors.red),
      Padding(padding:const EdgeInsets.all(15),child:Text(error!,textAlign:TextAlign.center)),
      FilledButton(onPressed:refresh,child:const Text('إعادة المحاولة')),
      TextButton(onPressed:()=>widget.onOpenOperations(context),child:const Text('غرفة العمليات القديمة')),
    ])) : RefreshIndicator(onRefresh:refresh,child:page==0?home():page==1?reportsView():page==2?commissionsView():page==3?expensesView():accountsView()),
    bottomNavigationBar:NavigationBar(selectedIndex:page,onDestinationSelected:(v)=>setState(()=>page=v),
        destinations:const [NavigationDestination(icon:Icon(Icons.home_outlined),label:'الرئيسية'),
          NavigationDestination(icon:Icon(Icons.receipt_long),label:'التقارير'),
          NavigationDestination(icon:Icon(Icons.monetization_on_outlined),label:'العمولات'),
          NavigationDestination(icon:Icon(Icons.account_balance_wallet_outlined),label:'المصاريف'),
          NavigationDestination(icon:Icon(Icons.payments_outlined),label:'الحسابات')]),
  ));
}


class RestaurantSettingsProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();

  bool _isRestaurantOpen = true; // حالة الزر اليدوي
  String _operationMode = 'manual'; // الوضع: auto أو manual
  String _openTime = '09:00';
  String _closeTime = '22:00';
  bool _isLoading = false;

  bool get isRestaurantOpen => _isRestaurantOpen;
  String get operationMode => _operationMode;
  String get openTime => _openTime;
  String get closeTime => _closeTime;
  bool get isLoading => _isLoading;

  Future<void> fetchSettings(String? token) async {
    if (token == null) return;
    _isLoading = true;
    notifyListeners();
    try {
      final settings = await _apiService.getRestaurantSettings(token);

      _isRestaurantOpen = settings['is_open'] ?? true;
      _operationMode = settings['operation_mode'] ?? 'manual';
      _openTime = settings['auto_open_time'] ?? '09:00';
      _closeTime = settings['auto_close_time'] ?? '22:00';

      // 🔥 [تم الحل]: استرجاع كود حفظ الإحداثيات لمنع فشل التسعير
      if (settings['restaurant_info'] != null) {
        final info = settings['restaurant_info'];

        // استخراج الإحداثيات بحذر لتجنب أخطاء (Null)
        double? lat = double.tryParse(info['latitude']?.toString() ?? '');
        double? lng = double.tryParse(info['longitude']?.toString() ?? '');

        if (lat != null && lng != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setDouble('restaurant_lat', lat);
          await prefs.setDouble('restaurant_lng', lng);
          print("📍 تم حفظ إحداثيات المطعم محلياً بنجاح (Lat: $lat, Lng: $lng)");
        } else {
          print("⚠️ تنبيه: إحداثيات المطعم القادمة من السيرفر غير صالحة أو فارغة.");
        }
      }

    } catch (e) {
      print("Error fetching settings: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // الدالة المحدثة: تقبل mode و isOpen
  Future<bool> updateRestaurantStatus(String? token, String mode, bool isOpen) async {
    if (token == null) return false;

    // تحديث الواجهة فوراً (Optimistic UI)
    String oldMode = _operationMode;
    bool oldStatus = _isRestaurantOpen;

    _operationMode = mode;
    _isRestaurantOpen = isOpen;
    notifyListeners();

    try {
      // استدعاء دالة API الجديدة
      final success = await _apiService.updateRestaurantStatusFull(token, mode, isOpen);
      if (!success) {
        // تراجع في حالة الفشل
        _operationMode = oldMode;
        _isRestaurantOpen = oldStatus;
        notifyListeners();
      }
      return success;
    } catch (e) {
      _operationMode = oldMode;
      _isRestaurantOpen = oldStatus;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateAutoTimes(String? token, String openTime, String closeTime) async {
    if (token == null) return false;
    _isLoading = true;
    notifyListeners();
    try {
      final success = await _apiService.updateRestaurantAutoTimes(token, openTime, closeTime);
      if (success) {
        _openTime = openTime;
        _closeTime = closeTime;
      }
      return success;
    } catch (e) {
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearData() {
    _isRestaurantOpen = true;
    _operationMode = 'manual';
    _openTime = '09:00';
    _closeTime = '22:00';
    notifyListeners();
  }
}
class RestaurantProductsProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  List<FoodItem> _allProducts = [];
  List<FoodItem> _filteredProducts = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<FoodItem> get products => _filteredProducts;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> fetchProducts(String? token) async {
    if (token == null) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _allProducts = await _apiService.getMyRestaurantProducts(token);
      _filteredProducts = _allProducts;
    } catch (e) {
      _errorMessage = "فشل جلب المنتجات: ${e.toString()}";
    }
    _isLoading = false;
    notifyListeners();
  }

  // تحديث المنتج (مع الصورة)
  Future<bool> updateProduct(String token, int productId, String name, String price, String salePrice, File? newImage, {String? unitType}) async {
    _isLoading = true;
    notifyListeners();
    bool success = false;
    try {
      // تم تحديث الدالة لتقبل الصورة
      success = await _apiService.updateMyProduct(token, productId, name, price, salePrice, newImage, unitType: unitType);
      if (success) {
        await fetchProducts(token);
      }
    } catch (e) {
      _errorMessage = "فشل تحديث المنتج: ${e.toString()}";
      success = false;
    }
    _isLoading = false;
    notifyListeners();
    return success;
  }

  // إضافة منتج جديد
  Future<bool> addProduct(String token, String name, String price, String? salePrice, String description, File? image) async {
    _isLoading = true;
    notifyListeners();
    bool success = false;
    try {
      success = await _apiService.createProduct(token, name, price, salePrice, description, image);
      if (success) {
        await fetchProducts(token);
      }
    } catch (e) {
      _errorMessage = "فشل إضافة المنتج: ${e.toString()}";
      success = false;
    }
    _isLoading = false;
    notifyListeners();
    return success;
  }

  void search(String query) {
    if (query.isEmpty) {
      _filteredProducts = _allProducts;
    } else {
      _filteredProducts = _allProducts
          .where((item) => item.name.toLowerCase().contains(query.toLowerCase()))
          .toList();
    }
    notifyListeners();
  }

  void clearData() {
    _allProducts = [];
    _filteredProducts = [];
    notifyListeners();
  }
}
// =======================================================================
// --- MODELS ---
// =======================================================================
class Area {
  final int id;
  final String name;
  final int parentId;
  Area({required this.id, required this.name, required this.parentId});
  factory Area.fromJson(Map<String, dynamic> json) => Area(id: json['id'], name: json['name'], parentId: json['parent']);
}


// BEYTEI V20: display local 12-hour Iraqi time without changing server storage.
String beyteiTime12(String value) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(value.trim());
  if (m == null) return value;
  final h = int.tryParse(m.group(1)!) ?? 0;
  if (h > 23) return value;
  return '${(h % 12 == 0) ? 12 : h % 12}:${m.group(2)} ${h < 12 ? 'صباحاً' : 'مساءً'}';
}

class Restaurant {
  final int id;
  final String name;
  final String imageUrl;
  bool isDeliverable;
  final double averageRating;
  final int ratingCount;
  final bool isOpen;
  final String autoOpenTime;
  final String autoCloseTime;
  final String nextOpenLabel;
  final double latitude;
  final double longitude;
  final String storeType; // 🔥 [جديد] نوع المتجر (restaurant أو market)

  Restaurant({
    required this.id,
    required this.name,
    required this.imageUrl,
    this.isDeliverable = false,
    this.averageRating = 0.0,
    this.ratingCount = 0,
    required this.isOpen,
    required this.autoOpenTime,
    required this.autoCloseTime,
    this.nextOpenLabel = '',
    required this.latitude,
    required this.longitude,
    this.storeType = 'restaurant', // افتراضي مطعم
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'next_open_label': nextOpenLabel,
    'image': {'src': imageUrl},
    'count': ratingCount,
    'meta_data': [
      {'key': '_wc_average_rating', 'value': averageRating.toString()},
      {'key': '_wc_rating_count', 'value': ratingCount.toString()},
      {'key': '_restaurant_is_open_final_state_received', 'value': isOpen ? '1' : '0'},
      {'key': '_restaurant_auto_open_time', 'value': autoOpenTime},
      {'key': '_restaurant_auto_close_time', 'value': autoCloseTime},
      {'key': 'restaurant_latitude', 'value': latitude.toString()},
      {'key': 'restaurant_longitude', 'value': longitude.toString()},
      {'key': 'store_type', 'value': storeType}, // حفظ النوع
    ],
  };

  factory Restaurant.fromJson(Map<String, dynamic> json) {
    double avgRating = 0.0;
    int rCount = 0;
    String openTime = '00:00';
    String closeTime = '23:59';
    String nextOpenLabel = (json['next_open_label'] ?? '').toString();
    bool finalIsOpenStatus = true;
    double lat = 0.0;
    double lng = 0.0;
    String sType = 'restaurant'; // افتراضي مطعم

    // V33: Woo product-category metadata decides the presentation. Never
    // infer a store type merely from its display name or create a second store.
    final rawStoreType = json['beytei_store_type'] ?? json['store_type'] ??
        json['_store_type'];
    if (rawStoreType != null && rawStoreType.toString().trim().isNotEmpty) {
      sType = rawStoreType.toString().trim().toLowerCase();
    }

    if (json['meta_data'] != null && json['meta_data'] is List) {
      final metaData = json['meta_data'] as List;

      var ratingMeta = metaData.firstWhere((m) => m is Map && m['key'] == '_wc_average_rating', orElse: () => null);
      if (ratingMeta != null) avgRating = double.tryParse(ratingMeta['value'].toString()) ?? 0.0;

      var countMeta = metaData.firstWhere((m) => m is Map && m['key'] == '_wc_rating_count', orElse: () => null);
      if (countMeta != null) rCount = int.tryParse(countMeta['value'].toString()) ?? 0;

      var isOpenMeta = metaData.firstWhere((m) => m is Map &&
          (m['key'] == '_restaurant_is_open_final_state_received' ||
              m['key'] == '_restaurant_is_open'), orElse: () => null);
      if (isOpenMeta != null) {
        final raw = isOpenMeta['value'].toString().toLowerCase();
        finalIsOpenStatus = raw == '1' || raw == 'true' || raw == 'yes';
      }

      var openMeta = metaData.firstWhere((m) => m is Map && m['key'] == '_restaurant_auto_open_time', orElse: () => null);
      if (openMeta != null) openTime = openMeta['value'].toString();

      var closeMeta = metaData.firstWhere((m) => m is Map && m['key'] == '_restaurant_auto_close_time', orElse: () => null);
      if (closeMeta != null) closeTime = closeMeta['value'].toString();

      var latMeta = metaData.firstWhere((m) => m is Map && m['key'] == 'restaurant_latitude', orElse: () => null);
      if (latMeta != null) lat = double.tryParse(latMeta['value'].toString()) ?? 0.0;

      var lngMeta = metaData.firstWhere((m) => m is Map && m['key'] == 'restaurant_longitude', orElse: () => null);
      if (lngMeta != null) lng = double.tryParse(lngMeta['value'].toString()) ?? 0.0;

      // Old and new server versions may send the term type through meta_data.
      var typeMeta = metaData.firstWhere((m) => m is Map &&
          const ['store_type', '_store_type', 'beytei_store_type',
            '_beytei_store_type'].contains(m['key']), orElse: () => null);
      if (typeMeta != null && typeMeta['value'] != null &&
          typeMeta['value'].toString().trim().isNotEmpty) {
        sType = typeMeta['value'].toString().trim().toLowerCase();
      }
    }

    // A direct backend status is authoritative when available.
    final rawOpen = json['is_open'] ?? json['accepting_orders'];
    if (rawOpen != null) {
      final value = rawOpen.toString().toLowerCase();
      finalIsOpenStatus = value == 'true' || value == '1';
    }

    // 🛡️🔥 استخراج الصورة بهيكل دفاعي يقبل جميع الصيغ (سيرفر، كاش، نصوص مباشرة)
    // يمنع اختفاء الصورة بعد الخروج والدخول أو عند تحديث الكاش
    String imageUrl = 'https://via.placeholder.com/300';
    if (json['image'] != null) {
      if (json['image'] is Map && json['image']['src'] != null) {
        imageUrl = json['image']['src'].toString();
      } else if (json['image'] is String && json['image'].toString().isNotEmpty) {
        imageUrl = json['image'].toString();
      }
    } else if (json['imageUrl'] != null && json['imageUrl'].toString().isNotEmpty) {
      imageUrl = json['imageUrl'].toString();
    }

    // Server is authoritative. Common spelling aliases map to the existing
    // Market/Baqala visual mode, with the old checkout/cart behavior unchanged.
    if (const ['supermarket', 'super_market', 'mini_market', 'mini-market',
      'minimarket'].contains(sType)) sType = 'grocery';

    return Restaurant(
      id: json['id'] ?? 0,
      name: json['name'] ?? 'اسم غير معروف',
      imageUrl: imageUrl, // 👈 استخدام الرابط الموحد والآمن
      averageRating: avgRating,
      ratingCount: rCount,
      isOpen: finalIsOpenStatus,
      autoOpenTime: openTime,
      autoCloseTime: closeTime,
      nextOpenLabel: nextOpenLabel,
      latitude: lat,
      longitude: lng,
      storeType: sType, // تعيين النوع بنجاح
    );
  }}
class FoodItem {
  final int id;
  final String name;
  final String description;
  final double price;
  final double? salePrice;
  final String imageUrl;
  int quantity;
  final int categoryId;
  final List<int> allCategoryIds;
  bool isDeliverable;
  final double averageRating;
  final int ratingCount;
  final double restaurantLat;
  final double restaurantLng;

  double selectedWeight;
  final String unitType; // 'piece' by default, 'kg' only when enabled by the manager
  bool get isSoldByWeight => unitType == 'kg';
  String customNote;
  final double platformMarkup;
  final bool isProductAvailable;
  final List<Map<String, dynamic>> menuOptionGroups;
  final List<Map<String, dynamic>> selectedMenuOptions;
  final String unavailableReason;
  final String availabilityStart;
  final String availabilityEnd;
  final bool stockAvailable;
  bool get withinAvailabilityHours {
    if(availabilityStart.isEmpty || availabilityEnd.isEmpty)return true;
    final pattern=RegExp(r'^\d{2}:\d{2}$');
    if(!pattern.hasMatch(availabilityStart)||!pattern.hasMatch(availabilityEnd))return false;
    final start=int.parse(availabilityStart.substring(0,2))*60+int.parse(availabilityStart.substring(3));
    final end=int.parse(availabilityEnd.substring(0,2))*60+int.parse(availabilityEnd.substring(3));
    final now=DateTime.now(),current=now.hour*60+now.minute;
    if(start==end)return false;
    return start<end?current>=start&&current<end:current>=start||current<end;
  }
  bool get canBuyAtThisTime => isProductAvailable && stockAvailable && withinAvailabilityHours;

  bool get hasMenuOptions => menuOptionGroups.isNotEmpty;
  double get menuExtrasPrice {
    var amount = 0.0;
    for (final groupSelection in selectedMenuOptions) {
      final gid = groupSelection['group_id']?.toString() ?? '';
      final ids = (groupSelection['option_ids'] as List? ?? []).map((e) => e.toString()).toSet();
      for (final group in menuOptionGroups) {
        if (group['id']?.toString() != gid) continue;
        for (final opt in (group['options'] as List? ?? [])) {
          if (opt is Map && ids.contains(opt['id']?.toString())) {
            amount += double.tryParse(opt['price_delta'].toString()) ?? 0;
          }
        }
      }
    }
    return amount;
  }
  String get selectedOptionsSummary {
    final pieces = <String>[];
    for (final selection in selectedMenuOptions) {
      final groupId = selection['group_id']?.toString();
      for (final group in menuOptionGroups) {
        if (group['id']?.toString() != groupId) continue;
        final selectedIds = (selection['option_ids'] as List? ?? []).map((e) => e.toString()).toSet();
        final labels = (group['options'] as List? ?? [])
            .whereType<Map>().where((o) => selectedIds.contains(o['id']?.toString()))
            .map((o) => o['name']?.toString() ?? '').where((x) => x.isNotEmpty).toList();
        if (labels.isNotEmpty) pieces.add('${group['name']}: ${labels.join('، ')}');
      }
    }
    return pieces.join(' | ');
  }
  String get selectedOptionsKey => jsonEncode((selectedMenuOptions.toList()
    ..sort((a,b) => a['group_id'].toString().compareTo(b['group_id'].toString())))
      .map((s) => {'group_id':s['group_id'], 'option_ids':
  ((s['option_ids'] as List? ?? []).map((e)=>e.toString()).toList()..sort())}).toList());

  FoodItem({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    this.salePrice,
    required this.imageUrl,
    this.quantity = 1,
    required this.categoryId,
    required this.allCategoryIds,
    this.isDeliverable = false,
    this.averageRating = 0.0,
    this.ratingCount = 0,
    this.restaurantLat = 0.0,
    this.restaurantLng = 0.0,
    this.selectedWeight = 1.0,
    this.unitType = 'piece',
    this.customNote = '',
    this.platformMarkup = 0.0,
    this.isProductAvailable = true,
    this.menuOptionGroups = const [],
    this.selectedMenuOptions = const [],
    this.unavailableReason = '',
    this.availabilityStart='',this.availabilityEnd='',this.stockAvailable=true,
  });

  FoodItem copyWith({
    double? selectedWeight,
    String? customNote,
    int? quantity,
    List<Map<String, dynamic>>? selectedMenuOptions,
  }) {
    return FoodItem(
      id: id, name: name, description: description, price: price, salePrice: salePrice,
      imageUrl: imageUrl, categoryId: categoryId, allCategoryIds: allCategoryIds,
      isDeliverable: isDeliverable, averageRating: averageRating, ratingCount: ratingCount,
      restaurantLat: restaurantLat, restaurantLng: restaurantLng,
      selectedWeight: isSoldByWeight ? (selectedWeight ?? this.selectedWeight) : 1.0,
      unitType: unitType,
      customNote: customNote ?? this.customNote,
      quantity: quantity ?? this.quantity,
      platformMarkup: platformMarkup,
      isProductAvailable: isProductAvailable,
      menuOptionGroups: menuOptionGroups,
      selectedMenuOptions: selectedMenuOptions ?? this.selectedMenuOptions,
      unavailableReason: unavailableReason,
      availabilityStart:availabilityStart, availabilityEnd:availabilityEnd,stockAvailable:stockAvailable,
    );
  }

  factory FoodItem.fromJson(Map<String, dynamic> json, {int? restaurantId}) {
    double safeParseDouble(dynamic value, [double defaultValue = 0.0]) {
      if (value == null) return defaultValue;
      if (value is double) return value;
      if (value is int) return value.toDouble();
      return double.tryParse(value.toString().trim()) ?? defaultValue;
    }
    int safeParseInt(dynamic value, [int defaultValue = 0]) {
      if (value == null) return defaultValue;
      return int.tryParse(value.toString()) ?? defaultValue;
    }
    String extractImageUrl(dynamic images) {
      if (images is List && images.isNotEmpty && images[0] is Map && images[0]['src'] != null) {
        return images[0]['src'];
      }
      if (json['image_url'] is String && json['image_url'].toString().isNotEmpty) {
        return json['image_url'].toString();
      }
      return '';
    }
    int extractRestaurantId(Map<String, dynamic> json) {
      if (json['meta_data'] != null && json['meta_data'] is List) {
        final metaData = json['meta_data'] as List;
        var parentIdMeta = metaData.firstWhere((m) => m is Map && m['key'] == '_restaurant_parent_id', orElse: () => null);
        if (parentIdMeta != null && parentIdMeta['value'] != null) {
          return int.tryParse(parentIdMeta['value'].toString()) ?? 0;
        }
      }
      dynamic categories = json['categories'];
      if (categories is List && categories.isNotEmpty && categories[0] is Map) {
        return int.tryParse(categories[0]['id'].toString()) ?? 0;
      }
      return 0;
    }
    List<int> catIds = [];
    if (json['categories'] != null && json['categories'] is List) {
      catIds = (json['categories'] as List)
          .map((c) => int.tryParse((c as Map)['id'].toString()) ?? 0).toList();
    }
    for (final key in const ['category_id', 'section_id', 'subcategory_id', 'menu_section_id']) {
      if (json[key] == null) continue;
      final childId = safeParseInt(json[key]);
      if (childId > 0 && !catIds.contains(childId)) catIds.add(childId);
    }
    final bool isWeightedUnit =
        (json['unit_type'] ?? 'piece').toString().trim().toLowerCase() == 'kg';
    final rawGroups = json['option_groups'] ?? json['menu_option_groups'] ?? json['groups'];
    final groups = rawGroups is List ? rawGroups.whereType<Map>()
        .map((g) => Map<String, dynamic>.from(g))
        .where((g) {
      if (g['options'] is! List || (g['options'] as List).isEmpty) return false;
      // A stale weight group must not make biscuits sold by piece show kg.
      final kind = (g['kind'] ?? '').toString().toLowerCase();
      final name = (g['name'] ?? '').toString().toLowerCase();
      final weightGroup = kind == 'weight' || (kind.isEmpty &&
          (name.contains('وزن') || name.contains('كيلو') ||
              name.contains('weight')));
      return isWeightedUnit || !weightGroup;
    }).toList()
        : <Map<String, dynamic>>[];
    final active = json['is_available'];
    final status = json['status']?.toString();
    // New backend separates actual stock/visibility from restaurant opening hours.
    // Legacy responses are conservative: an unavailable product stays unavailable.
    final intrinsic = json['intrinsic_product_available'] ?? json['product_available'];
    final bool productAvailable = (status == null || status == 'publish') &&
        (intrinsic is bool ? intrinsic : active != false);

    return FoodItem(
      id: json['id'] ?? 0,
      name: json['name'] ?? 'غير متوفر',
      description: json['short_description'] is String ? json['short_description'].replaceAll(RegExp(r'<[^>]*>|&nbsp;'), '').trim() : '',
      price: safeParseDouble(json['regular_price'] ?? json['price']),
      salePrice: (json['sale_price'] != '' && json['sale_price'] != null) ? safeParseDouble(json['sale_price'], -1.0) : null,
      imageUrl: extractImageUrl(json['images']),
      categoryId: restaurantId ?? safeParseInt(json['restaurant_id'], extractRestaurantId(json)),
      allCategoryIds: catIds,
      averageRating: safeParseDouble(json['average_rating']),
      ratingCount: safeParseInt(json['rating_count']),
      platformMarkup: safeParseDouble(json['platform_markup']),
      unitType: isWeightedUnit ? 'kg' : 'piece',
      isProductAvailable: productAvailable,
      menuOptionGroups: groups,
      unavailableReason: (json['unavailable_reason'] ?? 'غير متوفر حالياً').toString(),
      availabilityStart:(json['availability_start']??'').toString(),
      availabilityEnd:(json['availability_end']??'').toString(),
      stockAvailable:productAvailable,
    );
  }

  // 🔥 1. هل المنتج عليه تخفيض من المطعم أصلاً؟ (لمنع الخصم المزدوج)
  bool get hasIndividualSale => salePrice != null && salePrice! > 0 && salePrice! < price;

  // 🔥 2. السعر الأساسي للمنتج (مع أرباح المنصة)
  double get basePrice => (hasIndividualSale ? salePrice! : price) + platformMarkup;

  // 🔥 3. السعر النهائي للوزن والكمية
  double get finalPrice {
    final raw = max(0.0, basePrice * (isSoldByWeight ? selectedWeight : 1.0) + menuExtrasPrice);
    // Same rounding rule as Woo V17: once PER UNIT, only for weighted lines.
    // A plain meal with sauces keeps its pre-existing unweighted price.
    if (!isSoldByWeight || (selectedWeight - 1.0).abs() <= 0.00001) return raw;
    return raw <= 0 ? 0 : max(250.0,(raw / 250.0).roundToDouble() * 250.0);
  }

  String get formattedFinalPrice => '${NumberFormat('#,###', 'ar_IQ').format(finalPrice)} د.ع';
  double get displayPrice => finalPrice;
  String get formattedPrice => formattedFinalPrice;

  String get weightLabel {
    if (!isSoldByWeight) return 'قطعة';
    if (selectedWeight == 0.25) return "ربع كيلو (250غم)";
    if (selectedWeight == 0.5) return "نصف كيلو (500غم)";
    if (selectedWeight == 0.75) return "كيلو إلا ربع";
    if (selectedWeight == 1.0) return "1 كيلو";
    if (selectedWeight == 1.5) return "كيلو ونصف (1.5 كغم)";
    if (selectedWeight % 1 == 0) return "${selectedWeight.toInt()} كيلو";
    return "$selectedWeight كيلو";
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'quantity': quantity, 'categoryId': categoryId, 'selectedWeight': isSoldByWeight ? selectedWeight : 1.0, 'unit_type': unitType};
}

// V14: Decode and prepare large market menus away from Flutter's UI isolate.
// Keep the exact FoodItem model and server prices/options; no pagination or truncation.
Map<String, dynamic> _beyteiPrepareMenuPayload(Map<String, dynamic> request) {
  final restaurantId = request['restaurant_id'] as int;
  final raw = request['json'] as String;
  final dynamic parsed = jsonDecode(raw);
  final modern = parsed is Map && parsed['products'] is List;
  final List<dynamic> rows = modern ? (parsed['products'] as List) : (parsed as List);
  final items = <FoodItem>[];
  for (final row in rows) {
    if (row is! Map) continue;
    items.add(FoodItem.fromJson(
      Map<String, dynamic>.from(row), restaurantId: restaurantId,
    ));
  }
  return <String, dynamic>{
    'modern': modern,
    'items': items,
    'sections': modern && parsed['sections'] is List
        ? List<dynamic>.from(parsed['sections']) : <dynamic>[],
    'restaurant': modern && parsed['restaurant'] is Map
        ? Map<String, dynamic>.from(parsed['restaurant']) : <String, dynamic>{},
  };
}

// BEYTEI_CHECKOUT_V1: backend IDs can arrive as numbers or numeric strings.
List<int> _beyteiRestaurantIds(dynamic raw) => raw is List
    ? raw.map((v) => int.tryParse(v.toString())).whereType<int>()
        .where((v) => v > 0).toList(growable: false)
    : const <int>[];

class Order {
  final int id;
  final String status;
  final DateTime dateCreated;
  final String total;
  final String customerName;
  final String address;
  final String phone;
  final List<LineItem> lineItems;
  final String? destinationLat;
  final String? destinationLng;
  final String shippingTotal;
  // 🔥 الحقول الجديدة للسائق
  final String? driverName;
  final String? driverPhone;

  // 🔥 الحقول الجديدة للخصم والإجمالي الأصلي
  final double discountAmount;
  final double originalTotal;

  Order({
    required this.id,
    required this.status,
    required this.dateCreated,
    required this.total,
    required this.customerName,
    required this.address,
    required this.phone,
    required this.lineItems,
    this.destinationLat,
    this.destinationLng,
    required this.shippingTotal,
    this.driverName,
    this.driverPhone,
    this.discountAmount = 0.0,
    this.originalTotal = 0.0,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'status': status,
    'date_created': dateCreated.toIso8601String(),
    'total': total,
    'customerName': customerName,
    'address': address,
    'phone': phone,
    'line_items': lineItems.map((item) => item.toJson()).toList(),
    'shipping_total': shippingTotal,
    'destination_lat': destinationLat,
    'destination_lng': destinationLng,
    'driver_name': driverName,
    'driver_phone': driverPhone,
    'discountAmount': discountAmount, // 🔥 حفظ الخصم محلياً
    'originalTotal': originalTotal,   // 🔥 حفظ الإجمالي الأصلي محلياً
  };

  factory Order.fromJson(Map<String, dynamic> json) {
    final billing = json['billing'] is Map ? json['billing'] as Map : null;
    final shipping = json['shipping'] is Map ? json['shipping'] as Map : null;
    final orderId = int.tryParse(json['id']?.toString() ?? '');
    if (orderId == null || orderId <= 0) {
      throw const FormatException('Order ID missing or invalid');
    }
    final items = <LineItem>[];
    final rawItems = json['line_items'];
    if (rawItems is List) {
      for (final item in rawItems.whereType<Map>()) {
        try { items.add(LineItem.fromJson(Map<String, dynamic>.from(item))); }
        catch (_) { /* A single malformed line must not hide a confirmed order. */ }
      }
    }

    double discountAmount = double.tryParse(json['discountAmount']?.toString() ?? '') ?? 0.0;
    double finalTotalFromMeta = 0.0;

    // 🔥 استخراج بيانات الخصم والإجمالي النهائي من الميتا (المرسلة عند إنشاء الطلب)
    if (json['meta_data'] != null && json['meta_data'] is List) {
      for (var meta in json['meta_data']) {
        if (meta is Map && meta['key'] == 'calculated_discount_amount') {
          discountAmount = double.tryParse(meta['value'].toString()) ?? 0.0;
        }
        if (meta is Map && meta['key'] == 'calculated_final_total') {
          finalTotalFromMeta = double.tryParse(meta['value'].toString()) ?? 0.0;
        }
      }
    }

    String totalStr = json['total']?.toString() ?? '0';
    double totalDouble = double.tryParse(totalStr) ?? 0.0;

    // استخدام الإجمالي النهائي من الميتا إذا كان موجوداً، وإلا نستخدم الإجمالي العادي
    double actualTotal = finalTotalFromMeta > 0 ? finalTotalFromMeta : totalDouble;
    double originalTotalCalc = double.tryParse(json['originalTotal']?.toString() ?? '')
        ?? (actualTotal + discountAmount);

    return Order(
      id: orderId,
      status: json['status']?.toString() ?? 'unknown',
      dateCreated: DateTime.tryParse(json['date_created']?.toString() ?? '')
          ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      total: actualTotal.toString(),
      discountAmount: discountAmount,
      originalTotal: originalTotalCalc,
      customerName: json['customerName']?.toString() ?? '${billing?['first_name'] ?? ''} ${billing?['last_name'] ?? ''}'.trim(),
      address: (json['address'] ?? shipping?['address_1'] ?? billing?['address_1'] ?? '').toString(),
      phone: (json['phone'] ?? billing?['phone'] ?? '').toString(),
      lineItems: items,
      destinationLat: json['destination_lat']?.toString(),
      destinationLng: json['destination_lng']?.toString(),
      shippingTotal: json['shipping_total']?.toString() ?? '0',
      driverName: json['driver_name']?.toString(),
      driverPhone: json['driver_phone']?.toString(),
    );
  }

  Map<String, dynamic> get statusDisplay {
    switch (status) {
      case 'processing': return {'text': 'جاري تحضير الطلب', 'icon': Icons.soup_kitchen_outlined, 'color': Colors.blue};
      case 'out-for-delivery': return {'text': 'المندوب قادم إليك 🛵', 'icon': Icons.delivery_dining, 'color': Colors.orange.shade700};
      case 'completed': return {'text': 'تم توصيل الطلب', 'icon': Icons.check_circle, 'color': Colors.green};
      case 'cancelled': return {'text': 'تم إلغاء الطلب', 'icon': Icons.cancel, 'color': Colors.red};
      case 'pending': default: return {'text': 'تم استلام الطلب', 'icon': Icons.receipt_long, 'color': Colors.grey.shade700};
    }
  }
}
class PremiumCampaignProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();

  Map<String, dynamic>? _config;
  Timer? _campaignExpiryTimer;
  int _campaignRequestSequence = 0;
  int? _campaignAreaId;
  Map<String, dynamic>? _cartValidationResult;
  bool _isLoading = false;
  bool _hasShownPopup = false;

  // 🔥 متغيرات جديدة لخصم التوصيل بالمضلعات
  List<List<double>> _targetPolygon = [];
  double _discountedDeliveryFee = 0.0;
  String _outsidePolygonMessage = '';

  Map<String, dynamic>? get config {
    final end = DateTime.tryParse('${_config?['ends_at'] ?? ''}');
    return end != null && !DateTime.now().isBefore(end) ? null : _config;
  }

  void _clearCampaign() {
    _campaignExpiryTimer?.cancel();
    _config = null;
    _cartValidationResult = null;
    _targetPolygon = [];
    _discountedDeliveryFee = 0;
    _outsidePolygonMessage = '';
  }

  void _scheduleCampaignExpiry() {
    _campaignExpiryTimer?.cancel();
    final end = DateTime.tryParse('${_config?['ends_at'] ?? ''}');
    if (end == null) return;
    final delay = end.difference(DateTime.now());
    if (delay <= Duration.zero) {
      _clearCampaign();
      return;
    }
    _campaignExpiryTimer = Timer(delay, () {
      _clearCampaign();
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _campaignRequestSequence++;
    _campaignExpiryTimer?.cancel();
    super.dispose();
  }
  Map<String, dynamic>? get cartValidationResult => _cartValidationResult;
  bool get isLoading => _isLoading;

  // 🔥 Getters جديدة لخصم التوصيل
  List<List<double>> get targetPolygon => _targetPolygon;
  double get discountedDeliveryFee => _discountedDeliveryFee;
  String get outsidePolygonMessage => _outsidePolygonMessage;

  bool get hasDeliveryDiscount => config != null &&
      _config!['discount_type'] == 'delivery_fee' &&
      _discountedDeliveryFee > 0 &&
      _targetPolygon.isNotEmpty;

  Future<void> fetchCampaignConfig(int currentAreaId) async {
    final request = ++_campaignRequestSequence;
    if (_campaignAreaId != currentAreaId) {
      _clearCampaign();
      _hasShownPopup = false;
      _campaignAreaId = currentAreaId;
    }
    try {
      // ✅ التعديل الجوهري: إضافة area_id إلى رابط الـ API ليعرف السيرفر أي حملة يجلب
      final response = await http.get(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/premium-campaign-config?area_id=$currentAreaId'),
      ).timeout(const Duration(seconds: 10));

      if (request != _campaignRequestSequence) return;
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        bool isActive = data['show_campaign'] == true;

        // التحقق مما إذا كانت الحملة مفعلة لهذه المنطقة تحديداً
        if (isActive) {
          _config = data;

          // 🔥 استخراج بيانات خصم التوصيل من الاستجابة
          _discountedDeliveryFee = double.tryParse(
              data['discounted_delivery_fee']?.toString() ?? '0'
          ) ?? 0.0;

          _outsidePolygonMessage = data['outside_polygon_message']?.toString() ??
              'لا يهمك! حفظنا لك خصم التوصيل وسيكون على طلبك الجاي 🎁';

          // 🔥 استخراج إحداثيات المضلع
          _targetPolygon = [];
          if (data['target_polygon'] != null && data['target_polygon'] is List) {
            for (var point in data['target_polygon']) {
              if (point is List && point.length >= 2) {
                double lat = double.tryParse(point[0].toString()) ?? 0.0;
                double lng = double.tryParse(point[1].toString()) ?? 0.0;
                if (lat != 0.0 && lng != 0.0) {
                  _targetPolygon.add([lat, lng]);
                }
              }
            }
          }

          print("🚚 [PremiumCampaign] خصم التوصيل: ${_discountedDeliveryFee} د.ع");
          print("🗺️ [PremiumCampaign] نقاط المضلع: ${_targetPolygon.length}");
          _scheduleCampaignExpiry();
        } else {
          _clearCampaign();
        }
        notifyListeners();
      } else {
        _clearCampaign();
        notifyListeners();
      }
    } catch (e) {
      if (request != _campaignRequestSequence) return;
      _clearCampaign();
      notifyListeners();
      print("⚠️ فشل جلب إعدادات الحملة: $e");
    }
  }

  // 🔥 دالة فحص هل الزبون داخل المضلع (Ray Casting Algorithm)
  bool isPointInsidePolygon(double lat, double lng) {
    if (_targetPolygon.isEmpty) return false;

    bool inside = false;
    int j = _targetPolygon.length - 1;

    for (int i = 0; i < _targetPolygon.length; i++) {
      double yi = _targetPolygon[i][0];
      double xi = _targetPolygon[i][1];
      double yj = _targetPolygon[j][0];
      double xj = _targetPolygon[j][1];

      bool intersect = ((yi > lat) != (yj > lat)) &&
          (lng < (xj - xi) * (lat - yi) / (yj - yi) + xi);

      if (intersect) inside = !inside;
      j = i;
    }

    return inside;
  }

  // 🔥 دالة حساب خصم التوصيل (تُستدعى من CheckoutScreen و MenuScreen)
  Map<String, dynamic> checkDeliveryDiscount({
    required double userLat,
    required double userLng,
    required double originalDeliveryFee,
  }) {
    // إذا لا يوجد عرض توصيل نشط
    if (!hasDeliveryDiscount) {
      return {
        'has_discount': false,
        'display_fee': originalDeliveryFee,
        'original_fee': originalDeliveryFee,
        'discount_amount': 0.0,
        'message': '',
        'is_outside_polygon': false,
      };
    }

    // فحص هل الزبون داخل المضلع
    bool isInside = isPointInsidePolygon(userLat, userLng);

    if (isInside && _discountedDeliveryFee < originalDeliveryFee) {
      // ✅ داخل المضلع → خصم حقيقي
      double discountAmount = originalDeliveryFee - _discountedDeliveryFee;
      print("🚚 [DeliveryDiscount] داخل المضلع! الخصم: $discountAmount د.ع");

      return {
        'has_discount': true,
        'display_fee': _discountedDeliveryFee,      // ما يراه الزبون (500)
        'original_fee': originalDeliveryFee,        // ما يأخذه السائق (2000)
        'discount_amount': discountAmount,          // الفرق (1500)
        'message': '🚚 توصيل مخفض: ${_discountedDeliveryFee.toInt()} د.ع فقط!',
        'is_outside_polygon': false,
      };
    } else if (!isInside) {
      // ❌ خارج المضلع → رسالة وهمية
      print("🚚 [DeliveryDiscount] خارج المضلع - رسالة وهمية");

      return {
        'has_discount': false,
        'display_fee': originalDeliveryFee,
        'original_fee': originalDeliveryFee,
        'discount_amount': 0.0,
        'message': _outsidePolygonMessage,
        'is_outside_polygon': true,
      };
    }

    // حالة افتراضية
    return {
      'has_discount': false,
      'display_fee': originalDeliveryFee,
      'original_fee': originalDeliveryFee,
      'discount_amount': 0.0,
      'message': '',
      'is_outside_polygon': false,
    };
  }

  Future<void> validateCart(double cartTotal, int restaurantId, int areaId) async {
    // تم تحويل الاعتماد بالكامل للحساب المحلي لتسريع التطبيق وتوحيد الأرقام
    notifyListeners();
  }

  void markPopupAsShown() {
    _hasShownPopup = true;
  }

  bool get shouldShowPopup => config != null && !_hasShownPopup;

  // =======================================================================
  // 🔥 دوال الحساب المحلي (التقريب لأقرب 250 ومنع التخفيض المزدوج والحدود) 🔥
  // =======================================================================

  // 🔥 الدالة الجديدة: حساب الخصم الفعلي للمنتج بالتسلسل لمعرفة متى يتوقف الخصم
  double _getItemActualDiscount(FoodItem item, List<FoodItem> cartItems, int restaurantId) {
    if (config == null) return 0.0;
    List<int> included = _beyteiRestaurantIds(_config!['included_restaurants']);
    if (!included.contains(restaurantId)) return 0.0;
    if (item.hasIndividualSale) return 0.0; // لا خصم على المنتجات المخفضة أصلاً

    double minOrder = double.tryParse(_config!['min_order_value'].toString()) ?? 0;
    double eligibleSubtotal = 0.0;
    for (var i in cartItems) {
      if (!i.hasIndividualSale) {
        eligibleSubtotal += (i.finalPrice * i.quantity);
      }
    }
    if (eligibleSubtotal < minOrder) return 0.0;

    double discountVal = double.tryParse(_config!['discount_value'].toString()) ?? 0;
    String type = _config!['discount_type'] ?? 'percent';
    double maxCap = double.tryParse(_config!['max_discount_cap'].toString()) ?? 0;

    // 🔥 التوزيع التسلسلي: لتغطية الخصم حتى يمتلئ الحد الأقصى (Cap)
    double remainingCap = maxCap > 0 ? maxCap : double.infinity;
    double targetDiscount = 0.0;
    double fixedPool = discountVal;

    for (var currentItem in cartItems) {
      if (currentItem.hasIndividualSale) continue;

      double itemSubtotal = currentItem.finalPrice * currentItem.quantity;
      double calculatedDiscount = 0.0;

      if (type == 'percent') {
        calculatedDiscount = itemSubtotal * (discountVal / 100);
      } else if (type == 'fixed') {
        calculatedDiscount = fixedPool;
      }

      // تطبيق الحد الأقصى المتبقي
      if (remainingCap != double.infinity) {
        if (calculatedDiscount > remainingCap) calculatedDiscount = remainingCap;
      }

      // الخصم لا يمكن أن يتجاوز سعر المنتج نفسه
      if (calculatedDiscount > itemSubtotal) calculatedDiscount = itemSubtotal;

      // إذا وصلنا للمنتج المطلوب، نأخذ خصمه ونتوقف
      if (currentItem.id == item.id &&
          currentItem.selectedWeight == item.selectedWeight &&
          currentItem.customNote == item.customNote &&
          currentItem.selectedOptionsKey == item.selectedOptionsKey) {
        targetDiscount = calculatedDiscount;
        break;
      }

      // خصم القيمة من الرصيد المتبقي للـ Cap للوجبات التالية
      if (remainingCap != double.infinity) remainingCap -= calculatedDiscount;
      if (type == 'fixed') fixedPool -= calculatedDiscount;

      if (remainingCap <= 0 && type != 'fixed') break; // نفد الخصم المتاح!
      if (fixedPool <= 0 && type == 'fixed') break;
    }

    return (targetDiscount / 250.0).round() * 250.0;
  }

  // 🔥 1. حساب السعر للوجبة الواحدة (يدعم التوقف عند نفاد الخصم)
  Map<String, dynamic> calculateItemPrice(FoodItem item, int restaurantId, {List<FoodItem>? cartItems}) {
    if (item.hasIndividualSale) return {'has_discount': false, 'price': item.finalPrice};
    if (config == null) return {'has_discount': false, 'price': item.finalPrice};

    List<int> included = _beyteiRestaurantIds(_config!['included_restaurants']);
    if (!included.contains(restaurantId)) return {'has_discount': false, 'price': item.finalPrice};

    String type = _config!['discount_type'] ?? 'percent';
    double basePrice = item.finalPrice;
    double discountVal = double.tryParse(_config!['discount_value'].toString()) ?? 0;

    if (cartItems != null) {
      bool inCart = cartItems.any((i) => i.id == item.id && i.selectedWeight == item.selectedWeight &&
          i.customNote == item.customNote && i.selectedOptionsKey == item.selectedOptionsKey);

      if (inCart) {
        // إذا كان المنتج في السلة بالفعل
        double actualDiscount = _getItemActualDiscount(item, cartItems, restaurantId);
        if (actualDiscount > 0) {
          double unitDiscount = actualDiscount / item.quantity;
          double newPrice = basePrice - unitDiscount;
          if (newPrice < 0) newPrice = 0;
          return {
            'has_discount': true,
            'old_price': basePrice,
            'new_price': newPrice,
            'badge_text': type == 'percent' ? 'خصم %${discountVal.toInt()}' : 'مشمول بالعرض'
          };
        } else {
          return {'has_discount': false, 'price': basePrice};
        }
      } else {
        // إذا كان المنتج في المنيو (لم يُضف بعد)، نحاكي إضافته لنرى هل متبقي خصم؟
        List<FoodItem> simulatedCart = List.from(cartItems)..add(item.copyWith(quantity: 1));
        double actualDiscount = _getItemActualDiscount(item, simulatedCart, restaurantId);
        if (actualDiscount > 0) {
          double newPrice = basePrice - actualDiscount;
          if (newPrice < 0) newPrice = 0;
          return {
            'has_discount': true,
            'old_price': basePrice,
            'new_price': newPrice,
            'badge_text': type == 'percent' ? 'خصم %${discountVal.toInt()}' : 'مشمول بالعرض'
          };
        } else {
          return {'has_discount': false, 'price': basePrice}; // إرجاع السعر الأصلي إذا نفد الخصم!
        }
      }
    }

    // احتياطي (في حال لم يتم تمرير السلة، مثل شاشة البحث أو العروض السريعة)
    if (type == 'percent') {
      double rawNewPrice = basePrice - (basePrice * (discountVal / 100));
      double newPriceRounded = (rawNewPrice / 250.0).round() * 250.0;
      return {'has_discount': true, 'old_price': basePrice, 'new_price': newPriceRounded, 'badge_text': 'خصم %${discountVal.toInt()}'};
    } else if (type == 'fixed') {
      return {'has_discount': true, 'old_price': basePrice, 'new_price': basePrice, 'badge_text': 'مشمول بالخصم'};
    } else {
      return {'has_discount': true, 'old_price': basePrice, 'new_price': basePrice, 'badge_text': 'هدية مجانية 🎁'};
    }
  }

  // 2. حساب قيمة الخصم الكلي للسلة (مع مراعاة المنتجات المخفضة أصلاً والحدود)
  double calculateActualDiscount(List<FoodItem> cartItems, int restaurantId) {
    if (config == null) return 0.0;

    List<int> included = _beyteiRestaurantIds(_config!['included_restaurants']);
    if (!included.contains(restaurantId)) return 0.0;

    double minOrder = double.tryParse(_config!['min_order_value'].toString()) ?? 0;

    double eligibleSubtotal = 0.0;
    for (var item in cartItems) {
      if (!item.hasIndividualSale) {
        eligibleSubtotal += (item.finalPrice * item.quantity);
      }
    }

    // 🔥 التحقق من الحد الأدنى للطلب (إذا لم يصل للحد، لا خصم)
    if (eligibleSubtotal < minOrder) return 0.0;

    double discountVal = double.tryParse(_config!['discount_value'].toString()) ?? 0;
    String type = _config!['discount_type'] ?? 'percent';
    double calculatedDiscount = 0.0;

    if (type == 'percent') {
      calculatedDiscount = eligibleSubtotal * (discountVal / 100);
    } else if (type == 'fixed') {
      calculatedDiscount = discountVal;
      if (calculatedDiscount > eligibleSubtotal) calculatedDiscount = eligibleSubtotal;
    } else {
      return 0.0; // هدية
    }

    // 🔥 تطبيق الحد الأقصى للخصم (Cap Limit)
    double maxCap = double.tryParse(_config!['max_discount_cap'].toString()) ?? 0;
    if (maxCap > 0 && calculatedDiscount > maxCap) {
      calculatedDiscount = maxCap;
    }

    return (calculatedDiscount / 250.0).round() * 250.0;
  }

  // 3. بيانات الشريط التحفيزي (Upsell Banner)
  Map<String, dynamic> getSmartUpsellData(List<FoodItem> cartItems, int restaurantId) {
    if (config == null) return {'show': false};

    List<int> included = _beyteiRestaurantIds(_config!['included_restaurants']);
    if (!included.contains(restaurantId)) return {'show': false};

    double minOrder = double.tryParse(_config!['min_order_value'].toString()) ?? 0;
    double discountVal = double.tryParse(_config!['discount_value'].toString()) ?? 0;
    String type = _config!['discount_type'] ?? 'percent';
    double maxCap = double.tryParse(_config!['max_discount_cap'].toString()) ?? 0;

    String discountText = "";
    if (type == 'percent') {
      discountText = 'خصم %${discountVal.toInt()}';
    } else if (type == 'fixed') {
      discountText = 'خصم ${NumberFormat('#,###').format(discountVal)} د.ع';
    } else if (type == 'delivery_fee') { // ✅ تمت إضافته
      discountText = 'خصم على التوصيل 🚚';
    } else {
      discountText = 'هدية مجانية 🎁';
    }
    double eligibleSubtotal = 0.0;
    for (var item in cartItems) {
      if (!item.hasIndividualSale) eligibleSubtotal += (item.finalPrice * item.quantity);
    }

    // 🔥 التحقق من الحد الأدنى للطلب (رسالة التحفيز)
    if (eligibleSubtotal < minOrder) {
      double diff = minOrder - eligibleSubtotal;
      diff = (diff / 250.0).ceil() * 250.0;
      return {
        'show': true,
        'is_valid': false,
        'message': 'أضف وجبات بقيمة ${NumberFormat('#,###').format(diff)} د.ع للحصول على $discountText',
        'progress': (eligibleSubtotal / minOrder).clamp(0.0, 1.0)
      };
    } else {
      // 🔥 حساب الخصم الفعلي (مع الحد الأقصى) لعرض رسالة النجاح
      double actualDiscount = calculateActualDiscount(cartItems, restaurantId);

      String successMsg = '';
      if (actualDiscount > 0) {
        successMsg = 'مبروك! وفرت ${NumberFormat('#,###').format(actualDiscount)} د.ع 🎉';
        // إضافة رسالة للحد الأقصى إذا تم الوصول إليه
        if (maxCap > 0 && actualDiscount >= maxCap) {
          successMsg += ' (وصلت للحد الأقصى للخصم)';
        }
      } else {
        successMsg = 'مبروك! تم تفعيل الهدية المجانية 🎉';
      }

      return {
        'show': true, 'is_valid': true, 'message': successMsg, 'progress': 1.0
      };
    }
  }
}
// =======================================================================
// --- شاشة المطاعم المشمولة بالعرض المميز ---
// =======================================================================
class PremiumRestaurantsScreen extends StatelessWidget {
  final List<int> restaurantIds;

  const PremiumRestaurantsScreen({super.key, required this.restaurantIds});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("🔥 المطاعم المشمولة بالعرض"),
        backgroundColor: Colors.red.shade600,
        foregroundColor: Colors.white,
      ),
      body: Consumer<CustomerProvider>(
        builder: (context, customerProvider, child) {
          // فلترة المطاعم المشمولة فقط بناءً على الـ IDs القادمة من السيرفر
          final filteredRestaurants = customerProvider.allRestaurants.where((r) {
            return restaurantIds.isEmpty || restaurantIds.contains(r.id);
          }).toList();

          if (filteredRestaurants.isEmpty) {
            return const Center(child: Text("عذراً، لا توجد مطاعم متاحة حالياً."));
          }

          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.75,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: filteredRestaurants.length,
            itemBuilder: (ctx, i) => RestaurantCard(restaurant: filteredRestaurants[i]),
          );
        },
      ),
    );
  }
}

class LineItem {
  final String name;
  final int quantity;
  final String total;
  LineItem({required this.name, required this.quantity, required this.total});
  Map<String, dynamic> toJson() => {'name': name, 'quantity': quantity, 'total': total};
  factory LineItem.fromJson(Map<String, dynamic> json) => LineItem(
    name: json['name']?.toString() ?? '',
    quantity: int.tryParse(json['quantity']?.toString() ?? '') ?? 0,
    total: json['total']?.toString() ?? '',
  );
}
class RestaurantRatingsDashboard {
  final double averageRating;
  final int totalReviews;
  final List<Review> recentReviews;
  RestaurantRatingsDashboard({required this.averageRating, required this.totalReviews, required this.recentReviews});

  // --- Keep ONLY ONE toJson() Method ---
  Map<String, dynamic> toJson() => {
    'average_rating': averageRating,
    'total_reviews': totalReviews,
    'recent_reviews': recentReviews.map((r) => r.toJson()).toList(), // Requires toJson in Review
  };
  // --- End toJson() Method ---


  factory RestaurantRatingsDashboard.fromJson(Map<String, dynamic> json) => RestaurantRatingsDashboard(
    averageRating: (json['average_rating'] as num).toDouble(),
    totalReviews: json['total_reviews'],
    recentReviews: (json['recent_reviews'] as List).map((i) => Review.fromJson(i)).toList(),
  );
} // End of RestaurantRatingsDashboard class
class Review {
  final String productName;
  final String author;
  final int rating;
  final String content;
  final DateTime date;
  Review({required this.productName, required this.author, required this.rating, required this.content, required this.date});

  // --- Add this toJson() Method ONCE inside the class ---
  Map<String, dynamic> toJson() => {
    'product_name': productName,
    'author': author,
    'rating': rating,
    'content': content,
    'date': date.toIso8601String(), // Save date as text
  };
  // --- End toJson() Method ---


  factory Review.fromJson(Map<String, dynamic> json) => Review(
    productName: json['product_name'],
    author: json['author'],
    rating: json['rating'],
    content: json['content'],
    date: DateTime.parse(json['date']),
  );
} // End of Review class
// =======================================================================
// --- SERVICES ---
// =======================================================================
// --- DELIVERY CONFIG & PROVIDER (Client-Side Calculation) ---
// =======================================================================

class DeliveryConfig {
  final double baseDistanceKm;     // مسافة البداية (أول 5 كم)
  final double baseFee;            // سعر البداية (1000 د.ع)
  final double costPerKmAfterBase; // سعر الكيلو الإضافي (500 د.ع)
  final double maxDeliveryFee;     // الحد الأقصى للسعر (اختياري)

  DeliveryConfig({
    required this.baseDistanceKm,
    required this.baseFee,
    required this.costPerKmAfterBase,
    this.maxDeliveryFee = 15000.0,
  });

  factory DeliveryConfig.fromJson(Map<String, dynamic> json) {
    return DeliveryConfig(
      // قراءة القيم من السيرفر، أو استخدام القيم الافتراضية في حال الفشل
      baseDistanceKm: (json['base_distance_km'] as num? ?? 5.0).toDouble(),
      baseFee: (json['base_fee'] as num? ?? 1000.0).toDouble(),
      costPerKmAfterBase: (json['cost_per_km_after_base'] as num? ?? 500.0).toDouble(),
      maxDeliveryFee: (json['max_delivery_fee'] as num? ?? 15000.0).toDouble(),
    );
  }
}

// =======================================================================
// --- DELIVERY SYSTEM (OFFLINE-FIRST) ---
// =======================================================================
// موديل بسيط لإحداثيات المطعم
class RestaurantLocation {
  final double lat;
  final double lng;
  RestaurantLocation(this.lat, this.lng);
}

// =======================================================================
// --- Delivery Provider (Server-Side Calculation) ---
// =======================================================================
class DeliveryProvider with ChangeNotifier {
  // المتغيرات التي ستظهر في الواجهة
  double _deliveryFee = 0.0;
  String _message = "";
  bool _isLoading = false;
  bool _hasError = false;

  // Getters
  double get deliveryFee => _deliveryFee;
  String get message => _message;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

  // دالة التهيئة (لم نعد نحتاج لجلب ملف ضخم)
  Future<void> init() async {}

  /// 🔥 دالة حساب السعر (تتصل بالسيرفر فقط)
  Future<void> calculateDeliveryFee({
    required int restaurantId,
    required double userLat,
    required double userLng,
  }) async {
    _isLoading = true;
    _hasError = false;
    _message = "جاري حساب التكلفة...";
    notifyListeners();

    try {
      print("🚀 [Delivery] Asking Server for Price... RestID: $restaurantId");

      final response = await http.post(
        Uri.parse('https://re.beytei.com/wp-json/restaurant-app/v1/calculate-delivery-fee'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'restaurant_id': restaurantId,
          'lat': userLat,
          'lng': userLng
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // قراءة السعر
        _deliveryFee = (data['price'] as num).toDouble();

        // تحليل الرسالة حسب الطريقة
        String method = data['method'] ?? 'unknown';

        if (method == 'zone_fixed') {
          String zoneName = data['zone_name'] ?? 'منطقة محددة';
          _message = "✅ موقعك ضمن ($zoneName). أجرة ثابتة.";
        } else if (method == 'distance_calc') {
          var distance = data['distance'];
          if (_deliveryFee == 2000 && (distance is num && distance > 10)) {
            _message = "مسافة بعيدة ($distance كم) - تم تطبيق الحد الأقصى للسعر.";
          } else {
            _message = "📏 المسافة من المطعم: $distance كم.";
          }
        } else {
          _message = "تم تحديد التكلفة.";
        }

        print("✅ Success: $_deliveryFee IQD - $_message");

      } else {
        print("❌ Server Error: ${response.body}");
        _hasError = true;
        _deliveryFee = 0.0;
        _message = "تعذر حساب السعر (خطأ خادم).";
      }

    } catch (e) {
      print("❌ Connection Error: $e");
      _hasError = true;
      _deliveryFee = 0.0;
      _message = "تحقق من اتصال الإنترنت.";
    }

    _isLoading = false;
    notifyListeners();
  }

  void reset() {
    _deliveryFee = 0.0;
    _message = "";
    _hasError = false;
    notifyListeners();
  }
}





























class TeamOrdersScreen extends StatefulWidget {
  final String token;
  const TeamOrdersScreen({super.key, required this.token});

  @override
  State<TeamOrdersScreen> createState() => _TeamOrdersScreenState();
}

class _TeamOrdersScreenState extends State<TeamOrdersScreen> {
  late Future<List<UnifiedDeliveryOrder>> _ordersFuture;
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _ordersFuture = _fetchTeamOrders();
  }

  Future<List<UnifiedDeliveryOrder>> _fetchTeamOrders() async {
    try {
      // 🔥 الحل هنا: جلب توكن التاكسي المحفوظ محلياً بدلاً من استخدام توكن المطعم الممرر في widget.token
      final prefs = await SharedPreferences.getInstance();
      final taxiToken = prefs.getString('taxi_jwt_token');

      if (taxiToken == null || taxiToken.isEmpty) {
        throw Exception("لم يتم العثور على صلاحية دخول سيرفر التكسي (401)");
      }

      // 🔥 إرسال توكن التاكسي الصحيح للـ API
      final response = await _apiService.getTeamLeaderAssignedOrders(taxiToken);
      return response.map((json) => UnifiedDeliveryOrder.fromJson(json)).toList();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("فشل تحميل الطلبات: ${e.toString()}")),
        );
      }
      return [];
    }
  }

  void _refreshOrders() {
    setState(() {
      _ordersFuture = _fetchTeamOrders();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("طلبات فريقي", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.black,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshOrders,
          ),
        ],
      ),
      body: FutureBuilder<List<UnifiedDeliveryOrder>>(
        future: _ordersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(child: Text("حدث خطأ أثناء التحميل."));
          }
          final orders = snapshot.data!;
          if (orders.isEmpty) {
            return const Center(child: Text("لا توجد طلبات لفريقك حالياً 😴"));
          }
          return RefreshIndicator(
            onRefresh: () => _ordersFuture = _fetchTeamOrders(),
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: orders.length,
              itemBuilder: (context, index) {
                return TeamLeaderOrderCard(
                  order: orders[index],
                  token: widget.token,
                  onActionComplete: _refreshOrders,
                );
              },
            ),
          );
        },
      ),
    );
  }
}





class NotificationService {
  static final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'high_importance_channel',
    'تنبيهات الطلبات العاجلة',
    description: 'هذه القناة مخصصة لتنبيه السائقين والمطاعم.',
    importance: Importance.max,
    playSound: true,
    // ✨ 1. تحديد الصوت للقناة (للأندرويد 8 وما فوق)
    sound: RawResourceAndroidNotificationSound('woo_sound.mp3'),
    enableVibration: true,
  );

  static Future<void> initialize() async {
    // ... (نفس كود initialize السابق، لا تغيير فيه) ...
    // لكن تأكد من هذا السطر لإنشاء القناة بالصوت الجديد:
    await _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);
  }

  static Future<void> display(RemoteMessage message) async {
    try {
      final id = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      final NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          // ✨ 2. تحديد الصوت للإشعار الفردي (للأندرويد القديم)
          sound: const RawResourceAndroidNotificationSound('woo_sound'),
          enableVibration: true,
          fullScreenIntent: true,
          styleInformation: const BigTextStyleInformation(''),
        ),
        iOS: const DarwinNotificationDetails(
          presentSound: true,
          // ✨ 3. تحديد الصوت للآيفون
          sound: 'woo_sound.caf', // تأكد من الامتداد الصحيح
        ),
      );

      await _localNotifications.show(
        id,
        message.notification?.title ?? message.data['title'] ?? 'تنبيه جديد',
        message.notification?.body ?? message.data['body'] ?? '',
        platformChannelSpecifics,
        payload: message.data['order_id'],
      );
    } catch (e) {
      print("خطأ في عرض الإشعار: $e");
    }
  }
}
class CacheService {
  Future<void> saveData(String key, String data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, data);
  }

  Future<String?> getData(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  Future<void> clearAllCache() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    for (String key in keys) {
      if (key != 'jwt_token' && key != 'selectedAreaId' && key != 'selectedAreaName') {
        await prefs.remove(key);
      }
    }
  }
}

class OrderHistoryService {
  static const _key = 'order_history';

  // A confirmed order remains visible for this session even if disk I/O fails.
  static final Map<int, Order> _unsaved = <int, Order>{};
  Future<void> saveOrder(Order order) async {
    _unsaved[order.id] = order;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      final decoded = raw == null ? <dynamic>[] : jsonDecode(raw);
      if (decoded is! List) return; // preserve an unreadable existing history
      final rows = List<dynamic>.from(decoded);
      rows.removeWhere((e) => e is Map && e['id']?.toString() == order.id.toString());
      rows.insert(0, order.toJson());
      if (await prefs.setString(_key, jsonEncode(rows))) _unsaved.remove(order.id);
    } catch (_) {
      debugPrint('Confirmed order retained in memory; local history save failed.');
    }
  }

  Future<List<Order>> getOrders() async {
    final result = <int, Order>{..._unsaved};
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      final decoded = raw == null ? <dynamic>[] : jsonDecode(raw);
      if (decoded is List) {
        for (final row in decoded.whereType<Map>()) {
          try {
            final order = Order.fromJson(Map<String, dynamic>.from(row));
            result.putIfAbsent(order.id, () => order);
          } catch (_) { /* isolate corrupt legacy rows */ }
        }
      }
    } catch (_) { /* display any confirmed in-memory orders */ }
    return result.values.toList()
      ..sort((a, b) => b.dateCreated.compareTo(a.dateCreated));
  }

  // Refresh the local history price ONLY after Laravel returns a confirmed
  // order-scoped amount. No WooCommerce writes and no speculative amounts.
  Future<void> updateOrderTotalLocally(int orderId, int totalIqd) async {
    if (orderId <= 0 || totalIqd < 0) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return;
    try {
      final parsed = json.decode(raw);
      if (parsed is! List) return;
      var changed = false;
      for (final entry in parsed) {
        if (entry is Map && entry['id']?.toString() == orderId.toString()) {
          if (entry['total']?.toString() != totalIqd.toString()) {
            entry['total'] = totalIqd.toString();
            changed = true;
          }
          break;
        }
      }
      if (changed) await prefs.setString(_key, json.encode(parsed));
    } catch (_) {}
  }

  // 3. 🔥 الدالة الجديدة: تحديث حالة طلب موجود مسبقاً
  Future<void> updateOrderStatusLocally(int orderId, String newStatus) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? ordersString = prefs.getString(_key);

      if (ordersString != null) {
        List<dynamic> decodedData = json.decode(ordersString);
        bool isUpdated = false;

        // البحث عن الطلب وتحديث حالته فقط
        for (var i = 0; i < decodedData.length; i++) {
          if (decodedData[i]['id'] == orderId) {
            decodedData[i]['status'] = newStatus;
            isUpdated = true;
            break;
          }
        }

        // إذا تم التعديل، نحفظ القائمة الجديدة
        if (isUpdated) {
          await prefs.setString(_key, json.encode(decodedData));
          print("💾 تم تحديث حالة الطلب #$orderId محلياً بنجاح إلى: $newStatus");
        }
      }
    } catch (e) {
      print("⚠️ خطأ أثناء تحديث الطلب محلياً: $e");
    }
  }
}
// ==========================================
// 1. موديل العرض (Offer Model)
// ==========================================
class Offer {
  final int id;
  final int restaurantId;
  final String title;
  final String description;
  final String imageUrl;
  final double price;

  Offer({
    required this.id,
    required this.restaurantId,
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.price,
  });

  // لتحويل البيانات القادمة من السيرفر (منتج ووكومرس مميز)
  factory Offer.fromJson(Map<String, dynamic> json) {
    return Offer(
      id: json['id'],
      restaurantId: 0, // سيتم تحديده لاحقاً
      title: json['name'],
      description: json['short_description'] ?? '',
      imageUrl: (json['images'] != null && json['images'].isNotEmpty)
          ? json['images'][0]['src']
          : 'https://via.placeholder.com/300',
      price: double.tryParse(json['price'].toString()) ?? 0.0,
    );
  }
}

// ==========================================
// BEYTEI V47: a marketing badge is NOT a financial quote.
class BeyteiJointRestaurantOffer {
  final int campaignId;
  final int restaurantId;
  final int areaId;
  final String title;
  final String badge;
  final int platformPercent;
  final int merchantPercent;
  final bool freeDelivery;
  final bool checkoutReady;
  final DateTime? expiresAt;
  bool get isCurrent => expiresAt == null || DateTime.now().isBefore(expiresAt!);

  const BeyteiJointRestaurantOffer({required this.campaignId,
    required this.restaurantId,required this.areaId,required this.title,
    required this.badge,required this.platformPercent,
    required this.merchantPercent,required this.freeDelivery,
    required this.checkoutReady, this.expiresAt});

  factory BeyteiJointRestaurantOffer.fromJson(Map<String,dynamic> json) {
    int number(dynamic v) => int.tryParse('${v ?? ''}') ?? 0;
    return BeyteiJointRestaurantOffer(
      campaignId:number(json['id']),restaurantId:number(json['restaurant_id']),
      areaId:number(json['area_id']),title:(json['title']??'عرض بيتي').toString(),
      badge:(json['badge']??'عرض خاص').toString(),
      platformPercent:number(json['platform_percent']),
      merchantPercent:number(json['merchant_percent']),
      freeDelivery:json['free_delivery']==true,
      checkoutReady:json['checkout_ready']==true,
      expiresAt: DateTime.tryParse('${json['ends_at'] ?? ''}'),
    );
  }
}

class _BeyteiV47OfferView {
  final Restaurant store;
  final String badge;
  final bool isFreeDelivery;
  final bool isBoxReward;
  const _BeyteiV47OfferView(this.store, this.badge,
      this.isFreeDelivery, {this.isBoxReward = false});
}

// V49: old premium-card visual language; compact vertical cards in two rows.
class BeyteiV47RestaurantOfferCard extends StatelessWidget {
  final Restaurant store;
  final String badge;
  final bool isFreeDelivery;
  final bool isBoxReward;
  const BeyteiV47RestaurantOfferCard({super.key, required this.store,
    required this.badge, required this.isFreeDelivery,
    this.isBoxReward = false});

  @override
  Widget build(BuildContext context) {
    final canOrder = store.isOpen && store.isDeliverable;
    final Color badgeBg = isBoxReward ? Colors.amber.shade50 : Colors.red.shade50;
    final Color badgeBorder = isBoxReward ? Colors.amber.shade400 : Colors.red.shade400;
    final Color badgeColor = isBoxReward ? Colors.amber.shade800 : Colors.red.shade700;
    final IconData badgeIcon = isBoxReward ? Icons.inventory_2 :
    isFreeDelivery ? Icons.local_shipping_outlined : Icons.local_fire_department;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      elevation: 3,
      shadowColor: (isBoxReward ? Colors.amber : Colors.red).withOpacity(0.25),
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => MenuScreen(restaurant: store))),
        child: Stack(fit: StackFit.expand, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: CachedNetworkImage(
              imageUrl: store.imageUrl,
              fit: BoxFit.cover,
              placeholder: (_, __) => Container(color: Colors.grey.shade200),
              errorWidget: (_, __, ___) => Container(color: Colors.grey.shade100,
                  child: const Icon(Icons.storefront, color: Colors.grey, size: 32)),
            )),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 7),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(store.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 4),
                Container(
                  constraints: const BoxConstraints(maxWidth: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(color: badgeBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: badgeBorder)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(badgeIcon, color: badgeColor, size: 13),
                    const SizedBox(width: 3),
                    Flexible(child: Text(badge, maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: badgeColor, fontSize: 11,
                            fontWeight: FontWeight.bold))),
                  ]),
                ),
              ]),
            ),
          ]),
          if (!canOrder)
            Positioned.fill(child: Container(
              color: Colors.black.withOpacity(0.58),
              child: const Center(child: Text('مغلق حالياً',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
            )),
        ]),
      ),
    );
  }
}

// ==========================================
// 2. ويدجت بطاقة العرض العصرية (Modern Offer Card) - النسخة المحسنة
// =======================================================================
// --- بطاقة الوجبة المخفضة (ModernOfferCard) - متوافقة مع الشبكة ---
// =======================================================================
// =======================================================================
// --- بطاقة الوجبة المخفضة (ModernOfferCard) - متوافقة ومضغوطة ---
// =======================================================================
class ModernOfferCard extends StatelessWidget {
  final Offer offer;
  final List<Restaurant> allStores;

  const ModernOfferCard({
    super.key,
    required this.offer,
    required this.allStores,
  });

  @override
  Widget build(BuildContext context) {
    String cleanDescription = offer.description.replaceAll(RegExp(r'<[^>]*>|&nbsp;'), '').trim();
    if (cleanDescription.isEmpty) cleanDescription = "عرض مميز لفترة محدودة 🔥";

    return GestureDetector(
      onTap: () {
        try {
          final restaurant = allStores.firstWhere((r) => r.id == offer.restaurantId);
          Navigator.push(context, MaterialPageRoute(builder: (_) => MenuScreen(restaurant: restaurant)));
        } catch (e) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('المتجر غير متاح حالياً')));
        }
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
          image: DecorationImage(
            image: CachedNetworkImageProvider(offer.imageUrl),
            fit: BoxFit.cover,
          ),
        ),
        child: Stack(
          children: [
            // التدرج اللوني للنص لحمايته وإبرازه
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black.withOpacity(0.5), Colors.black.withOpacity(0.95)],
                  stops: const [0.2, 0.6, 1.0],
                ),
              ),
            ),

            // شارة "عرض نار" في الزاوية
            Positioned(
              top: 6,
              left: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.local_fire_department, color: Colors.white, size: 10),
                    SizedBox(width: 2),
                    Text("عرض نار", style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),

            // المحتوى السفلي (النصوص والأسعار)
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    offer.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    cleanDescription,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.grey[300], fontSize: 9),
                  ),
                  const SizedBox(height: 6),

                  // السعر المربع الذهبي وزر الطلب
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.amber),
                        ),
                        child: Text(
                          NumberFormat('#,###').format(offer.price),
                          style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 10),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text("اطلب", style: TextStyle(color: Colors.black, fontSize: 9, fontWeight: FontWeight.bold)),
                      )
                    ],
                  )
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

















class LoyaltyChallengeWidget extends StatefulWidget {
  const LoyaltyChallengeWidget({super.key});

  @override
  State<LoyaltyChallengeWidget> createState() => _LoyaltyChallengeWidgetState();
}

class _LoyaltyChallengeWidgetState extends State<LoyaltyChallengeWidget> {
  // للتحكم في ظهور الإشعار لمرة واحدة في الجلسة
  bool _isVisible = true;

  @override
  Widget build(BuildContext context) {
    final cartProvider = Provider.of<CartProvider>(context);
    final status = cartProvider.getLoyaltyChallengeStatus;

    if (!status['show'] || !_isVisible) {
      return const SizedBox.shrink();
    }

    // ✨ تحديد لون الخلفية والأيقونة بناءً على حالة التقدم
    Color backgroundColor = cartProvider.usageCount >= 3 ? Colors.amber.shade700 : Colors.teal.shade500;
    IconData icon = cartProvider.usageCount >= 3 ? Icons.celebration : Icons.local_fire_department;
    String title = cartProvider.usageCount >= 3 ? 'خصم الولاء متاح!' : 'تحدي جديد!';

    return Container(
      margin: const EdgeInsets.only(bottom: 15, left: 15, right: 15),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: backgroundColor.withOpacity(0.4), blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(icon, color: Colors.white, size: 24),
                  const SizedBox(width: 8),
                  Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
              GestureDetector(
                onTap: () {
                  setState(() => _isVisible = false); // إخفاء الإشعار بعد النقر
                },
                child: const Icon(Icons.close, color: Colors.white70, size: 20),
              ),
            ],
          ),
          const Divider(color: Colors.white54, height: 15),
          Text(status['message']!, style: const TextStyle(color: Colors.white, fontSize: 14)),
          if (cartProvider.promoterCode != null)
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Text(
                'رمزك: ${cartProvider.promoterCode}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14, decoration: TextDecoration.underline),
              ),
            ),
        ],
      ),
    );
  }
}

class CartProvider with ChangeNotifier {
  int? _boxRewardId;  // 🔥 معرف الجائزة من الصندوق
  int? get boxRewardId => _boxRewardId;
  final List<FoodItem> _items = [];
  List<FoodItem> get items => _items;
  int get cartCount => _items.fold(0, (sum, item) => sum + item.quantity);

  // السعر الكلي للوجبات (شامل الأرباح)
  double get totalPrice => _items.fold(0.0, (sum, item) => sum + (item.finalPrice * item.quantity));

  // 🔥 حساب إجمالي أرباح المنصة لكل السلة لإرسالها للسيرفر
  double get totalPlatformMarkup => _items.fold(0.0, (sum, item) => sum + (item.platformMarkup * (item.isSoldByWeight ? item.selectedWeight : 1.0) * item.quantity));

  String? _appliedCoupon;
  double _discountPercentage = 0.0;
  double _discountAmount = 0.0;
  String _discountType = '';

  String? _promoterCode;
  int _usageCount = 0;
  double _loyaltyDiscountPercentage = 0.0;

  // 🔥🔥🔥 الجديد: متغيرات مكافآت الصناديق
  double _boxRewardDiscount = 0.0;
  String? _boxRewardTitle;
  String? _boxRewardSource;
  String? _boxRewardRestaurantName;
  int? _boxRewardRestaurantId;

  String? get appliedCoupon => _appliedCoupon;
  String? get promoterCode => _promoterCode;
  int get usageCount => _usageCount;

  // 🔥🔥🔥 الجديد: Getters لمكافآت الصناديق
  double get boxRewardDiscount => _boxRewardDiscount;
  String? get boxRewardTitle => _boxRewardTitle;
  String? get boxRewardSource => _boxRewardSource;
  String? get boxRewardRestaurantName => _boxRewardRestaurantName;
  int? get boxRewardRestaurantId => _boxRewardRestaurantId;
  bool get hasBoxReward => _boxRewardDiscount > 0;

  bool _weightsAreEqual(double w1, double w2) => (w1 - w2).abs() < 0.001;
  bool _sameLine(FoodItem a, FoodItem b) => a.id == b.id &&
      _weightsAreEqual(a.selectedWeight,b.selectedWeight) &&
      a.customNote.trim() == b.customNote.trim() &&
      a.selectedOptionsKey == b.selectedOptionsKey;

  double get totalDiscountAmount {
    double couponDiscount = 0.0;
    if (_discountType == 'fixed_cart') {
      couponDiscount = _discountAmount;
    } else if (_discountType == 'percent') {
      couponDiscount = totalPrice * (_discountPercentage / 100);
    }
    double loyaltyDiscount = totalPrice * (_loyaltyDiscountPercentage / 100);

    // 🔥 الجديد: إضافة خصم الصندوق
    return max(couponDiscount, loyaltyDiscount) + _boxRewardDiscount;
  }

  double get discountedTotal => (totalPrice - totalDiscountAmount).clamp(0, double.infinity);

  // 🔥 الدوال المفقودة التي سببت الأخطاء
  Future<int> _loadUsageCount(String code) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('promoter_usage_$code') ?? 0;
  }

  Future<void> _recordSuccessfulOrder() async {
    final prefs = await SharedPreferences.getInstance();
    if (_promoterCode != null) {
      int currentCount = await _loadUsageCount(_promoterCode!);
      if (currentCount < 3) {
        await prefs.setInt('promoter_usage_$_promoterCode', currentCount + 1);
      } else {
        await prefs.setInt('promoter_usage_$_promoterCode', 0);
      }
    }
  }

  Map<String, dynamic> get getLoyaltyChallengeStatus {
    if (_promoterCode == null) {
      return {'show': false, 'message': 'لا يوجد رمز مروج مفعل.'};
    }
    if (_usageCount == 3) {
      return {'show': true, 'message': '🎉 تهانينا! خصم الـ 50% متاح الآن على سلتك!'};
    }
    final remaining = 3 - _usageCount;
    return {
      'show': true,
      'message': 'أنت في مرحلة الطلب رقم (${_usageCount + 1}). تبقى لك $remaining طلب للحصول على خصم ٥٠٪!',
    };
  }

  void removeCoupon() {
    _appliedCoupon = null;
    _discountPercentage = 0.0;
    _discountAmount = 0.0;
    _discountType = '';
    _promoterCode = null;
    _loyaltyDiscountPercentage = 0.0;
    // 🔥 لا نمسح خصم الصندوق هنا لأنه منفصل
    notifyListeners();
  }

  // 🔥🔥🔥 الجديد: تطبيق مكافأة الصندوق
  void applyBoxReward({
    required double amount,
    required String title,
    String? source,
    int? restaurantId,
    String? restaurantName,
  }) {
    _boxRewardDiscount = amount;
    _boxRewardTitle = title;
    _boxRewardSource = source ?? 'صندوق بيتي 🎁';
    _boxRewardRestaurantId = restaurantId;
    _boxRewardRestaurantName = restaurantName;
    notifyListeners();
    print("✅ تم تطبيق خصم الصندوق: $amount د.ع - $title");
  }

  // 🔥🔥🔥 الجديد: إزالة مكافأة الصندوق
  void removeBoxReward() {
    _boxRewardDiscount = 0.0;
    _boxRewardTitle = null;
    _boxRewardSource = null;
    _boxRewardRestaurantId = null;
    _boxRewardRestaurantName = null;
    notifyListeners();
  }

  // 🔥🔥🔥 الجديد: التحقق من صلاحية الجائزة للمطعم الحالي
  bool isBoxRewardValidForCurrentRestaurant() {
    if (!hasBoxReward) return false;
    if (_items.isEmpty) return false;

    // إذا لم يكن هناك مطعم محدد → صالحة لكل المطاعم
    if (_boxRewardRestaurantId == null || _boxRewardRestaurantId == 0) {
      return true;
    }

    // التحقق من أن كل عناصر السلة من نفس المطعم المحدد
    final currentRestaurantId = _items.first.categoryId;
    return currentRestaurantId == _boxRewardRestaurantId;
  }

  // 🔥🔥🔥 التعديل الجذري هنا: جلب المنطقة ومعرف الجهاز وتمريرهما للسيرفر 🔥🔥🔥
  Future<Map<String, dynamic>> applyCoupon(String code) async {
    final prefs = await SharedPreferences.getInstance();
    int areaId = prefs.getInt('selectedAreaId') ?? 0;
    String? deviceId = prefs.getString('unique_device_id');

    // 🔥 الجديد: جلب معرف المطعم من السلة
    int? restaurantId = _items.isNotEmpty ? _items.first.categoryId : null;

    final result = await ApiService().validateCoupon(
        code,
        areaId,
        totalPrice,
        deviceId,
        restaurantId  // 🔥 تمرير المطعم
    );

    if (result['is_promoter'] == true) {
      _promoterCode = code.toUpperCase();
      _usageCount = await _loadUsageCount(_promoterCode!);
      if (_usageCount == 3) {
        _loyaltyDiscountPercentage = 50.0;
        _discountType = 'loyalty_discount';
        result['message'] = '🎉 تهانينا! خصم 50% على هذا الطلب مفعل.';
      } else {
        _loyaltyDiscountPercentage = 0.0;
        _discountType = '';
        final remaining = 3 - _usageCount;
        result['message'] = "✅ تم تفعيل رمز المروج. تبقى $remaining طلب للحصول على خصم 50%!";
      }
      _appliedCoupon = null;
      _discountAmount = 0.0;
      _discountPercentage = 0.0;
      notifyListeners();
      return result;
    } else if (result['valid'] == true) {
      _appliedCoupon = code.toUpperCase();
      _discountType = result['discount_type'];
      _discountAmount = double.tryParse(result['amount'].toString()) ?? 0.0;
      if (_discountType == 'percent') _discountPercentage = _discountAmount;
      _promoterCode = null;
      _loyaltyDiscountPercentage = 0.0;

      // 🔥 الجديد: حفظ معرف الجائزة إذا كانت من الصندوق
      if (result['is_box_reward'] == true && result['reward_id'] != null) {
        _boxRewardId = result['reward_id'];
        _boxRewardTitle = result['reward_title'];
      }

      notifyListeners();
      return result;
    }

    // ❌ الكود مرفوض
    return result;
  }  // --- إدارة السلة ---
  void addToCart(FoodItem foodItem, BuildContext context, {int quantity = 1}) {
    if (!foodItem.isDeliverable || !foodItem.isProductAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('غير متوفر حالياً')));
      return;
    }
    if (_items.isNotEmpty) {
      int currentRestaurantId = _items.first.categoryId;
      if (currentRestaurantId != foodItem.categoryId) {
        _showClearCartDialog(context, foodItem, quantity);
        return;
      }
    }
    _performAddToCart(foodItem, quantity, context);
  }

  void _showClearCartDialog(BuildContext context, FoodItem foodItem, int quantity) async {
    bool? clear = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("تفريغ السلة؟"),
        content: const Text("لا يمكنك الطلب من متجرين مختلفين بوقت واحد."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("إلغاء")),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.red), child: const Text("تفريغ السلة")),
        ],
      ),
    );
    if (clear == true) {
      clearCart(preserveDeliveryQuote: true);
      _performAddToCart(foodItem, quantity, context);
    }
  }

  void _trackCart() {
    BeyteiGrowth.instance.record(_items.isEmpty ? 'cart_cleared' : 'cart_updated',
      restaurantId: _items.isEmpty ? null : _items.first.categoryId,
      cartCount: cartCount);
  }

  void _performAddToCart(FoodItem foodItem, int quantity, BuildContext context) {
    final existingIndex = _items.indexWhere((item) => _sameLine(item, foodItem));

    if (existingIndex != -1) {
      _items[existingIndex].quantity += quantity;
    } else {
      foodItem.quantity = quantity;
      _items.add(foodItem);
    }
    notifyListeners();
    _trackCart();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تمت الإضافة للسلة 🛒"), backgroundColor: Colors.green, duration: Duration(seconds: 1)));
  }

  void incrementQuantity(FoodItem foodItem) {
    final itemIndex = _items.indexWhere((item) => _sameLine(item, foodItem));
    if (itemIndex != -1) { _items[itemIndex].quantity++; notifyListeners(); _trackCart(); }
  }

  void decrementQuantity(FoodItem foodItem) {
    final itemIndex = _items.indexWhere((item) => _sameLine(item, foodItem));
    if (itemIndex != -1) {
      if (_items[itemIndex].quantity > 1) _items[itemIndex].quantity--;
      else _items.removeAt(itemIndex);
      if (_items.isEmpty) DeliveryLocationSession.releasePriceLock();
      notifyListeners();
      _trackCart();
    }
  }

  void clearCart({bool preserveDeliveryQuote = false}) {
    if (!preserveDeliveryQuote) DeliveryLocationSession.releasePriceLock();
    _items.clear();
    removeCoupon();
    removeBoxReward(); // 🔥 الجديد: مسح خصم الصندوق عند تفريغ السلة
    notifyListeners();
    _trackCart();
  }
}


class FoodItemBottomSheet extends StatefulWidget {
  final FoodItem foodItem;
  final bool isMarket;
  final int initialQuantity;
  const FoodItemBottomSheet({super.key, required this.foodItem,
    this.isMarket = false, this.initialQuantity = 1});

  @override
  State<FoodItemBottomSheet> createState() => _FoodItemBottomSheetState();
}

class _FoodItemBottomSheetState extends State<FoodItemBottomSheet> {
  int quantity = 1;
  @override void initState() {
    super.initState();
    quantity=widget.initialQuantity.clamp(1, 99);
    BeyteiGrowth.instance.record('product_view', restaurantId: widget.foodItem.categoryId, productId: widget.foodItem.id);
  }
  double _currentWeight = 1.0;
  final TextEditingController _noteController = TextEditingController();
  final List<double> _quickWeights = [1.5, 1.0, 0.5, 0.25];

  // 🔥 إضافة متغير الحماية من النقر المزدوج
  bool _isAdding = false;
  final Map<String, Set<String>> _chosenMenuOptions = {};

  // Structured manager weight groups already specify the selected price delta.
  // NEVER multiply this price again using the old market weight selector.
  bool get _hasManagedWeightGroup => widget.foodItem.menuOptionGroups.any((g) {
    final n = (g['name'] ?? '').toString().toLowerCase();
    return g['kind']?.toString() == 'weight' || n.contains('وزن') ||
        n.contains('كيلو') || n.contains('weight');
  });
  bool get _showLegacyWeight => widget.foodItem.isSoldByWeight && !_hasManagedWeightGroup;
  double get _effectiveWeight {
    if (!widget.foodItem.isSoldByWeight) return 1.0;
    if (_showLegacyWeight) return _currentWeight;
    for(final group in widget.foodItem.menuOptionGroups){
      final kind=(group['kind']??'').toString();
      final name=(group['name']??'').toString();
      if(kind!='weight' && !name.contains('وزن') && !name.contains('كيلو')
          && !name.toLowerCase().contains('weight'))continue;
      final selected=_chosenMenuOptions[group['id'].toString()] ?? <String>{};
      for(final option in (group['options'] as List? ?? [])){
        if(option is! Map || !selected.contains(option['id'].toString()))continue;
        final kg=double.tryParse((option['weight_kg']??'').toString());
        if(kg!=null && kg>0 && kg<=100)return kg;
      }
    }
    return 1.0;
  }

  List<Map<String, dynamic>> get _selectedForServer {
    final result = <Map<String,dynamic>>[];
    for (final g in widget.foodItem.menuOptionGroups) {
      final gid = g['id']?.toString() ?? '';
      final ids = (_chosenMenuOptions[gid] ?? {}).toList()..sort();
      if (ids.isNotEmpty) result.add({'group_id': gid,'option_ids':ids});
    }
    return result;
  }
  double get _extraPrice {
    return widget.foodItem.copyWith(selectedMenuOptions:_selectedForServer).menuExtrasPrice;
  }
  bool get _optionsValid {
    for (final g in widget.foodItem.menuOptionGroups) {
      final gid = g['id']?.toString() ?? '';
      final count = (_chosenMenuOptions[gid] ?? {}).length;
      final min = int.tryParse(g['min_select']?.toString() ?? '') ?? (g['required'] == true ? 1 : 0);
      final max = int.tryParse(g['max_select']?.toString() ?? '') ?? 1;
      if (count < min || count > max) return false;
    }
    return true;
  }
  void _toggleMenuChoice(Map<String,dynamic> group, Map option) {
    final gid = group['id'].toString();
    final oid = option['id'].toString();
    final single = group['type'] == 'single';
    final max = int.tryParse(group['max_select']?.toString() ?? '') ?? 1;
    setState(() {
      final active = _chosenMenuOptions.putIfAbsent(gid, () => <String>{});
      if (active.contains(oid)) {active.remove(oid);return;}
      if (single) active.clear();
      if (active.length < max) active.add(oid);
    });
  }
  Widget _buildRestaurantOptions() {
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      for(final group in widget.foodItem.menuOptionGroups) ...[
        Padding(padding:const EdgeInsets.only(top:12,bottom:6),
            child:Row(children:[
              Expanded(child:Text(group['name']?.toString() ?? 'الإضافات',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16))),
              Text(group['required'] == true?'إجباري':'اختياري',style:const TextStyle(color:Colors.grey)),
            ])),
        for(final raw in (group['options'] as List? ?? []))
          if(raw is Map) Builder(builder:(ctx){
            final gid = group['id']?.toString() ?? '';
            final oid = raw['id']?.toString() ?? '';
            final selected = _chosenMenuOptions[gid]?.contains(oid) ?? false;
            final extra = double.tryParse(raw['price_delta'].toString()) ?? 0;
            return ListTile(
              dense:true,contentPadding:EdgeInsets.zero,
              leading:Icon(selected?Icons.check_circle:Icons.radio_button_unchecked,
                  color:selected?Theme.of(ctx).primaryColor:Colors.grey),
              title:Text(raw['name']?.toString() ?? ''),
              trailing:Text(extra > 0?'+${NumberFormat('#,###','ar_IQ').format(extra)} د.ع':'مجاني'),
              onTap:_isAdding?null:()=>_toggleMenuChoice(group,raw),
            );
          }),
      ],
    ]);
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  bool _weightsAreEqual(double w1, double w2) => (w1 - w2).abs() < 0.001;

  void _showCustomWeightDialog() {
    final TextEditingController controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("أدخل الوزن (بالكيلو)", style: TextStyle(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(hintText: "مثال: 5.5", suffixText: "كغم", border: OutlineInputBorder(), prefixIcon: Icon(Icons.scale)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            onPressed: () {
              final val = double.tryParse(controller.text);
              if (val != null && val > 0) {
                setState(() => _currentWeight = val);
                Navigator.pop(ctx);
                HapticFeedback.lightImpact();
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).primaryColor),
            child: const Text("تأكيد", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 🔥 جلب بيانات السعر الذكي من البروفايدر ومحتويات السلة لتطبيق الخصم التسلسلي
    final premium = Provider.of<PremiumCampaignProvider>(context, listen: false);
    final cart = Provider.of<CartProvider>(context, listen: false); // 👈 التعديل الأهم هنا

    // 👈 تمرير محتويات السلة لكي يعرف إذا كان الخصم متاحاً أم نفد
    // Preview uses the selected weight/sauce and calculates entirely on-device.
    final previewItem = widget.foodItem.copyWith(
      selectedWeight: _effectiveWeight,
      selectedMenuOptions: _selectedForServer,
    );
    final priceData = premium.calculateItemPrice(
        previewItem,
        previewItem.categoryId,
        cartItems: cart.items
    );

    final bool hasPremiumDiscount = priceData['has_discount'] ?? false;

    // جلب السعر الجديد والقديم للقطعة الواحدة (قبل ضربه في الوزن)
    final double itemNewPrice = (priceData['new_price'] ?? previewItem.finalPrice).toDouble();
    final double itemOldPrice = (priceData['old_price'] ?? previewItem.finalPrice).toDouble();

    // حساب الإجمالي للكمية المطلوبة
    double totalNewPrice = itemNewPrice * quantity;

    return Container(
      padding: EdgeInsets.only(left: 20, right: 20, top: 20, bottom: MediaQuery.of(context).viewInsets.bottom + 20),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10)))),
            const SizedBox(height: 20),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(borderRadius: BorderRadius.circular(15), child: CachedNetworkImage(imageUrl: widget.foodItem.imageUrl, width: 80, height: 80, fit: BoxFit.cover)),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.foodItem.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      if(widget.foodItem.availabilityStart.isNotEmpty && widget.foodItem.availabilityEnd.isNotEmpty)
                        Text('يتوفر ${beyteiTime12(widget.foodItem.availabilityStart)} - ${beyteiTime12(widget.foodItem.availabilityEnd)}',
                            style:const TextStyle(fontSize:12,color:Colors.deepOrange)),
                      const SizedBox(height: 5),

                      // 🔥 عرض السعر المشطوب والسعر الجديد
                      if (hasPremiumDiscount && itemOldPrice != itemNewPrice) ...[
                        Text(
                            "${NumberFormat('#,###', 'ar_IQ').format(itemOldPrice)} د.ع",
                            style: const TextStyle(fontSize: 14, color: Colors.grey, decoration: TextDecoration.lineThrough, fontWeight: FontWeight.bold)
                        ),
                        Text(
                            "${NumberFormat('#,###', 'ar_IQ').format(itemNewPrice)} د.ع",
                            style: const TextStyle(fontSize: 18, color: Colors.red, fontWeight: FontWeight.bold)
                        ),
                      ] else ...[
                        Text(
                            "${NumberFormat('#,###', 'ar_IQ').format(itemNewPrice)} د.ع",
                            style: TextStyle(fontSize: 16, color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold)
                        ),
                      ]
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // 🔥 أزرار اختيار الوزن (للمسواك فقط)
            if (_showLegacyWeight) ...[
              const Text("اختر الوزن:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _buildWeightChip("كيلو ونصف", 1.5)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildWeightChip("1 كيلو", 1.0)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _buildWeightChip("نصف كيلو", 0.5)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildWeightChip("ربع كيلو", 0.25)),
                ],
              ),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: _isAdding ? null : _showCustomWeightDialog, // تعطيل النقر أثناء الإضافة
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: !_quickWeights.any((w) => _weightsAreEqual(w, _currentWeight)) ? Theme.of(context).primaryColor : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: !_quickWeights.any((w) => _weightsAreEqual(w, _currentWeight)) ? Theme.of(context).primaryColor : Colors.grey.shade300),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.edit_note_rounded, color: !_quickWeights.any((w) => _weightsAreEqual(w, _currentWeight)) ? Colors.white : Colors.grey.shade600, size: 20),
                      const SizedBox(width: 8),
                      Text("وزن مخصص", style: TextStyle(color: !_quickWeights.any((w) => _weightsAreEqual(w, _currentWeight)) ? Colors.white : Colors.grey.shade600, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],

            if (widget.foodItem.menuOptionGroups.isNotEmpty) ...[
              _buildRestaurantOptions(),
              const SizedBox(height:12),
            ],
            // 📝 حقل الملاحظات (للجميع)
            TextField(
              controller: _noteController,
              enabled: !_isAdding, // تعطيل الكتابة أثناء الإضافة
              decoration: InputDecoration(
                hintText: widget.isMarket ? 'ملاحظات (مثال: طماطة قوية، موز أصفر...)' : 'ملاحظات إضافية (بدون بصل، صوص إضافي...)',
                prefixIcon: const Icon(Icons.edit_note, color: Colors.grey),
                filled: true, fillColor: Colors.grey.shade100,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
              ),
            ),
            const Divider(height: 30),

            // التحكم بالعدد
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                    onPressed: (_isAdding || quantity <= 1) ? null : () => setState(() => quantity--),
                    icon: const Icon(Icons.remove_circle_outline, size: 35),
                    color: (_isAdding || quantity <= 1) ? Colors.grey : Theme.of(context).primaryColor
                ),
                const SizedBox(width: 20),
                Text('$quantity', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(width: 20),
                IconButton(
                    onPressed: _isAdding ? null : () => setState(() => quantity++),
                    icon: const Icon(Icons.add_circle_outline, size: 35),
                    color: _isAdding ? Colors.grey : Theme.of(context).primaryColor
                ),
              ],
            ),
            const SizedBox(height: 20),

            // 🔥 زر الإضافة المحمي من النقر المزدوج
            ElevatedButton(
              onPressed: (_isAdding || !_optionsValid || !widget.foodItem.isDeliverable || !widget.foodItem.canBuyAtThisTime)
                  ? null
                  : () {
                // ✅ قفل الزر فوراً لمنع أي نقرات لاحقة
                setState(() => _isAdding = true);

                FoodItem cartItem = widget.foodItem.copyWith(
                  selectedWeight: _effectiveWeight,
                  customNote: _noteController.text.trim(),
                  selectedMenuOptions: _selectedForServer,
                );

                Provider.of<CartProvider>(context, listen: false).addToCart(cartItem, context, quantity: quantity);

                // إغلاق النافذة (الزر معطل الآن ولن يستجيب لأي ضغطات متكررة)
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  backgroundColor: Theme.of(context).primaryColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("إضافة للسلة", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                  // 🔥 عرض المجموع الجديد بالخصم على الزر
                  Text("${NumberFormat('#,###', 'ar_IQ').format(totalNewPrice)} د.ع", style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeightChip(String label, double weight) {
    bool isSelected = _weightsAreEqual(_currentWeight, weight);
    return GestureDetector(
      onTap: _isAdding ? null : () { setState(() => _currentWeight = weight); HapticFeedback.lightImpact(); }, // تعطيل تغيير الوزن أثناء الإضافة
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).primaryColor : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? Theme.of(context).primaryColor : Colors.grey.shade300, width: 1.5),
        ),
        child: Text(label, textAlign: TextAlign.center, style: TextStyle(color: isSelected ? Colors.white : Colors.black87, fontWeight: FontWeight.bold)),
      ),
    );
  }
}
class _BeyteiPromotionException implements Exception {
  final String message;
  final String code;
  const _BeyteiPromotionException(this.message, {this.code = ''});
  @override
  String toString() => message;
}

class ApiService {
  final String _authString = 'Basic ${base64Encode(utf8.encode('$CONSUMER_KEY:$CONSUMER_SECRET'))}';
  final CacheService _cacheService = CacheService();

  Future<bool> createMarketingOrder({
    required String token,
    required String title,
    required String body,
    required String? imageUrl,
  }) async {
    return _executeWithRetry(() async {
      List<Map<String, dynamic>> metaData = [
        {"key": "_is_ad_request", "value": "true"},
        {"key": "ad_title", "value": title},
        {"key": "ad_content", "value": body},
        if (imageUrl != null && imageUrl.isNotEmpty)
          {"key": "ad_image", "value": imageUrl},
      ];

      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/create-ad-order'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: json.encode({
          'product_id': AD_PRODUCT_ID,
          'quantity': 1,
          'total_cost': AD_COST,
          'meta_data': metaData,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      } else {
        final body = json.decode(response.body);
        throw Exception(body['message'] ?? 'فشل إنشاء طلب الإعلان');
      }
    });
  }
// =============================================================================
// 👨‍💼 دوال التيم ليدر (Team Leader APIs)
// =============================================================================

  /// جلب محفظة التيم ليدر
  static Future<Map<String, dynamic>> getLeaderWallet(String token) async {
    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      final res = await http.get(
        Uri.parse('$baseUrl/taxi/v3/leader/wallet?_t=$timestamp'),
        headers: {
          'Authorization': 'Bearer $token',
          'Cache-Control': 'no-cache',
        },
      );
      return json.decode(res.body);
    } catch (e) {
      print("❌ [API] getLeaderWallet Error: $e");
      return {'success': false, 'message': 'فشل الاتصال: $e'};
    }
  }

  /// مسح الباركود وجلب تفاصيل التصفية
  /// مسح الباركود وجلب تفاصيل التصفية
  /// مسح الباركود وجلب تفاصيل التصفية
  static Future<Map<String, dynamic>> getSettlementDetails(String token, String barcodeToken) async {
    try {
      // 🔥 طباعة URL للتشخيص
      final url = '$baseUrl/taxi/v3/leader/get-settlement-details';
      print("🔍 [DEBUG] الاتصال بـ: $url");
      print("🔍 [DEBUG] Token: ${barcodeToken.substring(0, 20)}...");

      final res = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token'
        },
        body: json.encode({'barcode_token': barcodeToken}),
      );

      // 🔥 طباعة نوع الاستجابة
      print(" [DEBUG] Status Code: ${res.statusCode}");
      print("🔍 [DEBUG] Response Type: ${res.headers['content-type']}");

      // 🔥 التحقق مما إذا كانت الاستجابة HTML
      if (res.headers['content-type']?.contains('text/html') == true) {
        print("❌ [ERROR] السيرفر أرجع HTML بدلاً من JSON!");
        print("❌ [ERROR] تأكد من أن الدالة مسجلة في السيرفر على المسار الصحيح");
        return {'success': false, 'message': 'خطأ في الاتصال بالسيرفر - تأكد من تسجيل الدالة'};
      }

      return json.decode(res.body);
    } catch (e) {
      print("❌ [API] getSettlementDetails Error: $e");
      return {'success': false, 'message': 'فشل الاتصال: $e'};
    }
  }
  /// تأكيد التصفية النهائية
  static Future<Map<String, dynamic>> confirmSettlement(String token, String barcodeToken, double cashReceived, List<int> reviewedOrders) async {
    try {
      final res = await http.post(
        // ✅ التغيير من v2 إلى v3
        Uri.parse('$baseUrl/taxi/v3/leader/confirm-settlement'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
        body: json.encode({
          'barcode_token': barcodeToken,
          'cash_received': cashReceived,
          'reviewed_orders': reviewedOrders,
        }),
      );
      return json.decode(res.body);
    } catch (e) {
      print("❌ [API] confirmSettlement Error: $e");
      return {'success': false, 'message': 'فشل الاتصال: $e'};
    }
  }
  Future<Map<String, dynamic>> getCashbackStatus(String token) async {
    return _executeWithRetry(() async {
      final response = await http.get(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/cashback-status'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('فشل تحميل حالة الكاش باك');
    });
  }

  Future<Map<String, dynamic>> claimDiscountCoupon(String token) async {
    return _executeWithRetry(() async {
      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/claim-discount'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 15));

      final data = json.decode(response.body);
      if (response.statusCode == 200 && data['success'] == true) {
        return data;
      }
      throw Exception(data['message'] ?? 'فشل إصدار الكوبون');
    });
  }

  Future<bool> notifyDriverOrderReady(int sourceOrderId) async {
    return _executeWithRetry(() async {
      final response = await http.post(
        Uri.parse('$TAXI_URL/wp-json/taxi/v3/delivery/notify-ready'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'source_order_id': sourceOrderId.toString(),
          'secret_key': 'BEYTEI_SECURE_2025'
        }),
      );
      final data = json.decode(response.body);
      if (data['success'] == true) {
        return true;
      } else {
        throw Exception(data['message'] ?? ' فشل إرسال اتصل برقم الهاتف للسائق ');
      }
    });
  }

  Future<List<dynamic>> getTeamLeaderAssignedOrders(String token) async {
    // ✅ تم إزالة wp-json وتصحيح المسار إلى team-orders كما هو مبرمج في السيرفر
    final response = await http.get(
      Uri.parse('$TAXI_URL/taxi/v3/leader/team-orders'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
    );

    if (response.statusCode == 200) {
      final jsonResponse = json.decode(response.body);
      // دعم أكثر من هيكل للاستجابة
      return jsonResponse['orders'] ?? jsonResponse['data'] ?? [];
    } else {
      throw Exception('فشل تحميل طلبات الفريق: ${response.statusCode}');
    }
  }
  Future<List<dynamic>> checkRestaurantsStatusLight(List<int> ids) async {
    final uniqueIds = ids.where((id) => id > 0).toSet().toList();
    if (uniqueIds.isEmpty) return [];
    return _executeWithRetry(() async {
      final all = <dynamic>[];
      // WordPress batch endpoint accepts up to 100 IDs, never truncate the rest.
      for (var offset = 0; offset < uniqueIds.length; offset += 100) {
        final batch = uniqueIds.skip(offset).take(100).toList();
        final uri = Uri.parse(
            '$BEYTEI_URL/wp-json/restaurant-app/v1/customer-restaurants-status')
            .replace(queryParameters: {
          'ids': batch.join(','),
          '_beytei_status': DateTime.now().microsecondsSinceEpoch.toString(),
        });
        final response = await http.get(uri, headers: {
          'Accept': 'application/json',
          'Cache-Control': 'no-cache, no-store',
          'Pragma': 'no-cache',
        }).timeout(API_TIMEOUT);
        if (response.statusCode == 200) {
          final parsed = json.decode(response.body);
          if (parsed is! List) throw const FormatException('Invalid status list');
          all.addAll(parsed);
          continue;
        }
        if (response.statusCode != 404) {
          throw Exception('تعذر تحديث حالة المطاعم: ${response.statusCode}');
        }
        // Compatibility with older WordPress installations.
        final legacy = await http.post(
          Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/check-statuses-light'),
          headers: {'Content-Type':'application/json', 'Cache-Control':'no-cache'},
          body: json.encode({'ids': batch}),
        ).timeout(API_TIMEOUT);
        if (legacy.statusCode != 200) {
          throw Exception('تعذر تحديث حالة المطاعم (legacy): ${legacy.statusCode}');
        }
        final parsed = json.decode(legacy.body);
        if (parsed is! List) throw const FormatException('Invalid legacy status list');
        all.addAll(parsed);
      }
      return all;
    });
  }

  Future<List<dynamic>> getSubcategories(int restaurantId,
      {bool forceRefresh = false}) async {
    return _executeWithRetry(() async {
      final uri = Uri.parse(
        '$BEYTEI_URL/wp-json/restaurant-app/v1/restaurant/$restaurantId/subcategories',
      ).replace(queryParameters: forceRefresh ? {
        '_beytei_refresh': DateTime.now().microsecondsSinceEpoch.toString(),
      } : null);
      final response = await http.get(uri, headers: forceRefresh
          ? {'Cache-Control': 'no-cache, no-store', 'Pragma': 'no-cache'}
          : null).timeout(API_TIMEOUT);
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      if (forceRefresh) {
        throw Exception('تعذر تحديث أقسام المطعم: ${response.statusCode}');
      }
      return [];
    });
  }

  Future<bool> createSubcategory(String token, String name, String icon) async {
    return _executeWithRetry(() async {
      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/create-subcategory'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: json.encode({
          'name': name,
          'icon': icon,
          'display_order': 0
        }),
      );
      return response.statusCode == 201 || response.statusCode == 200;
    });
  }

  Future<bool> createProductWithSubcategory(String token, String name, String price, String? salePrice, String description, File? imageFile, int subcategoryId, {String unitType = 'piece'}) async {
    return _executeWithRetry(() async {
      String? imageBase64;
      if (imageFile != null) {
        List<int> imageBytes = await imageFile.readAsBytes();
        imageBase64 = base64Encode(imageBytes);
      }

      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/create-product'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: json.encode({
          'name': name,
          'regular_price': price,
          'sale_price': salePrice ?? '',
          'description': description,
          'unit_type': unitType,
          'image_base64': imageBase64,
          'category_id': subcategoryId,
        }),
      );
      return response.statusCode == 201 || response.statusCode == 200;
    });
  }

  Future<T> _executeWithRetry<T>(Future<T> Function() action) async {
    int attempts = 0;
    while (attempts < 3) {
      try {
        return await action().timeout(API_TIMEOUT);
      } catch (e) {
        attempts++;
        String errorString = e.toString();

        if (errorString.contains('403') || errorString.contains('429')) {
          print("⛔ تم إيقاف المحاولات فوراً لتجنب الحظر: $errorString");
          rethrow;
        }

        if (attempts >= 3) rethrow;

        int delaySeconds = pow(2, attempts).toInt();
        print("⚠️ فشل الطلب (محاولة $attempts)، انتظار $delaySeconds ثواني لتهدئة السيرفر...");

        await Future.delayed(Duration(seconds: delaySeconds));
      }
    }
    throw Exception('Failed after multiple retries');
  }

  Future<List<UnifiedDeliveryOrder>> getMiswakOrdersByRegion(int areaId, String token) async {
    final url = '$MISWAK_URL/wp-json/restaurant-app/v1/region-orders?area_id=$areaId&status=active';
    print("🟡 [1] طلب المسواك جاري الإرسال إلى: $url");

    return _executeWithRetry(() async {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        try {
          final List<dynamic> data = json.decode(response.body);
          if (data.isEmpty) return [];

          List<UnifiedDeliveryOrder> parsedOrders = data.map<UnifiedDeliveryOrder>((jsonObj) {
            double safeDouble(dynamic val) => val == null ? 0.0 : (double.tryParse(val.toString()) ?? 0.0);

            return UnifiedDeliveryOrder(
              id: jsonObj['id'],
              status: jsonObj['delivery_status'] ?? jsonObj['status'] ?? 'unknown',
              description: "مسواك: ${jsonObj['store_name'] ?? ''}",
              deliveryFee: safeDouble(jsonObj['shipping_total']),
              orderTotal: safeDouble(jsonObj['total']),
              pickupName: jsonObj['store_name'] ?? 'متجر مسواك',
              sourceType: 'market',
              destinationAddress: jsonObj['billing']?['address_1'] ?? jsonObj['customer_address'] ?? '',
              pickupLat: "0",
              pickupLng: "0",
              destLat: jsonObj['destination_lat']?.toString() ?? "0",
              destLng: jsonObj['destination_lng']?.toString() ?? "0",
              itemsSummary: "${jsonObj['line_items']?.length ?? 0} منتجات",
              dateCreated: DateTime.parse(jsonObj['date_created']).millisecondsSinceEpoch ~/ 1000,
              customerPhone: jsonObj['billing']?['phone'] ?? '',
              lineItems: jsonObj['line_items'] is List ? jsonObj['line_items'] : [],
              driverName: jsonObj['driver_name'],
              driverPhone: jsonObj['driver_phone'],
            );
          }).toList();

          return parsedOrders;

        } catch (e) {
          print("❌ [خطأ تحليل بيانات المسواك]: $e");
          return [];
        }
      } else {
        return [];
      }
    });
  }

  Future<Map<String, dynamic>> getTeamLeaderRewards(String token) async {
    return _executeWithRetry(() async {
      final response = await http.get(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/wallet'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('فشل تحميل بيانات المحفظة');
    });
  }

  Future<bool> respondToChallenge(String token, int challengeId, String action) async {
    return _executeWithRetry(() async {
      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/challenge-respond'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json'
        },
        body: json.encode({
          'challenge_id': challengeId,
          'action': action
        }),
      );

      if (response.statusCode == 200) {
        return true;
      } else {
        print("فشل الاستجابة للتحدي: ${response.body}");
        return false;
      }
    });
  }

  Future<Map<String, dynamic>> getWalletData(String token) async {
    return _executeWithRetry(() async {
      final response = await http.get(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/wallet'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('Failed to load wallet');
    });
  }

  Future<bool> buyNotification(String token, String text) async {
    return _executeWithRetry(() async {
      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/buy-notification'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: json.encode({'text': text}),
      );
      if (response.statusCode == 200) return true;
      final body = json.decode(response.body);
      throw Exception(body['message'] ?? 'فشل العملية');
    });
  }

  Future<bool> updateRestaurantStatusFull(String token, String mode, bool isOpen) async {
    return _executeWithRetry(() async {
      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/update-status'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: json.encode({
          'mode': mode,
          'is_open': isOpen ? 1 : 0
        }),
      );
      return response.statusCode == 200;
    });
  }

  Future<String> getRawRestaurants(int areaId,
      {bool forceRefresh = false}) async {
    const fields = 'id,name,image,count,meta_data,beytei_store_type,store_type';
    return _executeWithRetry(() async {
      final all = <dynamic>[];
      var totalPages = 1;
      // Paginate instead of silently dropping any restaurants after the first 100.
      for (var page = 1; page <= totalPages && page <= 20; page++) {
        final url = Uri.parse('$BEYTEI_URL/wp-json/wc/v3/products/categories')
            .replace(queryParameters: {
          'parent': '0', 'per_page': '100', '_fields': fields,
          'area_id': '$areaId', 'page': '$page',
          if (forceRefresh)
            '_beytei_refresh': DateTime.now().microsecondsSinceEpoch.toString(),
        });
        final response = await http.get(url, headers: {
          'Authorization': _authString,
          if (forceRefresh) 'Cache-Control': 'no-cache, no-store',
          if (forceRefresh) 'Pragma': 'no-cache',
        }).timeout(API_TIMEOUT);
        if (response.statusCode != 200) {
          throw Exception('Failed to load restaurants page $page: ${response.statusCode}');
        }
        final data = json.decode(response.body);
        if (data is! List) throw const FormatException('Invalid restaurant categories');
        all.addAll(data);
        if (page == 1) {
          totalPages = (int.tryParse(response.headers['x-wp-totalpages'] ?? '') ??
              (data.length == 100 ? 20 : 1)).clamp(1, 20).toInt();
        }
        if (data.length < 100) break;
      }
      return json.encode(all);
    });
  }

  Future<String> getRawDeliverableIds(int areaId) async {
    final url = '$BEYTEI_URL/wp-json/restaurant-app/v1/restaurants-by-area?area_id=$areaId';
    return _executeWithRetry(() async {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) return response.body;
      throw Exception('Failed to load deliverable IDs raw');
    });
  }

  // Prices, weights and sauces arrive once with the menu. The widget calculates locally.
  Future<String> getRawMenu(int restaurantId,
      {bool forceRefresh = false}) async {
    return _executeWithRetry(() async {
      final base = Uri.parse(
          '$BEYTEI_URL/wp-json/restaurant-app/v1/customer-restaurant-menu/$restaurantId');
      final uri = forceRefresh ? base.replace(queryParameters: {
        '_beytei_refresh': DateTime.now().microsecondsSinceEpoch.toString(),
      }) : base;
      final response = await http.get(
        uri,
        headers: {
          'Accept':'application/json',
          if (forceRefresh) 'Cache-Control':'no-cache, no-store',
          if (forceRefresh) 'Pragma':'no-cache',
        },
      ).timeout(API_TIMEOUT);
      if (response.statusCode == 200) return response.body;
      // Older servers are supported until the V3 extension is installed.
      if (response.statusCode != 404) throw Exception('تعذر تحميل المنيو: ${response.statusCode}');
      const fields = 'id,name,regular_price,sale_price,images,categories,short_description,average_rating,rating_count,meta_data,platform_markup';
      final legacyBase = Uri.parse(
          '$BEYTEI_URL/wp-json/wc/v3/products?category=$restaurantId&per_page=100&_fields=$fields');
      final legacyUri = forceRefresh ? legacyBase.replace(queryParameters: {
        ...legacyBase.queryParameters,
        '_beytei_refresh': DateTime.now().microsecondsSinceEpoch.toString(),
      }) : legacyBase;
      final legacy = await http.get(
        legacyUri,
        headers: {
          'Authorization':_authString,
          if (forceRefresh) 'Cache-Control':'no-cache, no-store',
          if (forceRefresh) 'Pragma':'no-cache',
        },
      ).timeout(API_TIMEOUT);
      if (legacy.statusCode == 200) return legacy.body;
      throw Exception('فشل تحميل قائمة المطعم');
    });
  }

  // Called once at checkout, NEVER when selecting each weight/sauce.
  // The final WooCommerce request also validates prices and availability.
  Future<void> verifyMenuBeforeCheckout(List<FoodItem> cart,int restaurantId) async {
    if(cart.isEmpty || restaurantId <= 0) return;
    final response=await http.get(Uri.parse(
        '$BEYTEI_URL/wp-json/restaurant-app/v1/customer-restaurant-menu/$restaurantId'),
      headers:{'Accept':'application/json'},
    ).timeout(API_TIMEOUT);
    if (response.statusCode == 404) return; // legacy backend: WooCommerce validates at checkout
    if (response.statusCode != 200) throw Exception('تعذر التأكد من توفر الوجبات؛ حاول مجدداً');
    final data=json.decode(response.body);
    if (data is! Map || data['products'] is! List) throw Exception('بيانات المنيو غير صحيحة');
    if ((data['restaurant'] as Map?)?['accepting_orders'] != true)
      throw Exception('المطعم لا يستقبل طلبات حالياً');
    final latest=<int,FoodItem>{};
    for(final row in data['products'] as List){
      final product=FoodItem.fromJson(Map<String,dynamic>.from(row as Map),restaurantId:restaurantId);
      latest[product.id]=product;
    }
    for(final item in cart){
      final fresh=latest[item.id];
      if(fresh==null || !fresh.isProductAvailable) throw Exception('الوجبة ${item.name} غير متوفرة حالياً');
      // Prevent silently charging a changed price or deleted sauce/weight.
      if((fresh.basePrice - item.basePrice).abs()>0.01)
        throw Exception('تغير سعر ${item.name}. يرجى تحديث السلة قبل المتابعة');
      if(fresh.unitType != item.unitType)
        throw Exception('تغير نوع بيع ${item.name}. يرجى إعادة إضافته للسلة');
      if(fresh.hasMenuOptions != item.hasMenuOptions)
        throw Exception('تغيرت خيارات ${item.name}. يرجى إعادة إضافتها للسلة');
      final selected=item.selectedMenuOptions;
      for(final g in fresh.menuOptionGroups){
        final ids=selected.where((s)=>s['group_id']?.toString()==g['id']?.toString())
            .expand((s)=>(s['option_ids'] as List? ?? [])).map((e)=>e.toString()).toList();
        final min=int.tryParse(g['min_select']?.toString()??'')??(g['required']==true?1:0);
        final max=int.tryParse(g['max_select']?.toString()??'')??1;
        final available=(g['options'] as List? ?? []).whereType<Map>().map((o)=>o['id'].toString()).toSet();
        if(ids.length<min || ids.length>max || ids.toSet().length!=ids.length || ids.any((id)=>!available.contains(id)))
          throw Exception('تغيرت خيارات ${item.name}. يرجى إعادة اختيارها');
      }
      final allowedGroupIds=fresh.menuOptionGroups.map((g)=>g['id'].toString()).toSet();
      if(selected.any((e)=>!allowedGroupIds.contains(e['group_id']?.toString())))
        throw Exception('تغيرت خيارات ${item.name}. يرجى تحديث السلة');
      final confirmed=fresh.copyWith(selectedMenuOptions:selected);
      if((confirmed.menuExtrasPrice-item.menuExtrasPrice).abs()>0.01)
        throw Exception('تغير سعر الإضافات لوجبة ${item.name}. يرجى تحديث السلة');
    }
  }

  Future<bool> createProduct(String token, String name, String price, String? salePrice, String? description, File? imageFile) async {
    return _executeWithRetry(() async {
      String? imageBase64;
      if (imageFile != null) {
        List<int> imageBytes = await imageFile.readAsBytes();
        imageBase64 = base64Encode(imageBytes);
      }

      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/create-product'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: json.encode({
          'name': name,
          'regular_price': price,
          'sale_price': salePrice,
          'description': description,
          'image_base64': imageBase64,
        }),
      );
      return response.statusCode == 201 || response.statusCode == 200;
    });
  }

  Future<bool> updateMyProduct(String token, int productId, String name, String price, String salePrice, File? newImageFile, {String? unitType}) async {
    return _executeWithRetry(() async {
      String? imageBase64;
      if (newImageFile != null) {
        List<int> imageBytes = await newImageFile.readAsBytes();
        imageBase64 = base64Encode(imageBytes);
      }

      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/update-product'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: json.encode({
          'product_id': productId,
          if (unitType != null) 'unit_type': unitType,
          'name': name,
          'regular_price': price,
          'sale_price': salePrice,
          'image_base64': imageBase64,
        }),
      );
      return response.statusCode == 200;
    });
  }

  Future<List<UnifiedDeliveryOrder>> getOrdersByRegion(int areaId, String token) async {
    final url = '$BEYTEI_URL/wp-json/restaurant-app/v1/region-orders?area_id=$areaId';
    return _executeWithRetry(() async {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map<UnifiedDeliveryOrder>((jsonObj) {
          return UnifiedDeliveryOrder.fromJson(jsonObj);
        }).toList();
      } else {
        throw Exception('Server Error: ${response.statusCode}');
      }
    });
  }

  Future<List<Area>> getAreas() async {
    const cacheKey = 'all_areas';
    return _executeWithRetry(() async {
      final response = await http.get(Uri.parse('$BEYTEI_URL/wp-json/wp/v2/area?per_page=100'));
      if (response.statusCode == 200) {
        await _cacheService.saveData(cacheKey, response.body);
        return (json.decode(response.body) as List).map((jsonObj) => Area.fromJson(jsonObj)).toList();
      }
      throw Exception('Server error ${response.statusCode}');
    });
  }

  Future<bool> updateMyLocation(String token, String lat, String lng) async {
    return _executeWithRetry(() async {
      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/update-my-location'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json'
        },
        body: json.encode({
          'lat': lat,
          'lng': lng,
        }),
      );
      return response.statusCode == 200;
    });
  }

  Future<List<Restaurant>> getAllRestaurants({required int areaId}) async {
    const fields = 'id,name,image,count,meta_data,beytei_store_type,store_type';
    final url = '$BEYTEI_URL/wp-json/wc/v3/products/categories?parent=0&per_page=100&page=1&_fields=$fields&area_id=$areaId';
    final cacheKey = 'restaurants_area_${areaId}_page_1_limit_100';

    return _executeWithRetry(() async {
      final response = await http.get(Uri.parse(url), headers: {'Authorization': _authString});
      if (response.statusCode == 200) {
        await _cacheService.saveData(cacheKey, response.body);
        final data = json.decode(response.body) as List;
        return data.map((jsonObj) => Restaurant.fromJson(jsonObj)).toList();
      }
      throw Exception('Server error ${response.statusCode}');
    });
  }

  Future<Restaurant> getRestaurantById(int restaurantId) async {
    const fields = 'id,name,image,count,meta_data,beytei_store_type,store_type';
    final url = '$BEYTEI_URL/wp-json/wc/v3/products/categories/$restaurantId?_fields=$fields';

    return _executeWithRetry(() async {
      final response = await http.get(Uri.parse(url), headers: {'Authorization': _authString});
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final restaurant = Restaurant.fromJson(data);
        restaurant.isDeliverable = true;
        return restaurant;
      }
      throw Exception('Server error ${response.statusCode}');
    });
  }

  Future<List<FoodItem>> getMyRestaurantProducts(String token) async {
    return _executeWithRetry(() async {
      final response = await http.get(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/my-products'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body) as List;
        return data.map((jsonObj) => FoodItem.fromJson(jsonObj)).toList();
      }
      throw Exception('Failed to load restaurant products');
    });
  }

  Future<Map<String, dynamic>> getDeliveryFee({
    required int restaurantId,
    required double customerLat,
    required double customerLng,
  }) async {
    return _executeWithRetry(() async {
      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/get-delivery-fee'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'restaurant_id': restaurantId,
          'customer_lat': customerLat,
          'customer_lng': customerLng,
        }),
      );
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      try {
        final errorBody = json.decode(response.body);
        throw Exception(errorBody['message'] ?? 'فشل حساب سعر التوصيل');
      } catch (e) {
        throw Exception('فشل حساب سعر التوصيل');
      }
    });
  }

  Future<Map<String, dynamic>> getRestaurantSettings(String token) async {
    return _executeWithRetry(() async {
      final response = await http.get(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/get-settings'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('Failed to load settings');
    });
  }

  Future<bool> updateRestaurantStatus(String token, bool isOpen) async {
    return _executeWithRetry(() async {
      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/update-status'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: json.encode({'is_open': isOpen ? 1 : 0}),
      );
      return response.statusCode == 200;
    });
  }

  Future<bool> updateRestaurantAutoTimes(String token, String openTime, String closeTime) async {
    return _executeWithRetry(() async {
      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/update-auto-times'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: json.encode({'open_time': openTime, 'close_time': closeTime}),
      );
      return response.statusCode == 200;
    });
  }

  Future<Set<int>> getDeliverableRestaurantIds(int areaId) async {
    final url = '$BEYTEI_URL/wp-json/restaurant-app/v1/restaurants-by-area?area_id=$areaId';
    return _executeWithRetry(() async {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        return (json.decode(response.body) as List).map<int>((item) => item['id']).toSet();
      }
      throw Exception('Failed to fetch deliverable restaurants');
    });
  }

  Future<List<FoodItem>> _getProducts(String params, String cacheKey) async {
    return _executeWithRetry(() async {
      const fields = 'id,name,regular_price,sale_price,images,categories,short_description,average_rating,rating_count,meta_data';
      final url = '$BEYTEI_URL/wp-json/wc/v3/products?$params&_fields=$fields';

      final response = await http.get(Uri.parse(url), headers: {'Authorization': _authString});
      if (response.statusCode == 200) {
        await _cacheService.saveData(cacheKey, response.body);
        return (json.decode(response.body) as List).map((jsonObj) => FoodItem.fromJson(jsonObj)).toList();
      }
      throw Exception('Failed to fetch products');
    });
  }

  Future<List<FoodItem>> getOnSaleItems() => _getProducts('on_sale=true&per_page=100', 'onsale_items');

  Future<List<FoodItem>> searchProducts({required String query}) => _getProducts('search=$query&per_page=20', 'search_$query');

  Future<List<FoodItem>> getProductsByTag({required String tagName}) async {
    return _executeWithRetry(() async {
      final tagsResponse = await http.get(Uri.parse('$BEYTEI_URL/wp-json/wc/v3/products/tags?search=$tagName&_fields=id'), headers: {'Authorization': _authString});
      if (tagsResponse.statusCode != 200) throw Exception('Failed to find tag');
      final tags = json.decode(tagsResponse.body);
      if (tags.isEmpty) return [];
      final tagId = tags[0]['id'];
      return _getProducts('tag=$tagId&per_page=10', 'tag_$tagId');
    });
  }

  Future<List<FoodItem>> getMenuForRestaurant(int categoryId) =>
      _getProducts('category=$categoryId&per_page=100&page=1', 'menu_${categoryId}_page_1_limit_100');



  // 🔥 الدالة المحدثة والمحسّنة لإرسال الطلب مع الخصم وخصم التوصيل
  Future<Order?> submitOrder({
    required String name,
    required String phone,
    required String address,
    required List<FoodItem> cartItems,
    String? couponCode,
    geolocator.Position? position,
    VerifiedDeliveryLocation? deliveryLocation,
    double? deliveryFee,           // 👈 السعر الذي سيدفعه الزبون (بعد الخصم إن وُجد)
    double? originalDeliveryFee,   // 🔥 [جديد] السعر الحقيقي الذي سيأخذه السائق
    double? deliveryDiscountAmount,// 🔥 [جديد] قيمة خصم التوصيل (الفرق)
    required int zoneId,
    int? restaurantId,
    int? regionId,
    bool useSmartWallet = false,
    double? platformMarkupTotal,
    required String checkoutSessionId,
    double? discountAmount,        // 👈 الخصم الكلي (كوبون + عرض مميز + خصم توصيل)
    double? finalTotal,            // 👈 المبلغ النهائي بعد كل الخصومات
    bool usedPremiumCampaign = false,
    BeyteiJointRestaurantOffer? jointPromotion,
    int? expectedPromotionTotalIqd,
  }) async {
    // 🛡️ 1. تجهيز خطوط الكوبونات (فقط إذا كان هناك كوبون عادي)
    List<Map<String, dynamic>> couponLines =
    couponCode != null && couponCode.isNotEmpty ? [{"code": couponCode}] : [];

    // 🚚 2. تجهيز خطوط الشحن (🔥 هام جداً: السائق يجب أن يرى السعر الحقيقي)
    double feeForDriver = originalDeliveryFee ?? deliveryFee ?? 0.0;
    List<Map<String, dynamic>> shippingLines = feeForDriver > 0
        ? [{"method_id": "flat_rate", "method_title": "توصيل", "total": feeForDriver.toString()}]
        : [];

    // 🔐 3. جلب البيانات المحفوظة
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();

    String? deviceId = prefs.getString('unique_device_id');
    if (deviceId == null) {
      deviceId = const Uuid().v4();
      await prefs.setString('unique_device_id', deviceId);
    }

    String? fcmToken = prefs.getString('fcm_token');
    String? voipToken = prefs.getString('voip_token');

    if (fcmToken == null) {
      fcmToken = await FirebaseMessaging.instance.getToken();
      if (fcmToken != null) await prefs.setString('fcm_token', fcmToken);
    }

    if (Platform.isIOS && (voipToken == null || voipToken.isEmpty)) {
      try {
        voipToken = await FlutterCallkitIncoming.getDevicePushTokenVoIP();
        if (voipToken != null && voipToken.isNotEmpty) {
          await prefs.setString('voip_token', voipToken);
        }
      } catch (e) {
        print("⚠️ [SubmitOrder] خطأ في جلب توكن الآيفون: $e");
      }
    }

    // Never promote cached coordinates to a fresh GPS measurement.
    final destination = deliveryLocation ?? VerifiedDeliveryLocation.fromGps(position);
    if (destination == null || !destination.isUsableAt(DateTime.now())) {
      throw StateError('يرجى التحقق من موقع التوصيل قبل إرسال الطلب.');
    }

    // 📦 5. بناء payload الطلب
    Map<String, dynamic> bodyPayload = {
      "payment_method": "cod",
      "payment_method_title": "الدفع عند الاستلام",
      "billing": {
        "first_name": name,
        "last_name": ".",
        "phone": phone,
        "address_1": address,
        "country": "IQ",
        "city": "Default",
        "postcode": "10001",
        "email": "customer@example.com"
      },
      "shipping": {
        "first_name": name,
        "last_name": ".",
        "address_1": address,
        "country": "IQ",
        "city": "Default",
        "postcode": "10001"
      },
      "line_items": cartItems.map((item) => {
        "product_id":item.id,
        "quantity":item.quantity,
        if (item.selectedMenuOptions.isNotEmpty || item.hasMenuOptions || item.customNote.trim().isNotEmpty || (item.selectedWeight - 1.0).abs() > 0.00001)
          "meta_data":[
            // Send ONLY the selected IDs; the server maps them to names once
            // at checkout and forwards the saved labels to the courier.
            if (item.hasMenuOptions) {"key":"_beytei_selected_options","value":item.selectedMenuOptions},
            if (item.customNote.trim().isNotEmpty)
              {"key":"_beytei_customer_note","value":item.customNote.trim()},
            // Keep legacy market/weight picker descriptive; this metadata
            // never authorizes a client price and does not change totals.
            if (item.isSoldByWeight && (item.selectedWeight - 1.0).abs() > 0.00001)
              {"key":"_beytei_selected_weight_kg","value":item.selectedWeight.toString()},
          ],
      }).toList(),
      "coupon_lines": couponLines,
      "shipping_lines": shippingLines,
      "meta_data": [
        {"key": "zone_id", "value": zoneId.toString()},
        {"key": "_customer_fcm_token", "value": fcmToken ?? ''},
        {"key": "fcm_token", "value": fcmToken ?? ''},
        {"key": "_device_id", "value": deviceId},
        {"key": "_checkout_session_id", "value": checkoutSessionId},

        // 💰 6. إرسال البيانات المالية للسيرفر
        if (useSmartWallet) {"key": "_use_smart_wallet", "value": "yes"},
        if (voipToken != null && voipToken.isNotEmpty) {"key": "voip_token", "value": voipToken},

        // 🔥 إرسال السعر الحقيقي (الذي سيقرأه سيرفر التكسي/السائق)
        if (feeForDriver > 0) {"key": "calculated_delivery_fee", "value": feeForDriver.toString()},

        if (platformMarkupTotal != null && platformMarkupTotal > 0) {"key": "calculated_platform_markup", "value": platformMarkupTotal.toString()},

        // 🔥 7. إرسال الخصم الكلي والمبلغ النهائي
        if (discountAmount != null && discountAmount > 0) ...[
          {"key": "calculated_discount_amount", "value": discountAmount.toString()}
        ],
        if (finalTotal != null && finalTotal > 0) ...[
          {"key": "calculated_final_total", "value": finalTotal.toString()}
        ],
        if (usedPremiumCampaign) {"key": "_used_premium_campaign", "value": "yes"},
        // V47 opt-in; old clients omit these fields.
        if (jointPromotion != null) ...[
          {"key":"_beytei_v47_campaign_id","value":jointPromotion.campaignId.toString()},
          {"key":"_beytei_v47_expected_platform_percent","value":jointPromotion.platformPercent.toString()},
          {"key":"_beytei_v47_expected_merchant_percent","value":jointPromotion.merchantPercent.toString()},
          {"key":"_beytei_v47_expected_free_delivery","value":jointPromotion.freeDelivery?'yes':'no'},
          {"key":"_beytei_v47_expected_total_iqd","value":(expectedPromotionTotalIqd??0).toString()},
        ],

        // 🔥🔥🔥 8. بيانات خصم التوصيل (للمحاسبة في السيرفر) 🔥🔥🔥
        if (deliveryDiscountAmount != null && deliveryDiscountAmount > 0) ...[
          {"key": "_delivery_discount_amount", "value": deliveryDiscountAmount.toString()},
          {"key": "_platform_delivery_subsidy", "value": deliveryDiscountAmount.toString()},
          {"key": "_discounted_delivery_fee", "value": (deliveryFee ?? 0).toString()},
          {"key": "_original_delivery_fee", "value": feeForDriver.toString()},
        ],

        // 📍 9. بيانات الموقع
        {"key": "_shipping_lat", "value": destination.latitude.toString()},
        {"key": "_shipping_lng", "value": destination.longitude.toString()},
        {"key": "_beytei_location_source_v1", "value": destination.source},
        {"key": "_beytei_location_captured_at_v1", "value": destination.capturedAt.toUtc().toIso8601String()},
        if (destination.accuracyMeters != null)
          {"key": "_beytei_location_accuracy_m_v1", "value": destination.accuracyMeters.toString()},
        if (restaurantId != null) {"key": "_restaurant_id", "value": restaurantId.toString()},
        if (regionId != null) {"key": "_region_id", "value": regionId.toString()},
      ],
    };

    // 📝 10. تسجيل البيانات المرسلة للفحص (Logs)
    print("📤 [SubmitOrder] إرسال الطلب للسيرفر:");
    print("  - سعر التوصيل للسائق: $feeForDriver د.ع");
    print("  - سعر التوصيل للزبون: ${deliveryFee ?? 0} د.ع");
    print("  - خصم التوصيل (Subsidy): ${deliveryDiscountAmount ?? 0} د.ع");
    print("  - الخصم الكلي: $discountAmount د.ع");
    print("  - المبلغ النهائي: $finalTotal د.ع");

    final body = json.encode(bodyPayload);

    // 🚀 11. إرسال الطلب للسيرفر
    try {
      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/wc/v3/orders'),
        headers: {'Authorization': _authString, 'Content-Type': 'application/json'},
        body: body,
      ).timeout(const Duration(seconds: 60));

      if (response.statusCode == 201) {
        print("✅ [SubmitOrder] تم إنشاء الطلب بنجاح!");
        final data = json.decode(response.body);
        final createdOrder = Order.fromJson(data);
        // Woo already returns a random per-order key. Store it only on this
        // device so Laravel can verify Woo ownership read-only, with NO WP edits.
        if (data is Map && createdOrder.id > 0) {
          final key = (data['order_key'] ?? '').toString();
          if (key.startsWith('wc_order_') && key.length >= 12 && key.length <= 160) {
            // The Woo order is already created; a local storage failure must
            // never make checkout look failed or invite a duplicate purchase.
            try {
              await const FlutterSecureStorage().write(
                key: 'beytei_woo_order_key_v44_' + createdOrder.id.toString(),
                value: key,
              );
            } catch (_) {
              debugPrint('Order key could not be saved locally; checkout remains successful.');
            }
          }
        }
        BeyteiGrowth.instance.orderSubmitted(createdOrder.id, checkoutSessionId);
        await OrderHistoryService().saveOrder(createdOrder);
        return createdOrder;
      } else if (const [400, 409, 422, 503].contains(response.statusCode)) {
        Map<String, dynamic>? error;
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map) error = Map<String, dynamic>.from(decoded);
        } catch (_) {}
        final code = error?['code']?.toString() ?? '';
        if (code.startsWith('promo_') || code.startsWith('premium_') ||
            code == 'beytei_promo_reserve_failed' || code == 'invalid_campaign_code') {
          throw _BeyteiPromotionException(
              error?['message']?.toString() ?? 'تغير العرض؛ يرجى تحديث السلة.', code: code);
        }
        if (response.statusCode == 409) {
          throw Exception('هذا الطلب تم استلامه مسبقاً. سيتم الاتصال بك لتأكيد الطلب.');
        }
        throw Exception('فشل إنشاء الطلب: ${response.statusCode}');
      } else {
        print("❌ [SubmitOrder] فشل إنشاء الطلب: ${response.statusCode}");
        print("   الرد: ${response.body}");
        throw Exception('فشل إنشاء الطلب: ${response.statusCode} - ${response.body}');
      }
    } on _BeyteiPromotionException {
      rethrow;
    } catch (e) {
      print("⚠️ [SubmitOrder] خطأ في الاتصال: $e");
      throw Exception('تأخر السيرفر أو انقطع الاتصال. يرجى التحقق من سجل الطلبات قبل إعادة المحاولة.');
    }
  }

  Future<List<Order>> getRestaurantOrders({required String status, required String token}) async {
    return _executeWithRetry(() async {
      final uri = Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/get-orders?status=$status');
      final response = await http.get(uri, headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'});
      if (response.statusCode == 200) {
        return (json.decode(response.body) as List).map((jsonObj) => Order.fromJson(jsonObj)).toList();
      }
      throw Exception('Failed to load orders: ${response.body}');
    });
  }

  Future<bool> updateOrderStatus(int orderId, String status) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt_token');
    if (token == null) throw Exception('User not logged in');

    final response = await _executeWithRetry(() => http.post(
      Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/update-order-status/$orderId'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: json.encode({'status': status}),
    ));
    return response.statusCode == 200;
  }

  Future<bool> submitReview({required int productId, required double rating, required String review, required String author, required String email}) async {
    final response = await _executeWithRetry(() => http.post(
      Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/submit-review'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'product_id': productId, 'rating': rating, 'review': review, 'author': author, 'email': email}),
    ));
    return response.statusCode == 201;
  }

  Future<Map<String, dynamic>> validateCoupon(
      String code,
      int areaId,
      double cartTotal,
      [String? deviceId,
        int? restaurantId]  // 🔥 الجديد
      ) async {
    try {
      final Map<String, dynamic> bodyData = {
        'code': code,
        'area_id': areaId,
        'cart_total': cartTotal,
      };
      if (deviceId != null && deviceId.isNotEmpty) {
        bodyData['device_id'] = deviceId;
      }
      if (restaurantId != null && restaurantId > 0) {
        bodyData['restaurant_id'] = restaurantId;  // 🔥 الجديد
      }

      final response = await _executeWithRetry(() => http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/validate-coupon'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(bodyData),
      ));

      if (response.statusCode == 200) return json.decode(response.body);
      return {'valid': false, 'message': 'كود غير صالح', 'error_code': 'SERVER_ERROR'};
    } catch (e) {
      return {'valid': false, 'message': 'خطأ في الاتصال بالخادم', 'error_code': 'CONNECTION_ERROR'};
    }
  }
  Future<RestaurantRatingsDashboard> getDashboardRatings(String token) async {
    return _executeWithRetry(() async {
      final response = await http.get(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/dashboard-ratings'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) return RestaurantRatingsDashboard.fromJson(json.decode(response.body));
      throw Exception('Failed to load dashboard ratings');
    });
  }

  Future<DeliveryConfig> getDeliveryConfig() async {
    return _executeWithRetry(() async {
      final response = await http.get(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/get-delivery-config'),
      );
      if (response.statusCode == 200) {
        return DeliveryConfig.fromJson(json.decode(response.body));
      }
      throw Exception('Failed to load delivery config');
    });
  }

  Future<Map<String, dynamic>> createUnifiedDeliveryRequest({
    required String token,
    required String sourceType,
    required String pickupName,
    required double pickupLat,
    required double pickupLng,
    required String destinationAddress,
    double? destinationLat,
    double? destinationLng,
    required String deliveryFee,
    required String orderDescription,
    required String endCustomerPhone,
    String? sourceOrderId,
  }) async {
    return await _executeWithRetry(() async {
      final response = await http.post(
        Uri.parse('https://banner.beytei.com/wp-json/taxi/v2/delivery/create'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: json.encode({
          'source_type': sourceType,
          'source_order_id': sourceOrderId,
          'pickup_location_name': pickupName,
          'pickup_lat': pickupLat.toString(),
          'pickup_lng': pickupLng.toString(),
          'destination_address': destinationAddress,
          'destination_lat': destinationLat?.toString() ?? "0",
          'destination_lng': destinationLng?.toString() ?? "0",
          'delivery_fee': deliveryFee,
          'order_description': orderDescription,
          'end_customer_phone': endCustomerPhone,
        }),
      );

      final responseBody = json.decode(response.body);

      if (response.statusCode == 201 && responseBody['success'] == true) {
        return responseBody;
      } else {
        final message = responseBody['message'] ?? 'فشل إرسال طلب التوصيل.';
        throw Exception(message);
      }
    });
  }

  Future<bool> testNotification() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt_token');
    if (token == null) throw Exception('User not logged in');

    final response = await _executeWithRetry(() => http.post(
      Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/test-notification'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
    ));
    return response.statusCode == 200;
  }

  Future<List<ZoneRide>> getTeamLeaderZoneRides(String token, int zoneId) async {
    final url = 'https://taxi.beytei.com/team-leader-rides?zone_id=$zoneId';

    print("🟡 [API - TeamLeader] جاري طلب الرحلات من: $url (Zone ID: $zoneId)");

    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        List ridesData = [];

        if (data.containsKey('data') && data['data'] != null) {
          if (data['data']['data'] != null) {
            ridesData = data['data']['data'];
          }
        }

        return ridesData.map((jsonObj) => ZoneRide.fromJson(jsonObj)).toList();
      } else {
        print("❌ [Server Error ${response.statusCode}] محتوى الرد من السيرفر: ${response.body}");
        throw Exception("فشل جلب الرحلات: ${response.statusCode}");
      }
    } catch (e) {
      throw Exception("حدث خطأ في الاتصال: $e");
    }
  }
}

class AuthService {
  // 1. تسجيل الدخول للسيرفرات القياسية (مطاعم + مسواك)
  // يعتمد على إضافة JWT Auth القياسية
  Future<String?> loginToServer(String baseUrl, String username, String password) async {
    try {
      print("🔵 [Auth] محاولة الدخول إلى السيرفر: $baseUrl");
      final response = await http.post(
          Uri.parse('$baseUrl/wp-json/jwt-auth/v1/token'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'username': username,
            'password': password
          })
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print("✅ [Auth] نجح الدخول إلى ($baseUrl)");
        return data['token'];
      }

      print("❌ [Auth] فشل الدخول ($baseUrl): كود ${response.statusCode} - ${response.body}");
      return null;
    } catch (e) {
      print("⚠️ [Auth] خطأ اتصال ($baseUrl): $e");
      return null;
    }
  }

  // 2. 🔥 [جديد] تسجيل الدخول لسيرفر التاكسي
  // يعتمد على Endpoint مخصص: /taxi-auth/v1/login
// 2. 🔥 [تحديث] تسجيل الدخول لسيرفر التاكسي بالرابط الجديد الناجح
// 2. 🔥 [تحديث] تسجيل الدخول لسيرفر التاكسي (Banner) لتبويب السائقين
// 2. 🔥 تسجيل الدخول لسيرفر المندوبين الحالي (Laravel)
  Future<String?> loginToTaxiServer(String username, String password) async {
    try {
      print("🚚 [Delivery Auth] محاولة الدخول لسيرفر المندوبين...");

      final response = await http.post(
        // ✅ تم إزالة wp-json وتصحيح المسار ليتطابق مع سيرفرك
          Uri.parse('$TAXI_URL/taxi/v3/leader/login'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'phone_number': username,
            'username': username, // نرسل الاثنين لضمان توافق السيرفر
            'password': password
          })
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true || data['token'] != null) {
          print("✅ [Delivery Auth] نجح دخول سيرفر المندوبين!");
          return data['token'] ?? data['data']['token'];
        }
      }

      print("❌ [Delivery Auth] فشل الدخول: ${response.body}");
      return null;
    } catch (e) {
      print("⚠️ [Delivery Auth] خطأ اتصال: $e");
      return null;
    }
  }

  // 3. 🔥 تسجيل الجهاز في السيرفرات الثلاثة
  Future<void> registerDeviceTokenTriple(String? restToken, String? miswakToken, String? taxiToken) async {
    try {
      String? fcmToken = await FirebaseMessaging.instance.getToken();
      if (fcmToken == null) return;

      await FirebaseMessaging.instance.subscribeToTopic('all_users');
      String platform = Platform.isAndroid ? 'android' : 'ios';
      Map<String, dynamic> standardBody = {'token': fcmToken, 'platform': platform};

      // أ) سيرفر المطاعم
      if (restToken != null) {
        await _sendTokenRequest(BEYTEI_URL, '/wp-json/restaurant-app/v1/register-device', restToken, standardBody, "مطاعم");
      }

      // ب) سيرفر المسواك
      // تسجيل توكن الجهاز على WordPress تم عبر restToken أعلاه؛ لا نكرر الإرسال.
      if (miswakToken != null && restToken == null) {
        await _sendTokenRequest(MISWAK_URL, '/wp-json/restaurant-app/v1/register-device', miswakToken, standardBody, "مسواك");
      }

      // ج) 🔥 سيرفر المندوبين
      if (taxiToken != null) {
        await _sendTokenRequest(
            TAXI_URL,
            '/taxi-auth/v1/update-fcm-token', // ✅ تم إزالة wp-json
            taxiToken,
            {'fcm_token': fcmToken},
            "سيرفر المندوبين"
        );
      }

    } catch (e) {
      print("⚠️ [FCM] خطأ عام في عملية التسجيل: $e");
    }
  }

  // 3. 🔥 [تحديث] تسجيل الجهاز في السيرفرات الثلاثة (Triple Registration)
  // هذه الدالة تضمن وصول الإشعارات من أي جهة (مطعم، مسواك، تكسي)

  // دالة مساعدة لإرسال الطلب (لتقليل تكرار الكود)
  Future<void> _sendTokenRequest(String baseUrl, String path, String token, Map body, String serverName) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl$path'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token'
        },
        body: json.encode(body),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("✅ [FCM] تم حفظ التوكن في سيرفر ($serverName)");
      } else {
        print("🔸 [FCM] رد غير متوقع من ($serverName): ${response.statusCode}");
      }
    } catch (e) {
      print("❌ [FCM] فشل الاتصال بسيرفر ($serverName): $e");
    }
  }

  // 4. تسجيل الخروج الكامل
  Future<void> logout() async {
    print("👋 [Auth] جاري تسجيل الخروج وتنظيف البيانات...");

    final prefs = await SharedPreferences.getInstance();
    final jwtToken = prefs.getString('jwt_token');

    // محاولة إخبار السيرفر الرئيسي بتسجيل الخروج (اختياري)
    if (jwtToken != null) {
      try {
        await http.post(
          Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/unregister-device'),
          headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $jwtToken'},
        ).timeout(const Duration(seconds: 3));
      } catch (e) {
        print("⚠️ فشل إرسال طلب الخروج للسيرفر: $e");
      }
    }

    // حذف التوكن من الفايربيس (اختياري، يفضل تركه لعدم فقدان الإشعارات عند الدخول مرة أخرى بسرعة)
    // await FirebaseMessaging.instance.deleteToken();

    // تنظيف الكاش والبيانات المحلية
    final cacheService = CacheService();
    await cacheService.clearAllCache();

    await prefs.remove('jwt_token');       // مطاعم
    await prefs.remove('miswak_jwt_token'); // مسواك
    await prefs.remove('taxi_jwt_token');   // تكسي
    await prefs.remove('taxi_monitoring_token');
    await prefs.remove('leader_zone_id');
    await prefs.remove('leader_zone_name');

    await prefs.remove('user_role');
    await prefs.remove('user_role');
    await prefs.remove('selectedAreaId');
    await prefs.remove('selectedAreaName');

    print("✅ [Auth] تم تسجيل الخروج بنجاح.");
  }

  // --- دوال للتوافق مع الكود القديم (Legacy Support) ---

  Future<String?> loginRestaurantOwner(String username, String password) async {
    return loginToServer(BEYTEI_URL, username, password);
  }

  Future<void> registerDeviceToken({int? areaId}) async {
    // هذه الدالة تستخدمها شاشة اختيار المنطقة للزوار
    // سنقوم بتسجيل التوكن في سيرفر المطاعم فقط
    String? fcmToken = await FirebaseMessaging.instance.getToken();
    if (fcmToken != null) {
      Map<String, dynamic> body = {
        'token': fcmToken,
        'platform': Platform.isAndroid ? 'android' : 'ios',
        if (areaId != null) 'area_id': areaId
      };

      // نرسل الطلب بدون توكن (للزوار) أو نتركه كما هو في السيرفر
      try {
        await http.post(
          Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/register-device'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode(body),
        );
      } catch (e) {
        print("Error registering guest token: $e");
      }
    }
  }
}


class TeamLeaderWallet {
  final double myBalance; // الرصيد المتاح
  final double liability; // الديون
  final double totalEarnings; // الأرباح الكلية (اختياري)

  TeamLeaderWallet({required this.myBalance, required this.liability, required this.totalEarnings});

  factory TeamLeaderWallet.fromJson(Map<String, dynamic> json) {
    // قراءة البيانات المسطحة القادمة من السيرفر
    return TeamLeaderWallet(
      myBalance: double.tryParse(json['wallet_balance'].toString()) ?? 0.0,
      liability: double.tryParse(json['liability'].toString()) ?? 0.0,
      totalEarnings: double.tryParse(json['total_earnings'].toString()) ?? 0.0,
    );
  }
}

class TeamLeaderChallenge {
  final int id;
  final String title;
  final String description;
  final String rewardAmount;
  final String type;
  final String iconUrl;

  TeamLeaderChallenge({
    required this.id,
    required this.title,
    required this.description,
    required this.rewardAmount,
    required this.type,
    required this.iconUrl,
  });

  factory TeamLeaderChallenge.fromJson(Map<String, dynamic> json) {
    return TeamLeaderChallenge(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      title: json['title'] ?? 'تحدي جديد',
      description: json['description'] ?? '',
      rewardAmount: json['reward_amount'] ?? '',
      type: json['type'] ?? 'general',
      iconUrl: json['icon_url'] ?? '',
    );
  }
}



class TeamLeaderRewardsScreen extends StatefulWidget {
  final String token;

  const TeamLeaderRewardsScreen({super.key, required this.token});

  @override
  State<TeamLeaderRewardsScreen> createState() => _TeamLeaderRewardsScreenState();
}

class _TeamLeaderRewardsScreenState extends State<TeamLeaderRewardsScreen> {
  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  TeamLeaderWallet? _wallet;
  List<TeamLeaderChallenge> _challenges = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if(!mounted) return;
    setState(() => _isLoading = true);
    try {
      // 1. جلب البيانات الحقيقية من السيرفر
      final data = await _apiService.getTeamLeaderRewards(widget.token);

      if (mounted) {
        setState(() {
          // 2. تعبئة المحفظة من البيانات المسطحة
          _wallet = TeamLeaderWallet.fromJson(data);

          // 3. تعبئة قائمة التحديات
          if (data['challenges'] != null) {
            final list = data['challenges'] as List;
            _challenges = list.map((e) => TeamLeaderChallenge.fromJson(e)).toList();
          } else {
            _challenges = [];
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("فشل تحميل البيانات: $e")));
      }
    }
  }

  // فتح الواتساب (لطلب الشحن أو التسوية)
  void _openWhatsAppRecharge() async {
    const phone = '9647854076931'; // رقم الواتساب الموحد
    final url = Uri.parse("https://wa.me/$phone?text=${Uri.encodeComponent('مرحباً، أنا تيم ليدر وأرغب بتسوية الحسابات أو شحن الرصيد.')}");
    if (await canLaunchUrl(url)) await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  Future<void> _handleChallengeAction(int id, String action) async {
    // تحديث الواجهة فوراً لإخفاء التحدي (Optimistic UI)
    final index = _challenges.indexWhere((c) => c.id == id);
    if (index == -1) return;

    final removedChallenge = _challenges[index];

    setState(() {
      _challenges.removeAt(index);
    });

    // إرسال الرد للسيرفر
    final success = await _apiService.respondToChallenge(widget.token, id, action);

    if (!success && mounted) {
      // في حال الفشل، نعيد التحدي للقائمة
      setState(() {
        _challenges.insert(index, removedChallenge);
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("فشل الاتصال، حاول مرة أخرى.")));
    } else {
      // في حال النجاح والقبول
      if(action == 'accept' && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم قبول التحدي! بالتوفيق 💪"), backgroundColor: Colors.green));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text("مكافآتي والرصيد", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.blueGrey),
            onPressed: _loadData,
          )
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // --- البطاقة الأولى: الرصيد المتاح (الأرباح) ---
            _buildWalletCard(
                title: "رصيدي (الأرباح)",
                amount: _wallet?.myBalance ?? 0.0,
                gradientColors: [const Color(0xFF1E3C72), const Color(0xFF2A5298)], // أزرق كحلي أنيق
                icon: Icons.account_balance_wallet,
                textColor: Colors.white,
                actionLabel: "سحب / شحن",
                onActionTap: _openWhatsAppRecharge
            ),

            const SizedBox(height: 15),

            // --- البطاقة الثانية: الديون (تظهر فقط إذا كانت > 0) ---
            if ((_wallet?.liability ?? 0) > 0)
              _buildWalletCard(
                  title: "في ذمتك (للمنصة)",
                  amount: _wallet?.liability ?? 0.0,
                  gradientColors: [Colors.orange.shade800, Colors.red.shade800], // برتقالي محمر للتحذير
                  icon: Icons.warning_amber_rounded,
                  textColor: Colors.white,
                  isLiability: true,
                  actionLabel: "تسديد الآن",
                  onActionTap: _openWhatsAppRecharge
              ),

            const SizedBox(height: 30),

            // --- قسم التحديات ---
            Row(
              children: [
                const Text(
                  "التحديات النشطة 🔥",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (_challenges.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                    child: Text("${_challenges.length} جديد", style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                  )
              ],
            ),
            const SizedBox(height: 15),

            // --- عرض التحديات ---
            if (_challenges.isEmpty)
              _buildEmptyState()
            else
              ..._challenges.map((challenge) => _buildChallengeCard(challenge)).toList(),
          ],
        ),
      ),
    );
  }

  // --- Widget: بطاقة المحفظة العصرية ---
  Widget _buildWalletCard({
    required String title,
    required double amount,
    required List<Color> gradientColors,
    required IconData icon,
    required Color textColor,
    bool isLiability = false,
    String? actionLabel,
    VoidCallback? onActionTap,
  }) {
    final format = NumberFormat('#,###', 'ar_IQ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: gradientColors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: gradientColors.last.withOpacity(0.4), blurRadius: 10, offset: const Offset(0, 5)),
        ],
      ),
      child: Stack(
        children: [
          // زخرفة خلفية خفيفة
          Positioned(
            right: -20, top: -20,
            child: Icon(icon, size: 100, color: Colors.white.withOpacity(0.1)),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(icon, color: Colors.white70, size: 24),
                      const SizedBox(width: 10),
                      Text(title, style: TextStyle(color: textColor.withOpacity(0.9), fontSize: 16, fontWeight: FontWeight.w600)),
                    ],
                  ),

                  // زر الإجراء الصغير (شحن/تسديد)
                  if (actionLabel != null)
                    InkWell(
                      onTap: onActionTap,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            Text(actionLabel, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_forward_ios, size: 10, color: Colors.white)
                          ],
                        ),
                      ),
                    )
                ],
              ),

              const SizedBox(height: 25),

              Text(
                "${format.format(amount)} د.ع",
                style: TextStyle(color: textColor, fontSize: 32, fontWeight: FontWeight.bold),
              ),

              if (isLiability)
                Padding(
                  padding: const EdgeInsets.only(top: 5.0),
                  child: const Text(
                    "يرجى تسويتهاعند الوصول الى 50 الف ",
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Widget: بطاقة التحدي التفاعلية ---
  Widget _buildChallengeCard(TeamLeaderChallenge challenge) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 10, offset: const Offset(0, 5))],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // أيقونة التحدي
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.emoji_events, color: Colors.amber, size: 30),
                ),
                const SizedBox(width: 15),

                // تفاصيل التحدي
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(challenge.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 5),
                      Text(challenge.description, style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.4)),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green.shade100),
                        ),
                        child: Text(
                          "المكافأة: ${challenge.rewardAmount}",
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.green.shade700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // أزرار التحكم (قبول / تجاهل)
          Container(
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(20), bottomRight: Radius.circular(20)),
              border: Border(top: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => _handleChallengeAction(challenge.id, 'ignore'),
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15), foregroundColor: Colors.grey),
                    child: const Text("تجاهل"),
                  ),
                ),
                Container(width: 1, height: 30, color: Colors.grey.shade300),
                Expanded(
                  child: TextButton(
                    onPressed: () => _handleChallengeAction(challenge.id, 'accept'),
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15), foregroundColor: const Color(0xFF1E3C72)),
                    child: const Text("قبول التحدي", style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Widget: حالة فارغة ---
  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(40),
      alignment: Alignment.center,
      child: Column(
        children: [
          Icon(Icons.check_circle_outline, size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 15),
          Text("لا توجد تحديات حالياً", style: TextStyle(color: Colors.grey.shade500, fontSize: 16)),
          Text("أنت مسيطر على الوضع! 🦁", style: TextStyle(color: Colors.grey.shade400, fontSize: 12)),
        ],
      ),
    );
  }
}









class NetworkErrorWidget extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const NetworkErrorWidget({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.wifi_off_rounded, size: 80, color: Colors.grey.shade400),
            const SizedBox(height: 24),
            Text('حدث خطأ في الشبكة', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(message, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.grey.shade600), textAlign: TextAlign.center),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('إعادة المحاولة'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                textStyle: const TextStyle(fontSize: 16, fontFamily: 'Tajawal', fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FoodCard extends StatelessWidget {
  final FoodItem food;
  final bool isMarket;

  const FoodCard({super.key, required this.food, this.isMarket = false});

  @override
  Widget build(BuildContext context) {
    final bool canOrder = food.isDeliverable && food.isProductAvailable;

    // 🔥 التعديل الأهم: نستخدم Consumer2 لربط شاشة المنيو بالسلة لمعرفة الحد الأقصى للخصم
    return Consumer2<PremiumCampaignProvider, CartProvider>(
        builder: (context, premium, cart, child) {

          // 🔥 تمرير cart.items لكي يتعرف على هل تجاوزنا الحد الأقصى أم لا
          final priceData = premium.calculateItemPrice(food, food.categoryId, cartItems: cart.items);
          final bool hasPremiumDiscount = priceData['has_discount'] ?? false;

          // استخراج الأسعار (تكون مقربة تلقائياً، وتعود للسعر الحقيقي إذا نفد الحد الأقصى)
          final double itemNewPrice = priceData['new_price'] ?? food.finalPrice;
          final double itemOldPrice = priceData['old_price'] ?? food.finalPrice;

          return GestureDetector(
            onTap: () {
              if (canOrder) {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (context) => FoodItemBottomSheet(foodItem: food, isMarket: isMarket),
                );
              } else {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailScreen(foodItem: food)));
              }
            },
            child: Opacity(
              opacity: canOrder ? 1.0 : 0.5,
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 15),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(bottom: BorderSide(color: Color(0xFFEEEEEE), width: 1)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                food.name,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (!canOrder) ...[
                                const SizedBox(height:5),
                                Text('غير متوفر حالياً',style:TextStyle(color:Colors.red.shade700,fontWeight:FontWeight.bold,fontSize:12)),
                              ],
                              if (food.description.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  food.description,
                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                              const SizedBox(height: 12),

                              // 🔥🔥🔥 نظام عرض الأسعار المشطوبة 🔥🔥🔥
                              if (hasPremiumDiscount && itemOldPrice != itemNewPrice) ...[
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(4)),
                                      child: Text(
                                        '${NumberFormat('#,###', 'ar_IQ').format(itemNewPrice)} د.ع',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${NumberFormat('#,###', 'ar_IQ').format(itemOldPrice)} د.ع',
                                      style: TextStyle(
                                          decoration: TextDecoration.lineThrough,
                                          color: Colors.grey.shade500,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600
                                      ),
                                    ),
                                  ],
                                ),
                              ] else if (hasPremiumDiscount && itemOldPrice == itemNewPrice) ...[
                                // إذا كان الخصم ثابت أو هدية نعرض السعر العادي مع شارة
                                Row(
                                  children: [
                                    Text(
                                      food.formattedPrice,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(4), border: Border.all(color: Colors.red.shade100)),
                                      child: Text(priceData['badge_text'] ?? '', style: TextStyle(color: Colors.red.shade700, fontSize: 10, fontWeight: FontWeight.bold)),
                                    )
                                  ],
                                ),
                              ] else ...[
                                Text(
                                  food.formattedPrice,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),

                      Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10, right: 10),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: CachedNetworkImage(
                                imageUrl: food.imageUrl,
                                width: 110,
                                height: 110,
                                // Prevent full-resolution market photos from filling memory.
                                memCacheWidth: 320,
                                memCacheHeight: 320,
                                fit: BoxFit.cover,
                                placeholder: (context, url) => Shimmer.fromColors(
                                  baseColor: Colors.grey[300]!, highlightColor: Colors.grey[100]!,
                                  child: Container(color: Colors.white, width: 110, height: 110),
                                ),
                              ),
                            ),
                          ),
                          if (!canOrder)
                            Positioned(
                              top: 0, bottom: 10, left: 0, right: 10,
                              child: Container(
                                decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), borderRadius: BorderRadius.circular(12)),
                                child: const Center(child: Text('غير متاح', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
                              ),
                            ),

                          // زر الإضافة العائم
                          Positioned(
                            bottom: 0,
                            left: 0,
                            child: InkWell(
                              onTap: canOrder ? () => showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor: Colors.transparent,
                                  builder: (context) => FoodItemBottomSheet(foodItem: food, isMarket: isMarket)
                              ) : null,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 4)],
                                ),
                                child: Icon(Icons.add_circle, color: canOrder ? Theme.of(context).primaryColor : Colors.grey, size: 38),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
    );
  }
}


class HorizontalRestaurantCard extends StatelessWidget {
  final Restaurant restaurant;
  const HorizontalRestaurantCard({super.key, required this.restaurant});

  @override
  Widget build(BuildContext context) {
    // 1. Check if it's available (within region + open)
    final bool isDeliverable = restaurant.isDeliverable;
    final bool isOpen = restaurant.isOpen;
    final bool canOrder = isDeliverable && isOpen;

    return GestureDetector(
      // 2. Update onTap
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => MenuScreen(restaurant: restaurant))),
        child: Opacity(
            opacity: 1.0, // 3. Remove opacity dimming
            child: Container(
                width: 100,
                margin: const EdgeInsets.only(left: 15),
                child: Column(children: [
                  Stack(alignment: Alignment.center, children: [
                    CircleAvatar(
                        radius: 40,
                        backgroundImage:
                        CachedNetworkImageProvider(restaurant.imageUrl),
                        backgroundColor: Colors.grey[200]),
                    // 4. Update Overlay
                    if (!isDeliverable) // Out of region
                      Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.5),
                              shape: BoxShape.circle),
                          child: const Center(
                              child: Text('خارج\nالتوصيل',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: Colors.white, fontSize: 12))))
                    else if (!isOpen) // Closed
                      Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.5),
                              shape: BoxShape.circle),
                          child: const Center(
                              child: Text('مغلق\nحالياً',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: Colors.white, fontSize: 12))))
                  ]),
                  const SizedBox(height: 8),
                  Text(restaurant.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 12))
                ]))));
  }

  // 5. Add helper function (copied from RestaurantCard)
  void _showClosedDialog(BuildContext context, Restaurant restaurant) {
    String title;
    String message;
    IconData icon;
    Color iconColor;

    if (!restaurant.isDeliverable) {
      // 1. Out of delivery zone
      title = "خارج منطقة التوصيل";
      message = "عذراً، هذا المطعم لا يوصل إلى منطقتك المحددة حالياً.";
      icon = Icons.location_off_outlined;
      iconColor = Colors.orange.shade700;
    } else if (!restaurant.isOpen) {
      // 2. In zone but closed
      title = "المطعم مغلق حالياً";
      message = "لا يستقبل المطعم طلبات الآن.\n\n"
          "الفتح القادم: ${restaurant.nextOpenLabel.isNotEmpty ? restaurant.nextOpenLabel : beyteiTime12(restaurant.autoOpenTime)}\n"
          "موعد الإغلاق المعتاد: ${beyteiTime12(restaurant.autoCloseTime)}";
      icon = Icons.store_mall_directory_outlined;
      iconColor = Colors.red.shade600;
    } else {
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(icon, color: iconColor, size: 28),
            const SizedBox(width: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(message, style: const TextStyle(fontSize: 16, height: 1.5)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text("حسناً",
                  style: TextStyle(fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }
}
// =======================================================================
// --- بطاقة المتجر (مطعم / مسواك) الشبكية ---
// =======================================================================
class RestaurantCard extends StatelessWidget {
  final Restaurant restaurant;
  const RestaurantCard({super.key, required this.restaurant});

  @override
  Widget build(BuildContext context) {
    final isOpen = restaurant.isOpen;
    final covered = restaurant.isDeliverable;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: const Color(0xFFE8EDF4)),
      ),
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => MenuScreen(restaurant: restaurant)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(flex: 3, child: Stack(fit: StackFit.expand, children: [
            CachedNetworkImage(
              imageUrl: restaurant.imageUrl,
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(color: const Color(0xFFF1F5F9)),
              errorWidget: (context, url, error) => Container(
                color: const Color(0xFFF1F5F9),
                child: const Icon(Icons.storefront_rounded, size: 34,
                    color: Color(0xFF95A7BD)),
              ),
            ),
            if (!isOpen)
              Positioned.fill(child: Container(color: Colors.white.withOpacity(0.23))),
            if (!isOpen || !covered)
              Positioned(top: 9, right: 9, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF26354B).withOpacity(0.89),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(!covered ? 'خارج التغطية' : 'مغلق حالياً',
                    style: const TextStyle(color: Colors.white,
                        fontSize: 10, fontWeight: FontWeight.w700)),
              )),
          ])),
          Expanded(flex: 2, child: Padding(
            padding: const EdgeInsets.fromLTRB(9, 8, 9, 9),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(restaurant.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14,
                        fontWeight: FontWeight.w800, color: Color(0xFF19283E))),
                const SizedBox(height: 7),
                Row(children: [
                  Container(width: 6, height: 6,
                      decoration: BoxDecoration(shape: BoxShape.circle,
                          color: isOpen && covered
                              ? const Color(0xFF21A67A) : const Color(0xFF9AA8B8))),
                  const SizedBox(width: 4),
                  Flexible(child: Text(isOpen && covered ? 'يستقبل الطلبات' :
                  (!covered ? 'تصفح فقط' : 'يفتح لاحقاً'),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10,
                          color: Color(0xFF67788C), fontWeight: FontWeight.w600))),
                ]),
              ],
            ),
          )),
        ]),
      ),
    );
  }
}

// =======================================================================
// --- بطاقة الوجبة المخفضة (ModernOfferCard) - متوافقة مع الشبكة ---
// =======================================================================

class OrderCard extends StatefulWidget {
  final Order order;
  final VoidCallback onStatusChanged;
  final bool isCompleted;
  final String? pickupCode;

  const OrderCard({
    super.key,
    required this.order,
    required this.onStatusChanged,
    this.isCompleted = false,
    this.pickupCode,
  });

  @override
  State<OrderCard> createState() => _OrderCardState();
}

class _OrderCardState extends State<OrderCard> {
  bool _isNotifyingDriver = false;

  // 🔥 دالة إشعار المندوب بتجهيز الطلب
  Future<void> _notifyDriverReady() async {
    setState(() => _isNotifyingDriver = true);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    try {
      final apiService = ApiService();
      final success = await apiService.notifyDriverOrderReady(widget.order.id);

      if (success && mounted) {
        showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              title: const Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green),
                  SizedBox(width: 10),
                  Text("تم إرسال الإشعار", style: TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              content: Text("تم إرسال إشعار للكابتن (${widget.order.driverName}) للتوجه إليك واستلام الطلب."),
              actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("حسناً"))],
            ));
      }
    } catch (e) {
      if (mounted) scaffoldMessenger.showSnackBar(SnackBar(content: Text(e.toString().replaceAll("Exception: ", "")), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isNotifyingDriver = false);
    }
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    if (phoneNumber.isEmpty || phoneNumber == 'N/A') return;
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(launchUri)) await launchUrl(launchUri);
  }

  // تصميم عصري لحالات الطلب
  Map<String, dynamic> _getStatusDetails(String status) {
    switch (status.toLowerCase()) {
      case 'processing':
      case 'pending':
        return {'text': 'جاري البحث عن مندوب ⏳', 'color': Colors.orange.shade700, 'icon': Icons.search, 'bgColor': Colors.orange.shade50};
      case 'driver-assigned':
      case 'accepted':
        return {'text': 'المندوب في الطريق إليك 🛵', 'color': Colors.blue.shade700, 'icon': Icons.check_circle_outline, 'bgColor': Colors.blue.shade50};
      case 'picked_up':
      case 'out-for-delivery':
        return {'text': 'تم استلام الطلب من المطعم 🚀', 'color': Colors.teal.shade700, 'icon': Icons.delivery_dining, 'bgColor': Colors.teal.shade50};
      case 'completed':
      case 'delivered':
        return {'text': 'تم التوصيل للزبون 🎉', 'color': Colors.green.shade700, 'icon': Icons.check_circle, 'bgColor': Colors.green.shade50};
      case 'cancelled':
      case 'failed':
      case 'trash':
        return {'text': 'تم إلغاء الطلب ❌', 'color': Colors.red.shade700, 'icon': Icons.cancel, 'bgColor': Colors.red.shade50};
      default:
        return {'text': status, 'color': Colors.grey.shade700, 'icon': Icons.info_outline, 'bgColor': Colors.grey.shade100};
    }
  }

  @override
  Widget build(BuildContext context) {
    final formatter = DateFormat('yyyy-MM-dd – hh:mm a', 'ar');
    final formattedDate = formatter.format(widget.order.dateCreated.toLocal());

    bool isFinished = ['completed', 'cancelled', 'refunded', 'failed', 'trash', 'picked_up', 'out-for-delivery', 'delivered'].contains(widget.order.status.toLowerCase());
    bool hasDriver = widget.order.driverName != null && widget.order.driverName!.isNotEmpty;
    bool isCancelled = widget.order.status.toLowerCase() == 'cancelled';

    final statusDetails = _getStatusDetails(widget.order.status);

    return Card(
      elevation: 3,
      margin: const EdgeInsets.only(bottom: 15),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: isCancelled ? BorderSide(color: Colors.red.shade200, width: 1.5) : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. الرأس (تاريخ ورقم الطلب)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                      color: isCancelled ? Colors.grey.shade300 : Colors.teal.shade600,
                      borderRadius: BorderRadius.circular(8)
                  ),
                  child: Text("#${widget.order.id}", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                ),
                Text(formattedDate, style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
            const Divider(height: 25),

            // 2. تفاصيل الزبون (تم إخفاء رقم الهاتف)
            Row(
              children: [
                CircleAvatar(backgroundColor: isCancelled ? Colors.grey.shade300 : Colors.teal.shade50, child: Icon(Icons.person, color: isCancelled ? Colors.grey : Colors.teal)),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.order.customerName, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, decoration: isCancelled ? TextDecoration.lineThrough : null)),
                      const SizedBox(height: 4),
                      Text("العنوان: ${widget.order.address}", style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),

            // 3. محتويات الطلب
            Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(8)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: widget.order.lineItems.map((item) => Text("• ${item.quantity} x ${item.name}", style: const TextStyle(fontWeight: FontWeight.w500))).toList()
                )
            ),

            const SizedBox(height: 10),
            Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("المطلوب من المندوب:", style: TextStyle(color: Colors.grey, fontSize: 14)),
                  Text("${widget.order.total} د.ع", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isCancelled ? Colors.grey : Colors.green)),
                ]
            ),
            const SizedBox(height: 15),

            // 🔥🔥🔥 4. شريط الحالة والمندوب (تصميم سمائي عصري مع رقم الهاتف) 🔥🔥🔥
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: statusDetails['bgColor'],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: statusDetails['color'].withOpacity(0.3))
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // الجزء العلوي: حالة الطلب
                  Row(
                    children: [
                      Icon(statusDetails['icon'], color: statusDetails['color'], size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                            statusDetails['text'],
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: statusDetails['color'])
                        ),
                      ),

                      // زر الاتصال بالمندوب (دائري أخضر)
                      if (hasDriver && widget.order.driverPhone != null && widget.order.driverPhone!.isNotEmpty)
                        Container(
                          decoration: BoxDecoration(
                            color: isCancelled ? Colors.grey.shade300 : Colors.green.shade50,
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: Icon(Icons.call, color: isCancelled ? Colors.grey : Colors.green.shade700),
                            tooltip: "اتصال بالمندوب",
                            onPressed: () => _makePhoneCall(widget.order.driverPhone!),
                          ),
                        ),
                    ],
                  ),

                  // الجزء السفلي: بطاقة المندوب السمائية 💎 (تظهر فقط إذا وافق السائق)
                  if (hasDriver)
                    Container(
                      margin: const EdgeInsets.only(top: 12.0),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: isCancelled ? Colors.grey.shade200 : const Color(0xFFE3F2FD), // لون سمائي فاتح جداً
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: isCancelled ? Colors.grey.shade300 : const Color(0xFF90CAF9)), // إطار سمائي
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isCancelled ? Colors.grey.shade300 : const Color(0xFFBBDEFB),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.two_wheeler, size: 20, color: isCancelled ? Colors.grey : const Color(0xFF1565C0)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "الكابتن: ${widget.order.driverName}",
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: isCancelled ? Colors.grey : const Color(0xFF0D47A1), // أزرق كحلي
                                      decoration: isCancelled ? TextDecoration.lineThrough : null
                                  ),
                                ),
                                const SizedBox(height: 2),
                                // إضافة رقم الهاتف للسائق باحترافية
                                if (widget.order.driverPhone != null && widget.order.driverPhone!.isNotEmpty)
                                  Row(
                                    children: [
                                      Icon(Icons.phone_android, size: 12, color: isCancelled ? Colors.grey : const Color(0xFF1976D2)),
                                      const SizedBox(width: 4),
                                      Text(
                                        widget.order.driverPhone!,
                                        style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: isCancelled ? Colors.grey : const Color(0xFF1976D2),
                                            decoration: isCancelled ? TextDecoration.lineThrough : null
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            // 🔥 5. زر (تم تجهيز الطلب) يظهر فقط للمطعم عندما يكون الطلب قيد التنفيذ ولم يستلمه السائق بعد 🔥
            if (!isFinished && hasDriver && !['picked_up', 'out-for-delivery', 'delivered'].contains(widget.order.status.toLowerCase())) ...[
              const SizedBox(height: 15),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _isNotifyingDriver ? null : _notifyDriverReady,
                  icon: _isNotifyingDriver
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.notifications_active, color: Colors.white),
                  label: Text(_isNotifyingDriver ? "جاري الإرسال..." : "تم تجهيز الطلب - إرسال تنبيه للمندوب"),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo.shade600,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
                  ),
                ),
              )
            ],

            // كود التسليم (إن وجد)
            if (widget.pickupCode != null && !isFinished)
              Container(
                  margin: const EdgeInsets.only(top: 10),
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.amber.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.amber.shade200)),
                  child: Text("كود التسليم للمندوب: ${widget.pickupCode}", textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber.shade900, letterSpacing: 1.5))
              ),
          ],
        ),
      ),
    );
  }
}






class OrderHistoryCard extends StatelessWidget {
  final Order order;
  const OrderHistoryCard({super.key, required this.order});

  // دالة فتح الخريطة
  Future<void> _launchMaps(BuildContext context, String? lat, String? lng) async {
    if (lat == null || lng == null || lat.isEmpty || lng.isEmpty || lat == "0" || lng == "0") {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الإحداثيات غير متوفرة لهذا الطلب')),
        );
      }
      return;
    }
    try {
      final double latitude = double.parse(lat);
      final double longitude = double.parse(lng);
      if (context.mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => InAppMapScreen(
              latitude: latitude,
              longitude: longitude,
              title: 'موقع التوصيل',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('خطأ في تنسيق الإحداثيات.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final formatter = DateFormat('yyyy-MM-dd – hh:mm a', 'ar');
    final formattedDate = formatter.format(order.dateCreated.toLocal());
    final totalFormatted = NumberFormat('#,###', 'ar_IQ').format(double.tryParse(order.total) ?? 0);
    final statusInfo = order.statusDisplay;

    final bool hasCoordinates = (order.destinationLat != null && order.destinationLat!.isNotEmpty);

    // 🔥 تحديد هل الطلب نشط أم منتهي
    final bool isActive = !['completed', 'cancelled', 'refunded', 'failed', 'trash'].contains(order.status.toLowerCase());

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      elevation: 3,
      shadowColor: Colors.black.withOpacity(0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10)
                  ),
                  child: Text('طلب #${order.id}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Theme.of(context).primaryColor)),
                ),
                Text(formattedDate, style: TextStyle(color: Colors.grey.shade500, fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ),
            const Divider(height: 24),
            ...order.lineItems.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(6)),
                  child: Text('${item.quantity}×', style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w500))),
              ]),
            )).toList(),

            const Divider(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.location_on_outlined, color: Colors.grey.shade400, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: hasCoordinates
                      ? InkWell(
                    onTap: () => _launchMaps(context, order.destinationLat, order.destinationLng),
                    child: Text(
                      "تم تحديد الموقع (اضغط للعرض)",
                      style: TextStyle(
                        color: Theme.of(context).primaryColor,
                        decoration: TextDecoration.underline,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  )
                      : Text(order.address, style: TextStyle(color: Colors.grey.shade700)),
                ),
              ],
            ),

            const Divider(height: 24),

            // 🔥🔥🔥 عرض السعر المشطوب والإجمالي بعد الخصم (نفس تصميم المنيو) 🔥🔥🔥
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('الإجمالي', style: TextStyle(color: Colors.grey.shade600, fontSize: 15)),

                if (order.discountAmount > 0)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // السعر النهائي بعد الخصم
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(4)),
                        child: Text(
                          '$totalFormatted د.ع',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // السعر الأصلي مشطوب
                      Text(
                        '${NumberFormat('#,###', 'ar_IQ').format(order.originalTotal)} د.ع',
                        style: TextStyle(
                            decoration: TextDecoration.lineThrough,
                            color: Colors.grey.shade500,
                            fontSize: 14,
                            fontWeight: FontWeight.w600
                        ),
                      ),
                    ],
                  )
                else
                // في حال لم يكن هناك خصم
                  Text('$totalFormatted د.ع', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ],
            ),

            const SizedBox(height: 16),

            // 🔥🔥🔥 الزر الاحترافي للتتبع بدلاً من النص للطلبات النشطة 🔥🔥🔥
            if (isActive)
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => OrderTrackingScreen(order: order), // افتح شاشة التتبع
                      ),
                    );
                  },
                  icon: const Icon(Icons.track_changes, color: Colors.white),
                  label: Text(
                    "تتبع الطلب - ${statusInfo['text']}",
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade600, // لون مميز للطلبات النشطة
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 2,
                  ),
                ),
              )
            else
            // النص العادي للطلبات المنتهية (تم التوصيل/ملغى)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: statusInfo['color'].withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12)
                ),
                child: Row(
                  children: [
                    Icon(statusInfo['icon'], color: statusInfo['color'], size: 22),
                    const SizedBox(width: 10),
                    Text('الحالة:', style: TextStyle(fontSize: 14, color: Colors.grey.shade700)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        statusInfo['text'],
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: statusInfo['color']),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}class TeamLeaderOrderCard extends StatefulWidget {
  final UnifiedDeliveryOrder order;
  final String token;
  final VoidCallback onActionComplete;

  const TeamLeaderOrderCard({
    super.key,
    required this.order,
    required this.token,
    required this.onActionComplete,
  });

  @override
  State<TeamLeaderOrderCard> createState() => _TeamLeaderOrderCardState();
}

class _TeamLeaderOrderCardState extends State<TeamLeaderOrderCard> {
  bool _isLoading = false;
  final ApiService _apiService = ApiService();

  // عرض التفاصيل (محدث ومحسن)
  void _showOrderDetails(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          builder: (_, controller) => Container(
            padding: const EdgeInsets.all(20),
            child: ListView(
              controller: controller,
              children: [
                Center(child: Container(width: 50, height: 5, margin: const EdgeInsets.only(bottom: 15), decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10)))),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("تفاصيل الطلب #${widget.order.id}", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    Text(widget.order.sourceType == 'market' ? "🛒 مسواك" : "🍔 مطعم", style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.bold)),
                  ],
                ),
                const Divider(height: 25),
                // قائمة المنتجات
                if (widget.order.lineItems.isNotEmpty)
                  ...widget.order.lineItems.map((item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Row(
                      children: [
                        Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(8)), child: Text("${item['quantity']}x", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue))),
                        const SizedBox(width: 12),
                        Expanded(child: Text(item['name'] ?? '', style: const TextStyle(fontSize: 16))),
                        Text("${NumberFormat('#,###').format(double.tryParse(item['total'].toString()) ?? 0)} د.ع", style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  )).toList()
                else
                  Center(child: Text(widget.order.itemsSummary.isNotEmpty ? widget.order.itemsSummary : "لا توجد تفاصيل إضافية")),
                const Divider(height: 25),
                // الملخص المالي
                _buildSummaryRow("سعر الطلب:", widget.order.orderTotal),
                const SizedBox(height: 8),
                _buildSummaryRow("سعر التوصيل:", widget.order.deliveryFee),
                const Divider(height: 20),
                _buildSummaryRow("الإجمالي الكلي:", widget.order.orderTotal + widget.order.deliveryFee, isBold: true, color: Colors.green),
                const SizedBox(height: 20),

                // معلومات السائق في التفاصيل
                if (widget.order.driverName != null && widget.order.driverName!.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(10)),
                    child: Row(
                      children: [
                        const Icon(Icons.delivery_dining, color: Colors.blue),
                        const SizedBox(width: 10),
                        Expanded(child: Text("المندوب: ${widget.order.driverName}", style: const TextStyle(fontWeight: FontWeight.bold))),
                        if (widget.order.driverPhone != null && widget.order.driverPhone!.isNotEmpty)
                          IconButton(icon: const Icon(Icons.phone, color: Colors.green), onPressed: () => _makePhoneCall(widget.order.driverPhone!)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () => Navigator.pop(ctx), style: ElevatedButton.styleFrom(backgroundColor: Colors.grey[200], foregroundColor: Colors.black), child: const Text("إغلاق"))),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSummaryRow(String label, double amount, {bool isBold = false, Color? color}) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: TextStyle(fontSize: 16, fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
      Text("${NumberFormat('#,###').format(amount)} د.ع", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color ?? Colors.black)),
    ]);
  }

  // 🔥 زر الطوارئ للتيم ليدر (إعادة الإرسال اليدوي)
  Future<void> _emergencyDispatch() async {
    setState(() => _isLoading = true);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    try {
      final response = await http.post(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/manual-dispatch-taxi'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Content-Type': 'application/json'
        },
        body: json.encode({'order_id': widget.order.id}),
      );

      if (response.statusCode == 200) {
        if (mounted) {
          showDialog(context: context, builder: (ctx) => AlertDialog(
            title: const Text("تم الإرسال 👮‍♂️"),
            content: const Text("تم إرسال إشارة الطوارئ لسيرفر التكسي بنجاح."),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("حسناً"))],
          ));
          widget.onActionComplete();
        }
      } else {
        throw Exception("فشل الإرسال اليدوي");
      }
    } catch (e) {
      if (mounted) scaffoldMessenger.showSnackBar(SnackBar(content: Text("خطأ: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    if (phoneNumber.isEmpty) return;
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(launchUri)) await launchUrl(launchUri);
  }

  // دالة مساعدة للحصول على تفاصيل الحالة بشكل عصري
  Map<String, dynamic> _getStatusDetails(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
      case 'processing':
        return {'text': 'جاري البحث عن سائق ⏳', 'color': Colors.orange.shade700, 'icon': Icons.search, 'bgColor': Colors.orange.shade50};
      case 'accepted':
      case 'driver-assigned':
        return {'text': 'تم القبول (في الطريق للمصدر)', 'color': Colors.blue.shade700, 'icon': Icons.check_circle_outline, 'bgColor': Colors.blue.shade50};
      case 'at_store':
        return {'text': 'الكابتن وصل للمصدر 📍', 'color': Colors.indigo.shade700, 'icon': Icons.storefront, 'bgColor': Colors.indigo.shade50};
      case 'picked_up':
      case 'out-for-delivery':
        return {'text': 'تم الاستلام (في الطريق للزبون) 🛵', 'color': Colors.teal.shade700, 'icon': Icons.delivery_dining, 'bgColor': Colors.teal.shade50};
      case 'completed':
      case 'delivered':
        return {'text': 'تم التوصيل بنجاح 🎉', 'color': Colors.green.shade700, 'icon': Icons.check_circle, 'bgColor': Colors.green.shade50};
      case 'cancelled':
      case 'failed':
      case 'refunded':
      case 'trash':
        return {'text': 'تم الإلغاء ❌', 'color': Colors.red.shade700, 'icon': Icons.cancel, 'bgColor': Colors.red.shade50};
      default:
        return {'text': status, 'color': Colors.grey.shade700, 'icon': Icons.info_outline, 'bgColor': Colors.grey.shade100};
    }
  }

  @override
  Widget build(BuildContext context) {
    Color sourceTypeColor = Colors.blue;
    IconData sourceTypeIcon = Icons.info;
    if (widget.order.sourceType == 'restaurant') { sourceTypeColor = Colors.orange; sourceTypeIcon = Icons.restaurant; }
    else if (widget.order.sourceType == 'market') { sourceTypeColor = Colors.purple; sourceTypeIcon = Icons.shopping_basket; }

    bool isActive = !['completed', 'delivered', 'cancelled', 'refunded', 'failed', 'trash'].contains(widget.order.status.toLowerCase());

    // جلب تفاصيل الحالة العصرية
    final statusDetails = _getStatusDetails(widget.order.status);
    final bool isCancelled = widget.order.status.toLowerCase() == 'cancelled';

    double grandTotal = widget.order.orderTotal + widget.order.deliveryFee;

    // تحويل التاريخ
    final DateTime date = DateTime.fromMillisecondsSinceEpoch(widget.order.dateCreated * 1000);
    final String formattedDate = DateFormat('yyyy-MM-dd', 'ar').format(date);
    final String formattedTime = DateFormat('hh:mm a', 'ar').format(date);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            // 1. صف التاريخ والوقت
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formattedDate, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                Text(formattedTime, style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 5),

            // 2. الرأس (الرقم والسعر)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Chip(
                  avatar: Icon(sourceTypeIcon, size: 16, color: Colors.white),
                  label: Text("#${widget.order.id}"),
                  backgroundColor: isCancelled ? Colors.grey : sourceTypeColor, // تبهيت اللون إذا ألغي
                  labelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                        "${NumberFormat('#,###').format(grandTotal)} د.ع",
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: isCancelled ? Colors.grey : Colors.green,
                            decoration: isCancelled ? TextDecoration.lineThrough : null // شطب السعر إذا ألغي
                        )
                    ),
                    Text("توصيل: ${NumberFormat('#,###').format(widget.order.deliveryFee)}", style: TextStyle(fontSize: 10, color: Colors.grey[600])),
                  ],
                ),
              ],
            ),
            const Divider(),

            // 3. العناوين
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text("من: ${widget.order.pickupName}", style: TextStyle(fontWeight: FontWeight.bold, color: isCancelled ? Colors.grey : Colors.black)),
              subtitle: Text("إلى: ${widget.order.destinationAddress}", maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: IconButton(icon: Icon(Icons.phone, color: isCancelled ? Colors.grey : Colors.green), onPressed: () => _makePhoneCall(widget.order.customerPhone)),
            ),

            // 🔥 4. عرض معلومات المندوب (احترافي ودائم الظهور إن وجد) 🔥
            if (widget.order.driverName != null && widget.order.driverName!.isNotEmpty)
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                    color: isCancelled ? Colors.grey.shade100 : Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: isCancelled ? Colors.grey.shade300 : Colors.amber.shade200)
                ),
                child: Row(
                  children: [
                    Icon(Icons.motorcycle, color: isCancelled ? Colors.grey : Colors.orange),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("الكابتن المستلم:", style: TextStyle(fontSize: 10, color: Colors.grey)),
                          Text(widget.order.driverName!, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: isCancelled ? Colors.grey : Colors.black)),
                        ],
                      ),
                    ),
                    if (widget.order.driverPhone != null && widget.order.driverPhone!.isNotEmpty)
                      IconButton(
                        icon: Icon(Icons.call, color: isCancelled ? Colors.grey : Colors.green),
                        onPressed: () => _makePhoneCall(widget.order.driverPhone!),
                        tooltip: "اتصل بالسائق",
                      ),
                  ],
                ),
              ),

            const SizedBox(height: 10),

            // 🔥🔥🔥 5. منطقة التحكم الآلي والحالة العصرية 🔥🔥🔥
            Column(
              children: [
                // زر التفاصيل (دائماً موجود)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.list_alt, size: 18),
                    label: const Text("عرض التفاصيل"),
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: BorderSide(color: Colors.grey.shade300),
                        foregroundColor: Colors.black87
                    ),
                    onPressed: () => _showOrderDetails(context),
                  ),
                ),

                const SizedBox(height: 8),

                // شريط الحالة الآلي (العصري)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: statusDetails['bgColor'],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: statusDetails['color'].withOpacity(0.5))
                  ),
                  child: Row(
                    children: [
                      Icon(statusDetails['icon'], color: statusDetails['color']),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("الحالة الحالية:", style: TextStyle(fontSize: 10, color: Colors.grey)),
                            Text(
                                statusDetails['text'],
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: statusDetails['color']
                                )
                            ),
                          ],
                        ),
                      ),

                      // زر التدخل (طوارئ) - يظهر فقط إذا لم يكن هناك سائق والطلب ما زال معلقاً
                      if ((widget.order.driverName == null || widget.order.driverName!.isEmpty) && isActive && !isCancelled)
                        IconButton(
                          icon: _isLoading
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.refresh, color: Colors.orange),
                          tooltip: "إعادة إرسال الطلب (طوارئ)",
                          onPressed: _isLoading ? null : _emergencyDispatch,
                        )
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _data;
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final token = Provider.of<AuthProvider>(context, listen: false).token;
    if (token == null) return;
    try {
      final data = await _apiService.getWalletData(token);
      if (mounted) setState(() { _data = data; _isLoading = false; });
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // فتح الواتساب للشحن
  void _openWhatsAppRecharge() async {
    const phone = '9647854076931'; // الرقم الدولي
    const message = 'مرحباً، أرغب بشحن رصيد محفظتي في منصة بيتي.';
    final url = Uri.parse("https://wa.me/$phone?text=${Uri.encodeComponent(message)}");
    if (await canLaunchUrl(url)) await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  // شراء الإشعار
  void _showBuyNotificationDialog() {
    final TextEditingController _textController = TextEditingController();
    final balance = _data?['wallet_balance'] ?? 0;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Row(children: [Icon(Icons.campaign, color: Colors.orange), SizedBox(width: 10), Text("إعلان للمنطقة")]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("أرسل إشعاراً لجميع المستخدمين في منطقتك لزيادة مبيعاتك! 🚀", style: TextStyle(fontSize: 13, color: Colors.grey)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(10)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("تلفة الخدمة:", style: TextStyle(fontWeight: FontWeight.bold)),
                  const Text("5,000 د.ع", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _textController,
              decoration: const InputDecoration(
                hintText: "اكتب نص العرض هنا... (مثال: خصم 20% اليوم فقط!)",
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            if (balance < 5000)
              Padding(
                padding: const EdgeInsets.only(top: 10.0),
                child: Text("رصيدك الحالي ($balance د.ع) غير كافي.", style: const TextStyle(color: Colors.red, fontSize: 12)),
              )
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            onPressed: balance < 5000 ? null : () async {
              Navigator.pop(ctx);
              _processPurchase(_textController.text);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text("شراء وإرسال"),
          )
        ],
      ),
    );
  }

  Future<void> _processPurchase(String text) async {
    if(text.isEmpty) return;
    final token = Provider.of<AuthProvider>(context, listen: false).token!;
    // إظهار تحميل
    showDialog(context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator()));

    try {
      await _apiService.buyNotification(token, text);
      if(mounted) {
        Navigator.pop(context); // غلق التحميل
        _loadData(); // تحديث الرصيد
        showDialog(context: context, builder: (_) => AlertDialog(
          title: const Text("تم بنجاح! 🎉"),
          content: const Text("تم استلام طلبك وخصم المبلغ. سيتم إرسال الإشعار للمستخدمين بعد المراجعة السريعة."),
          actions: [TextButton(onPressed: ()=>Navigator.pop(context), child: const Text("تم"))],
        ));
      }
    } catch(e) {
      if(mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: ${e.toString().replaceAll("Exception: ", "")}"), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = Provider.of<AuthProvider>(context).userRole; // owner or leader

    if (_isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final walletBalance = _data?['wallet_balance'] ?? 0;
    final totalEarnings = _data?['total_earnings'] ?? 0; // مبيعات المطعم
    final liability = _data?['liability'] ?? 0;
    final challenges = _data?['challenges'] as List? ?? [];

    return Scaffold(
      appBar: AppBar(title: const Text("محفظتي والأرباح"), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // بطاقة الأرباح (مبيعات المطعم)
            _buildCard(
              title: "إجمالي المبيعات (مكتملة)",
              amount: totalEarnings,
              color: Colors.green,
              icon: Icons.store,
              subtitle: "جميع الطلبات التي قمت بتجهيزها",
            ),
            const SizedBox(height: 15),

            // بطاقة الرصيد (القابل للشحن)
            _buildCard(
                title: "رصيدي الحالي",
                amount: walletBalance,
                color: const Color(0xFF1E3C72),
                icon: Icons.account_balance_wallet,
                subtitle: "رصيد الخدمات والمكافآت",
                action: ElevatedButton.icon(
                  onPressed: _openWhatsAppRecharge,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text("شحن رصيد"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF1E3C72),
                    elevation: 0,
                  ),
                )
            ),
            const SizedBox(height: 15),

            // بطاقة الديون (في الذمة)
            if (liability > 0)
              _buildCard(
                title: "مستحقات للمنصة (في ذمتك)",
                amount: liability,
                color: Colors.red.shade700,
                icon: Icons.warning_amber_rounded,
                subtitle: "يرجى تسديدها لتجنب إيقاف الحساب",
              ),

            const SizedBox(height: 25),

            // زر خدمة الإشعار المدفوع (للمطاعم)
            if (role == 'owner') ...[
              const Text("🚀 خدمات التسويق", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              InkWell(
                onTap: _showBuyNotificationDialog,
                child: Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [Colors.orange.shade400, Colors.deepOrange]),
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [BoxShadow(color: Colors.orange.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                        child: const Icon(Icons.campaign, color: Colors.white, size: 28),
                      ),
                      const SizedBox(width: 15),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("أرسل إشعار للمنطقة", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                            Text("الوصول لجميع الزبائن بـ 5,000 د.ع", style: TextStyle(color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_ios, color: Colors.white70, size: 16),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 25),
            ],

            // قسم التحديات
            const Align(alignment: Alignment.centerRight, child: Text("التحديات والعروض 🔥", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            const SizedBox(height: 10),
            if (challenges.isEmpty)
              const Center(child: Padding(padding: EdgeInsets.all(20), child: Text("لا توجد تحديات نشطة حالياً")))
            else
              ...challenges.map((c) => _buildChallengeCard(c)).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildCard({required String title, required dynamic amount, required Color color, required IconData icon, String? subtitle, Widget? action}) {
    final format = NumberFormat('#,###', 'ar_IQ');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: color.withOpacity(0.4), blurRadius: 10, offset: const Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(icon, color: Colors.white70),
                  const SizedBox(width: 10),
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 16)),
                ],
              ),
              if (action != null) action,
            ],
          ),
          const SizedBox(height: 15),
          Text("${format.format(amount)} د.ع", style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
          if (subtitle != null) ...[
            const SizedBox(height: 5),
            Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ]
        ],
      ),
    );
  }

  Widget _buildChallengeCard(dynamic challenge) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: ListTile(
        leading: const CircleAvatar(backgroundColor: Colors.amber, child: Icon(Icons.emoji_events, color: Colors.white)),
        title: Text(challenge['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(challenge['description'] ?? ''),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8)),
          child: Text(challenge['reward_amount'] ?? '', style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.bold, fontSize: 12)),
        ),
      ),
    );
  }
}









class RatingDialog extends StatefulWidget {
  final int productId;
  const RatingDialog({super.key, required this.productId});
  @override
  State<RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<RatingDialog> {
  final _apiService = ApiService();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _reviewController = TextEditingController();
  double _rating = 3.0;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _submitReview() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final success = await _apiService.submitReview(productId: widget.productId, rating: _rating, review: _reviewController.text, author: _nameController.text, email: _emailController.text);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(success ? "شكراً لك، تم إرسال تقييمك بنجاح!" : "فشل إرسال التقييم."), backgroundColor: success ? Colors.green : Colors.red));
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("حدث خطأ: ${e.toString()}"), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("إضافة تقييم"),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(controller: _nameController, decoration: const InputDecoration(labelText: 'الاسم'), validator: (v) => v!.isEmpty ? 'الحقل مطلوب' : null),
            TextFormField(controller: _emailController, decoration: const InputDecoration(labelText: 'البريد الإلكتروني'), keyboardType: TextInputType.emailAddress, validator: (v) => v!.isEmpty ? 'الحقل مطلوب' : null),
            TextFormField(controller: _reviewController, decoration: const InputDecoration(labelText: 'ملاحظاتك'), maxLines: 3),
            const SizedBox(height: 20),
            RatingBar.builder(initialRating: _rating, minRating: 1, direction: Axis.horizontal, allowHalfRating: false, itemCount: 5, itemPadding: const EdgeInsets.symmetric(horizontal: 4.0), itemBuilder: (context, _) => const Icon(Icons.star, color: Colors.amber), onRatingUpdate: (rating) => setState(() => _rating = rating)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text("إلغاء")),
        ElevatedButton(onPressed: _isLoading ? null : _submitReview, child: _isLoading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text("إرسال")),
      ],
    );
  }
}

class ReviewCard extends StatelessWidget {
  final Review review;
  const ReviewCard({super.key, required this.review});
  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Expanded(child: Text(review.productName, style: const TextStyle(fontWeight: FontWeight.bold))),
            RatingBarIndicator(rating: review.rating.toDouble(), itemBuilder: (context, index) => const Icon(Icons.star, color: Colors.amber), itemCount: 5, itemSize: 16.0),
          ]),
          const Divider(),
          Text(review.content.isEmpty ? "لا يوجد تعليق." : review.content, style: TextStyle(color: Colors.grey.shade700)),
          const SizedBox(height: 8),
          Align(alignment: Alignment.bottomLeft, child: Text("${review.author} - ${DateFormat('yyyy/MM/dd').format(review.date)}", style: const TextStyle(fontSize: 12, color: Colors.grey))),
        ]),
      ),
    );
  }
}


// (الصق هذا بدلاً من ShimmerHomeScreen القديم)
class ShimmerHorizontalRestaurantCard extends StatelessWidget {
  const ShimmerHorizontalRestaurantCard({super.key});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 100, margin: const EdgeInsets.only(left: 15),
      child: Column(children: [const CircleAvatar(radius: 40, backgroundColor: Colors.white), const SizedBox(height: 8), Container(height: 10, width: 70, color: Colors.white)]),
    );
  }
}

class ShimmerRestaurantCard extends StatelessWidget {
  const ShimmerRestaurantCard({super.key});
  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!, highlightColor: Colors.grey[100]!,
      child: Card(
        clipBehavior: Clip.antiAlias, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(flex: 3, child: Container(color: Colors.white)),
          Expanded(flex: 2, child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.center, children: [
              Column(children: [Container(height: 12, width: 100, color: Colors.white), const SizedBox(height: 4), Container(height: 12, width: 70, color: Colors.white)]),
              Container(height: 30, width: 100, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20))),
            ]),
          )),
        ]),
      ),
    );
  }
}


class ShimmerFoodCard extends StatelessWidget {
  const ShimmerFoodCard({super.key});
  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!, highlightColor: Colors.grey[100]!,
      child: Container(
        width: 180, margin: const EdgeInsets.only(left: 15),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(height: 140, width: double.infinity, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20))),
          const SizedBox(height: 10),
          Container(height: 15, width: 120, color: Colors.white),
          const SizedBox(height: 10),
          Container(height: 15, width: 60, color: Colors.white),
          const Spacer(),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Container(height: 20, width: 70, color: Colors.white),
            Container(height: 40, width: 40, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
          ]),
          const SizedBox(height: 5),
        ]),
      ),
    );
  }
}

// =======================================================================
// --- MAIN APP ENTRY POINT & WRAPPERS ---
// =======================================================================
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  runApp(const RestaurantModule());
}

// =======================================================================
// 🔄 خدمة التحديث الصامت للموقع عند الدخول/العودة (ضعها قبل الكلاس)
// =======================================================================
class BackgroundLocationRefresher {
  static Future<void> silentRefresh() async {
    try { await DeliveryLocationSession.warmUp(force: true); } catch (_) {}
  }
}

// =========================================================
// 🎡 كلاس رسم عجلة الحظ برمجياً (Native CustomPaint)
// =========================================================
class FortuneWheelPainter extends CustomPainter {
  final List<String> items;
  FortuneWheelPainter({required this.items});

  @override
  void paint(Canvas canvas, Size size) {
    final double radius = size.width / 2;
    final Offset center = Offset(radius, radius);
    final double sweepAngle = (2 * pi) / items.length;

    for (int i = 0; i < items.length; i++) {
      // 1. رسم الشريحة (قطعة البيتزا)
      final paint = Paint()
        ..color = i.isEven ? const Color(0xFFFBC02D) : const Color(0xFF512DA8) // ألوان بيتي (أصفر وأرجواني)
        ..style = PaintingStyle.fill;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * sweepAngle,
        sweepAngle,
        true,
        paint,
      );

      // 2. رسم حدود بين الشرائح
      final borderPaint = Paint()
        ..color = Colors.white
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), i * sweepAngle, sweepAngle, true, borderPaint);

      // 3. رسم النصوص داخل كل شريحة
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(i * sweepAngle + (sweepAngle / 2));

      final textPainter = TextPainter(
        text: TextSpan(
          text: items[i],
          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Tajawal'),
        ),
        textDirection: TextDirection.rtl,
      );
      textPainter.layout();

      // إزاحة النص ليكون في طرف العجلة
      canvas.translate(radius * 0.6, -textPainter.height / 2);
      textPainter.paint(canvas, Offset.zero);
      canvas.restore();
    }

    // 4. رسم دائرة صغيرة في المركز
    final centerCirclePaint = Paint()..color = Colors.white;
    canvas.drawCircle(center, 15, centerCirclePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// =======================================================================
// --- MAIN APP ENTRY POINT & WRAPPERS ---
// =======================================================================

class RestaurantModule extends StatefulWidget {
  const RestaurantModule({super.key});

  @override
  State<RestaurantModule> createState() => _RestaurantModuleState();
}


class _RestaurantModuleState extends State<RestaurantModule> with WidgetsBindingObserver {
  StreamSubscription<RemoteMessage>? _menuPushSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeServices();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // تأكد أن هذه الدالة معرفة ومستمرة في ملفك
      BackgroundLocationRefresher.silentRefresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _menuPushSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initializeServices() async {
    await NotificationService.initialize();
    await FirebaseMessaging.instance.requestPermission();
    FirebaseMessaging.onMessageOpenedApp.listen(_handleBackgroundMessage);
    _menuPushSubscription = FirebaseMessaging.onMessage.listen((message) {
      if (BeyteiMenuCacheEvents.isMenuEvent(message.data)) {
        BeyteiMenuCacheEvents.handleForeground(message);
      }
    });
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null && BeyteiMenuCacheEvents.isMenuEvent(initial.data)) {
      await BeyteiMenuCacheEvents.invalidate(initial.data);
    }
    print("✅ Notification & Call Services Initialized");
  }

  Future<void> _handleBackgroundMessage(RemoteMessage message) async {
    print("🔔 [Background Message] Received: ${message.data}");
    if (BeyteiMenuCacheEvents.isMenuEvent(message.data)) {
      await BeyteiMenuCacheEvents.invalidate(message.data);
      if (BeyteiMenuCacheEvents.isMenuContentEvent(message.data)) {
        BeyteiMenuCacheEvents.announceMenuChange(
            int.tryParse(message.data['restaurant_id']?.toString() ?? '') ?? 0);
      }
      return;
    }

    if (message.data['type'] == 'voip_call') {
      // 🔥 1. استخراج البيانات الجديدة الخاصة بـ LiveKit من الإشعار
      final roomName = message.data['room_name'] ?? message.data['channel_name'] ?? '';
      final livekitUrl = message.data['livekit_url'] ?? 'wss://call.beytei.com';
      final token = message.data['token'] ?? ''; // يجب أن يرسلها السيرفر في Payload
      final driverName = message.data['driver_name'] ?? message.data['driverName'] ?? 'الكابتن';

      // 2. حفظ البيانات محلياً للاستخدام لاحقاً
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString('pending_call_room', roomName);
      await prefs.setString('pending_call_driver', driverName);
      await prefs.setString('pending_call_token', token);
      await prefs.setString('pending_call_url', livekitUrl);
      await prefs.setBool('has_pending_call', true);

      // 3. توجيه المستخدم إلى شاشة المكالمة المحدثة
      if (navigatorKey.currentState != null) {
        navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (context) => ActiveVoiceCallScreen(
              roomName: roomName,       // ✅ تم التعديل من channelName
              livekitUrl: livekitUrl,   // ✅ إضافة جديدة مطلوبة
              token: token,             // ✅ إضافة جديدة مطلوبة
              remoteName: driverName,
              onCallEnded: () {
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }
              },
            ),
          ),
        );
      }
    }
    else if (message.data['type'] == 'chat_message') {
      final orderId = message.data['order_id'];
      final driverName = message.data['sender_name'] ?? 'المندوب';

      await Future.delayed(const Duration(milliseconds: 500));

      if (navigatorKey.currentState != null && orderId != null) {
        navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (context) => CustomerChatPage(
              orderId: orderId.toString(),
              driverName: driverName,
              customerName: 'الزبون',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => NavigationProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => CustomerProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => RestaurantSettingsProvider()),
        ChangeNotifierProvider(create: (_) => DeliveryProvider()),
        ChangeNotifierProvider(create: (_) => DeliveryConfigProvider()),
        ChangeNotifierProvider(create: (_) => SmartWalletProvider()),
        ChangeNotifierProvider(create: (_) => PremiumCampaignProvider()),

        ChangeNotifierProxyProvider<AuthProvider, DashboardProvider>(
          create: (_) => DashboardProvider(),
          update: (_, auth, dashboard) {
            if (auth.isLoggedIn && dashboard != null && auth.token != null) {
              dashboard.fetchDashboardData(auth.token!, silent: true);
            }
            return dashboard!;
          },
        ),

        ChangeNotifierProxyProvider<AuthProvider, RestaurantSettingsProvider>(
          create: (_) => RestaurantSettingsProvider(),
          update: (_, auth, settings) {
            if (settings != null && auth.isLoggedIn && auth.token != null) {
              settings.fetchSettings(auth.token);
            } else if (settings != null && !auth.isLoggedIn) {
              settings.clearData();
            }
            return settings!;
          },
        ),

        ChangeNotifierProxyProvider<AuthProvider, RestaurantProductsProvider>(
          create: (_) => RestaurantProductsProvider(),
          update: (_, auth, products) {
            if (products != null && auth.isLoggedIn && auth.token != null) {
              products.fetchProducts(auth.token);
            } else if (products != null && !auth.isLoggedIn) {
              products.clearData();
            }
            return products!;
          },
        ),
      ],
      child: MaterialApp(
        navigatorKey: navigatorKey,
        title: 'Beytei Restaurants',
        theme: ThemeData(
            primarySwatch: Colors.teal,
            scaffoldBackgroundColor: const Color(0xFFF5F5F5),
            fontFamily: 'Tajawal',
            appBarTheme: const AppBarTheme(
                backgroundColor: Colors.white,
                elevation: 0.5,
                iconTheme: IconThemeData(color: Colors.black),
                titleTextStyle: TextStyle(
                    color: Colors.black,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Tajawal'
                )
            )
        ),
        debugShowCheckedModeBanner: false,
        home: const AuthWrapper(),
      ),
    );
  }
}

class MapLocationPicker extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;
  final String mapStyleUrl;

  const MapLocationPicker({
    super.key,
    this.initialLat,
    this.initialLng,
    this.mapStyleUrl = 'https://tiles.openfreemap.org/styles/liberty',
  });

  @override
  State<MapLocationPicker> createState() => _MapLocationPickerState();
}

class _MapLocationPickerState extends State<MapLocationPicker>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  ml.MapLibreMapController? _mapController;

  // النقطة الابتدائية العشوائية
  ml.LatLng _selectedPoint = ml.LatLng(32.5000, 45.8000);

  bool _isMapReady = false;
  bool _isLocating = false;
  bool _isSaving = false; // 🔥 حالة الانتظار عند الحفظ
  bool _autoLocated = false;
  bool _manualMode = false;
  bool _userChoseManual = false;
  bool _resumeLocationSettings = false;
  bool _hasAreaContext = false;

  double _currentZoom = 14.0;
  final double _minAllowedZoom = 16.0;

  AnimationController? _pulseController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // 🔥 إذا كان هناك موقع ابتدائي (محفوظ مسبقاً)، استخدمه
    if (widget.initialLat != null &&
        widget.initialLng != null &&
        widget.initialLat != 0.0 &&
        widget.initialLng != 0.0) {
      _selectedPoint = ml.LatLng(widget.initialLat!, widget.initialLng!);
      _hasAreaContext = true;
      _userChoseManual = true;
      _manualMode = true;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isMapReady && _mapController != null) {
          _mapController!.animateCamera(
              ml.CameraUpdate.newLatLngZoom(_selectedPoint, 17.0)
          );
        }
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkAreaAndSetFallback();
      });
    }

    _pulseController = AnimationController(
        vsync: this,
        duration: const Duration(seconds: 2)
    )..repeat();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseController?.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed && _resumeLocationSettings) {
      _resumeLocationSettings = false;
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) _tryAutoDetectLocation(fromSettings: true);
      });
    }
  }

  Future<void> _checkAreaAndSetFallback() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      int? areaId = prefs.getInt('selectedAreaId');

      if (areaId != null && [84, 85, 42, 36].contains(areaId)) {
        _moveToCity(areaId);
      } else {
        _showCitySelectionDialog();
      }
    } catch (e) {
      print("Error checking area: $e");
    }
  }

  void _moveToCity(int areaId) {
    ml.LatLng cityPoint;
    switch (areaId) {
      case 84: cityPoint = ml.LatLng(32.5055, 45.8247); break;
      case 85: cityPoint = ml.LatLng(32.9288, 44.7766); break;
      case 42: cityPoint = ml.LatLng(32.5385, 45.4190); break;
      case 36: cityPoint = ml.LatLng(32.90941, 45.06359); break;
      default: cityPoint = ml.LatLng(32.5000, 45.8000);
    }

    if (mounted) {
      setState(() {
        _selectedPoint = cityPoint;
        _hasAreaContext = true;
        _manualMode = true;
      });

      if (_isMapReady && _mapController != null) {
        _mapController!.animateCamera(
            ml.CameraUpdate.newLatLngZoom(cityPoint, 14.0)
        );
      }
    }
  }

  void _showCitySelectionDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => WillPopScope(
        onWillPop: () async => true,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.location_city, color: Colors.blue),
              SizedBox(width: 10),
              Text('أين تتواجد حالياً؟',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            ],
          ),
          content: const Text(
              'يرجى تحديد مدينتك لنوجه الخريطة بدقة إلى منطقتك.',
              style: TextStyle(color: Colors.grey)
          ),
          actionsPadding: const EdgeInsets.all(10),
          contentPadding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 15
          ),
          actions: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ElevatedButton(
                  onPressed: () => _saveAndMove(ctx, 84, "الكوت"),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade50,
                      foregroundColor: Colors.blue.shade800,
                      elevation: 0
                  ),
                  child: const Text("محافظة واسط - الكوت",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () => _saveAndMove(ctx, 85, "الصويرة"),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade50,
                      foregroundColor: Colors.blue.shade800,
                      elevation: 0
                  ),
                  child: const Text("قضاء الصويرة",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () => _saveAndMove(ctx, 42, "النعمانية"),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade50,
                      foregroundColor: Colors.blue.shade800,
                      elevation: 0
                  ),
                  child: const Text("قضاء النعمانية",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () => _saveAndMove(ctx, 36, "العزيزية"),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade50,
                      foregroundColor: Colors.blue.shade800,
                      elevation: 0
                  ),
                  child: const Text("قضاء العزيزية",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }

  Future<void> _saveAndMove(BuildContext ctx, int areaId, String areaName) async {
    Navigator.pop(ctx);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('selectedAreaId', areaId);
    await prefs.setString('selectedAreaName', areaName);
    BeyteiGrowth.instance.record('area_selected', areaId: areaId);

    _moveToCity(areaId);
  }

  Future<void> _tryAutoDetectLocation({
    bool isUserInitiated = false, bool fromSettings = false,
  }) async {
    if (!mounted || _isLocating || _isSaving) return;
    if (!isUserInitiated && !fromSettings && _userChoseManual) return;
    setState(() => _isLocating = true);
    try {
      VerifiedDeliveryLocation? fix;
      if (isUserInitiated) {
        final result = await DeliveryLocationUi.requestCurrent(context,
          allowMap: false, onSettings: () => _resumeLocationSettings = true);
        if (result.action != DeliveryGpsAction.settings) _resumeLocationSettings = false;
        fix = result.fix;
      } else {
        fix = await DeliveryLocationSession.measure(force: fromSettings);
      }
      if (!mounted) return;
      final acquired = fix;
      if (acquired != null) {
        setState(() {
          _selectedPoint = ml.LatLng(acquired.latitude, acquired.longitude);
          _hasAreaContext = true;
          _autoLocated = true;
          _manualMode = false;
          _userChoseManual = false;
          _currentZoom = 17.0;
        });
        if (_isMapReady && _mapController != null) {
          await _mapController!.animateCamera(
            ml.CameraUpdate.newLatLngZoom(_selectedPoint, 17.0));
        }
      } else {
        // Approximate GPS can orient the map, but cannot price an order.
        final hint = DeliveryLocationSession.lastMapHint;
        final age = hint == null ? null : DateTime.now().difference(hint.timestamp);
        if (!_userChoseManual && hint != null && age != null &&
            !age.isNegative && age <= const Duration(minutes: 1)) {
          setState(() {
            _selectedPoint = ml.LatLng(hint.latitude, hint.longitude);
            _hasAreaContext = true;
          });
          if (_isMapReady && _mapController != null) {
            await _mapController!.animateCamera(
              ml.CameraUpdate.newLatLngZoom(_selectedPoint, 16.0));
          }
        }
        if (mounted) setState(() { _manualMode = true; _autoLocated = false; });
      }
    } catch (_) {
      if (mounted) setState(() { _manualMode = true; _autoLocated = false; });
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _showModernToast(String msg, {bool isError = false}) {
    Fluttertoast.showToast(
        msg: msg,
        toastLength: Toast.LENGTH_LONG,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: isError ? Colors.red.shade600 : Colors.black87,
        textColor: Colors.white
    );
  }

  void _onCameraMove(ml.CameraPosition position) {
    _currentZoom = position.zoom;
    _selectedPoint = position.target;
  }

  void _onCameraIdle() {
    if (!_isLocating && mounted) {
      setState(() {
        _autoLocated = false;
        _manualMode = true;
      });
    }
  }

  // 🔥 دالة الحفظ مع الانتظار
  Future<void> _confirmAndSaveLocation() async {
    if (!mounted || _isSaving || _isLocating) return;
    if (!_isMapReady || _mapController == null) {
      _showModernToast('انتظر فتح الخريطة، ثم حدد عنوانك.', isError: true);
      return;
    }
    if (!_hasAreaContext) { _showCitySelectionDialog(); return; }
    setState(() => _isSaving = true);
    try {
      final camera = await _mapController!.queryCameraPosition();
      if (!mounted) return;
      if (camera == null || camera.zoom < _minAllowedZoom) {
        _showModernToast('قرّب الخريطة وضع الدبوس على باب المنزل.', isError: true);
        return;
      }
      final pin = VerifiedDeliveryLocation.confirmedPin(
        camera.target.latitude, camera.target.longitude);
      if (pin == null) {
        _showModernToast('اختر عنواناً صحيحاً على الخريطة.', isError: true);
        return;
      }
      await DeliveryLocationSession.select(pin);
      if (!mounted) return;
      Navigator.pop(context, {'lat': pin.latitude, 'lng': pin.longitude, 'source': pin.source});
    } catch (_) {
      if (mounted) _showModernToast('تعذر حفظ العنوان. حاول مرة أخرى.', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          ml.MapLibreMap(
            styleString: widget.mapStyleUrl,
            initialCameraPosition: ml.CameraPosition(
                target: _selectedPoint,
                zoom: 14.0
            ),
            onMapCreated: (controller) {
              _mapController = controller;
              setState(() => _isMapReady = true);

              // 🔥 التقريب لدرجة 17 إذا كان الموقع محفوظاً مسبقاً
              double initialZoom = (_autoLocated || _userChoseManual) ? 17.0 : 14.0;
              controller.animateCamera(
                  ml.CameraUpdate.newLatLngZoom(_selectedPoint, initialZoom)
              );
            },
            onCameraMove: _onCameraMove,
            onCameraIdle: _onCameraIdle,
            // Native location layer must not require permission for manual maps.
            myLocationEnabled: false,
            myLocationTrackingMode: ml.MyLocationTrackingMode.none,
            compassEnabled: false,
            logoViewMargins: const Point(-100, -100),
            attributionButtonMargins: const Point(-100, -100),
          ),

          // 🔥 الدبوس في المنتصف
          Center(
            child: IgnorePointer(
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _autoLocated ? Colors.green.shade700 : Colors.black87,
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(color: Colors.white, spreadRadius: 2)
                      ],
                    ),
                  ),
                  Positioned(
                    bottom: 4,
                    child: Icon(
                      Icons.location_pin,
                      color: _autoLocated ? Colors.green : Colors.red,
                      size: 48,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // زر الرجوع
          Positioned(
            top: 40,
            left: 20,
            child: SafeArea(
              child: Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)
                ),
                elevation: 4,
                child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios, size: 20),
                    onPressed: () => Navigator.pop(context)
                ),
              ),
            ),
          ),

          // زر GPS
          if (!_isLocating && !_autoLocated)
            Positioned(
              top: 40,
              right: 20,
              child: SafeArea(
                child: Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)
                  ),
                  elevation: 4,
                  child: IconButton(
                    icon: const Icon(Icons.my_location, color: Colors.blue),
                    onPressed: () => _tryAutoDetectLocation(isUserInitiated: true),
                  ),
                ),
              ),
            ),

          // panel السفلي
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black12,
                      blurRadius: 20,
                      offset: Offset(0, -10)
                  )
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                      width: 40,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(10)
                      )
                  ),

                  if (_isLocating) ...[
                    const SizedBox(
                        height: 30,
                        width: 30,
                        child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: Colors.blue
                        )
                    ),
                    const SizedBox(height: 12),
                    const Text(
                        'جاري معالجة وتأكيد موقعك...',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Icon(
                          _autoLocated
                              ? Icons.verified
                              : (_manualMode ? Icons.edit_location_alt : Icons.gps_fixed),
                          color: _autoLocated
                              ? Colors.green
                              : (_manualMode ? Colors.blue : Colors.orange),
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _autoLocated
                                ? 'راجع الدبوس ثم أكد عنوان التوصيل'
                                : (_manualMode
                                ? '📍 تم تحديد الموقع يدوياً (اسحب الخريطة)'
                                : '🔄 جاري انتظار تحديد الموقع...'),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: _autoLocated
                                  ? Colors.green.shade700
                                  : (_manualMode
                                  ? Colors.blue.shade700
                                  : Colors.orange.shade700),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    if (_manualMode && _currentZoom < _minAllowedZoom)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8
                        ),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.red.shade200)
                        ),
                        child: Row(
                          children: [
                            Icon(
                                Icons.zoom_in,
                                color: Colors.red.shade700,
                                size: 20
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'يرجى تقريب الخريطة أكثر لتحديد الموقع بدقة!',
                                style: TextStyle(
                                    color: Colors.red.shade700,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // 🔥 زر التأكيد مع حالة الانتظار
                    SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton.icon(
                        onPressed: (_isSaving || _isLocating || !_isMapReady) ? null : _confirmAndSaveLocation,
                        icon: _isSaving
                            ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                            : const Icon(Icons.check_circle_outline, size: 22),
                        label: Text(
                          _isSaving
                              ? 'جاري الحفظ...'
                              : 'تأكيد هذا الموقع',
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: (_manualMode && _currentZoom < _minAllowedZoom)
                              ? Colors.grey.shade400
                              : (_autoLocated
                              ? Colors.green.shade600
                              : Colors.blue.shade600),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Overlay أثناء الحفظ
          if (_isSaving)
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                child: Container(
                  color: Colors.black.withOpacity(0.3),
                  child: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: Colors.white),
                        SizedBox(height: 16),
                        Text(
                          'جاري حفظ الموقع...',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}











class RestaurantSettingsScreen extends StatefulWidget {
  const RestaurantSettingsScreen({super.key});

  @override
  State<RestaurantSettingsScreen> createState() => _RestaurantSettingsScreenState();
}

class _RestaurantSettingsScreenState extends State<RestaurantSettingsScreen> {

  // دالة لتحديث الوضع (Auto/Manual) والحالة (Open/Closed)
  Future<void> _updateSettings(RestaurantSettingsProvider provider, {required String mode, required bool isOpen}) async {
    final token = Provider.of<AuthProvider>(context, listen: false).token;
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    // ملاحظة: نحتاج لتحديث دالة updateOpenStatus في البروفايدر لتقبل mode أيضاً
    // سأكتب لك تحديث البروفايدر في الأسفل، هنا نفترض أنها تقبل المعاملات
    final success = await provider.updateRestaurantStatus(token, mode, isOpen);

    if (success) {
      String message = "";
      if (mode == 'auto') {
        message = "تم تفعيل الجدول التلقائي. سيفتح ويغلق حسب الوقت.";
      } else {
        message = isOpen ? "تم فتح المطعم يدوياً." : "تم إغلاق المطعم يدوياً.";
      }
      scaffoldMessenger.showSnackBar(SnackBar(content: Text(message), backgroundColor: Colors.green));
    } else {
      scaffoldMessenger.showSnackBar(const SnackBar(content: Text('فشل تحديث الإعدادات.'), backgroundColor: Colors.red));
    }
  }

  Future<void> _showTimePicker(BuildContext context, RestaurantSettingsProvider provider, bool isOpeningTime) async {
    // التأكد من تنسيق الوقت لتجنب الأخطاء
    TimeOfDay initialTime;
    try {
      final timeStr = isOpeningTime ? provider.openTime : provider.closeTime;
      final parts = timeStr.split(':');
      initialTime = TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    } catch (e) {
      initialTime = const TimeOfDay(hour: 9, minute: 0);
    }

    final TimeOfDay? newTime = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );

    if (newTime != null) {
      final hour24 = newTime.hour;
      final minute = newTime.minute;
      final formattedTime24 = '${hour24.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

      final token = Provider.of<AuthProvider>(context, listen: false).token;
      final String newOpenTime = isOpeningTime ? formattedTime24 : provider.openTime;
      final String newCloseTime = isOpeningTime ? provider.closeTime : formattedTime24;

      final success = await provider.updateAutoTimes(token, newOpenTime, newCloseTime);

      if (mounted) {
        final scaffoldMessenger = ScaffoldMessenger.of(context);
        if (success) {
          scaffoldMessenger.showSnackBar(const SnackBar(content: Text('تم تحديث أوقات العمل التلقائية بنجاح.'), backgroundColor: Colors.green));
        } else {
          scaffoldMessenger.showSnackBar(const SnackBar(content: Text('فشل تحديث الأوقات.'), backgroundColor: Colors.red));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<RestaurantSettingsProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        // تحديد حالة الأزرار بناءً على البيانات القادمة من السيرفر
        bool isAutoMode = provider.operationMode == 'auto';
        bool isManualOpen = provider.isRestaurantOpen; // هذه تمثل الزر اليدوي

        return RefreshIndicator(
          onRefresh: () async {
            final token = Provider.of<AuthProvider>(context, listen: false).token;
            await provider.fetchSettings(token);
          },
          child: ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              // بطاقة نظام التشغيل
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("نظام التشغيل", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const Divider(),

                      // 1. زر التبديل بين التلقائي واليدوي
                      SwitchListTile(
                        title: const Text("تفعيل الجدول التلقائي"),
                        subtitle: const Text("يفتح ويغلق تلقائياً حسب الأوقات المحددة بالأسفل."),
                        value: isAutoMode,
                        activeColor: Colors.blue,
                        onChanged: (val) {
                          // إذا فعلنا التلقائي -> نرسل auto ونحتفظ بالحالة الحالية
                          // إذا عطلنا التلقائي -> نرسل manual
                          String newMode = val ? 'auto' : 'manual';
                          _updateSettings(provider, mode: newMode, isOpen: isManualOpen);
                        },
                      ),

                      // 2. زر التحكم اليدوي (يظهر فقط إذا كان الوضع يدوي)
                      AnimatedCrossFade(
                        firstChild: Container(), // نخفيه في الوضع التلقائي
                        secondChild: Column(
                          children: [
                            const Divider(),
                            SwitchListTile(
                              title: Text(
                                isManualOpen ? 'المطعم: مفتوح الآن 🟢' : 'المطعم: مغلق الآن 🔴',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isManualOpen ? Colors.green : Colors.red
                                ),
                              ),
                              subtitle: const Text("تحكم يدوي كامل (تجاوز التوقيت)."),
                              value: isManualOpen,
                              activeColor: Colors.green,
                              inactiveThumbColor: Colors.red,
                              onChanged: (val) {
                                // هنا الوضع manual دائماً لأننا في هذا الجزء
                                _updateSettings(provider, mode: 'manual', isOpen: val);
                              },
                            ),
                          ],
                        ),
                        crossFadeState: isAutoMode ? CrossFadeState.showFirst : CrossFadeState.showSecond,
                        duration: const Duration(milliseconds: 300),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // بطاقة تحديد الأوقات
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("إعدادات الجدول التلقائي", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 5),
                      Text(
                        isAutoMode ? "النظام يعمل وفق هذه الأوقات حالياً." : "هذه الأوقات غير مفعلة لأن الوضع يدوي.",
                        style: TextStyle(fontSize: 12, color: isAutoMode ? Colors.green : Colors.grey),
                      ),
                      const Divider(),
                      ListTile(
                        title: const Text('وقت الفتح'),
                        trailing: Text(provider.openTime, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        leading: const Icon(Icons.wb_sunny_outlined),
                        onTap: () => _showTimePicker(context, provider, true),
                      ),
                      const Divider(),
                      ListTile(
                        title: const Text('وقت الإغلاق'),
                        trailing: Text(provider.closeTime, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        leading: const Icon(Icons.nightlight_round),
                        onTap: () => _showTimePicker(context, provider, false),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});
  @override
  Widget build(BuildContext context) {
    // ✨ التغيير: دائماً نذهب للتحقق من الموقع ثم الصفحة الرئيسية
    // لم نعد نجبر المستخدم على دخول الداشبورد هنا
    return const LocationCheckWrapper();
  }
}
class LocationCheckWrapper extends StatefulWidget {
  const LocationCheckWrapper({super.key});
  @override
  State<LocationCheckWrapper> createState() => _LocationCheckWrapperState();
}

class _LocationCheckWrapperState extends State<LocationCheckWrapper> {
  Future<int?> _checkLocationAndSubscribe() async {
    final prefs = await SharedPreferences.getInstance();
    final int? areaId = prefs.getInt('selectedAreaId');

    // 🔥 التعديل الجوهري: إذا وجدنا منطقة محفوظة، نعيد الاشتراك فوراً
    if (areaId != null) {
      // لا ننتظر النتيجة (await) لكي لا نعطل فتح التطبيق، نتركها تعمل في الخلفية
      FirebaseMessaging.instance.subscribeToTopic('area_$areaId').then((_) {
        print("✅ [Auto-Subscribe] تم إعادة الاشتراك تلقائياً في: area_$areaId");
      }).catchError((e) {
        print("⚠️ [Auto-Subscribe] فشل الاشتراك: $e");
      });
    }

    return areaId;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int?>(
      future: _checkLocationAndSubscribe(), // نستخدم الدالة المعدلة
      builder: (context, snapshot) {
        // حالة الانتظار
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SplashScreen();
        }

        // إذا وجدنا بيانات منطقة -> الصفحة الرئيسية
        if (snapshot.hasData && snapshot.data != null) {
          return const MainScreen();
        }

        // إذا لم نجد -> شاشة الترحيب واختيار المنطقة
        return const WelcomeScreen();
      },
    );
  }
}
// =======================================================================
// --- SCREENS ---
// =======================================================================

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [ Theme.of(context).primaryColor, const Color(0xFF00897B) ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.food_bank_rounded, size: 120, color: Colors.white),
              SizedBox(height: 20),
              Text( "مطاعم بيتي", style: TextStyle( fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white, ),),
              SizedBox(height: 10),
              Text( "أشهى المأكولات تصلك أينما كنت", style: TextStyle( fontSize: 16, color: Colors.white70, ),),
            ],
          ),
        ),
      ),
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [ Theme.of(context).primaryColor, const Color(0xFF00897B) ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.location_on_outlined, size: 120, color: Colors.white),
                const SizedBox(height: 20),
                const Text( "أهلاً بك في مطاعم بيتي", style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white), textAlign: TextAlign.center, ),
                const SizedBox(height: 10),
                const Text( "لتصفح المطاعم، الرجاء تحديد منطقة التوصيل أولاً", style: TextStyle(fontSize: 16, color: Colors.white70), textAlign: TextAlign.center, ),
                const SizedBox(height: 40),
                ElevatedButton.icon(
                  icon: const Icon(Icons.map_outlined),
                  label: const Text("حدد منطقة التوصيل"),
                  onPressed: () {
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const SelectLocationScreen(),
                    ));
                  },
                  style: ElevatedButton.styleFrom(
                    foregroundColor: Theme.of(context).primaryColor, backgroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                    textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, fontFamily: 'Tajawal'),
                    shape: RoundedRectangleBorder( borderRadius: BorderRadius.circular(30), ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final List<GlobalKey<NavigatorState>> _navigatorKeys = [GlobalKey<NavigatorState>(), GlobalKey<NavigatorState>(), GlobalKey<NavigatorState>(), GlobalKey<NavigatorState>()];

  void showOrdersAfterCheckout() {
    if (!mounted) return;
    final navigation = context.read<NavigationProvider>();
    final notifications = context.read<NotificationProvider>();
    navigation.changeTab(2);
    _navigatorKeys[2].currentState?.popUntil((route) => route.isFirst);
    _navigatorKeys[3].currentState?.popUntil((route) => route.isFirst);
    notifications.triggerRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final navProvider = Provider.of<NavigationProvider>(context);
    return WillPopScope(
      onWillPop: () async {
        final currentNavigator = _navigatorKeys[navProvider.currentIndex].currentState;
        if (currentNavigator != null && currentNavigator.canPop()) {
          currentNavigator.pop();
          return false;
        }
        if (navProvider.currentIndex != 0) {
          navProvider.changeTab(0);
          return false;
        }
        return true;
      },
      child: Scaffold(
        body: IndexedStack(
          index: navProvider.currentIndex,
          children: <Widget>[
            _buildOffstageNavigator(0),
            _buildOffstageNavigator(1),
            _buildOffstageNavigator(2),
            _buildOffstageNavigator(3)
          ],
        ),
        bottomNavigationBar: _buildCustomBottomNav(navProvider),


      ),
    );
  }

  Widget _buildOffstageNavigator(int index) {
    return Offstage(
      offstage: Provider.of<NavigationProvider>(context).currentIndex != index,
      child: Navigator(
        key: _navigatorKeys[index],
        onGenerateRoute: (settings) {
          Widget pageBuilder;
          switch (index) {
            case 0: pageBuilder = const HomeScreen(); break;
            case 1: pageBuilder = const CustomerWalletScreen(); break;
            case 2: pageBuilder = const OrdersHistoryScreen(); break;
            case 3: pageBuilder = const CartScreen(); break;
            default: pageBuilder = const HomeScreen();
          }
          return MaterialPageRoute(builder: (context) => pageBuilder, settings: settings);
        },
      ),
    );
  }

  Widget _buildCustomBottomNav(NavigationProvider navProvider) {
    return BottomNavigationBar(
      type: BottomNavigationBarType.fixed,
      items: <BottomNavigationBarItem>[
        const BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home), label: 'الرئيسية'),
        const BottomNavigationBarItem(
            icon: Icon(Icons.account_balance_wallet_outlined),
            activeIcon: Icon(Icons.account_balance_wallet),
            label: 'مكافآت وخصومات'
        ),
        const BottomNavigationBarItem(icon: Icon(Icons.history_outlined), activeIcon: Icon(Icons.history), label: 'طلباتي'),
        BottomNavigationBarItem(
          icon: Consumer<CartProvider>(builder: (context, cart, child) => Badge(isLabelVisible: cart.cartCount > 0, label: Text(cart.cartCount.toString()), child: const Icon(Icons.shopping_cart_outlined))),
          activeIcon: Consumer<CartProvider>(builder: (context, cart, child) => Badge(isLabelVisible: cart.cartCount > 0, label: Text(cart.cartCount.toString()), child: const Icon(Icons.shopping_cart))),
          label: 'السلة',
        ),
      ],
      currentIndex: navProvider.currentIndex,
      onTap: navProvider.changeTab,
    );
  }
}
class TestNotificationFAB extends StatelessWidget {
  const TestNotificationFAB({super.key});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: "test_notifications_btn",
      backgroundColor: Colors.deepPurple,
      onPressed: () async {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => const Center(child: CircularProgressIndicator()),
        );

        // جلب التوكنات
        String? fcmToken = await FirebaseMessaging.instance.getToken();
        String? voipToken = "";
        try {
          voipToken = await FlutterCallkitIncoming.getDevicePushTokenVoIP();
        } catch (e) {
          voipToken = "خطأ أو غير مدعوم";
        }

        if (context.mounted) {
          Navigator.pop(context); // إغلاق التحميل
          _showTokensDialog(context, fcmToken ?? "فارغ", voipToken ?? "فارغ");
        }
      },
      child: const Icon(Icons.bug_report, color: Colors.white),
    );
  }

  void _showTokensDialog(BuildContext context, String fcm, String voip) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("🔍 فحص الإشعارات والتوكنات", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("1️⃣ توكن الإشعارات العادية (FCM):", style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
              SelectableText(fcm, style: const TextStyle(fontSize: 12)),
              const Divider(height: 20),
              const Text("2️⃣ توكن المكالمات (VoIP):", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              SelectableText(voip, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 15),
              const Text("💡 أرسل التوكن الأخضر للسيرفر ليستخدمه في الإشعارات العادية.", style: TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () async {
              // اختبار الإشعار العادي من داخل التطبيق
              final plugin = FlutterLocalNotificationsPlugin();
              const details = NotificationDetails(
                iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
                android: AndroidNotificationDetails('test_channel', 'Test', importance: Importance.max),
              );
              await plugin.show(999, "✅ إشعار عادي", "هذا إشعار تجريبي يعمل بنجاح وبدون كراش!", details);
              Navigator.pop(ctx);
            },
            child: const Text("اختبار إشعار عادي"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("إغلاق", style: TextStyle(color: Colors.black)),
          ),
        ],
      ),
    );
  }
}

class CustomerWalletScreen extends StatefulWidget {
  const CustomerWalletScreen({super.key});

  @override
  State<CustomerWalletScreen> createState() => _CustomerWalletScreenState();
}

class _CustomerWalletScreenState extends State<CustomerWalletScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  int _areaId = 0;
  bool _isCheckingArea = true;

  // 🔥 الجديد: حماية من الاستدعاء المتكرر (منع الحلقة اللانهائية)
  DateTime? _lastFetchTime;
  static const _minFetchInterval = Duration(seconds: 2);

  @override
  void initState() {
    super.initState();
    // 🔥 إضافة مراقب دورة حياة التطبيق
    WidgetsBinding.instance.addObserver(this);
    _checkAreaAndLoadData();
  }

  // 🔥 مراقبة دورة حياة التطبيق (عند العودة من الخلفية فقط)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    // عند استئناف التطبيق من الخلفية → جلب البيانات المحدثة
    if (state == AppLifecycleState.resumed && !_isCheckingArea) {
      _safeFetchWalletStatus("التطبيق استؤنف من الخلفية");
    }
  }

  // 🔥 دالة آمنة لجلب البيانات مع حماية من التكرار
  void _safeFetchWalletStatus(String source) {
    // التحقق من عدم الاستدعاء المتكرر خلال ثانيتين
    final now = DateTime.now();
    if (_lastFetchTime != null &&
        now.difference(_lastFetchTime!) < _minFetchInterval) {
      print("⏭️ [WalletScreen] تم تجاهل الاستدعاء من ($source) - قريب جداً من السابق");
      return;
    }

    _lastFetchTime = now;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        print("🔄 [WalletScreen] $source - جلب البيانات...");
        Provider.of<SmartWalletProvider>(context, listen: false)
            .fetchWalletStatus(_areaId);
      }
    });
  }

  Future<void> _checkAreaAndLoadData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _areaId = prefs.getInt('selectedAreaId') ?? 0;
      _isCheckingArea = false;
    });

    // استدعاء أولي للبيانات
    _safeFetchWalletStatus("أول استدعاء - Area ID: $_areaId");
  }

  @override
  void dispose() {
    // 🔥 إزالة مراقب دورة الحياة
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // =========================================================
  // 📦 فتح صندوق (ينتقل إلى شاشة الأنيميشن)
  // =========================================================
  void _openBox(String boxType) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BoxOpeningAnimation(
          boxType: boxType,
          areaId: _areaId,
        ),
      ),
    );

    // 🔥 تحديث البيانات بعد العودة من شاشة الصندوق
    _safeFetchWalletStatus("العودة من فتح الصندوق");
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingArea) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final wallet = Provider.of<SmartWalletProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FD),
      appBar: AppBar(
        // ✅ التعديل الجذري: عنوان موحد لجميع المناطق
        title: const Text(
          'مكافآت وخصومات',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.black87),
            tooltip: "تحديث البيانات",
            onPressed: () {
              _safeFetchWalletStatus("تحديث يدوي");
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('جاري تحديث البيانات...'),
                  duration: Duration(seconds: 1),
                ),
              );
            },
          ),
        ],
      ),
      body: wallet.isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: () async {
          _safeFetchWalletStatus("سحب للتحديث");
          // انتظار بسيط لإظهار مؤشر السحب
          await Future.delayed(const Duration(milliseconds: 500));
        },
        // ✅ التعديل الجذري: عرض نظام الصناديق دائماً لجميع المناطق
        child: _buildBoxSystem(wallet),
      ),
    );
  }

  // =========================================================
  // 🎁 نظام الصناديق الموحد (لجميع المناطق بما فيها الكوت)
  // =========================================================
  Widget _buildBoxSystem(SmartWalletProvider wallet) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // 🎯 بطاقة الترحيب
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF00BCD4), Color(0xFF0097A7)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF00BCD4).withOpacity(0.3),
                blurRadius: 15,
              )
            ],
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("🎁 مكافآت بيتي",
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Text("أكمل طلبك واحصل على صناديق تحتوي جوائز حصرية!",
                  style: TextStyle(color: Colors.white70, fontSize: 14)),
            ],
          ),
        ),

        const SizedBox(height: 25),

        // 🔥 🔥 🔥 الجديد: بطاقة الكود المحفوظ (بارزة جداً)
        if (wallet.hasSavedCoupon) _buildSavedCouponCard(wallet),

        // 📦 عداد الصناديق (ثلاث بطاقات)
        Row(
          children: [
            Expanded(
              child: _buildBoxCounter(
                icon: Icons.inventory_2,
                count: wallet.silverBoxes,
                label: 'فضي',
                color: const Color(0xFF90A4AE),
                type: 'silver',
                onTap: wallet.silverBoxes > 0 ? () => _openBox('silver') : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildBoxCounter(
                icon: Icons.workspace_premium,
                count: wallet.goldBoxes,
                label: 'ذهبي',
                color: const Color(0xFFFFC107),
                type: 'gold',
                onTap: wallet.goldBoxes > 0 ? () => _openBox('gold') : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildBoxCounter(
                icon: Icons.diamond,
                count: wallet.diamondBoxes,
                label: 'ألماسي',
                color: const Color(0xFF00BCD4),
                type: 'diamond',
                onTap:
                wallet.diamondBoxes > 0 ? () => _openBox('diamond') : null,
              ),
            ),
          ],
        ),

        const SizedBox(height: 25),

        // 🏆 شريط التقدم للصندوق الذهبي
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.blue.shade50,
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.emoji_events, color: Colors.amber, size: 22),
                  SizedBox(width: 8),
                  Text('🔥 تقدم الصندوق الذهبي',
                      style:
                      TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: wallet.ordersProgressForGold / 10,
                  backgroundColor: Colors.grey.shade200,
                  valueColor: const AlwaysStoppedAnimation(Color(0xFFFFC107)),
                  minHeight: 10,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                wallet.ordersProgressForGold < 10
                    ? 'تبقى لك ${10 - wallet.ordersProgressForGold} طلبات للحصول على صندوق ذهبي 🥇'
                    : '🎉 اكتمل! لديك صندوق ذهبي جاهز للفتح',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              ),
              if (wallet.isStreakActive) ...[
                const SizedBox(height: 6),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '⏱️ Streak نشط: باقي ${wallet.streakDaysLeft} أيام',
                    style: TextStyle(
                        color: Colors.green.shade700,
                        fontSize: 12,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 25),

        // 🎯 أزرار فتح الصناديق
        if (wallet.silverBoxes > 0)
          _buildOpenBoxBtn(
            'silver',
            'فتح صندوق فضي 🥈',
            const Color(0xFF90A4AE),
            wallet.silverBoxes,
          ),
        if (wallet.goldBoxes > 0) ...[
          const SizedBox(height: 12),
          _buildOpenBoxBtn(
            'gold',
            'فتح صندوق ذهبي 🥇',
            const Color(0xFFFFC107),
            wallet.goldBoxes,
          ),
        ],
        if (wallet.diamondBoxes > 0) ...[
          const SizedBox(height: 12),
          _buildOpenBoxBtn(
            'diamond',
            'فتح صندوق ألماسي 💎',
            const Color(0xFF00BCD4),
            wallet.diamondBoxes,
          ),
        ],
        if (wallet.silverBoxes == 0 &&
            wallet.goldBoxes == 0 &&
            wallet.diamondBoxes == 0)
          Container(
            padding: const EdgeInsets.all(30),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Column(
              children: [
                Icon(Icons.inventory_2_outlined, size: 60, color: Colors.grey),
                SizedBox(height: 10),
                Text('لا توجد صناديق متاحة حالياً',
                    style: TextStyle(
                        color: Colors.grey,
                        fontSize: 16,
                        fontWeight: FontWeight.bold)),
                SizedBox(height: 5),
                Text('أكمل طلبك القادم للحصول على صندوق فضي!',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                    textAlign: TextAlign.center),
              ],
            ),
          ),

        const SizedBox(height: 25),

        // 📜 شرح النظام
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('🎯 كيف تحصل على الصناديق؟',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 12),
              _buildInfoRow('🥈', 'صندوق فضي', 'مع كل طلب يوصلك'),
              _buildInfoRow('🥇', 'صندوق ذهبي', 'بعد إكمال 10 طلبات'),
              _buildInfoRow('💎', 'صندوق ألماسي', 'نادر جداً - حملات خاصة'),
            ],
          ),
        ),

        // 🎫 آخر جائزة فزت بها
        if (wallet.lastWonPrizeName != null) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.celebration, color: Colors.green, size: 22),
                    SizedBox(width: 8),
                    Text("آخر جائزة فزت بها:",
                        style: TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.bold,
                            fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  wallet.lastWonPrizeName!,
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // 🔥 🔥 🔥 الجديد: بطاقة الكود المحفوظ (بارزة جداً)
  Widget _buildSavedCouponCard(SmartWalletProvider wallet) {
    final isExpired = wallet.savedCouponExpiry != null &&
        wallet.savedCouponExpiry!.isBefore(DateTime.now());

    if (isExpired) {
      // إذا كان منتهي الصلاحية، نحذفه
      Future.microtask(() => wallet.clearSavedCoupon());
      return const SizedBox.shrink();
    }

    final daysLeft = wallet.savedCouponExpiry != null
        ? wallet.savedCouponExpiry!.difference(DateTime.now()).inDays
        : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.amber.shade400,
            Colors.orange.shade500,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.amber.shade400.withOpacity(0.4),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          // الرأس
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.card_giftcard,
                    color: Colors.amber,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '🎁 جائزتك جاهزة!',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        wallet.savedCouponTitle ?? 'جائزة الصندوق',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                if (daysLeft != null && daysLeft > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '⏰ $daysLeft يوم',
                      style: TextStyle(
                        color: Colors.amber.shade700,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // الكود
          Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // قيمة الخصم
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: Colors.amber.shade300, width: 2),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        wallet.savedCouponType == 'discount' ||
                            wallet.savedCouponType == 'coupon_percent'
                            ? Icons.percent
                            : Icons.attach_money,
                        color: Colors.amber.shade700,
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        wallet.savedCouponType == 'discount' ||
                            wallet.savedCouponType == 'coupon_percent'
                            ? 'خصم ${wallet.savedCouponValue.toInt()}%'
                            : '${NumberFormat('#,###', 'en_US').format(wallet.savedCouponValue)} د.ع',
                        style: TextStyle(
                          color: Colors.amber.shade800,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 15),

                // كود الخصم
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: Colors.amber.shade300,
                        width: 2,
                        style: BorderStyle.solid),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'كود الخصم:',
                        style: TextStyle(
                          color: Colors.amber.shade700,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        wallet.savedCouponCode!,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 3,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 15),

                // المطعم المحدد
                if (wallet.savedCouponRestaurant != null &&
                    wallet.savedCouponRestaurant!.isNotEmpty)
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.store, color: Colors.blue.shade700, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          'مخصص لـ: ${wallet.savedCouponRestaurant}',
                          style: TextStyle(
                            color: Colors.blue.shade800,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 20),

                // الأزرار
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Clipboard.setData(
                              ClipboardData(text: wallet.savedCouponCode!));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('✅ تم نسخ الكود بنجاح!'),
                              backgroundColor: Colors.green,
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy, color: Colors.white),
                        label: const Text(
                          'نسخ الكود',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber.shade600,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          // الانتقال للسلة
                          Provider.of<NavigationProvider>(context, listen: false)
                              .changeTab(3);
                        },
                        icon: const Icon(Icons.shopping_cart, color: Colors.white),
                        label: const Text(
                          'استخدم الآن',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade600,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // زر الحذف
                TextButton.icon(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('حذف الكود؟'),
                        content: const Text(
                            'هل أنت متأكد من حذف هذا الكود؟ لن تتمكن من استعادته.'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('إلغاء'),
                          ),
                          TextButton(
                            onPressed: () {
                              wallet.clearSavedCoupon();
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('🗑️ تم حذف الكود'),
                                  backgroundColor: Colors.orange,
                                ),
                              );
                            },
                            child: const Text(
                              'حذف',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                  icon: const Icon(Icons.delete_outline,
                      color: Colors.white54, size: 18),
                  label: const Text(
                    'حذف الكود',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // 🎨 ويدجتات مساعدة
  // =========================================================
  Widget _buildBoxCounter({
    required IconData icon,
    required int count,
    required String label,
    required Color color,
    required String type,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color.withOpacity(0.15), color.withOpacity(0.05)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.3), width: 1.5),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 6),
            Text('$count',
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.bold, color: color)),
            Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            if (count > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text('افتح',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildOpenBoxBtn(
      String type,
      String title,
      Color color,
      int count,
      ) {
    return SizedBox(
      width: double.infinity,
      height: 55,
      child: ElevatedButton.icon(
        onPressed: () => _openBox(type),
        icon: const Icon(Icons.lock_open, color: Colors.white),
        label: Text('$title ($count)',
            style: const TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 5,
        ),
      ),
    );
  }

  Widget _buildInfoRow(String emoji, String title, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 14)),
                Text(desc,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
// =======================================================================
// 🎡 رسام العجلة الديناميكي (يرسم الجوائز من السيرفر)
// =======================================================================
class WheelPainter extends CustomPainter {
  final List<Map<String, dynamic>> prizes;

  WheelPainter({required this.prizes});

  @override
  void paint(Canvas canvas, Size size) {
    if (prizes.isEmpty) return;

    final double radius = size.width / 2;
    final Offset center = Offset(radius, radius);
    final double sweepAngle = (2 * pi) / prizes.length;

    for (int i = 0; i < prizes.length; i++) {
      final prize = prizes[i];

      // 1️⃣ رسم الشريحة باللون القادم من السيرفر
      final colorHex = prize['color'] ?? '#FF5722';
      final color = _hexToColor(colorHex);

      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * sweepAngle,
        sweepAngle,
        true,
        paint,
      );

      // 2️⃣ رسم حدود بيضاء بين الشرائح
      final borderPaint = Paint()
        ..color = Colors.white
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * sweepAngle,
        sweepAngle,
        true,
        borderPaint,
      );

      // 3️⃣ رسم الأيقونة والنص داخل كل شريحة
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(i * sweepAngle + (sweepAngle / 2));

      // رسم الأيقونة (Emoji)
      final icon = prize['icon'] ?? '🎁';
      final iconPainter = TextPainter(
        text: TextSpan(
          text: icon,
          style: const TextStyle(fontSize: 24),
        ),
        textDirection: TextDirection.rtl,
      );
      iconPainter.layout();
      canvas.translate(radius * 0.5, -iconPainter.height / 2);
      iconPainter.paint(canvas, Offset.zero);

      // رسم اسم الجائزة
      final title = prize['title'] ?? 'جائزة';
      final textPainter = TextPainter(
        text: TextSpan(
          text: title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            fontFamily: 'Tajawal',
          ),
        ),
        textDirection: TextDirection.rtl,
        maxLines: 2,
      );
      textPainter.layout(maxWidth: radius * 0.6);
      canvas.translate(0, iconPainter.height + 5);
      textPainter.paint(canvas, Offset.zero);

      canvas.restore();
    }

    // 4️⃣ رسم دائرة خارجية
    final outerCirclePaint = Paint()
      ..color = Colors.amber
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;

    canvas.drawCircle(center, radius - 2, outerCirclePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;

  // 🔥 دالة مساعدة لتحويل اللون من Hex
  Color _hexToColor(String hex) {
    hex = hex.replaceAll('#', '');
    if (hex.length == 6) {
      hex = 'FF$hex';
    }
    return Color(int.parse(hex, radix: 16));
  }
}




class CustomerLoginScreen extends StatefulWidget {
  const CustomerLoginScreen({super.key});

  @override
  State<CustomerLoginScreen> createState() => _CustomerLoginScreenState();
}

class _CustomerLoginScreenState extends State<CustomerLoginScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController(); // يستخدم فقط عند إنشاء حساب جديد

  bool _isLoading = false;
  bool _isNewUser = false; // للتبديل بين واجهة الدخول والتسجيل
  bool _obscurePassword = true;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _fadeAnimation = CurvedAnimation(parent: _animationController, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  // ===========================================================================
  // 🔥 دالة الدخول / التسجيل المدمجة
  // ===========================================================================
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final phone = _phoneController.text.trim();
    final password = _passwordController.text;
    final name = _nameController.text.trim();

    try {
      // 1. تحديد الرابط (الباك إند الخاص بك يقوم بتحويل التسجيل إلى دخول إذا كان الرقم موجوداً)
      // تأكد أن TAXI_URL معرف في ثوابت التطبيق الخاص بك
      final String apiUrl = 'https://banner.beytei.com/wp-json/taxi-auth/v1/register/customer';

      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'phone_number': phone,
          'password': password,
          'name': name.isEmpty ? 'زبون بيتي' : name, // اسم افتراضي إذا كان دخولا فقط
        }),
      ).timeout(const Duration(seconds: 15));

      final data = json.decode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        // ✅ نجاح العملية (سواء دخول أو إنشاء حساب)
        final String token = data['token'];

        // حفظ التوكن في الجهاز
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('jwt_token', token);
        await prefs.setString('user_role', 'customer');

        // تحديث الـ Provider
        if (mounted) {
          final authProvider = Provider.of<AuthProvider>(context, listen: false);
          await authProvider.login(phone, password, 'customer'); // تحديث حالة التطبيق الداخلية

          // تسجيل التوكن للإشعارات (FCM)
          AuthService().registerDeviceTokenTriple(token, null, null);

          Navigator.pop(context); // إغلاق شاشة الدخول
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("تم تسجيل الدخول بنجاح! مرحباً بك 🚀"),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else {
        // ❌ خطأ في الدخول (مثلاً الباسورد خطأ أو الرقم محظور)
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? 'تأكد من رقم الهاتف وكلمة المرور.'),
              backgroundColor: Colors.red.shade700,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("تعذر الاتصال بالسيرفر، يرجى المحاولة لاحقاً."),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ===========================================================================
  // 🎨 بناء الواجهة العصرية
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      extendBodyBehindAppBar: true,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // --- الهيدر (صورة وتحدي المحفظة) ---
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(top: 80, bottom: 40, left: 20, right: 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Theme.of(context).primaryColor, const Color(0xFF00897B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(40), bottomRight: Radius.circular(40)),
                boxShadow: [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10))],
              ),
              child: const Column(
                children: [
                  Icon(Icons.account_balance_wallet, size: 80, color: Colors.white),
                  SizedBox(height: 15),
                  Text("تحدي بيتي 🏆", style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white)),
                  SizedBox(height: 8),
                  Text("سجل دخولك، اطلب 5 طلبات، وخصم الباقي علينا!", textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: Colors.white70)),
                ],
              ),
            ),

            const SizedBox(height: 30),

            // --- الفورم ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    // تبديل بين تسجيل الدخول وحساب جديد
                    Container(
                      decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(15)),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setState(() => _isNewUser = false);
                                _animationController.reverse();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                decoration: BoxDecoration(
                                  color: !_isNewUser ? Colors.white : Colors.transparent,
                                  borderRadius: BorderRadius.circular(15),
                                  boxShadow: !_isNewUser ? [BoxShadow(color: Colors.grey.shade300, blurRadius: 5)] : [],
                                ),
                                child: Center(child: Text("تسجيل دخول", style: TextStyle(fontWeight: FontWeight.bold, color: !_isNewUser ? Theme.of(context).primaryColor : Colors.grey))),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setState(() => _isNewUser = true);
                                _animationController.forward();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                decoration: BoxDecoration(
                                  color: _isNewUser ? Colors.white : Colors.transparent,
                                  borderRadius: BorderRadius.circular(15),
                                  boxShadow: _isNewUser ? [BoxShadow(color: Colors.grey.shade300, blurRadius: 5)] : [],
                                ),
                                child: Center(child: Text("حساب جديد", style: TextStyle(fontWeight: FontWeight.bold, color: _isNewUser ? Theme.of(context).primaryColor : Colors.grey))),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),

                    // حقل الاسم (يظهر فقط في حالة الحساب الجديد)
                    SizeTransition(
                      sizeFactor: _fadeAnimation,
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _nameController,
                            decoration: InputDecoration(
                              labelText: 'الاسم الكريم',
                              prefixIcon: const Icon(Icons.person_outline),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                              filled: true,
                              fillColor: Colors.grey.shade100,
                            ),
                            validator: (v) => _isNewUser && v!.isEmpty ? 'الرجاء إدخال اسمك' : null,
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),

                    // حقل الهاتف
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: 'رقم الهاتف',
                        prefixIcon: const Icon(Icons.phone_android),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                        filled: true,
                        fillColor: Colors.grey.shade100,
                      ),
                      validator: (v) => v!.isEmpty ? 'الرجاء إدخال رقم الهاتف' : null,
                    ),
                    const SizedBox(height: 20),

                    // حقل كلمة المرور
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'كلمة المرور',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                        ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                        filled: true,
                        fillColor: Colors.grey.shade100,
                      ),
                      validator: (v) {
                        if (v!.isEmpty) return 'الرجاء إدخال كلمة المرور';
                        if (_isNewUser && v.length < 6) return 'يجب أن لا تقل عن 6 رموز';
                        return null;
                      },
                    ),
                    const SizedBox(height: 40),

                    // زر الإرسال
                    SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).primaryColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                          elevation: 3,
                        ),
                        child: _isLoading
                            ? const SizedBox(width: 25, height: 25, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                            : Text(
                          _isNewUser ? "إنشاء حساب وبدء التحدي" : "دخول",
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}






// =======================================================================
// --- البطاقات العصرية (Modern Cards) للمسواك والمطاعم ---
// =======================================================================

// 1. بطاقة العروض في قسم (المحلات الأكثر شيوعاً)
class ModernPromoCard extends StatelessWidget {
  final Offer offer;
  final List<Restaurant> allStores;

  const ModernPromoCard({super.key, required this.offer, required this.allStores});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        try {
          final restaurant = allStores.firstWhere((r) => r.id == offer.restaurantId);
          Navigator.push(context, MaterialPageRoute(builder: (_) => MenuScreen(restaurant: restaurant)));
        } catch (e) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('المتجر غير متاح حالياً')));
        }
      },
      child: Container(
        width: 260,
        margin: const EdgeInsets.only(left: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          image: DecorationImage(
            image: CachedNetworkImageProvider(offer.imageUrl),
            fit: BoxFit.cover,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            gradient: LinearGradient(
              colors: [Colors.black.withOpacity(0.8), Colors.transparent],
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
            ),
          ),
          padding: const EdgeInsets.all(12),
          alignment: Alignment.bottomRight,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                offer.title,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(4)
                ),
                child: const Text("عرض خاص", style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
              )
            ],
          ),
        ),
      ),
    );
  }
}

// 2. بطاقة المطعم الأفقية (لقسم أفضل المطاعم)
// 2. بطاقة المطعم الأفقية (لقسم أفضل المطاعم)
class ModernHorizontalRestaurantCard extends StatelessWidget {
  final Restaurant restaurant;
  const ModernHorizontalRestaurantCard({super.key, required this.restaurant});

  @override
  Widget build(BuildContext context) {
    bool canOrder = restaurant.isDeliverable && restaurant.isOpen;

    return GestureDetector(
      onTap: () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => MenuScreen(restaurant: restaurant))),
      child: Opacity(
        opacity: canOrder ? 1.0 : 0.6,
        child: Container(
          width: 280,
          margin: const EdgeInsets.only(left: 12),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5)],
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CachedNetworkImage(
                  imageUrl: restaurant.imageUrl,
                  width: 70,
                  height: 70,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(color: Colors.grey[200]),
                  errorWidget: (context, url, error) => Container(color: Colors.grey[200], child: const Icon(Icons.store)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            restaurant.name,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(color: Colors.purple, borderRadius: BorderRadius.circular(4)),
                          child: const Text("Pro", style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                        )
                      ],
                    ),
                    if (!canOrder)
                      const Padding(
                        padding: EdgeInsets.only(top: 4.0),
                        child: Text("مغلق أو خارج التغطية", style: TextStyle(color: Colors.red, fontSize: 11, fontWeight: FontWeight.bold)),
                      )
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showClosedDialog(BuildContext context, Restaurant restaurant) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text("عذراً"),
        content: Text(!restaurant.isDeliverable ? "هذا المتجر لا يوصل لمنطقتك المحددة حالياً." : "المتجر مغلق حالياً. يفتح في: ${restaurant.nextOpenLabel.isNotEmpty ? restaurant.nextOpenLabel : beyteiTime12(restaurant.autoOpenTime)}"),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("حسناً"))],
      ),
    );
  }
}


// 3. بطاقة المتجر العمودية (للقائمة الرئيسية السفلية)
class ModernVerticalRestaurantCard extends StatelessWidget {
  final Restaurant restaurant;
  const ModernVerticalRestaurantCard({super.key, required this.restaurant});

  @override
  Widget build(BuildContext context) {
    bool canOrder = restaurant.isDeliverable && restaurant.isOpen;

    return GestureDetector(
      onTap: () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => MenuScreen(restaurant: restaurant))),
      child: Opacity(
        opacity: canOrder ? 1.0 : 0.6,
        child: Container(
          margin: const EdgeInsets.only(bottom: 15),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5)],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
                    child: CachedNetworkImage(
                      imageUrl: restaurant.imageUrl,
                      width: double.infinity,
                      height: 150,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(color: Colors.grey[200], height: 150),
                      errorWidget: (context, url, error) => Container(color: Colors.grey[200], height: 150, child: const Icon(Icons.store, size: 50)),
                    ),
                  ),
                  if (!canOrder)
                    Container(
                      height: 150,
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.5),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
                      ),
                      child: Center(
                          child: Text(
                              !restaurant.isDeliverable ? 'خارج\nمنطقتك' : 'مغلق حالياً',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)
                          )
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(restaurant.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    if (restaurant.storeType == 'market')
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8)),
                        child: const Icon(Icons.shopping_basket, color: Colors.green, size: 20),
                      )
                  ],
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}
// =======================================================================
// --- شاشة الزبون الرئيسية (HomeScreen) ---
// =======================================================================
// =======================================================================
// --- شاشة الزبون الرئيسية (HomeScreen) المحدثة مع Slivers ---
// =======================================================================
// =======================================================================
// --- شاشة الزبون الرئيسية (HomeScreen) المحدثة مع 6 أيقونات ---
// =======================================================================

// =======================================================================
// --- شاشة الزبون الرئيسية (HomeScreen) ---
// =======================================================================
// =======================================================================
// --- شاشة الزبون الرئيسية (HomeScreen) - النسخة النهائية المحسّنة ---
// =======================================================================
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  Timer? _statusRefreshTimer;

  int? _selectedAreaId;
  String? _selectedAreaName;

  // فلاتر الواجهة
  String _activeMainCategory = 'all'; // all, restaurant, market, pastry, grocery, meat, offers, premium

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _statusRefreshTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (!mounted || _selectedAreaId == null ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          ModalRoute.of(context)?.isCurrent != true) return;
      final provider = Provider.of<CustomerProvider>(context, listen: false);
      unawaited(provider.refreshVisibleStatuses());
    });
    _loadAreaFromPrefs();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialData());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(Provider.of<CustomerProvider>(context, listen: false)
          .refreshVisibleStatuses(force: true));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _statusRefreshTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAreaFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final areaId = prefs.getInt('selectedAreaId');
    final areaName = prefs.getString('selectedAreaName');
    if (areaId != null) {
      setState(() {
        _selectedAreaId = areaId;
        _selectedAreaName = areaName;
      });
    }
  }

  Future<void> _loadInitialData() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    final areaId = prefs.getInt('selectedAreaId');
    final areaName = prefs.getString('selectedAreaName');

    if (areaId != null && _selectedAreaId == null) {
      setState(() {
        _selectedAreaId = areaId;
        _selectedAreaName = areaName;
      });
    }

    Provider.of<DeliveryConfigProvider>(context, listen: false).fetchAndCacheConfig();

    if (_selectedAreaId != null) {
      final provider = Provider.of<CustomerProvider>(context, listen: false);
      provider.fetchHomeData(_selectedAreaId!, isRefresh: false);
      provider.fetchOffers(_selectedAreaId!);
      unawaited(provider.fetchJointRestaurantOffers(_selectedAreaId!));

      final premiumProvider = Provider.of<PremiumCampaignProvider>(context, listen: false);

      // 🔥 الحل الجذري للنافذة المنبثقة: انتظار التحميل ثم إظهارها بأمان
      premiumProvider.fetchCampaignConfig(_selectedAreaId!).then((_) {
        if (mounted && premiumProvider.shouldShowPopup && premiumProvider.config != null) {
// 🔥 التعديل: قراءة الصورة من الكائن الداخلي 'popup' كما يرسلها السيرفر الآن
          final String popupImage = premiumProvider.config!['popup']?['image']?.toString() ?? '';
          if (popupImage.isNotEmpty) {
            _showCampaignPopup(context, premiumProvider);
          }
        }
      });
    }
  }

  void _onSearchSubmitted(String query) {
    if (query.isNotEmpty && _selectedAreaId != null) {
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => SearchScreen(searchQuery: query, selectedAreaId: _selectedAreaId!)));
    }
  }

  // 🔥 دالة النافذة المنبثقة المعدلة (مع زر اطلب الآن)
  void _showCampaignPopup(BuildContext context, PremiumCampaignProvider premium) {
    // تأشير أنه تم العرض لكي لا تظهر مرة أخرى في نفس الجلسة
    premium.markPopupAsShown();

    showDialog(
        context: context,
        builder: (ctx) {
          return Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            insetPadding: const EdgeInsets.all(20),
            child: Stack(
              alignment: Alignment.topRight,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // صورة البانر
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: CachedNetworkImage(
                        imageUrl: premium.config!['popup']?['image'] ?? '',
                        fit: BoxFit.contain,
                        placeholder: (context, url) => const Center(child: Padding(
                          padding: EdgeInsets.all(40.0),
                          child: CircularProgressIndicator(color: Colors.amber),
                        )),
                        errorWidget: (context, url, error) => const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // 🔥 زر "اطلب الآن"
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(ctx); // إغلاق النافذة
                          // توجيه الزبون إلى قسم المطاعم المميزة المشمولة بالعرض
                          setState(() {
                            _activeMainCategory = 'premium';
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber.shade600,
                          foregroundColor: Colors.black87,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                          elevation: 4,
                        ),
                        child: const Text(
                            "اطلب الآن 🔥",
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)
                        ),
                      ),
                    )
                  ],
                ),
                // زر إغلاق النافذة (X)
                Positioned(
                  top: 0,
                  right: 0,
                  child: GestureDetector(
                    onTap: () => Navigator.pop(ctx),
                    child: Container(
                      margin: const EdgeInsets.all(8),
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                      child: const Icon(Icons.close, color: Colors.white, size: 20),
                    ),
                  ),
                )
              ],
            ),
          );
        }
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: _buildProMaxAppBar(),
      body: Consumer<CustomerProvider>(
        builder: (context, provider, child) {
          return Consumer<PremiumCampaignProvider>(
            builder: (context, premiumProvider, child) {
              if (_selectedAreaId == null) {
                return const Center(child: Text("يرجى تحديد منطقة لعرض المتاجر"));
              }

              if (provider.hasError && provider.homeData.isEmpty) {
                return NetworkErrorWidget(
                    message: 'تحقق من اتصال الانترنيت.',
                    onRetry: () => provider.fetchHomeData(_selectedAreaId!, isRefresh: true));
              }

              // (تم إزالة استدعاء النافذة المنبثقة من هنا لأننا نقلناه إلى _loadInitialData)

              final allStores = provider.orderedRestaurants;

              List<Restaurant> filteredStores = allStores.where((store) {
                if (_activeMainCategory == 'all') return true;
                if (_activeMainCategory == 'offers') return false;

                if (_activeMainCategory == 'premium') {
                  final includedIds = _beyteiRestaurantIds(premiumProvider.config?['included_restaurants']);
                  return includedIds.isEmpty ? true : includedIds.contains(store.id);
                }

                if (_activeMainCategory == 'market') return store.storeType == 'market';
                return store.storeType == _activeMainCategory;
              }).toList();

              return RefreshIndicator(
                onRefresh: () async {
                  await Future.wait([
                    provider.fetchHomeData(_selectedAreaId!, isRefresh: true),
                    provider.fetchOffers(_selectedAreaId!),
                    provider.fetchJointRestaurantOffers(_selectedAreaId!),
                    premiumProvider.fetchCampaignConfig(_selectedAreaId!),
                  ]);
                },
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 15),
                        child: _buildModernSearchBar(),
                      ),
                    ),
                    const SliverToBoxAdapter(child: BeyteiGrowthTile()),

                    SliverPersistentHeader(
                      pinned: true,
                      floating: false,
                      delegate: _StickyTopCategoriesDelegate(
                        child: Container(
                          padding: const EdgeInsets.only(bottom: 5, top: 5),
                          decoration: const BoxDecoration(
                            color: Color(0xFFF9F9F9),
                            border: Border(bottom: BorderSide(color: Color(0xFF00BCD4), width: 2.0)),
                          ),
                          child: _buildTopCategories(premiumProvider.config != null),
                        ),
                        height: 95.0,
                      ),
                    ),

                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 20),

                          if (provider.activeOffers.isNotEmpty && (_activeMainCategory == 'all' || _activeMainCategory == 'offers')) ...[
                            if (_activeMainCategory == 'all') ...[
                              const Center(child: Text("عروض حصرية 🔥", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87))),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 200,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  itemCount: provider.activeOffers.length,
                                  itemBuilder: (ctx, i) => Container(
                                    width: 150,
                                    margin: const EdgeInsets.only(left: 12),
                                    child: ModernOfferCard(offer: provider.activeOffers[i], allStores: allStores),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 25),
                            ],

                            if (_activeMainCategory == 'offers') ...[
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 10),
                                child: Text("جميع الوجبات المخفضة 🔥", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                              ),
                              if (provider.activeOffers.isEmpty)
                                const Center(child: Padding(padding: EdgeInsets.all(40), child: Text("لا توجد عروض حالياً.")))
                              else
                                GridView.builder(
                                  physics: const NeverScrollableScrollPhysics(),
                                  shrinkWrap: true,
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2, childAspectRatio: 0.70, crossAxisSpacing: 10, mainAxisSpacing: 10,
                                  ),
                                  itemCount: provider.activeOffers.length,
                                  itemBuilder: (ctx, i) => ModernOfferCard(offer: provider.activeOffers[i], allStores: allStores),
                                ),
                              const SizedBox(height: 30),
                            ],
                          ],

                          // BEYTEI V47: unified TWO-ROW restaurant offers,
                          // combining LIVE joint deals with the original premium promotion.
                          // Legacy on-sale MEAL offers above remain unchanged.
                          if (_activeMainCategory == 'all')
                            Builder(builder: (context) {
                              final offers = <_BeyteiV47OfferView>[];
                              final added = <int>{};
                              final available = <int, Restaurant>{
                                for (final store in allStores) store.id: store
                              };
                              for (final deal in provider.jointRestaurantOffers) {
                                final store = available[deal.restaurantId];
                                if (store == null || !added.add(store.id)) continue;
                                // Only the customer's total benefit is visible; funding shares are internal.
                                final label = deal.freeDelivery ? 'توصيل مجاني'
                                    : 'خصم ${deal.platformPercent + deal.merchantPercent}%';
                                offers.add(_BeyteiV47OfferView(
                                    store,label,deal.freeDelivery));
                              }
                              final config = premiumProvider.config;
                              if (config != null) {
                                final raw = config['included_restaurants'];
                                final ids = raw is List
                                    ? raw.map((e) => int.tryParse('$e') ?? 0).toSet()
                                    : <int>{};
                                final type=(config['discount_type']??'percent').toString();
                                final value=double.tryParse('${config['discount_value']??0}')??0;
                                final fee=double.tryParse('${config['discounted_delivery_fee']??0}')??0;
                                final isBoxReward = value == 0 && type != 'free_item' && type != 'delivery_fee';
                                final label = isBoxReward ? 'اطلب واربح 🎁'
                                    : type=='delivery_fee' ? (fee == 0 ? 'توصيل مجاني' : 'توصيل بـ ${fee.toInt()} د.ع')
                                    : type=='percent' ? 'خصم ${value.toInt()}%'
                                    : type=='fixed' ? 'خصم ${NumberFormat('#,###').format(value)} د.ع'
                                    : type=='free_item' ? 'هدية مجانية' : 'عرض حصري';
                                for (final store in allStores) {
                                  if (!ids.contains(store.id) || !added.add(store.id)) continue;
                                  offers.add(_BeyteiV47OfferView(store,label,
                                      type=='delivery_fee'&&fee==0,isBoxReward:isBoxReward));
                                }
                              }
                              if (offers.isEmpty) return const SizedBox.shrink();
                              // Two offers side-by-side on small lists; larger lists use two horizontal rows.
                              final rows = offers.length > 2 ? 2 : 1;
                              final screenWidth = MediaQuery.of(context).size.width;
                              final cardWidth = ((screenWidth - 44) / 2).clamp(120.0, 165.0).toDouble();
                              final scale = MediaQuery.of(context).textScaleFactor;
                              final cardHeight = 154.0 + ((scale - 1).clamp(0.0, 2.0).toDouble() * 72);
                              return Column(crossAxisAlignment:CrossAxisAlignment.center,children:[
                                const Padding(padding:EdgeInsets.symmetric(horizontal:16),
                                    child:Text('خصومات حصرية الك 🎁',textAlign:TextAlign.center,
                                        style:TextStyle(fontSize:18,fontWeight:FontWeight.bold,color:Colors.red))),
                                const SizedBox(height:12),
                                SizedBox(height:cardHeight * rows + (rows - 1) * 10.0 + 8.0,
                                    child:GridView.builder(
                                      scrollDirection:Axis.horizontal,
                                      physics:const BouncingScrollPhysics(),
                                      padding:const EdgeInsets.symmetric(horizontal:16,vertical:4),
                                      gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount:rows,mainAxisExtent:cardWidth,
                                          mainAxisSpacing:10,crossAxisSpacing:10),
                                      itemCount:offers.length,
                                      itemBuilder:(ctx,i) {
                                        final item=offers[i];
                                        return BeyteiV47RestaurantOfferCard(
                                            store:item.store,badge:item.badge,
                                            isFreeDelivery:item.isFreeDelivery,isBoxReward:item.isBoxReward);
                                      },
                                    )),
                                const SizedBox(height:20),
                              ]);
                            }),

                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 5),
                            child: Text(
                                _getCategoryTitle(_activeMainCategory),
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)
                            ),
                          ),

                        ],
                      ),
                    ),
                    if (provider.isLoadingHome && filteredStores.isEmpty)
                      SliverToBoxAdapter(child: _buildHomeShimmer())
                    else if (filteredStores.isEmpty)
                      const SliverToBoxAdapter(
                        child: Center(child: Padding(
                          padding: EdgeInsets.all(40),
                          child: Text('لا توجد متاجر مطابقة في هذا القسم.'),
                        )),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverGrid(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.75,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                          delegate: SliverChildBuilderDelegate(
                                (ctx, i) => RestaurantCard(restaurant: filteredStores[i]),
                            childCount: filteredStores.length,
                            addAutomaticKeepAlives: false,
                            addRepaintBoundaries: true,
                          ),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 30)),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildPremiumStoreCard(Restaurant restaurant, String discountText, BuildContext context, {bool isBoxReward = false}) {
    bool canOrder = restaurant.isDeliverable && restaurant.isOpen;

    Color badgeBgColor = isBoxReward ? Colors.amber.shade50 : Colors.red.shade50;
    Color badgeBorderColor = isBoxReward ? Colors.amber.shade400 : Colors.red.shade400;
    Color badgeTextColor = isBoxReward ? Colors.amber.shade800 : Colors.red.shade700;
    IconData badgeIcon = isBoxReward ? Icons.inventory_2 : Icons.local_fire_department;
    String displayText = isBoxReward ? "اطلب وربح  🎁" : discountText;

    return GestureDetector(
      onTap: () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => MenuScreen(restaurant: restaurant))),
      child: Card(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        elevation: 4,
        shadowColor: (isBoxReward ? Colors.amber : Colors.red).withOpacity(0.3),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 3,
                  child: CachedNetworkImage(
                    imageUrl: restaurant.imageUrl,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(color: Colors.grey[200]),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          restaurant.name,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: badgeBgColor,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: badgeBorderColor, width: 1),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(badgeIcon, color: badgeTextColor, size: 12),
                              const SizedBox(width: 3),
                              Text(
                                displayText,
                                style: TextStyle(color: badgeTextColor, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        )
                      ],
                    ),
                  ),
                )
              ],
            ),
            if (!canOrder)
              Container(
                decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), borderRadius: BorderRadius.circular(15)),
                child: const Center(child: Text("مغلق حالياً", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
              )
          ],
        ),
      ),
    );
  }

  Widget _buildHomeShimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: GridView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2, childAspectRatio: 0.75, crossAxisSpacing: 12, mainAxisSpacing: 12,
        ),
        itemCount: 6,
        itemBuilder: (_, __) => Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
        ),
      ),
    );
  }

  String _getCategoryTitle(String category) {
    switch (category) {
      case 'market': return "أسواق المسواك";
      case 'pastry': return "المعجنات والحلويات";
      case 'grocery': return "المرطبات";
      case 'meat': return "القصابة واللحوم";
      case 'restaurant': return "المطاعم المتاحة";
      case 'premium': return "المطاعم المميزة 🌟";
      case 'offers': return "جميع العروض الحصرية 🔥";
      default: return "أفضل المتاجر";
    }
  }

  AppBar _buildProMaxAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      leading: SecretAdminButton(
        icon: Icons.admin_panel_settings,
        onTap: () {
          final auth = Provider.of<AuthProvider>(context, listen: false);
          if (auth.isLoggedIn && auth.userRole == 'leader') {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => RegionDashboardScreen(token: auth.token!, areaId: 0, areaName: "منطقتك")));
          }
        },
        onLongPress: () {
          final auth = Provider.of<AuthProvider>(context, listen: false);
          if (!auth.isLoggedIn || auth.userRole != 'leader') {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TeamLeaderLoginScreen()));
          } else {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => RegionDashboardScreen(token: auth.token!, areaId: 0, areaName: "منطقتك")));
          }
        },
      ),
      title: InkWell(
        onTap: () async {
          final result = await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SelectLocationScreen(isCancellable: true)));
          if (result == true) _loadInitialData();
        },
        child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_selectedAreaName ?? "اختر منطقة", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black)),
              const Icon(Icons.keyboard_arrow_down, size: 20, color: Colors.black)
            ]
        ),
      ),
      centerTitle: true,
      actions: [
        SecretAdminButton(
          icon: Icons.store,
          onTap: () {
            final auth = Provider.of<AuthProvider>(context, listen: false);
            if (auth.isLoggedIn && auth.userRole == 'owner') {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RestaurantDashboardScreen()));
            }
          },
          onLongPress: () {
            final auth = Provider.of<AuthProvider>(context, listen: false);
            if (!auth.isLoggedIn || auth.userRole != 'owner') {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RestaurantLoginScreen()));
            } else {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RestaurantDashboardScreen()));
            }
          },
        ),
      ],
    );
  }

  Widget _buildModernSearchBar() {
    return Container(
      height: 45,
      decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(10)),
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onSubmitted: _onSearchSubmitted,
        decoration: const InputDecoration(
          hintText: 'ابحث عن وجبة، مطعم...',
          hintStyle: TextStyle(fontSize: 14),
          prefixIcon: Icon(Icons.search, color: Colors.grey),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }

  Widget _buildTopCategories(bool hasPremiumCampaign) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5.0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasPremiumCampaign)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: _buildCategoryImage(
                  title: "اربح وياطلبك 🌟", imagePath: 'assets/icon/premium_icon.png',
                  isSelected: _activeMainCategory == 'premium',
                  onTap: () => setState(() => _activeMainCategory = _activeMainCategory == 'premium' ? 'all' : 'premium'),
                ),
              ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: _buildCategoryImage(
                title: "المطاعم", imagePath: 'assets/icon/restaurant_icon.png',
                isSelected: _activeMainCategory == 'restaurant',
                onTap: () => setState(() => _activeMainCategory = _activeMainCategory == 'restaurant' ? 'all' : 'restaurant'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: _buildCategoryImage(
                title: "مسواك", imagePath: 'assets/icon/market_icon.png',
                isSelected: _activeMainCategory == 'market',
                onTap: () => setState(() => _activeMainCategory = _activeMainCategory == 'market' ? 'all' : 'market'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: _buildCategoryImage(
                title: "عروض", imagePath: 'assets/icon/offer_icon.png',
                isSelected: _activeMainCategory == 'offers',
                onTap: () => setState(() => _activeMainCategory = _activeMainCategory == 'offers' ? 'all' : 'offers'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: _buildCategoryImage(
                title: "مرطبات", imagePath: 'assets/icon/grocery_icon.png',
                isSelected: _activeMainCategory == 'grocery',
                onTap: () => setState(() => _activeMainCategory = _activeMainCategory == 'grocery' ? 'all' : 'grocery'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: _buildCategoryImage(
                title: "دجاج ولحوم", imagePath: 'assets/icon/meat_icon.png',
                isSelected: _activeMainCategory == 'meat',
                onTap: () => setState(() => _activeMainCategory = _activeMainCategory == 'meat' ? 'all' : 'meat'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: _buildCategoryImage(
                title: "خبز وافران", imagePath: 'assets/icon/pastry_icon.png',
                isSelected: _activeMainCategory == 'pastry',
                onTap: () => setState(() => _activeMainCategory = _activeMainCategory == 'pastry' ? 'all' : 'pastry'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryImage({required String title, required String imagePath, required bool isSelected, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52, height: 52,
            decoration: BoxDecoration(
              color: isSelected ? Colors.cyan.shade50 : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: isSelected ? Border.all(color: const Color(0xFF00BCD4), width: 1.5) : null,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(imagePath, fit: BoxFit.cover, errorBuilder: (c, e, s) => const Icon(Icons.image_not_supported, color: Colors.grey, size: 24)),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 60,
            child: Text(
              title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.visible,
              style: TextStyle(fontSize: 10, fontWeight: isSelected ? FontWeight.bold : FontWeight.w600, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }
}



// =======================================================================
// --- كلاس مساعد لتثبيت الأقسام في أعلى الشاشة (Sticky Header) ---
// =======================================================================
class _StickyTopCategoriesDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyTopCategoriesDelegate({required this.child, required this.height});

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox.expand(child: child);
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) {
    return true;
  }
}



// =======================================================================
// --- كلاس مساعد لتثبيت الأقسام في أعلى الشاشة (Sticky Header) ---
// =======================================================================


























// =======================================================================
// --- بطاقة المتجر (مطعم / مسواك) الشبكية ---
// =======================================================================

// =======================================================================
// --- بطاقة الوجبة المخفضة (ModernOfferCard) - متوافقة مع الشبكة ---
// =======================================================================

class SelectLocationScreen extends StatefulWidget {
  final bool isCancellable;
  const SelectLocationScreen({super.key, this.isCancellable = false});
  @override
  State<SelectLocationScreen> createState() => _SelectLocationScreenState();
}

class _SelectLocationScreenState extends State<SelectLocationScreen> {
  final ApiService _apiService = ApiService();
  final TextEditingController _searchController = TextEditingController();
  List<Area> _allAreas = [];
  List<Area> _filteredAreas = [];
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _loadAreas();
    _searchController.addListener(_filterAreas);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAreas() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    try {
      final areas = await _apiService.getAreas();
      if (mounted) {
        setState(() {
          _allAreas = areas;
          _filteredAreas = areas;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _hasError = true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _filterAreas() {
    final query = _searchController.text.toLowerCase();
    setState(() => _filteredAreas = _allAreas
        .where((area) => area.name.toLowerCase().contains(query))
        .toList());
  }

  // 🔥🔥🔥 الدالة المعدلة والمصححة 🔥🔥🔥
  Future<void> _saveSelection(int areaId, String areaName) async {
    final prefs = await SharedPreferences.getInstance();

    // 1. إلغاء الاشتراك من القناة القديمة
    int? oldAreaId = prefs.getInt('selectedAreaId');
    if (oldAreaId != null && oldAreaId != areaId) {
      await FirebaseMessaging.instance.unsubscribeFromTopic('area_$oldAreaId');
    }

    // 2. الاشتراك في القناة الجديدة
    await FirebaseMessaging.instance.subscribeToTopic('area_$areaId');

    // 3. حفظ البيانات الجديدة
    await prefs.setInt('selectedAreaId', areaId);
    await prefs.setString('selectedAreaName', areaName);
    BeyteiGrowth.instance.record('area_selected', areaId: areaId);

    // 4. تسجيل التوكن في الباك إند
    AuthService().registerDeviceToken(areaId: areaId);

    // 5. الانتقال للصفحة التالية
    if (mounted) {
      if (widget.isCancellable) {
        Navigator.of(context).pop(true);
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LocationCheckWrapper()),
              (route) => false,
        );
      }
    }
  }
  @override
  Widget build(BuildContext context) {
    // تجميع المحافظات (الأب = 0)
    final governorates = _filteredAreas.where((a) => a.parentId == 0).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('اختر منطقة التوصيل'),
        automaticallyImplyLeading: widget.isCancellable,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'ابحث عن مدينتك...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Colors.grey.shade200,
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _hasError
                ? NetworkErrorWidget(
              message: "فشل تحميل المناطق",
              onRetry: _loadAreas,
            )
                : ListView.builder(
              itemCount: governorates.length,
              itemBuilder: (context, index) {
                final governorate = governorates[index];
                // جلب المدن التابعة لهذه المحافظة
                final cities = _filteredAreas
                    .where((a) => a.parentId == governorate.id)
                    .toList();

                return ExpansionTile(
                  title: Text(
                    governorate.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  children: cities
                      .map((city) => ListTile(
                    title: Text(city.name),
                    onTap: () => _saveSelection(city.id, city.name),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
                  ))
                      .toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class RestaurantsScreen extends StatefulWidget {
  const RestaurantsScreen({super.key});
  @override
  State<RestaurantsScreen> createState() => _RestaurantsScreenState();
}

class _RestaurantsScreenState extends State<RestaurantsScreen> {
  int? _selectedAreaId;
  Timer? _statusRefreshTimer;

  @override
  void initState() {
    super.initState();
    _statusRefreshTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (!mounted ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          ModalRoute.of(context)?.isCurrent != true) return;
      unawaited(Provider.of<CustomerProvider>(context, listen: false)
          .refreshVisibleStatuses());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialData());
  }

  @override
  void dispose() {
    _statusRefreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadInitialData({bool isRefresh = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    _selectedAreaId = prefs.getInt('selectedAreaId');
    if (_selectedAreaId != null) {
      Provider.of<CustomerProvider>(context, listen: false).fetchAllRestaurants(_selectedAreaId!, isRefresh: isRefresh);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('المطاعم')),
      body: Consumer<CustomerProvider>(
        builder: (context, provider, child) {
          if (_selectedAreaId == null) return const Center(child: Text("يرجى تحديد منطقة أولاً."));

          if (provider.isLoadingRestaurants && provider.allRestaurants.isEmpty) {
            return GridView.builder(padding: const EdgeInsets.all(15), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 15, mainAxisSpacing: 15, childAspectRatio: 0.7), itemCount: 6, itemBuilder: (context, index) => const ShimmerRestaurantCard());
          }
          if (provider.hasError && provider.allRestaurants.isEmpty) {
            return NetworkErrorWidget(message: 'فشل في جلب المطاعم', onRetry: () => _loadInitialData(isRefresh: true));
          }
          if (provider.allRestaurants.isEmpty) {
            return const Center(child: Text("لا توجد مطاعم متاحة حالياً"));
          }

          final sorted = provider.orderedRestaurants;
          return RefreshIndicator(
            onRefresh: () async => _loadInitialData(isRefresh: true),
            child: GridView.builder(
              padding: const EdgeInsets.all(15),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 15, mainAxisSpacing: 15, childAspectRatio: 0.7),
              itemCount: sorted.length,
              itemBuilder: (context, index) {
                return RestaurantCard(restaurant: sorted[index]);
              },
            ),
          );
        },
      ),
    );
  }
}
// ✨ ألصق هذا الكود في ملف re.dart

class PermissionService {
  static Future<bool> handleLocationPermission(BuildContext context) async {
    bool serviceEnabled = await geolocator.Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('خدمات الموقع معطلة. الرجاء تفعيل خدمات الموقع.'))
        );
      }
      return false;
    }

    geolocator.LocationPermission permission = await geolocator.Geolocator.checkPermission();
    if (permission == geolocator.LocationPermission.denied) {
      permission = await geolocator.Geolocator.requestPermission();
      if (permission == geolocator.LocationPermission.denied) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('تم رفض إذن الوصول للموقع.'))
          );
        }
        return false;
      }
    }

    if (permission == geolocator.LocationPermission.deniedForever) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم رفض إذن الموقع بشكل دائم، يرجى تفعيله من إعدادات التطبيق.'))
        );
      }
      return false;
    }

    return true;
  }
}

class MenuScreen extends StatefulWidget {
  final Restaurant restaurant;
  const MenuScreen({super.key, required this.restaurant});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

// A lightweight, on-device index for one restaurant's loaded menu.
// No remote search requests and no additional packages are required.
class _BeyteiMenuSearchEntry {
  final FoodItem item;
  final String title;
  final List<String> titleWords;
  final String details;
  final List<String> detailsWords;
  final String categories;
  final List<String> categoryWords;

  const _BeyteiMenuSearchEntry({
    required this.item,
    required this.title,
    required this.titleWords,
    required this.details,
    required this.detailsWords,
    required this.categories,
    required this.categoryWords,
  });
}

class _MenuScreenState extends State<MenuScreen> with WidgetsBindingObserver {
  int _selectedCategoryId = 0;
  List<dynamic> _subcategories = [];
  bool _isLoadingCats = true;
  // Per-store V36 display selection. Legacy is the safe default.
  String _storeLayoutMode = 'legacy';
  List<dynamic> _lastRawSections = const [];
  bool _shouldClearCart = true;
  bool _isRefreshingMenu = false;
  bool _pendingMenuRefreshFromPush = false;
  Timer? _menuStatusTimer;

  // Menu-only search; kept separate from the homepage/server search.
  final TextEditingController _menuSearchController = TextEditingController();
  final FocusNode _menuSearchFocus = FocusNode();
  final GlobalKey _menuSearchAnchor = GlobalKey();
  Timer? _menuSearchDebounce;
  String _menuSearchQuery = '';
  List<FoodItem>? _lastSearchSource;
  List<_BeyteiMenuSearchEntry> _menuSearchEntries = const [];
  List<FoodItem>? _lastSearchResultSource;
  String _lastSearchResultQuery = '';
  List<FoodItem> _lastSearchResult = const [];

  static String _normalizeMenuSearch(String input) {
    final cleaned = input.toLowerCase()
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
        .replaceAll('ـ', '')
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ؤ', 'و').replaceAll('ئ', 'ي')
        .replaceAll('ى', 'ي').replaceAll('ة', 'ه')
        .replaceAll('ی', 'ي').replaceAll('ک', 'ك')
        .replaceAll('پ', 'ب')
        .replaceAll(RegExp(r'[^\u0621-\u064Aa-z0-9]+'), ' ')
        .trim();
    if (cleaned.isEmpty) return '';
    return cleaned.split(RegExp(r'\s+')).map((original) {
      var word = original;
      if (word.length > 4 && word.startsWith('ال')) word = word.substring(2);
      switch (word) {
        case 'بركر':
        case 'برغر':
        case 'بيركر':
        case 'همبرغر':
          return 'برجر';
        case 'شاورمه':
          return 'شاورما';
        case 'بطاطس':
        case 'بطاطه':
          return 'بطاطا';
        case 'عصاير':
          return 'عصاير';
        default:
          return word;
      }
    }).join(' ');
  }

  // Optimal-string-alignment edit distance also counts swapped neighboring
  // letters as one typo; bounded to avoid searching distant/unrelated words.
  static int _menuTypoDistance(String a, String b, int limit) {
    if (a == b) return 0;
    if ((a.length - b.length).abs() > limit) return limit + 1;
    final m = b.length;
    var older = List<int>.generate(m + 1, (i) => i);
    var previous = List<int>.generate(m + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final current = List<int>.filled(m + 1, 0);
      current[0] = i;
      var minimum = i;
      for (var j = 1; j <= m; j++) {
        final substitution = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        var distance = min(min(previous[j] + 1, current[j - 1] + 1),
            previous[j - 1] + substitution);
        if (i > 1 && j > 1 &&
            a.codeUnitAt(i - 1) == b.codeUnitAt(j - 2) &&
            a.codeUnitAt(i - 2) == b.codeUnitAt(j - 1)) {
          distance = min(distance, older[j - 2] + 1);
        }
        current[j] = distance;
        minimum = min(minimum, distance);
      }
      if (minimum > limit) return limit + 1;
      older = previous;
      previous = current;
    }
    return previous[m];
  }

  static int? _menuTextMatchScore(
      String text, List<String> words, String query, List<String> terms) {
    if (text.isEmpty) return null;
    if (text == query) return 0;
    if (text.startsWith(query)) return 3;
    if (text.contains(query)) return 7;
    var total = 0;
    for (final term in terms) {
      int? best;
      for (final word in words) {
        int? score;
        if (word == term) {
          score = 0;
        } else if (term.length >= 2 && word.startsWith(term)) {
          score = 2;
        } else if (term.length >= 3 && word.contains(term)) {
          score = 4;
        } else if (term.length >= 3) {
          final allowance = term.length <= 5 ? 1 : 2;
          if (_menuTypoDistance(term, word, allowance) <= allowance) {
            score = 10;
          }
        }
        if (score != null && (best == null || score < best)) best = score;
        if (best == 0) break;
      }
      if (best == null) return null;
      total += best;
    }
    return 12 + total;
  }

  void _ensureMenuSearchIndex(List<FoodItem> menu) {
    if (identical(_lastSearchSource, menu)) return;
    final labels = <int, String>{
      for (final cat in _subcategories)
        if (cat is Map && cat['id'] is int)
          cat['id'] as int: cat['name']?.toString() ?? '',
    };
    _menuSearchEntries = menu.map((item) {
      final title = _normalizeMenuSearch(item.name);
      final description = _normalizeMenuSearch(
          item.description.replaceAll(RegExp(r'<[^>]*>'), ' '));
      final categories = _normalizeMenuSearch(item.allCategoryIds
          .map((id) => labels[id] ?? '').where((name) => name.isNotEmpty).join(' '));
      List<String> tokens(String value) => value.isEmpty
          ? const <String>[] : value.split(' ');
      return _BeyteiMenuSearchEntry(
        item: item,
        title: title,
        titleWords: tokens(title),
        details: description,
        detailsWords: tokens(description),
        categories: categories,
        categoryWords: tokens(categories),
      );
    }).toList(growable: false);
    _lastSearchSource = menu;
    _lastSearchResultSource = null;
  }

  List<FoodItem> _searchWithinCurrentMenu(List<FoodItem> menu) {
    final query = _menuSearchQuery;
    if (query.isEmpty) return menu;
    _ensureMenuSearchIndex(menu);
    if (identical(menu, _lastSearchResultSource) &&
        query == _lastSearchResultQuery) return _lastSearchResult;
    final terms = query.split(' ');
    final found = <({FoodItem food, int score, int order})>[];
    for (var i = 0; i < _menuSearchEntries.length; i++) {
      final entry = _menuSearchEntries[i];
      var rank = _menuTextMatchScore(entry.title, entry.titleWords, query, terms);
      if (rank == null && entry.details.isNotEmpty) {
        final combined = '${entry.title} ${entry.details}';
        rank = _menuTextMatchScore(combined,
            [...entry.titleWords, ...entry.detailsWords], query, terms);
        if (rank != null) rank += 65;
      }
      if (rank == null && entry.categories.isNotEmpty) {
        rank = _menuTextMatchScore(entry.categories, entry.categoryWords, query, terms);
        if (rank != null) rank += 125;
      }
      if (rank != null) found.add((food: entry.item, score: rank, order: i));
    }
    found.sort((a, b) {
      final score = a.score.compareTo(b.score);
      return score != 0 ? score : a.order.compareTo(b.order);
    });
    _lastSearchResultSource = menu;
    _lastSearchResultQuery = query;
    _lastSearchResult = List<FoodItem>.unmodifiable(found.map((r) => r.food));
    return _lastSearchResult;
  }

  void _onMenuSearchChanged(String text) {
    _menuSearchDebounce?.cancel();
    final normalized = _normalizeMenuSearch(text);
    if (normalized.isEmpty) {
      if (_menuSearchQuery.isNotEmpty) setState(() => _menuSearchQuery = '');
      return;
    }
    _menuSearchDebounce = Timer(const Duration(milliseconds: 180), () {
      if (mounted && normalized != _menuSearchQuery) {
        setState(() => _menuSearchQuery = normalized);
      }
    });
  }

  void _clearMenuSearch() {
    _menuSearchDebounce?.cancel();
    _menuSearchController.clear();
    _menuSearchFocus.unfocus();
    if (_menuSearchQuery.isNotEmpty) setState(() => _menuSearchQuery = '');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onScroll();
    });
  }

  void _focusMenuSearch() {
    final searchContext = _menuSearchAnchor.currentContext;
    if (searchContext == null) return;
    Scrollable.ensureVisible(searchContext,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic, alignment: 0.12).then((_) {
      if (mounted) _menuSearchFocus.requestFocus();
    });
  }

  Widget _buildMenuSearchField() {
    final primary = Theme.of(context).primaryColor;
    return Container(
      key: _menuSearchAnchor,
      margin: const EdgeInsets.fromLTRB(15, 12, 15, 9),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE7EDF3)),
      ),
      child: TextField(
        controller: _menuSearchController,
        focusNode: _menuSearchFocus,
        onChanged: _onMenuSearchChanged,
        textInputAction: TextInputAction.search,
        textDirection: TextDirection.rtl,
        autocorrect: true,
        enableSuggestions: true,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 15),
          hintText: _isMarketVisual ? 'ابحث في منتجات المسواك...' : 'ابحث عن وجبة في هذا المطعم...',
          hintStyle: TextStyle(color: Colors.blueGrey.shade400, fontSize: 13),
          prefixIcon: Icon(Icons.search_rounded, color: primary, size: 21),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _menuSearchController,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox(width: 0, height: 0)
                : IconButton(
              tooltip: 'مسح البحث',
              icon: const Icon(Icons.close_rounded, size: 19),
              color: Colors.blueGrey,
              onPressed: _clearMenuSearch,
            ),
          ),
        ),
      ),
    );
  }


  double _deliveryFee = -1.0;
  bool _isLoadingDeliveryFee = true;
  String _deliveryMessage = 'جاري التحقق من الموقع...';
  // هذه الإحداثيات تخص طلب المطعم الحالي، ولا تتغير عند تحديث GPS في main.dart.
  double? _deliveryLat;
  double? _deliveryLng;
  String _deliverySource = 'auto';
  bool _isUsingManualLocation = false;
  bool _isFetchingGps = false;
  double _originalFee = -1;
  double _deliveryDiscount = 0;
  int _quoteRequestId = 0;
  bool _resumeMenuGps = false;
  bool _menuAddressDialogOpen = false;
  bool _locationChangedNotice = false;
  Timer? _menuLocationTimer;

  // Local wall-clock timer only: never requests the network. Keeps automatic opening
  // and closing times correct even when a customer leaves the menu open.
  Timer? _openingBoundaryTimer;
  void _scheduleAvailabilityBoundary() {
    _openingBoundaryTimer?.cancel();
    if (!mounted) return;
    final provider = Provider.of<CustomerProvider>(context, listen: false);
    final statusUntil=provider.timeUntilLocalAvailabilityChange(widget.restaurant.id);
    final productUntil=provider.timeUntilProductAvailabilityChange(widget.restaurant.id);
    final until=statusUntil==null?productUntil:
    productUntil==null?statusUntil:
    (statusUntil<productUntil?statusUntil:productUntil);
    if (until == null) return;
    _openingBoundaryTimer = Timer(until + const Duration(seconds: 2), () async {
      if (!mounted) return;
      // A boundary must be verified with WordPress, not guessed from stale menu JSON.
      await provider.refreshRestaurantStatusNow(widget.restaurant.id);
      if (!mounted) return;
      provider.reapplyCachedAvailability(widget.restaurant.id);
      _scheduleAvailabilityBoundary();
    });
  }

  // Refresh when FCM reports an edit, even when multiple edits target the
  // same restaurant. There is no visible refresh button or silent snackbar.
  void _handleMenuUpdated() {
    final id = BeyteiMenuCacheEvents.changedRestaurant.value;
    if (mounted && (id == widget.restaurant.id || id == 0)) {
      unawaited(_refreshMenuSilently());
      if (_supportsMarketLayouts) unawaited(_fetchMarketLayout());
    }
  }

  Future<void> _refreshMenuSilently() async {
    // Do not drop an edit received while a previous menu refresh is running.
    // Coalesce such pushes into one follow-up request for this restaurant.
    if (_isRefreshingMenu) {
      _pendingMenuRefreshFromPush = true;
      return;
    }
    await _refreshMenuFromServer(silent: true);
  }

  // Pull-to-refresh explicitly bypasses the 8-hour menu cache. Silent push
  // uses exactly the same network and category-refresh pipeline without UI.
  Future<void> _refreshMenuManually() async {
    await _refreshMenuFromServer(silent: false);
    if (_supportsMarketLayouts) await _fetchMarketLayout();
  }

  Future<void> _refreshMenuFromServer({required bool silent}) async {
    if (_isRefreshingMenu || !mounted) return;
    setState(() => _isRefreshingMenu = true);
    final provider = Provider.of<CustomerProvider>(context, listen: false);
    try {
      // Always fetch the newest menu; no 8-hour cache shortcuts.
      await provider.fetchMenuForRestaurant(widget.restaurant.id,
          isRefresh: true, throwOnError: true);
      if (!mounted) return;
      final items = provider.menuItems[widget.restaurant.id] ?? <FoodItem>[];
      if (provider.hasBundledMenuFor(widget.restaurant.id)) {
        setState(() => _applyMenuSections(
            provider.sectionsFor(widget.restaurant.id), items));
      } else {
        // Legacy API: refresh categories too, and replace cached categories only
        // after a successful network response.
        final freshCats = await ApiService().getSubcategories(
            widget.restaurant.id, forceRefresh: true);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cats_${widget.restaurant.id}', jsonEncode(freshCats));
        await prefs.setInt('cats_cache_time_${widget.restaurant.id}',
            DateTime.now().millisecondsSinceEpoch);
        if (!mounted) return;
        setState(() => _applyMenuSections(freshCats, items));
      }
      await provider.refreshRestaurantStatusNow(widget.restaurant.id);
      if (!mounted) return;
      _scheduleAvailabilityBoundary();
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('تم تحديث المنيو والأقسام من السيرفر')));
      }
    } catch (error) {
      debugPrint('Beytei menu ${silent ? 'silent push' : 'pull'} refresh failed: $error');
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('تعذر تحديث المنيو، البيانات المحفوظة ما زالت متاحة: $error')));
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshingMenu = false);
        if (_pendingMenuRefreshFromPush) {
          _pendingMenuRefreshFromPush = false;
          unawaited(_refreshMenuSilently());
          if (_supportsMarketLayouts) unawaited(_fetchMarketLayout());
        }
      }
    }
  }

  List<dynamic> _sectionsWithMeals(List<dynamic> raw, List<FoodItem> menu) {
    if (menu.isEmpty) return <dynamic>[];
    final used = <int>{for (final item in menu) ...item.allCategoryIds};
    // Market > Drinks > Soda must keep Market and Drinks visible even when
    // products live only in the deepest category. Restaurant behavior unchanged.
    if (_isMarketVisual || _storeLayoutMode == 'hybrid') {
      final parents = <int, int>{};
      for (final section in raw) {
        if (section is! Map) continue;
        final id = int.tryParse('${section['id']}');
        final parent = int.tryParse('${section['parent']}');
        if (id != null && parent != null) parents[id] = parent;
      }
      for (final leaf in used.toList()) {
        var id = leaf;
        final seen = <int>{};
        while (parents.containsKey(id) && seen.add(id)) {
          final parent = parents[id]!;
          if (parent == widget.restaurant.id) break;
          used.add(parent);
          id = parent;
        }
      }
    }
    return raw.where((section) {
      if (section is! Map) return false;
      final id = int.tryParse(section['id']?.toString() ?? '');
      return id != null && used.contains(id);
    }).toList();
  }

  void _applyMenuSections(List<dynamic> sections, List<FoodItem> items) {
    _lastRawSections = List<dynamic>.from(sections);
    final visible = _sectionsWithMeals(sections, items);
    // Normalize IDs: the API may serialize section IDs as strings.
    _subcategories = visible.map((raw) {
      final section = Map<String, dynamic>.from(raw as Map);
      section['id'] = int.parse(section['id'].toString());
      section['name'] = section['name']?.toString() ?? 'القسم';
      return section;
    }).toList();
    _isLoadingCats = false;
    final validIds = <int>{0, for (final cat in _subcategories) cat['id'] as int};
    _categoryKeys.removeWhere((id, _) => !validIds.contains(id));
    _categoryChipKeys.removeWhere((id, _) => !validIds.contains(id));
    // Menu contents can change item heights and section positions.
    _sectionStartOffsets.clear();
    for (final id in validIds) {
      _categoryKeys.putIfAbsent(id, () => GlobalKey());
      _categoryChipKeys.putIfAbsent(id, () => GlobalKey());
    }
    _lastIndexedMenu = null; // rebuild buckets after a fresh section payload
    _lastSearchSource = null; // refresh search text/category index too
    _lastSearchResultSource = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _recordSectionOffsets();
      _onScroll();
    });
    if (_selectedCategoryId != 0 && !_categoryKeys.containsKey(_selectedCategoryId)) {
      _selectedCategoryId = 0;
    }
  }

  // V14: Keep a lightweight category index, refreshed only on new menu data
  // or changed section IDs. Food cards remain truly lazy via SliverList.builder.
  List<FoodItem>? _lastIndexedMenu;
  String _lastIndexedSectionKey = '';
  final Map<int, List<FoodItem>> _categoryItems = {};
  List<FoodItem> _uncategorizedItems = const <FoodItem>[];

  void _ensureCategoryIndex(List<FoodItem> menu) {
    final categoryIds = _subcategories.map((c) => c['id'] as int).toList();
    final key = categoryIds.join(',');
    if (identical(_lastIndexedMenu, menu) && _lastIndexedSectionKey == key) return;

    final buckets = <int, List<FoodItem>>{
      for (final id in categoryIds) id: <FoodItem>[],
    };
    final others = <FoodItem>[];
    for (final food in menu) {
      var matched = false;
      final seenIds = <int>{};
      for (final categoryId in food.allCategoryIds) {
        if (!seenIds.add(categoryId)) continue;
        final bucket = buckets[categoryId];
        if (bucket == null) continue;
        bucket.add(food);
        matched = true;
      }
      if (!matched) others.add(food);
    }
    _categoryItems
      ..clear()
      ..addAll(buckets);
    _uncategorizedItems = others;
    _lastIndexedMenu = menu;
    _lastIndexedSectionKey = key;
  }

  final ScrollController _scrollController = ScrollController();
  final ScrollController _categoryScrollController = ScrollController();
  final Map<int, GlobalKey> _categoryKeys = {};
  final Map<int, GlobalKey> _categoryChipKeys = {};
  final Map<int, double> _sectionStartOffsets = {};
  bool _isAutoScrolling = false;

  bool get _isMarketSystem => const ['market', 'grocery', 'meat'].contains(widget.restaurant.storeType);
  bool get _supportsMarketLayouts => const ['market', 'grocery'].contains(widget.restaurant.storeType);
  bool get _isMarketVisual => _supportsMarketLayouts && _storeLayoutMode == 'modern';
  List<Map<String, dynamic>> _marketBanners = [];
  Map<int, Map<String, dynamic>> _marketSectionStyles = {};
  Future<void> _fetchMarketLayout() async {
    if (!_supportsMarketLayouts) return;
    try {
      final response = await http.get(Uri.parse(
          '$BEYTEI_URL/wp-json/restaurant-app/v1/customer-market-layout/${widget.restaurant.id}'),
      ).timeout(API_TIMEOUT);
      if (response.statusCode != 200) return;
      final data = jsonDecode(response.body);
      if (data is! Map || data['banners'] is! List) return;
      final styles = <int, Map<String, dynamic>>{};
      for (final row in (data['sections'] as List? ?? const [])) {
        if (row is! Map) continue;
        final id = int.tryParse('${row['id']}');
        if (id != null) styles[id] = Map<String, dynamic>.from(row);
      }
      final rawMode=(data['display_mode']??'legacy').toString();
      final appliedMode=const ['legacy','modern','hybrid'].contains(rawMode)
          ? rawMode : 'legacy';
      final prefs=await SharedPreferences.getInstance();
      await prefs.setString('beytei_display_mode_v36_${widget.restaurant.id}',appliedMode);
      if (mounted) setState(() {
        _storeLayoutMode=appliedMode;
        _marketBanners = (data['banners'] as List)
            .whereType<Map>().map((b) => Map<String, dynamic>.from(b)).toList();
        _marketSectionStyles = styles;
        // Keep old 8-hour menu cache; only re-evaluate visible sections locally.
        if (_lastRawSections.isNotEmpty) {
          final menu=Provider.of<CustomerProvider>(context,listen:false)
              .menuItems[widget.restaurant.id] ?? const <FoodItem>[];
          _applyMenuSections(_lastRawSections, menu);
        }
      });
    } catch (error) {
      debugPrint('Miswak banners temporarily unavailable: $error');
    }
  }

  int _hybridModernRoot(int id) {
    if (_storeLayoutMode != 'hybrid' || id <= 0) return 0;
    final byId=<int,Map<String,dynamic>>{
      for(final row in _subcategories)
        if(row is Map<String,dynamic>) row['id'] as int:row,
    };
    var current=id; var modernRoot=0; final seen=<int>{};
    while(current>0 && seen.add(current)) {
      if (_marketSectionStyles[current]?['presentation_mode']=='modern') {
        modernRoot=current;
      }
      current=int.tryParse('${byId[current]?['parent']??0}')??0;
    }
    return modernRoot;
  }

  List<Map<String,dynamic>> get _hybridModernRoots {
    if (_storeLayoutMode!='hybrid') return const [];
    return _subcategories.whereType<Map<String,dynamic>>()
        .where((cat) => _hybridModernRoot(cat['id'] as int)==cat['id'])
        .toList();
  }

  void _goToPlatformCartFromHybrid(BuildContext pageContext) {
    final navigation=Provider.of<NavigationProvider>(context,listen:false);
    _shouldClearCart=false;
    Navigator.of(pageContext).pop();
    if(mounted) Navigator.pop(context);
    navigation.changeTab(3);
  }

  Future<void> _openHybridModernSection(int sectionId) async {
    if (_storeLayoutMode!='hybrid' || _hybridModernRoot(sectionId)==0) return;
    final allCats=_subcategories.whereType<Map<String,dynamic>>().map((cat)=>{
      ...cat,
      ...?_marketSectionStyles[cat['id'] as int],
    }).toList();
    final byId={for(final cat in allCats) cat['id'] as int:cat};
    final root=_hybridModernRoot(sectionId);
    final rootCat=byId[root];
    if(rootCat==null || !mounted) return;
    final provider=Provider.of<CustomerProvider>(context,listen:false);
    final store=provider.allRestaurants.firstWhere(
            (r)=>r.id==widget.restaurant.id,orElse:()=>widget.restaurant);
    await Navigator.push<void>(context,MaterialPageRoute(builder:(pageContext)=>
        Scaffold(backgroundColor:Colors.white,
          bottomNavigationBar:BeyteiMarketCartSummary(onCart:(){
            _goToPlatformCartFromHybrid(pageContext);
          }),
          body:Consumer<CustomerProvider>(builder:(ctx,customer,_)=>
              BeyteiVideoMarketStorefront(
                key:ValueKey('hybrid_$root'), store:store, rootCategoryId:root,
                headerName:'${rootCat['name']}',
                products:customer.menuItems[widget.restaurant.id] ?? const <FoodItem>[],
                categories:_subcategories.whereType<Map<String,dynamic>>().map((cat)=>{
                  ...cat,...?_marketSectionStyles[cat['id'] as int],
                }).toList(), banners:_marketBanners,
                onLocationEdit:_showLocationRequiredDialog,
                onRefresh:_refreshMenuManually,
                onBack:()=>Navigator.pop(pageContext),
                onCart:(){
                  _goToPlatformCartFromHybrid(pageContext);
                },
              ),
          ),
        ),
    ));
  }

  Widget _buildHybridMarketEntrances() {
    final roots=_hybridModernRoots;
    if(roots.isEmpty)return const SizedBox.shrink();
    return Padding(padding:const EdgeInsets.fromLTRB(14,12,14,4),
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        for(final cat in roots) Padding(
          padding:const EdgeInsets.only(bottom:10),
          child:Material(color:const Color(0xFFFFF4F4),
              borderRadius:BorderRadius.circular(15),
              child:InkWell(onTap:()=>_openHybridModernSection(cat['id'] as int),
                  borderRadius:BorderRadius.circular(15),
                  child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[
                    ClipRRect(borderRadius:BorderRadius.circular(11),
                        child:SizedBox(width:72,height:72,child:
                        (cat['image_url']??'').toString().isNotEmpty
                            ?CachedNetworkImage(imageUrl:'${cat['image_url']}',fit:BoxFit.cover,
                            errorWidget:(_,__,___)=>const Icon(Icons.storefront_rounded))
                            :const Icon(Icons.storefront_rounded,size:35,
                            color:BeyteiMarketPalette.brand))),
                    const SizedBox(width:12),
                    Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                      Text('${cat['name']}',style:const TextStyle(
                          fontSize:16,fontWeight:FontWeight.w800)),
                      const Text('تسوق الأقسام والعروض بشكل الماركت الحديث',
                          style:TextStyle(fontSize:11,color:Colors.black54)),
                    ])),
                    const Icon(Icons.chevron_left_rounded,
                        color:BeyteiMarketPalette.brand,size:26),
                  ])))),
        ),
      ]),
    );
  }

  Widget _buildMarketCategories() {
    if (!_isMarketVisual || _subcategories.isEmpty) return const SizedBox.shrink();
    final cats = _subcategories.take(12).toList();
    return Container(color: Colors.white,
      padding: const EdgeInsets.fromLTRB(10, 16, 10, 5),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            child: Text('تسوق حسب القسم', style: TextStyle(fontWeight: FontWeight.w800,
                fontSize: 16, color: Color(0xFF28201A)))),
        GridView.builder(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4, childAspectRatio: .88,
              mainAxisSpacing: 7, crossAxisSpacing: 6),
          itemCount: cats.length,
          itemBuilder: (context, i) {
            final cat = cats[i] as Map;
            final url = (cat['image_url'] ?? '').toString();
            final icon = (cat['icon'] ?? '🛒').toString();
            return InkWell(onTap: () => _scrollToCategory(cat['id'] as int),
              child: Column(children: [
                Expanded(child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(color: const Color(0xFFFAF2E8),
                    alignment: Alignment.center,
                    child: url.isEmpty ? Text(icon, style: const TextStyle(fontSize: 25))
                        : CachedNetworkImage(imageUrl: url, fit: BoxFit.cover,
                        width: double.infinity, height: double.infinity,
                        errorWidget: (_, __, ___) => Text(icon,
                            style: const TextStyle(fontSize: 25))),
                  ),
                )),
                const SizedBox(height: 3),
                Text((cat['name'] ?? '').toString(), maxLines: 1,
                    overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
              ]),
            );
          },
        ),
      ]),
    );
  }

  Widget _productsSliver(List<FoodItem> products) {
    if (_isMarketVisual) {
      return SliverPadding(padding: const EdgeInsets.fromLTRB(11, 7, 11, 6),
        sliver: SliverGrid(
          delegate: SliverChildBuilderDelegate(
                  (context, i) => BeyteiMarketProductTile(
                  key: ValueKey('market_${products[i].id}'), food: products[i]),
              childCount: products.length,
              addRepaintBoundaries: true, addAutomaticKeepAlives: false),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, childAspectRatio: .70,
              mainAxisSpacing: 10, crossAxisSpacing: 10),
        ),
      );
    }
    return SliverList(delegate: SliverChildBuilderDelegate(
          (context, i) => FoodCard(key: ValueKey(products[i].id),
          food: products[i], isMarket: _isMarketSystem),
      childCount: products.length, addRepaintBoundaries: true,
      addAutomaticKeepAlives: false,
    ));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    BeyteiMenuCacheEvents.menuChangeSequence.addListener(_handleMenuUpdated);
    BeyteiGrowth.instance.record('restaurant_view', restaurantId: widget.restaurant.id);
    _menuLocationTimer = Timer.periodic(const Duration(minutes: 2), (_) {
      if (mounted && ModalRoute.of(context)?.isCurrent == true &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(_refreshDeviceWhileMenuOpen());
      }
    });
    // While this route is visible, keep real opening flags fresh.
    _menuStatusTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (!mounted ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          ModalRoute.of(context)?.isCurrent != true) return;
      final provider = Provider.of<CustomerProvider>(context, listen: false);
      unawaited(provider.refreshRestaurantStatusNow(widget.restaurant.id));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_supportsMarketLayouts) {
        final prefs=await SharedPreferences.getInstance();
        final cached=prefs.getString('beytei_display_mode_v36_${widget.restaurant.id}');
        if (mounted && const ['legacy','modern','hybrid'].contains(cached)) {
          setState(() => _storeLayoutMode=cached!);
        }
      }
      await _initData();
      unawaited(_fetchMarketLayout());
      if (!mounted) return;
      final provider = Provider.of<CustomerProvider>(context, listen: false);
      unawaited(provider.refreshRestaurantStatusNow(widget.restaurant.id));
      final accepting = provider.acceptingOrdersFor(widget.restaurant.id) ?? widget.restaurant.isOpen;
      if (accepting && widget.restaurant.isDeliverable) {
        _performFullLocationAndFeeCheck();
      } else {
        setState(() {
          _isLoadingDeliveryFee = false;
          _deliveryFee = -1;
          _deliveryMessage = 'التصفح فقط - الطلب غير متاح حالياً';
        });
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(_refreshMenuOnResume());
      if (_resumeMenuGps) {
        _resumeMenuGps = false;
        unawaited(_resumeMenuGpsFromSettings());
      } else if (ModalRoute.of(context)?.isCurrent == true) {
        unawaited(_refreshDeviceWhileMenuOpen());
      }
    }
  }

  Future<void> _refreshMenuOnResume() async {
    if (!mounted) return;
    final provider = Provider.of<CustomerProvider>(context, listen: false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final menuWasDirty = prefs.getBool('beytei_menu_dirty_${widget.restaurant.id}') ?? false;
    await provider.refreshRestaurantStatusNow(widget.restaurant.id);
    // Background FCM writes a dirty flag in SharedPreferences. Normal entry
    // still respects the menu TTL when no product/category edit occurred.
    await provider.fetchMenuForRestaurant(widget.restaurant.id);
    if (!mounted) return;
    final items = provider.menuItems[widget.restaurant.id] ?? const <FoodItem>[];
    if (provider.hasBundledMenuFor(widget.restaurant.id)) {
      setState(() => _applyMenuSections(provider.sectionsFor(widget.restaurant.id), items));
    } else if (menuWasDirty) {
      // On legacy WordPress the sections use a separate cache: background
      // notifications must invalidate and refetch that cache as well.
      try {
        final cats = await ApiService().getSubcategories(widget.restaurant.id,
            forceRefresh: true);
        await prefs.setString('cats_${widget.restaurant.id}', jsonEncode(cats));
        await prefs.setInt('cats_cache_time_${widget.restaurant.id}',
            DateTime.now().millisecondsSinceEpoch);
        if (mounted) setState(() => _applyMenuSections(cats, items));
      } catch (error) {
        debugPrint('Beytei legacy sections refresh on resume failed: $error');
      }
    }
    if (mounted) _scheduleAvailabilityBoundary();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    BeyteiMenuCacheEvents.menuChangeSequence.removeListener(_handleMenuUpdated);
    _openingBoundaryTimer?.cancel();
    _menuStatusTimer?.cancel();
    _menuLocationTimer?.cancel();
    _menuSearchDebounce?.cancel();
    _menuSearchController.dispose();
    _menuSearchFocus.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _categoryScrollController.dispose();
    super.dispose();
  }

  bool _validCoordinates(double lat, double lng) =>
      lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180 &&
          !(lat == 0 && lng == 0);

  bool _isManualSource(String value) =>
      value.toLowerCase().contains('manual') || value.toLowerCase().contains('map');

  bool _campaignIncludesRestaurant(PremiumCampaignProvider premium) {
    final config = premium.config;
    if (config == null) return false;
    final raw = config['included_restaurants'];
    if (raw is! List || raw.isEmpty) return true;
    return raw.any((id) => int.tryParse(id.toString()) == widget.restaurant.id);
  }

  // يستعمل منطق مزود العروض نفسه، مع دعم التوصيل المجاني (0 دينار).
  Map<String, dynamic> _discountForDestination(
      PremiumCampaignProvider premium, double lat, double lng, double baseFee) {
    if (!_campaignIncludesRestaurant(premium) || baseFee < 0) {
      return {'display_fee': baseFee, 'discount_amount': 0.0,
        'has_discount': false, 'message': '', 'is_outside_polygon': false};
    }
    final result = premium.checkDeliveryDiscount(
      userLat: lat, userLng: lng, originalDeliveryFee: baseFee,
    );
    final config = premium.config;
    if (config != null && config['discount_type'] == 'delivery_fee' &&
        premium.targetPolygon.isNotEmpty && premium.discountedDeliveryFee == 0 &&
        premium.isPointInsidePolygon(lat, lng) && baseFee > 0) {
      return {'display_fee': 0.0, 'discount_amount': baseFee,
        'has_discount': true, 'message': 'توصيل مجاني ضمن منطقة العرض',
        'is_outside_polygon': false};
    }
    return result;
  }

  Future<void> _performFullLocationAndFeeCheck() async {
    if (!mounted) return;
    final request = ++_quoteRequestId;
    setState(() {
      _isLoadingDeliveryFee = true;
      _deliveryMessage = 'جاري تحديد سعر التوصيل...';
    });
    try {
      await DeliveryLocationSession.load();
      if (!mounted || request != _quoteRequestId) return;
      var fix = DeliveryLocationSession.selected;
      if (fix == null || !fix.isManual) {
        final age = fix == null ? null : DateTime.now().difference(fix.capturedAt);
        final fresh = await DeliveryLocationSession.measure(
          force: age == null || age.isNegative || age > const Duration(seconds: 15));
        if (!mounted || request != _quoteRequestId) return;
        final active = DeliveryLocationSession.selected;
        if (active?.isManual == true) {
          fix = active;
        } else if (fresh != null &&
            !(fix != null && DeliveryLocationSession.priceLocked &&
              fix.distanceTo(fresh) > VerifiedDeliveryLocation.majorMovementMeters)) {
          await DeliveryLocationSession.select(fresh);
          fix = fresh;
        } else {
          setState(() {
            _deliveryFee = -1;
            _isLoadingDeliveryFee = false;
            _locationChangedNotice = fresh != null;
            _deliveryMessage = fresh == null
              ? 'حدد عنوان التوصيل لحساب الأجرة. يمكنك متابعة التصفح.'
              : 'تغيّر موقع الهاتف. اختر عنوان التوصيل لحساب الأجرة.';
          });
          return;
        }
      }
      if (!mounted || request != _quoteRequestId || fix == null) return;
      await _applyMenuDestination(fix);
    } catch (_) {
      if (mounted && request == _quoteRequestId) setState(() {
        _isLoadingDeliveryFee = false;
        _deliveryFee = -1;
        _deliveryMessage = 'حدد عنوان التوصيل، أو تابع تصفح المنيو.';
      });
    }
  }

  Future<void> _applyMenuDestination(VerifiedDeliveryLocation fix) async {
    if (!mounted) return;
    DeliveryLocationSession.lockQuote();
    setState(() {
      _deliveryLat = fix.latitude;
      _deliveryLng = fix.longitude;
      _deliverySource = fix.source;
      _isUsingManualLocation = fix.isManual;
      _locationChangedNotice = false;
    });
    await _calculateDeliveryFee();
  }

  Future<void> _refreshDeviceWhileMenuOpen() async {
    if (!mounted || _isFetchingGps || _isLoadingDeliveryFee ||
        _menuAddressDialogOpen) return;
    await DeliveryLocationSession.load();
    if (!mounted) return;
    final active = DeliveryLocationSession.selected;
    if (active != null && active.isManual) {
      if (_deliveryLat != active.latitude || _deliveryLng != active.longitude) {
        await _applyMenuDestination(active);
      }
      return;
    }
    final fresh = await DeliveryLocationSession.measure(force: true);
    if (!mounted || fresh == null || _isFetchingGps || _isLoadingDeliveryFee ||
        ModalRoute.of(context)?.isCurrent != true) return;
    if (DeliveryLocationSession.selected?.isManual == true) return;
    if (active == null || _deliveryFee < 0) {
      if (active == null || !DeliveryLocationSession.priceLocked ||
          active.distanceTo(fresh) <= VerifiedDeliveryLocation.majorMovementMeters) {
        await DeliveryLocationSession.select(fresh);
        if (mounted) await _applyMenuDestination(fresh);
      }
    } else if (active.distanceTo(fresh) > VerifiedDeliveryLocation.majorMovementMeters) {
      setState(() => _locationChangedNotice = true);
    }
  }

  Future<void> _calculateDeliveryFee() async {
    final lat = _deliveryLat;
    final lng = _deliveryLng;
    final destination = DeliveryLocationSession.selected;
    if (!mounted || lat == null || lng == null || !_validCoordinates(lat, lng) ||
        destination == null || destination.latitude != lat || destination.longitude != lng) {
      if (mounted) setState(() {_deliveryFee = -1; _isLoadingDeliveryFee = false;});
      return;
    }
    final request = ++_quoteRequestId;
    setState(() {
      _isLoadingDeliveryFee = true;
      _deliveryMessage = 'جاري حساب السعر والعروض...';
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final areaId = prefs.getInt('selectedAreaId') ?? prefs.getInt('shared_area_id') ?? 0;
      final areaName = prefs.getString('selectedAreaName') ?? prefs.getString('shared_area_name') ?? 'المنطقة';
      final config = Provider.of<DeliveryConfigProvider>(context, listen: false);
      final premium = Provider.of<PremiumCampaignProvider>(context, listen: false);
      if (config.cachedConfig == null) await config.fetchAndCacheConfig();
      if (premium.config == null) await premium.fetchCampaignConfig(areaId);
      if (!mounted || request != _quoteRequestId) return;
      // لا نعرض أجرة افتراضية على أنها تسعيرة مؤكدة من السيرفر.
      if (config.cachedConfig == null) {
        setState(() {_deliveryFee = -1; _isLoadingDeliveryFee = false;
        _deliveryMessage = 'تعذر جلب تسعيرة التوصيل، أعد المحاولة';});
        return;
      }
      final result = config.calculateFeeDetails(
        userLat: lat, userLng: lng, restaurantId: widget.restaurant.id,
        areaId: areaId, areaName: areaName,
      );
      final baseFee = (result['fee'] as num?)?.toDouble() ?? -1;
      if (baseFee < 0) throw StateError('No valid delivery quote');
      final discount = _discountForDestination(premium, lat, lng, baseFee);
      final amount = (discount['display_fee'] as num?)?.toDouble() ?? baseFee;
      final discountValue = (discount['discount_amount'] as num?)?.toDouble() ?? 0;
      final serviceFee = (result['service_fee'] as num?)?.toDouble() ?? 0;
      final cashback = (result['cashback_amount'] as num?)?.toDouble() ?? 0;
      final message = (result['message'] ?? '').toString();
      if (DeliveryLocationSession.selected != destination) {
        if (mounted) setState(() { _isLoadingDeliveryFee = false; _deliveryFee = -1; });
        return;
      }
      final quote = <String, dynamic>{
        'restaurant_id': widget.restaurant.id,
        'lat': lat, 'lng': lng, 'source': _deliverySource,
        'area_id': areaId, 'area_name': areaName,
        'original_fee': baseFee, 'display_fee': amount,
        'service_fee': serviceFee, 'cashback': cashback,
        'discount_amount': discountValue,
        'has_discount': discount['has_discount'] == true,
        'is_outside_polygon': discount['is_outside_polygon'] == true,
        'discount_message': (discount['message'] ?? '').toString(),
        'message': message,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };
      if (!mounted || request != _quoteRequestId) return;
      DeliveryLocationSession.saveQuote(widget.restaurant.id, quote);
      setState(() {
        _deliveryFee = amount;
        _originalFee = baseFee;
        _deliveryDiscount = discountValue;
        _deliveryMessage = message;
        _isLoadingDeliveryFee = false;
      });
    } catch (e) {
      debugPrint('Menu fee calculation failed: $e');
      if (mounted && request == _quoteRequestId) setState(() {
        _deliveryFee = -1;
        _isLoadingDeliveryFee = false;
        _deliveryMessage = 'تعذر حساب التوصيل؛ حاول مجدداً';
      });
    }
  }

  // المستخدم هو من يطلب الانتقال إلى موقعه الحالي. إذا فشل GPS لا نمسح موقعه اليدوي.
  Future<void> _tryUseCurrentGpsInMenu() async {
    if (_isFetchingGps || !mounted) return;
    setState(() => _isFetchingGps = true);
    DeliveryGpsResult? result;
    try {
      result = await DeliveryLocationUi.requestCurrent(context,
        onSettings: () => _resumeMenuGps = true);
      if (!mounted) return;
      if (result.fix != null) {
        await DeliveryLocationSession.select(result.fix!);
        if (mounted) await _applyMenuDestination(result.fix!);
      }
    } catch (_) {
      _showMenuLocationMessage('تعذر تحديث الموقع. اختر عنوانك من الخريطة.');
    } finally {
      if (mounted) setState(() => _isFetchingGps = false);
    }
    if (!mounted || result == null) return;
    if (result.action != DeliveryGpsAction.settings) _resumeMenuGps = false;
    if (result.action == DeliveryGpsAction.map) await _handleManualLocationPickInMenu();
  }

  Future<void> _resumeMenuGpsFromSettings() async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    final fix = await DeliveryLocationSession.measure(force: true);
    if (!mounted) return;
    if (fix != null) {
      await DeliveryLocationSession.select(fix);
      if (mounted) await _applyMenuDestination(fix);
    } else {
      _showMenuLocationMessage('لم يتوفر موقع دقيق بعد. يمكنك اختيار الخريطة.');
    }
  }

  void _showMenuLocationMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message), behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 4),
    ));
  }

  Widget _buildManualLocationNotice() {
    final needsLocation = !_isLoadingDeliveryFee && _deliveryFee < 0;
    if (!_isUsingManualLocation && !needsLocation && !_locationChangedNotice) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 2),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFFFF7E8),
        borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_locationChangedNotice ? 'تغيّر موقع الهاتف' :
            needsLocation ? 'حدد عنوان التوصيل لحساب الأجرة' : 'موقع التوصيل محدد يدوياً',
          style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(needsLocation ? 'يمكنك تصفح المنتجات وإضافة ما تريده دون إذن الموقع.'
            : _locationChangedNotice ? 'أبقِ العنوان المختار أو حدّثه قبل الطلب.'
            : 'الأجرة محسوبة لهذا العنوان.',
          style: const TextStyle(fontSize: 12)),
        Wrap(spacing: 8, children: [
          TextButton.icon(
            onPressed: _isFetchingGps ? null : _tryUseCurrentGpsInMenu,
            icon: const Icon(Icons.my_location, size: 17),
            label: const Text('موقعي الحالي')),
          TextButton.icon(
            onPressed: _isFetchingGps ? null : _showLocationRequiredDialog,
            icon: const Icon(Icons.map_outlined, size: 17),
            label: const Text('اختيار عنوان')),
        ]),
      ]),
    );
  }

  Future<void> _showLocationRequiredDialog() async {
    if (!mounted || _menuAddressDialogOpen || _isFetchingGps) return;
    _menuAddressDialogOpen = true;
    String? action;
    try {
      action = await DeliveryLocationUi.chooseAddress(context);
    } finally {
      _menuAddressDialogOpen = false;
    }
    if (!mounted || action == null) return;
    if (action == 'gps') {
      await _tryUseCurrentGpsInMenu();
    } else if (action == 'map') {
      await _handleManualLocationPickInMenu();
    } else {
      final fix = action.startsWith('saved:')
        ? await DeliveryLocationSession.chooseSaved(action.substring(6))
        : action.startsWith('name:')
          ? await DeliveryLocationSession.saveSelectedAs(action.substring(5)) : null;
      if (mounted && fix != null) await _applyMenuDestination(fix);
    }
  }

  Future<bool> _handleManualLocationPickInMenu() async {
    if (!mounted || _isFetchingGps) return false;
    try {
      final hint = DeliveryLocationSession.lastMapHint;
      final active = DeliveryLocationSession.selected;
      final result = await Navigator.push(context, MaterialPageRoute(
        builder: (_) => MapLocationPicker(
          mapStyleUrl: 'https://tiles.openfreemap.org/styles/liberty',
          initialLat: active?.latitude ?? hint?.latitude,
          initialLng: active?.longitude ?? hint?.longitude,
        ),
      ));
      if (!mounted || result is! Map || result['lat'] == null ||
          result['lng'] == null) return false;
      final fix = DeliveryLocationSession.selected;
      if (fix == null || !fix.isManual) return false;
      await _applyMenuDestination(fix);
      return _deliveryFee >= 0;
    } catch (_) {
      if (mounted) _showMenuLocationMessage('تعذر فتح الخريطة. حاول مرة أخرى.');
      return false;
    }
  }

  void _retryCalculation() {
    unawaited(_showLocationRequiredDialog());
  }

  Future<bool> _cachedSectionsStillValid(SharedPreferences prefs, int id) async {
    final t = prefs.getInt('cats_cache_time_$id') ?? 0;
    if (prefs.getBool('beytei_menu_dirty_$id') ?? false) return false;
    final age = DateTime.now().millisecondsSinceEpoch - t;
    return t > 0 && age >= 0 && age < AppConstants.menuCacheLifetime.inMilliseconds;
  }

  Future<void> _initData() async {
    final provider = Provider.of<CustomerProvider>(context, listen: false);
    await provider.fetchMenuForRestaurant(widget.restaurant.id);
    if (!mounted) return;
    _scheduleAvailabilityBoundary();
    final items = provider.menuItems[widget.restaurant.id] ?? const <FoodItem>[];

    final accepting = provider.acceptingOrdersFor(widget.restaurant.id);
    if (accepting != null &&
        !provider.hasFreshLiveStatus(widget.restaurant.id)) {
      provider.updateSingleRestaurantStatus(widget.restaurant.id, accepting,
          widget.restaurant.autoOpenTime, widget.restaurant.autoCloseTime);
    }

    // V13 menu endpoint already contains categories: zero extra HTTP calls.
    if (provider.hasBundledMenuFor(widget.restaurant.id)) {
      setState(() => _applyMenuSections(
          provider.sectionsFor(widget.restaurant.id), items));
      return;
    }

    // Legacy WooCommerce only: first display cached sections without waiting.
    final prefs = await SharedPreferences.getInstance();
    final cacheKey = 'cats_${widget.restaurant.id}';
    final cachedCats = prefs.getString(cacheKey);
    List<dynamic> cached = <dynamic>[];
    if (cachedCats != null) {
      try {
        final decoded = jsonDecode(cachedCats);
        if (decoded is List) cached = decoded;
        if (mounted) setState(() => _applyMenuSections(cached, items));
      } catch (_) {}
    }
    if (cachedCats != null && await _cachedSectionsStillValid(prefs, widget.restaurant.id)) {
      return;
    }
    try {
      final cats = await ApiService().getSubcategories(widget.restaurant.id);
      await prefs.setString(cacheKey, jsonEncode(cats));
      await prefs.setInt('cats_cache_time_${widget.restaurant.id}',
          DateTime.now().millisecondsSinceEpoch);
      if (mounted) setState(() => _applyMenuSections(cats, items));
    } catch (e) {
      if (mounted && cachedCats == null) setState(() => _isLoadingCats = false);
    }
  }

  // Every visible section contributes an absolute scroll anchor. Keeping the
  // anchors already passed means the active section remains accurate even when
  // Flutter lazily disposes off-screen food cards.
  void _recordSectionOffsets() {
    if (!_scrollController.hasClients) return;
    for (final category in _subcategories) {
      final id = category['id'] as int;
      final context = _categoryKeys[id]?.currentContext;
      final render = context?.findRenderObject();
      if (render is! RenderBox || !render.attached || !render.hasSize) continue;
      final top = render.localToGlobal(Offset.zero).dy;
      if (!top.isFinite) continue;
      _sectionStartOffsets[id] = _scrollController.offset + top -
          MediaQuery.of(this.context).padding.top - kToolbarHeight;
    }
  }

  void _onScroll() {
    if (!mounted || !_scrollController.hasClients || _isAutoScrolling ||
        _menuSearchQuery.isNotEmpty) return;
    _recordSectionOffsets();
    final offset = _scrollController.offset;
    // 55px sticky category rail lives below the pinned app bar.
    final threshold = offset + 55.0;
    int active = 0;
    double passedOffset = double.negativeInfinity;
    for (final category in _subcategories) {
      final id = category['id'] as int;
      final start = _sectionStartOffsets[id];
      if (start != null && start <= threshold && start >= passedOffset) {
        active = id;
        passedOffset = start;
      }
    }
    // On the first layout no heading positions may be available yet.
    if (_selectedCategoryId != active) {
      setState(() => _selectedCategoryId = active);
      _scrollCategoryBarToActive(active);
    }
  }

  Future<void> _scrollToCategory(int id) async {
    if (!mounted || !_scrollController.hasClients || _isAutoScrolling) return;
    setState(() {
      _selectedCategoryId = id;
      _isAutoScrolling = true;
    });
    _scrollCategoryBarToActive(id);
    try {
      if (id == 0) {
        await _scrollController.animateTo(0, duration: const Duration(
            milliseconds: 370), curve: Curves.easeInOutCubic);
      } else {
        // First attempt precise RenderBox target (legacy behavior).
        final targetKey = _categoryKeys[id];
        var target = _sectionStartOffsets[id];
        final render = targetKey?.currentContext?.findRenderObject();
        if (render is RenderBox && render.attached && render.hasSize) {
          final top = render.localToGlobal(Offset.zero).dy;
          target = _scrollController.offset + top -
              MediaQuery.of(context).padding.top - kToolbarHeight - 58.0;
        }
        if (target == null) {
          // For a never-rendered distant sliver, seek in large bounded chunks.
          // No eager creation of hundreds of FoodCard widgets is required.
          final requestedIndex = _subcategories.indexWhere((e) => e['id'] == id);
          final previousIndex = _subcategories.lastIndexWhere((e) {
            final start = _sectionStartOffsets[e['id']];
            return start != null && start <= _scrollController.offset + 55;
          });
          final currentIndex = previousIndex < 0 ? 0 : previousIndex;
          final forward = requestedIndex >= currentIndex;
          for (var step = 0; step < 240 && mounted; step++) {
            final extent = _scrollController.position;
            // Never skip a short section while seeking through lazy slivers.
            final delta = extent.viewportDimension * 0.70;
            final next = (_scrollController.offset + (forward ? delta : -delta))
                .clamp(extent.minScrollExtent, extent.maxScrollExtent).toDouble();
            if ((next - _scrollController.offset).abs() < 1) break;
            _scrollController.jumpTo(next);
            await WidgetsBinding.instance.endOfFrame;
            _recordSectionOffsets();
            target = _sectionStartOffsets[id];
            if (target != null) break;
          }
        }
        if (target != null && mounted && _scrollController.hasClients) {
          final extent = _scrollController.position;
          await _scrollController.animateTo(
            target.clamp(extent.minScrollExtent, extent.maxScrollExtent).toDouble(),
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeInOutCubic,
          );
        }
      }
    } finally {
      if (mounted) {
        _isAutoScrolling = false;
        _recordSectionOffsets();
        _onScroll();
      }
    }
  }

  void _scrollCategoryBarToActive(int id) {
    if (!_categoryScrollController.hasClients) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_categoryScrollController.hasClients) return;
      final render = _categoryChipKeys[id]?.currentContext?.findRenderObject();
      if (render is! RenderBox || !render.attached || !render.hasSize) return;
      final viewport = RenderAbstractViewport.of(render);
      final position = _categoryScrollController.position;
      final target = viewport.getOffsetToReveal(render, 0.5).offset
          .clamp(position.minScrollExtent, position.maxScrollExtent).toDouble();
      if ((position.pixels - target).abs() < 4) return;
      unawaited(_categoryScrollController.animateTo(target,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic));
    });
  }

  Future<bool> _onWillPop() async {
    if (!_shouldClearCart) return true;
    final cart = Provider.of<CartProvider>(context, listen: false);
    if (cart.cartCount > 0) {
      bool? exit = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: const Text("تفريغ السلة", textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold)),
          content: const Text("سيتم تفريغ محتويات السلة، هل أنت متأكد؟", textAlign: TextAlign.center),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("نعم"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.grey.shade200),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("لا"),
            ),
          ],
        ),
      );
      if (exit == true) {
        cart.clearCart();
        return true;
      }
      return false;
    }
    DeliveryLocationSession.releasePriceLock();
    return true;
  }

  // No extra HTTP call while entering menu: availability is bundled with menu.
  Future<void> _checkRestaurantStatusNow() async {
    final provider=Provider.of<CustomerProvider>(context,listen:false);
    final accepting=provider.acceptingOrdersFor(widget.restaurant.id);
    if(accepting==false){
      provider.updateSingleRestaurantStatus(widget.restaurant.id,false,
          widget.restaurant.autoOpenTime,widget.restaurant.autoCloseTime);
    }
  }

  Widget _buildDeliveryFeeWidget() {
    Color bgColor = Colors.white24;
    Color textColor = Colors.white;
    IconData icon = Icons.delivery_dining;
    String displayText = '';
    VoidCallback? onTapAction = _isFetchingGps ? null : _showLocationRequiredDialog;

    if (_isLoadingDeliveryFee) {
      displayText = 'جاري الحساب...';
      icon = Icons.hourglass_empty;
    } else if (_deliveryFee == -1.0) {
      bgColor = Colors.redAccent.withOpacity(0.9);
      displayText = 'حدد موقعك لحساب التوصيل';
      icon = Icons.location_off;
      onTapAction = _retryCalculation;
    } else if (_deliveryFee == 0) {
      bgColor = Colors.green.withOpacity(0.8);
      displayText = 'توصيل مجاني';
      icon = Icons.check_circle;
    } else {
      displayText = 'التوصيل  ${NumberFormat('#,###', 'ar_IQ').format(_deliveryFee)} د.ع';
      if (_deliveryMessage.contains('الافتراضي') || _deliveryMessage.contains('موحدة')) {
        bgColor = Colors.amber.withOpacity(0.8);
      }
    }

    return GestureDetector(
      onTap: onTapAction,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          border: onTapAction != null ? Border.all(color: Colors.white54) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: textColor, size: 16),
            const SizedBox(width: 6),
            Text(displayText, style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuShimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade300,
      highlightColor: Colors.grey.shade100,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(height: 20, width: double.infinity, color: Colors.white),
                  const SizedBox(height: 6),
                  Container(height: 12, width: 100, color: Colors.white),
                  const SizedBox(height: 12),
                  Container(height: 20, width: 60, color: Colors.white),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(width: 110, height: 110, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12))),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: _isMarketVisual
            ? Consumer<CustomerProvider>(builder: (context, customer, _) =>
            BeyteiVideoMarketStorefront(
              store: customer.allRestaurants.firstWhere(
                      (r) => r.id == widget.restaurant.id,
                  orElse: () => widget.restaurant),
              products: customer.menuItems[widget.restaurant.id] ?? const <FoodItem>[],
              categories: _subcategories.map((section) => {
                ...section,
                ...?_marketSectionStyles[int.tryParse('${section['id']}')],
              }).toList(),
              banners: _marketBanners,
              onLocationEdit: _showLocationRequiredDialog,
              onRefresh: _refreshMenuManually,
              onBack: () async {
                if (await _onWillPop() && mounted) Navigator.pop(context);
              },
              onCart: () {
                _shouldClearCart = false;
                Navigator.pop(context);
                Provider.of<NavigationProvider>(context, listen: false).changeTab(3);
              },
            ))
            : RefreshIndicator(
          onRefresh: _refreshMenuManually,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            controller: _scrollController,
            slivers: [
              SliverAppBar(
                expandedHeight: _isMarketVisual ? 162.0 : 220.0,
                backgroundColor: _isMarketVisual ? const Color(0xFFB80A25) : null,
                pinned: true,
                // No explicit refresh button: pull down on the menu instead.
                leading: IconButton(
                  icon: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
                    child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                  ),
                  onPressed: () async {
                    if (await _onWillPop() && mounted) Navigator.pop(context);
                  },
                ),
                actions: [
                  IconButton(
                    tooltip: 'البحث في المنيو',
                    onPressed: _focusMenuSearch,
                    icon: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: const BoxDecoration(
                          color: Colors.black45, shape: BoxShape.circle),
                      child: const Icon(Icons.search_rounded, color: Colors.white, size: 20),
                    ),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_isMarketVisual) const ColoredBox(color: Color(0xFFB80A25))
                      else CachedNetworkImage(imageUrl: widget.restaurant.imageUrl, fit: BoxFit.cover),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.black.withOpacity(0.4), Colors.transparent, Colors.black.withOpacity(0.9)],
                            stops: const [0.0, 0.4, 1.0],
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 15,
                        left: 15,
                        right: 15,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.restaurant.name, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            _buildDeliveryFeeWidget()
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Closed restaurants remain browsable; all add-to-cart actions stay disabled.
              SliverToBoxAdapter(child: Consumer<CustomerProvider>(
                builder: (context, provider, _) {
                  final accepting = provider.acceptingOrdersFor(widget.restaurant.id) ??
                      widget.restaurant.isOpen;
                  final deliverable = provider.allRestaurants.any((r) =>
                  r.id == widget.restaurant.id && r.isDeliverable) || widget.restaurant.isDeliverable;
                  if (accepting && deliverable) return const SizedBox.shrink();
                  final hours = provider.openingLabelFor(widget.restaurant.id, widget.restaurant);
                  return Container(
                    margin: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.orange.shade200)),
                    child: Row(children: [
                      const Icon(Icons.storefront_outlined, color: Colors.deepOrange),
                      const SizedBox(width: 10),
                      Expanded(child: Text(!deliverable
                          ? 'يمكنك تصفح المنيو، لكن التوصيل غير متاح إلى منطقتك الآن.'
                          : '${_isMarketVisual ? 'المتجر' : 'المطعم'} مغلق حالياً ولا يستقبل الطلبات. وقت الفتح: $hours. يمكنك تصفح المنتجات الآن.',
                          style: const TextStyle(fontWeight: FontWeight.w600))),
                    ]),
                  );
                },
              )),
              SliverToBoxAdapter(child: _buildManualLocationNotice()),
              if (_deliveryDiscount > 0 && _originalFee > _deliveryFee)
                SliverToBoxAdapter(child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 9, 16, 3),
                  child: Row(children: [
                    Icon(Icons.local_offer_rounded, color: Color(0xFF168565), size: 17),
                    SizedBox(width: 7),
                    Expanded(child: Text('عرض التوصيل محسوب ضمن السعر الظاهر',
                        style: TextStyle(color: Color(0xFF168565),
                            fontWeight: FontWeight.w700, fontSize: 12))),
                  ]),
                )),
              SliverToBoxAdapter(
                child: Consumer<PremiumCampaignProvider>(
                  builder: (context, premium, child) {
                    if (premium.config == null) return const SizedBox.shrink();
                    final includedIds = _beyteiRestaurantIds(premium.config!['included_restaurants']);
                    if (!includedIds.contains(widget.restaurant.id)) return const SizedBox.shrink();

                    double discountValue = double.tryParse(premium.config!['discount_value'].toString()) ?? 0.0;
                    String discountType = premium.config!['discount_type'] ?? 'percent';
                    double discountedDeliveryFee = double.tryParse(premium.config!['discounted_delivery_fee']?.toString() ?? '0') ?? 0.0;

                    bool isZeroDiscount = (discountValue == 0 && discountType != 'free_item' && discountType != 'delivery_fee');

                    String discountText = "";
                    if (!isZeroDiscount) {
                      if (discountType == 'percent') {
                        discountText = "خصم ${discountValue.toInt()}%";
                      } else if (discountType == 'fixed') {
                        discountText = "خصم ${NumberFormat('#,###', 'ar_IQ').format(discountValue)} د.ع";
                      } else if (discountType == 'delivery_fee') {
                        discountText = "توصيل بـ ${discountedDeliveryFee.toInt()} د.ع 🚚";
                      } else {
                        discountText = "هدية مجانية 🎁";
                      }
                    }

                    IconData boxIcon = isZeroDiscount ? Icons.inventory_2_outlined : Icons.local_fire_department;
                    Color mainColor = isZeroDiscount ? Colors.amber.shade800 : Colors.red.shade700;
                    Color subColor = isZeroDiscount ? Colors.amber.shade700 : Colors.red.shade600;
                    Color bgColor = isZeroDiscount ? Colors.amber.shade50 : Colors.red.shade50;
                    Color borderColor = isZeroDiscount ? Colors.amber.shade300 : Colors.red.shade300;

                    return Container(
                      margin: const EdgeInsets.fromLTRB(15, 15, 15, 5),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: bgColor,
                        border: Border.all(color: borderColor, width: 1.5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(boxIcon, color: mainColor, size: 28),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isZeroDiscount ? "هذا المطعم مشمول بالعروض الصندوك 🎁" : "هذا المطعم مشمول بـخصم $discountText!",
                                  style: TextStyle(color: mainColor, fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isZeroDiscount ? "على طلبك القادم اطلب هسه واربح صندوق الهدايا!" : "اطلب الآن والخصم يطبق تلقائياً في السلة.",
                                  style: TextStyle(color: subColor, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              if (_storeLayoutMode == 'hybrid' && _hybridModernRoots.isNotEmpty)
                SliverToBoxAdapter(child:_buildHybridMarketEntrances()),
              if (_isMarketVisual && _marketBanners.isNotEmpty)
                SliverToBoxAdapter(child: BeyteiMarketBannerCarousel(
                    banners: _marketBanners)),
              if (_isMarketVisual && _menuSearchQuery.isEmpty)
                SliverToBoxAdapter(child: _buildMarketCategories()),
              SliverToBoxAdapter(child: _buildMenuSearchField()),
              if (_menuSearchQuery.isEmpty) SliverPersistentHeader(
                pinned: true,
                delegate: _StickyCategoryDelegate(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(bottom: BorderSide(color: Color(0xFFEEEEEE), width: 1)),
                    ),
                    child: _isLoadingCats && _subcategories.isEmpty
                        ? ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: 5,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      itemBuilder: (ctx, i) => Shimmer.fromColors(
                        baseColor: Colors.grey.shade300,
                        highlightColor: Colors.grey.shade100,
                        child: Container(
                          width: 80,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                        ),
                      ),
                    )
                        : ListView(
                      controller: _categoryScrollController,
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      children: [
                        _buildCategoryChip(0, "الكل"),
                        ..._subcategories.where((cat)=>_storeLayoutMode!='hybrid' ||
                            _hybridModernRoot(cat['id'] as int)==0 ||
                            _hybridModernRoot(cat['id'] as int)==cat['id'])
                            .map((cat) => _buildCategoryChip(cat['id'] as int, cat['name'] as String)),
                      ],
                    ),
                  ),
                ),
              ),
              Consumer<CustomerProvider>(
                builder: (context, provider, child) {
                  final menu = provider.menuItems[widget.restaurant.id] ?? [];

                  if (provider.isLoadingMenu && menu.isEmpty) {
                    return SliverList(
                      delegate: SliverChildBuilderDelegate(
                            (context, index) => _buildMenuShimmer(),
                        childCount: 5,
                      ),
                    );
                  }

                  if (menu.isEmpty) {
                    Restaurant currentRest = provider.allRestaurants.firstWhere(
                          (r) => r.id == widget.restaurant.id,
                      orElse: () => widget.restaurant,
                    );
                    if (!currentRest.isOpen) {
                      return SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.door_sliding_outlined, size: 80, color: Colors.grey.shade400),
                              const SizedBox(height: 16),
                              const Text("المطعم مغلق حالياً", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              Text("يفتح تلقائياً في: ${beyteiTime12(currentRest.autoOpenTime)}", style: TextStyle(fontSize: 16, color: Colors.grey.shade700)),
                            ],
                          ),
                        ),
                      );
                    }
                    return const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: Text("المطعم لا يحتوي على وجبات حالياً")),
                    );
                  }

                  if (_menuSearchQuery.isNotEmpty) {
                    final matches = _searchWithinCurrentMenu(menu);
                    if (matches.isEmpty) {
                      return SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 42),
                          child: Column(
                            children: [
                              Icon(Icons.search_off_rounded,
                                  size: 42, color: Colors.blueGrey.shade200),
                              const SizedBox(height: 10),
                              const Text('ما لقينا وجبة بهذا الاسم',
                                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                              const SizedBox(height: 5),
                              Text('جرّب كلمة أقصر أو كتابة مختلفة',
                                  style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade500)),
                              const SizedBox(height: 12),
                              TextButton.icon(
                                onPressed: _clearMenuSearch,
                                icon: const Icon(Icons.grid_view_rounded, size: 18),
                                label: const Text('عرض جميع الوجبات'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return SliverMainAxisGroup(slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(17, 5, 17, 9),
                          child: Text('${matches.length} وجبة مطابقة',
                              style: TextStyle(fontSize: 12,
                                  color: Colors.blueGrey.shade600,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                      _productsSliver(matches),
                      const SliverToBoxAdapter(child: SizedBox(height: 90)),
                    ]);
                  }

                  List<Widget> sliverSections = [];

                  if (_subcategories.isEmpty) {
                    sliverSections.add(
                      _productsSliver(menu),
                    );
                  } else {
                    _ensureCategoryIndex(menu);
                    for (var cat in _subcategories) {
                      final catItems = _categoryItems[cat['id']] ?? const <FoodItem>[];
                      // Modern subtrees appear only in their own storefront, not twice.
                      if (_storeLayoutMode=='hybrid' &&
                          _hybridModernRoot(cat['id'] as int)>0) continue;
                      // Only sections containing actual meals should appear.
                      if (catItems.isEmpty) continue;

                      sliverSections.add(
                        SliverToBoxAdapter(
                          child: Container(
                            // The anchor MUST be a RenderBox. A key on the Sliver
                            // itself produces RenderSliverToBoxAdapter instead.
                            key: _categoryKeys[cat['id']],
                            width: double.infinity,
                            color: Colors.grey.shade50,
                            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                            child: Text(
                              cat['name'],
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      );

                      sliverSections.add(
                        _productsSliver(catItems),
                      );
                    }

                    final uncategorized = _uncategorizedItems;
                    if (uncategorized.isNotEmpty) {
                      sliverSections.add(
                        SliverToBoxAdapter(
                          child: Container(
                            width: double.infinity,
                            color: Colors.grey.shade50,
                            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                            child: const Text("أخرى", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      );

                      sliverSections.add(
                        _productsSliver(uncategorized),
                      );
                    }
                  }

                  sliverSections.add(const SliverToBoxAdapter(child: SizedBox(height: 90)));
                  return SliverMainAxisGroup(slivers: sliverSections);
                },
              ),
            ],
          ),
        ),
        bottomNavigationBar: Consumer2<CartProvider, PremiumCampaignProvider>(
          builder: (context, cart, premium, child) {
            if (cart.cartCount == 0) return const SizedBox.shrink();

            final upsellData = premium.getSmartUpsellData(cart.items, widget.restaurant.id);
            final bool showUpsell = upsellData['show'] ?? false;
            final bool isValid = upsellData['is_valid'] ?? false;
            final double progress = upsellData['progress'] ?? 0.0;
            final String message = upsellData['message'] ?? '';

            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, -5))],
              ),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showUpsell)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        color: isValid ? Colors.green.shade50 : Colors.blue.shade50,
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Icon(
                                  isValid ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                                  color: isValid ? Colors.green : Colors.grey,
                                  size: 20,
                                ),
                                Expanded(
                                  child: Text(
                                    message,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: isValid ? Colors.green.shade800 : Colors.black87,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (!isValid) ...[
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 6,
                                  backgroundColor: Colors.grey.shade300,
                                  valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).primaryColor),
                                ),
                              ),
                            ]
                          ],
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: ElevatedButton(
                        onPressed: () {
                          _shouldClearCart = false;
                          Navigator.pop(context);
                          Provider.of<NavigationProvider>(context, listen: false).changeTab(3);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8)),
                              child: Text("${cart.cartCount}", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            ),
                            const Text("عرض السلة", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                            Text("${NumberFormat('#,###', 'ar_IQ').format(cart.totalPrice)} د.ع", style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCategoryChip(int id, String name) {
    final isSelected = _selectedCategoryId == id;
    return GestureDetector(
      key: _categoryChipKeys.putIfAbsent(id, () => GlobalKey()),
      onTap: () => (_storeLayoutMode=='hybrid' && _hybridModernRoot(id)>0)
          ? _openHybridModernSection(id) : _scrollToCategory(id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).primaryColor : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? Theme.of(context).primaryColor : Colors.transparent),
        ),
        child: Text(
          name,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.black87,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}

class _StickyCategoryDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  _StickyCategoryDelegate({required this.child});
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => child;
  @override
  double get maxExtent => 55.0;
  @override
  double get minExtent => 55.0;
  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) => true;
}




class MultiSliver extends StatelessWidget {
  final List<Widget> children;
  const MultiSliver({super.key, required this.children});
  @override
  Widget build(BuildContext context) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
            (BuildContext context, int index) => children[index],
        childCount: children.length,
      ),
    );
  }
}

// ✨ كلاس لجعل شريط الأقسام ثابتاً أثناء النزول
// ✨ كلاس مساعد لدمج الـ Slivers معاً (ضعه في أي مكان أسفل الملف)

class SearchScreen extends StatefulWidget {
  final String searchQuery;
  final int selectedAreaId;
  const SearchScreen({super.key, required this.searchQuery, required this.selectedAreaId});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late Future<List<FoodItem>> _searchFuture;
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _loadAndFilterSearch();
  }

  void _loadAndFilterSearch() {
    setState(() {
      // ✨ [الإصلاح]: حذفنا areaId من هنا
      _searchFuture = _apiService.searchProducts(query: widget.searchQuery).then((allResults) async {

        // (الكود التالي سليم ومهم للفلترة داخل التطبيق)
        final deliverableIds = await _apiService.getDeliverableRestaurantIds(widget.selectedAreaId);

        final provider = Provider.of<CustomerProvider>(context, listen: false);
        final statusMap = { for (var r in provider.allRestaurants) r.id : r.isOpen };

        // ✨ [الإصلاح الأهم]: الفلترة حسب المنطقة تتم هنا الآن
        return allResults.where((item) {
          final isDeliverable = deliverableIds.contains(item.categoryId);
          if (!isDeliverable) return false; // فلترة المنطقة

          item.isDeliverable = statusMap[item.categoryId] ?? false; // فلترة حالة الفتح
          return true;
        }).toList();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('نتائج البحث عن: "${widget.searchQuery}"')),
      body: FutureBuilder<List<FoodItem>>(
        future: _searchFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return GridView.builder(padding: const EdgeInsets.all(15), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 15, mainAxisSpacing: 15, childAspectRatio: 0.75), itemCount: 8, itemBuilder: (context, index) => const ShimmerFoodCard());
          if (snapshot.hasError) return NetworkErrorWidget(message: "فشل البحث", onRetry: _loadAndFilterSearch);
          if (!snapshot.hasData || snapshot.data!.isEmpty) return const Center(child: Text("لم يتم العثور على نتائج لبحثك"));

          final results = snapshot.data!;
          return GridView.builder(padding: const EdgeInsets.all(15), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 15, mainAxisSpacing: 15, childAspectRatio: 0.75), itemCount: results.length, itemBuilder: (context, index) => FoodCard(food: results[index]));
        },
      ),
    );
  }
}

class DetailScreen extends StatelessWidget {
  final FoodItem foodItem;
  const DetailScreen({super.key, required this.foodItem});

  @override
  Widget build(BuildContext context) {

    // ✨ --- [إضافة جديدة] ---
    // 1. جلب حالة المنتج
    final bool isDeliverable = foodItem.isDeliverable && foodItem.isProductAvailable;

    // 2. جلب بيانات المطعم الأب (للحصول على الأوقات)
    final provider = Provider.of<CustomerProvider>(context, listen: false);
    Restaurant? restaurant;

    // محاولة إيجاد المطعم في القائمة الشاملة
    try {
      restaurant = provider.allRestaurants.firstWhere((r) => r.id == foodItem.categoryId);
    } catch (e) {
      // إذا لم نجده (ربما من شاشة البحث)، ابحث في بيانات الصفحة الرئيسية
      try {
        restaurant = (provider.homeData['restaurants'] as List<dynamic>? ?? [])
            .cast<Restaurant>()
            .firstWhere((r) => r.id == foodItem.categoryId);
      } catch (e) {
        restaurant = null; // لم يتم العثور عليه
      }
    }

    // 3. تجهيز رسالة الأوقات
    final String openTime = restaurant?.autoOpenTime ?? "N/A";
    final String closeTime = restaurant?.autoCloseTime ?? "N/A";
    // --- [نهاية الإضافة] ---

    return Scaffold(
      appBar: AppBar(title: Text(foodItem.name)),
      body: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Hero(
            tag: 'food_image_${foodItem.id}',
            child: CachedNetworkImage(imageUrl: foodItem.imageUrl, fit: BoxFit.cover, height: 300, placeholder: (c, u) => Container(height: 300, color: Colors.grey[200], child: const Center(child: CircularProgressIndicator())), errorWidget: (c, u, e) => Container(height: 300, color: Colors.grey[200], child: const Icon(Icons.error))),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(foodItem.name, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Text(foodItem.formattedPrice, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Text(foodItem.description, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700, height: 1.5)),
              const Divider(height: 30),
              const Text("التقييمات", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Row(children: [
                RatingBarIndicator(rating: foodItem.averageRating, itemBuilder: (context, index) => const Icon(Icons.star, color: Colors.amber), itemCount: 5, itemSize: 20.0, direction: Axis.horizontal),
                const SizedBox(width: 10),
                Text("(${foodItem.ratingCount} تقييم)", style: const TextStyle(color: Colors.grey)),
              ]),
              const SizedBox(height: 10),
              Center(child: OutlinedButton(child: const Text("أضف تقييمك"), onPressed: () => showDialog(context: context, builder: (context) => RatingDialog(productId: foodItem.id)))),
            ]),
          ),
        ]),
      ),

      // ✨ --- [تم تعديل هذا القسم بالكامل] ---
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16.0),
        child: isDeliverable
        // 1. في حال كان المنتج متاحاً (اعرض الزر)
            ? ElevatedButton.icon(
          icon: const Icon(Icons.add_shopping_cart, color: Colors.white),
          label: const Text("إضافة إلى السلة", style: TextStyle(color: Colors.white, fontSize: 18)),
          onPressed: () {
            if (foodItem.hasMenuOptions) {
              showModalBottomSheet(context:context,isScrollControlled:true,
                  backgroundColor:Colors.transparent,
                  builder:(_)=>FoodItemBottomSheet(foodItem:foodItem));
            } else {
              Provider.of<CartProvider>(context, listen: false).addToCart(foodItem, context);
            }
          },
          style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)), backgroundColor: Theme.of(context).primaryColor),
        )
        // 2. في حال كان مغلقاً (اعرض الرسالة كما في صورتك)
            : Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "غير متوفر حالياً",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.red.shade700,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              if (restaurant != null) // اعرض الأوقات فقط إذا وجدنا المطعم
                Text(
                  "سيكون متاحاً $openTime - $closeTime",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
            ],
          ),
        ),
      ),
      // --- [نهاية التعديل] ---
    );
  }
}
class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> with SingleTickerProviderStateMixin {
  late AnimationController _flashController;
  late Animation<Color?> _colorAnimation;

  @override
  void initState() {
    super.initState();
    // 🔥 إعداد الوميض الأصفر لمدة ثانية ونصف
    _flashController = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
    _colorAnimation = ColorTween(
        begin: Colors.yellow.shade200,
        end: Colors.transparent
    ).animate(CurvedAnimation(parent: _flashController, curve: Curves.easeOut));

    _flashController.forward();

    // 🔥 التحقق من العروض الذكية عند فتح السلة
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkCampaign();
    });
  }

  // 🔥 دالة التحقق من الحملة التسويقية (تتصل بالبروفايدر)
  Future<void> _checkCampaign() async {
    final cart = Provider.of<CartProvider>(context, listen: false);
    if (cart.items.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final areaId = prefs.getInt('selectedAreaId') ?? 0;
    final restaurantId = cart.items.first.categoryId; // نأخذ آيدي المطعم من أول منتج

    if (mounted) {
      Provider.of<PremiumCampaignProvider>(context, listen: false)
          .validateCart(cart.totalPrice, restaurantId, areaId);
    }
  }

  @override
  void dispose() {
    _flashController.dispose();
    super.dispose();
  }

  // 🔥 ودجت الشريط التحفيزي الذكي (Upsell Banner)
  Widget _buildSmartUpsellBanner(PremiumCampaignProvider premium, CartProvider cart) {
    if (cart.items.isEmpty) return const SizedBox.shrink();

    // نعتمد على الحساب المحلي الذكي
    int restaurantId = cart.items.first.categoryId;
    final upsellData = premium.getSmartUpsellData(cart.items, restaurantId);

    if (upsellData['show'] != true) return const SizedBox.shrink(); // لا يوجد عرض

    // استخراج بيانات العرض
    bool isValid = upsellData['is_valid'] ?? false;
    String message = upsellData['message'] ?? '';
    double progress = upsellData['progress'] ?? 0.0;

    // تجنب عرض شريط فارغ
    if (message.isEmpty) return const SizedBox.shrink();

    // استخراج الألوان
    Color bannerColor = isValid ? Colors.green.shade600 : Colors.red.shade600;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(15, 15, 15, 5),
      decoration: BoxDecoration(
          color: isValid ? Colors.green.shade50 : Colors.red.shade50,
          border: Border.all(color: bannerColor.withOpacity(0.5), width: 1.5),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(color: bannerColor.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 3))
          ]
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                // أيقونة تتغير حسب الحالة
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                      color: bannerColor.withOpacity(0.2),
                      shape: BoxShape.circle
                  ),
                  child: Icon(
                    isValid ? Icons.celebration_rounded : Icons.local_offer,
                    color: bannerColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),

                // رسالة التحفيز أو النجاح
                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(
                        color: isValid ? Colors.green.shade800 : Colors.red.shade800,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        height: 1.4
                    ),
                  ),
                ),
              ],
            ),
          ),

          // شريط التقدم (Progress Bar) الجذاب
          if (!isValid)
            Padding(
              padding: const EdgeInsets.only(left: 12, right: 12, bottom: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  backgroundColor: Colors.red.shade100,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.red.shade600),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        title: const Text('سلتي', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
      ),
      body: Consumer<CartProvider>(
        builder: (ctx, cart, child) {
          if (cart.items.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.shopping_cart_outlined, size: 80, color: Colors.grey.shade400),
                  const SizedBox(height: 15),
                  const Text('سلّتك فارغة!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87)),
                  const SizedBox(height: 5),
                  Text('أضف بعض الوجبات الشهية لتبدأ', style: TextStyle(color: Colors.grey.shade600)),
                ],
              ),
            );
          }
          return AnimatedBuilder(
            animation: _colorAnimation,
            builder: (context, child) {
              return Container(
                color: _colorAnimation.value, // تطبيق الوميض على الخلفية
                child: child,
              );
            },
            child: Column(
              children: [
                // 🔥 إضافة شريط السلة الذكي المحسن
                Consumer<PremiumCampaignProvider>(
                  builder: (context, premium, child) => _buildSmartUpsellBanner(premium, cart),
                ),

                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(15),
                    itemCount: cart.items.length,
                    itemBuilder: (ctx, index) => _buildCartItemCard(context, cart, cart.items[index]),
                  ),
                ),
                _buildCartSummary(context, cart)
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCartItemCard(BuildContext context, CartProvider cart, FoodItem item) {
    // 🔥 ربط كل منتج بمحرك الخصم ليتغير سعره مباشرة
    return Consumer<PremiumCampaignProvider>(
        builder: (context, premium, child) {
          final priceData = premium.calculateItemPrice(item, item.categoryId, cartItems: cart.items);
          final bool hasPremiumDiscount = priceData['has_discount'] ?? false;

          final double itemNewPrice = (priceData['new_price'] ?? item.finalPrice).toDouble();
          final double itemOldPrice = (priceData['old_price'] ?? item.finalPrice).toDouble();

          return Card(
              elevation: 2,
              margin: const EdgeInsets.only(bottom: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(children: [
                    ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: CachedNetworkImage(
                          imageUrl: item.imageUrl,
                          width: 85,
                          height: 85,
                          fit: BoxFit.cover,
                          placeholder: (c, u) => Container(color: Colors.grey.shade200),
                        )
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16), maxLines: 2, overflow: TextOverflow.ellipsis),
                              if (item.selectedOptionsSummary.isNotEmpty) ...[
                                const SizedBox(height:4),
                                Text(item.selectedOptionsSummary,style:const TextStyle(fontSize:12,color:Colors.blueGrey)),
                              ],
                              const SizedBox(height: 6),

                              // 🔥 عرض السعر المشطوب (في حال وجود خصم)
                              if (hasPremiumDiscount && itemOldPrice != itemNewPrice) ...[
                                Text(
                                    "${NumberFormat('#,###', 'ar_IQ').format(itemOldPrice)} د.ع",
                                    style: const TextStyle(fontSize: 13, color: Colors.grey, decoration: TextDecoration.lineThrough)
                                ),
                                Text(
                                    "${NumberFormat('#,###', 'ar_IQ').format(itemNewPrice)} د.ع",
                                    style: const TextStyle(fontSize: 16, color: Colors.red, fontWeight: FontWeight.bold)
                                ),
                              ] else ...[
                                Text(
                                    "${NumberFormat('#,###', 'ar_IQ').format(itemNewPrice)} د.ع",
                                    style: TextStyle(fontSize: 15, color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold)
                                ),
                              ]
                            ]
                        )
                    ),
                    Container(
                      decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: Colors.grey.shade300)
                      ),
                      child: Row(children: [
                        IconButton(
                            icon: const Icon(Icons.remove, size: 20),
                            color: Colors.black87,
                            onPressed: () async {
                              cart.decrementQuantity(item);
                              await _checkCampaign(); // 🔥 إعادة الحساب عند تقليل الكمية
                            }
                        ),
                        Text(item.quantity.toString(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        IconButton(
                            icon: const Icon(Icons.add, size: 20),
                            color: Theme.of(context).primaryColor,
                            onPressed: () async {
                              cart.incrementQuantity(item);
                              await _checkCampaign(); // 🔥 إعادة الحساب عند زيادة الكمية
                            }
                        )
                      ]),
                    )
                  ])
              )
          );
        }
    );
  }

  // 🔥🔥🔥 الدالة المعدلة: ملخص السلة مع دعم جوائز الصناديق 🔥🔥🔥
  Widget _buildCartSummary(BuildContext context, CartProvider cart) {
    // 🔥 استخدام Consumer2 لربط المحركين معاً
    return Consumer2<PremiumCampaignProvider, SmartWalletProvider>(
        builder: (context, premium, wallet, child) {
          int restaurantId = cart.items.isNotEmpty ? cart.items.first.categoryId : 0;

          // 💰 المجموع الأصلي بدون خصم
          double rawTotal = cart.totalPrice;

          // 💰 حساب قيمة الخصم من المحرك (العرض المميز)
          double premiumDiscount = premium.calculateActualDiscount(cart.items, restaurantId);
          final jointFeed=Provider.of<CustomerProvider>(context).jointRestaurantOffers;
          BeyteiJointRestaurantOffer? activeJointOffer;
          if (!cart.hasBoxReward && cart.appliedCoupon==null &&
              cart.totalDiscountAmount<=0 && cart.items.isNotEmpty &&
              cart.items.every((item)=>item.categoryId==restaurantId && !item.hasIndividualSale)) {
            for (final deal in jointFeed) {
              if (deal.restaurantId==restaurantId && deal.checkoutReady) {
                activeJointOffer = deal;
                final foodBase=(cart.totalPrice-cart.totalPlatformMarkup)
                    .clamp(0.0,double.infinity).toDouble();
                premiumDiscount=(foodBase*deal.platformPercent/100).roundToDouble() +
                    (foodBase*deal.merchantPercent/100).roundToDouble();
                break;
              }
            }
          }

          // 🔥 الجديد: خصم الصندوق
          double boxRewardDiscount = cart.boxRewardDiscount;
          String? boxRewardTitle = cart.boxRewardTitle;
          String? boxRewardSource = cart.boxRewardSource;

          // 🔥 التحقق من صلاحية الصندوق للمطعم الحالي
          bool isBoxRewardValid = cart.isBoxRewardValidForCurrentRestaurant();
          String? boxRewardWarning;

          if (cart.hasBoxReward && !isBoxRewardValid) {
            boxRewardWarning = '⚠️ هذه الجائزة مخصصة لـ "${cart.boxRewardRestaurantName}" فقط';
            boxRewardDiscount = 0; // لا تُطبق
          }

          // 💰 المجموع النهائي بعد كل الخصومات
          double finalTotal = rawTotal - premiumDiscount - boxRewardDiscount;
          if (finalTotal < 0) finalTotal = 0;

          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, -10))],
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // 🔥 تحذير إذا كان الصندوق لمطعم آخر
                  if (boxRewardWarning != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 15),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.warning_amber, color: Colors.orange.shade700, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              boxRewardWarning,
                              style: TextStyle(
                                color: Colors.orange.shade900,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              cart.removeBoxReward();
                              wallet.clearBoxReward();
                            },
                            child: const Text('إزالة',
                                style: TextStyle(color: Colors.red, fontSize: 12)),
                          ),
                        ],
                      ),
                    ),

                  // 🔥 تفصيل الخصم في السلة
                  if (premiumDiscount > 0) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('المجموع الأصلي:', style: TextStyle(fontSize: 14, color: Colors.grey)),
                        Text('${NumberFormat('#,###').format(rawTotal)} د.ع', style: const TextStyle(fontSize: 14, decoration: TextDecoration.lineThrough, color: Colors.grey)),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('خصم العرض 🔥:', style: TextStyle(fontSize: 14, color: Colors.red, fontWeight: FontWeight.bold)),
                        Text('- ${NumberFormat('#,###').format(premiumDiscount)} د.ع', style: const TextStyle(fontSize: 14, color: Colors.red, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ],

                  // 🔥 الجديد: عرض خصم الصندوق
                  if (boxRewardDiscount > 0 && isBoxRewardValid) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.amber.shade100,
                            Colors.orange.shade100,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.amber.shade300),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.card_giftcard,
                              color: Colors.amber.shade800, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  boxRewardTitle ?? 'جائزة الصندوق 🎁',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.amber.shade900,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (boxRewardSource != null)
                                  Text(
                                    'من ${boxRewardSource}',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.amber.shade800,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            '- ${NumberFormat('#,###').format(boxRewardDiscount)} د.ع',
                            style: TextStyle(
                              fontSize: 15,
                              color: Colors.amber.shade900,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            color: Colors.amber.shade800,
                            onPressed: () {
                              cart.removeBoxReward();
                              wallet.clearBoxReward();
                            },
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (premiumDiscount > 0 || boxRewardDiscount > 0)
                    const Divider(height: 20),

                  ValueListenableBuilder<int>(
                    valueListenable: DeliveryLocationSession.changes,
                    builder: (context, _, __) {
                      final quote = DeliveryLocationSession.quoteFor(restaurantId);
                      double? fee = (quote?['display_fee'] as num?)?.toDouble();
                      final base = (quote?['original_fee'] as num?)?.toDouble();
                      if (quote != null && activeJointOffer != null) {
                        fee = activeJointOffer!.freeDelivery ? 0 : base;
                      } else if (quote != null &&
                          premium.config?['discount_type'] != 'delivery_fee' &&
                          ((quote['discount_amount'] as num?)?.toDouble() ?? 0) > 0) {
                        fee = base;
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(children: [
                          const Expanded(child: Text('أجرة التوصيل', style: TextStyle(fontSize: 13))),
                          Text(fee == null || fee < 0 ? 'تحدد حسب العنوان' :
                            fee == 0 ? 'مجاني' : '${NumberFormat('#,###').format(fee)} د.ع',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        ]),
                      );
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('إجمالي المنتجات', style: TextStyle(fontSize: 16, color: Colors.black87, fontWeight: FontWeight.bold)),
                      Text('${NumberFormat('#,###').format(finalTotal)} د.ع', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      onPressed: () {
                        if (cart.items.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('السلة فارغة، أضف وجبة أولاً.')));
                          return;
                        }
                        Navigator.push(context, MaterialPageRoute(builder: (_) => CheckoutScreen(cart: cart)));
                      },
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                        backgroundColor: Theme.of(context).primaryColor,
                        elevation: 2,
                      ),
                      child: const Text('متابعة لإتمام الدفع', style: TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  )
                ],
              ),
            ),
          );
        }
    );
  }
}

class CheckoutScreen extends StatefulWidget {
  final CartProvider cart;
  const CheckoutScreen({super.key, required this.cart});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _couponController = TextEditingController();

  // The profile is local and scoped to the current Firebase identity.
  bool _isDeliveryProfileLoading = true;
  bool _hasSavedDeliveryProfile = false;
  bool _isEditingDeliveryProfile = true;
  bool _requiresLandmarkConfirmation = false;
  Map<String, String>? _savedProfileSnapshot;
  String _checkoutSessionId = const Uuid().v4();
  bool _isCalculatingFees = true;
  int? _pricedAreaId;
  double? _selectedCheckoutLat;
  double? _selectedCheckoutLng;
  String _selectedCheckoutSource = 'auto';
  int _pricingSequence = 0;
  bool _isLoadingLocationGps = false;
  bool _resumeCheckoutGps = false;
  bool _checkoutAddressDialogOpen = false;
  Map<String, dynamic>? _lastCheckoutQuote;
  static const String _checkoutQuoteKey = 'beytei_delivery_quote_v3';
  double? _savedLandmarkLatitude;
  double? _savedLandmarkLongitude;

  bool _isSubmitting = false;
  bool _isApplyingCoupon = false;
  double _deliveryFee = -1.0;
  double _serviceFee = 0.0;
  double _cashbackAmount = 0.0;
  VerifiedDeliveryLocation? _capturedPosition;
  String _locationMessage = "جاري حساب موقعك...";
  late AnimationController _pulseController;

  // 🔥 متغيرات خصم التوصيل الجديدة
  double _originalDeliveryFee = 0.0;
  double _deliveryDiscountAmount = 0.0;
  bool _hasDeliveryDiscount = false;
  bool _isOutsideDeliveryPolygon = false;
  String _deliveryDiscountMessage = '';

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);
    _couponController.text = widget.cart.appliedCoupon ?? '';
    BeyteiGrowth.instance.record('checkout_started', restaurantId: widget.cart.items.isEmpty ? null : widget.cart.items.first.categoryId, cartCount: widget.cart.cartCount);
    WidgetsBinding.instance.addObserver(this);
    _loadDeliveryProfile();
    WidgetsBinding.instance.addPostFrameCallback((_) => _calculateInitialFees());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _couponController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _resumeCheckoutGps) {
      _resumeCheckoutGps = false;
      unawaited(_resumeCheckoutGpsFromSettings());
    }
  }

  String get _deliveryProfileStorageKey {
    final uid = fb_auth.FirebaseAuth.instance.currentUser?.uid ?? 'guest';
    return 'beytei_checkout_delivery_profile_v1_$uid';
  }

  // يقبل المسافات والشرطات والأرقام العربية ورموز +964 / 00964.
  String _normalizePhone(String raw) {
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    const persianDigits = '۰۱۲۳۴۵۶۷۸۹';
    final converted = raw.replaceAllMapped(RegExp(r'[٠-٩۰-۹]'), (match) {
      final char = match.group(0)!;
      final arabicIndex = arabicDigits.indexOf(char);
      final index = arabicIndex >= 0 ? arabicIndex : persianDigits.indexOf(char);
      return index.toString();
    });
    var digits = converted.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('00964')) digits = digits.substring(2);
    if (digits.startsWith('964')) digits = '0${digits.substring(3)}';
    if (digits.startsWith('7') && digits.length == 10) digits = '0$digits';
    return digits;
  }

  String? _nameError(String? input) {
    final value = (input ?? '').trim();
    if (value.length < 2) return 'يرجى إدخال الاسم الكامل';
    if (value.length > 80) return 'الاسم طويل جداً';
    return null;
  }

  // التحقق مرن في طول الرقم: الأرقام غير المعتادة تحتاج تأكيداً فقط.
  String? _phoneError(String? input) {
    final phone = _normalizePhone(input ?? '');
    if (phone.isEmpty) return 'يرجى إدخال رقم الهاتف';
    if (!phone.startsWith('07') || phone.length < 10 || phone.length > 13) {
      return 'يرجى مراجعة رقم الهاتف';
    }
    return null;
  }

  Future<bool> _confirmUnusualPhoneIfNeeded() async {
    final phone = _normalizePhone(_phoneController.text);
    if (RegExp(r'^07[0-9]{9}$').hasMatch(phone)) return true;
    if (!mounted) return false;
    return await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأكيد رقم الهاتف'),
        content: Text(
          'رقم الهاتف $phone مختلف عن الطول المعتاد للأرقام العراقية. '
              'تأكد منه حتى يتمكن المندوب من الاتصال بك. هل تريد المتابعة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('تعديل الرقم'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('متابعة بهذا الرقم'),
          ),
        ],
      ),
    ) ?? false;
  }

  String? _landmarkError(String? input) {
    final value = (input ?? '').trim();
    if (value.length < 4) return 'اكتب أقرب نقطة دالة بشكل أوضح';
    if (value.length > 180) return 'نقطة الدلالة طويلة جداً';
    return null;
  }

  void _deliveryMessage(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red.shade700 : const Color(0xFF177A45),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _loadDeliveryProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_deliveryProfileStorageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final name = (decoded['name'] ?? '').toString().trim();
          final phone = _normalizePhone((decoded['phone'] ?? '').toString());
          final landmark = (decoded['landmark'] ?? '').toString().trim();
          if (_nameError(name) == null && _phoneError(phone) == null &&
              _landmarkError(landmark) == null) {
            _nameController.text = name;
            _phoneController.text = phone;
            _addressController.text = landmark;
            _savedProfileSnapshot = {
              'name': name, 'phone': phone, 'landmark': landmark,
            };

            bool locationChanged = false;
            final storedLat = double.tryParse((decoded['landmark_lat'] ?? '').toString());
            final storedLng = double.tryParse((decoded['landmark_lng'] ?? '').toString());
            _savedLandmarkLatitude = storedLat;
            _savedLandmarkLongitude = storedLng;
            final currentLocation = _capturedPosition;
            if (storedLat != null && storedLng != null && currentLocation != null) {
              locationChanged = geolocator.Geolocator.distanceBetween(
                storedLat, storedLng, currentLocation.latitude, currentLocation.longitude,
              ) > 750;
            }
            if (!mounted) return;
            setState(() {
              _hasSavedDeliveryProfile = true;
              _requiresLandmarkConfirmation = locationChanged;
              _isEditingDeliveryProfile = locationChanged;
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Could not load delivery profile: $e');
    } finally {
      if (mounted) setState(() => _isDeliveryProfileLoading = false);
    }
  }

  Future<bool> _saveDeliveryProfile({bool showMessage = true}) async {
    final name = _nameController.text.trim();
    final phone = _normalizePhone(_phoneController.text);
    final landmark = _addressController.text.trim();
    final validationError = _nameError(name) ?? _phoneError(phone) ??
        _landmarkError(landmark);
    if (validationError != null) {
      if (mounted) {
        setState(() => _isEditingDeliveryProfile = true);
        _deliveryMessage(validationError, error: true);
      }
      return false;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      // Location coordinates are NOT frozen with the textual landmark.
      // We retain them only to remind users to check a landmark after moving.
      final loc = _capturedPosition;
      final payload = jsonEncode({
        'name': name,
        'phone': phone,
        'landmark': landmark,
        if (loc != null) 'landmark_lat': loc.latitude,
        if (loc != null) 'landmark_lng': loc.longitude,
      });
      final saved = await prefs.setString(_deliveryProfileStorageKey, payload);
      if (!saved) throw StateError('Local storage did not confirm save');
      if (!mounted) return false;
      _phoneController.text = phone;
      _savedProfileSnapshot = {
        'name': name, 'phone': phone, 'landmark': landmark,
      };
      _savedLandmarkLatitude = loc?.latitude;
      _savedLandmarkLongitude = loc?.longitude;
      setState(() {
        _hasSavedDeliveryProfile = true;
        _isEditingDeliveryProfile = false;
        _requiresLandmarkConfirmation = false;
      });
      FocusScope.of(context).unfocus();
      if (showMessage) _deliveryMessage('تم حفظ بيانات التوصيل للطلبات القادمة ✓');
      return true;
    } catch (e) {
      debugPrint('Could not save delivery profile: $e');
      _deliveryMessage('تعذر حفظ البيانات، يرجى المحاولة مجدداً.', error: true);
      return false;
    }
  }

  void _cancelDeliveryProfileEdit() {
    final original = _savedProfileSnapshot;
    if (original == null) return;
    _nameController.text = original['name'] ?? '';
    _phoneController.text = original['phone'] ?? '';
    _addressController.text = original['landmark'] ?? '';
    setState(() => _isEditingDeliveryProfile = false);
  }

  Widget _deliveryInfoLine(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: const Color(0xFF406690)),
          const SizedBox(width: 10),
          SizedBox(width: 87, child: Text(label,
              style: const TextStyle(fontSize: 12, color: Colors.black54))),
          Expanded(child: Text(value,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              softWrap: true)),
        ],
      ),
    );
  }

  Widget _buildDeliveryProfileCard() {
    final accent = const Color(0xFF1765BD);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5EAF0)),
        boxShadow: const [BoxShadow(
          color: Color(0x09000000), blurRadius: 18, offset: Offset(0, 5),
        )],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF3FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.contact_phone_outlined, color: accent, size: 23),
              ),
              const SizedBox(width: 10),
              const Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('بيانات التوصيل', style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold,
                  )),
                  SizedBox(height: 2),
                  Text('تنحفظ مرة وتبقى جاهزة للطلبات القادمة',
                      style: TextStyle(color: Colors.black54, fontSize: 11)),
                ],
              )),
              if (_hasSavedDeliveryProfile && !_isEditingDeliveryProfile)
                TextButton.icon(
                  onPressed: () => setState(() => _isEditingDeliveryProfile = true),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: const Text('تعديل'),
                ),
            ],
          ),
          const Divider(height: 24),
          if (_isDeliveryProfileLoading)
            const Center(child: Padding(
              padding: EdgeInsets.all(15),
              child: CircularProgressIndicator(strokeWidth: 2),
            ))
          else if (_hasSavedDeliveryProfile && !_isEditingDeliveryProfile) ...[
            Row(children: [
              Icon(Icons.check_circle_rounded, size: 18,
                  color: Colors.green.shade700),
              const SizedBox(width: 7),
              const Text('البيانات محفوظة وجاهزة', style: TextStyle(
                color: Color(0xFF177A45), fontSize: 12,
                fontWeight: FontWeight.w600,
              )),
            ]),
            const SizedBox(height: 9),
            _deliveryInfoLine(Icons.person_outline, 'الاسم', _nameController.text),
            _deliveryInfoLine(Icons.phone_outlined, 'الهاتف', _phoneController.text),
            _deliveryInfoLine(Icons.place_outlined, 'نقطة الدلالة', _addressController.text),
          ] else ...[
            if (_requiresLandmarkConfirmation) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: const Row(children: [
                  Icon(Icons.info_outline, color: Colors.deepOrange, size: 19),
                  SizedBox(width: 7),
                  Expanded(child: Text(
                    'يبدو أن موقعك تغيّر. راجع أقرب نقطة دالة ثم اضغط حفظ.',
                    style: TextStyle(fontSize: 12),
                  )),
                ]),
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _nameController,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: 'الاسم الكامل',
                prefixIcon: const Icon(Icons.person_outline),
                filled: true, fillColor: const Color(0xFFF9FBFD),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              validator: _nameError,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textDirection: ui.TextDirection.ltr,
              textInputAction: TextInputAction.next,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹+\s\-]')),
                LengthLimitingTextInputFormatter(20),
              ],
              decoration: InputDecoration(
                labelText: 'رقم الهاتف',
                hintText: '07xxxxxxxxx',
                prefixIcon: const Icon(Icons.phone_outlined),
                filled: true, fillColor: const Color(0xFFF9FBFD),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              validator: _phoneError,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _addressController,
              maxLines: 2,
              minLines: 1,
              maxLength: 180,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'أقرب نقطة دالة',
                hintText: 'مثلاً: قرب جامع الحي، مقابل الصيدلية',
                helperText: 'الموقع على الخريطة يُحدد بشكل منفصل وبصورة تلقائية',
                helperMaxLines: 2,
                prefixIcon: const Icon(Icons.place_outlined),
                filled: true, fillColor: const Color(0xFFF9FBFD),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              validator: _landmarkError,
            ),
            const SizedBox(height: 3),
            Row(children: [
              Expanded(child: ElevatedButton.icon(
                onPressed: _isSubmitting
                    ? null : () async { await _saveDeliveryProfile(); },
                icon: const Icon(Icons.check_rounded),
                label: Text(_hasSavedDeliveryProfile ? 'حفظ التعديلات' : 'حفظ بيانات التوصيل'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent, foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              )),
              if (_hasSavedDeliveryProfile) ...[
                const SizedBox(width: 8),
                TextButton(onPressed: _cancelDeliveryProfileEdit,
                    child: const Text('إلغاء')),
              ],
            ]),
          ],
        ],
      ),
    );
  }

  void _checkLandmarkAfterGps(double latitude, double longitude) {
    final storedLat = _savedLandmarkLatitude;
    final storedLng = _savedLandmarkLongitude;
    if (!_hasSavedDeliveryProfile || storedLat == null || storedLng == null) return;
    final meters = geolocator.Geolocator.distanceBetween(
      storedLat, storedLng, latitude, longitude,
    );
    if (meters > 750 && mounted && !_requiresLandmarkConfirmation) {
      setState(() {
        _requiresLandmarkConfirmation = true;
        _isEditingDeliveryProfile = true;
      });
    }
  }

  bool _validCoordinates(double lat, double lng) =>
      lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180 &&
          !(lat == 0 && lng == 0);

  bool _manualSource(String source) =>
      source.toLowerCase().contains('manual') || source.toLowerCase().contains('map');

  bool _campaignIncludesRestaurant(PremiumCampaignProvider premium, int id) {
    final config = premium.config;
    if (config == null) return false;
    final raw = config['included_restaurants'];
    if (raw == null) return true;
    if (raw is! List) return false;
    return raw.isEmpty || raw.any((r) => int.tryParse(r.toString()) == id);
  }

  Map<String, dynamic> _discountForDestination(PremiumCampaignProvider premium,
      double lat, double lng, double baseFee, int restaurantId) {
    if (!_campaignIncludesRestaurant(premium, restaurantId) || baseFee < 0) {
      return {'display_fee': baseFee, 'discount_amount': 0.0,
        'has_discount': false, 'message': '', 'is_outside_polygon': false};
    }
    final result = premium.checkDeliveryDiscount(
      userLat: lat, userLng: lng, originalDeliveryFee: baseFee,
    );
    if (premium.config?['discount_type'] == 'delivery_fee' &&
        premium.targetPolygon.isNotEmpty && premium.discountedDeliveryFee == 0 &&
        premium.isPointInsidePolygon(lat, lng) && baseFee > 0) {
      return {'display_fee': 0.0, 'discount_amount': baseFee,
        'has_discount': true, 'message': 'توصيل مجاني ضمن منطقة العرض',
        'is_outside_polygon': false};
    }
    return result;
  }

  // The previous quote is a price reference only, never a GPS fix.
  Future<void> _calculateInitialFees({VerifiedDeliveryLocation? verifiedLocation}) async {
    final request = ++_pricingSequence;
    if (!mounted) return;
    setState(() {
      _isCalculatingFees = true;
      _locationMessage = 'جاري مطابقة أجرة التوصيل مع المنيو...';
    });
    try {
      if (widget.cart.items.isEmpty) {
        if (mounted) setState(() {
          _isCalculatingFees = false;
          _deliveryFee = -1;
          _locationMessage = 'السلة فارغة';
        });
        return;
      }
      final restaurantId = widget.cart.items.first.categoryId;
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final areaId = prefs.getInt('selectedAreaId') ?? 0;
      final areaName = prefs.getString('selectedAreaName') ?? 'المنطقة';
      await DeliveryLocationSession.load();
      if (!mounted || request != _pricingSequence) return;
      final previousQuote = _lastCheckoutQuote ??
          DeliveryLocationSession.quoteFor(restaurantId);
      var fix = verifiedLocation ?? DeliveryLocationSession.selected;
      // Use the same destination that the menu priced. GPS is verified
      // at submission, not silently substituted when checkout opens.
      if (fix == null || (!fix.isUsableAt(DateTime.now()) && previousQuote == null)) {
        fix = await DeliveryLocationSession.measure(force: true);
      }
      if (!mounted || request != _pricingSequence) return;
      if (fix == null) {
        final active = DeliveryLocationSession.selected;
        final hint = DeliveryLocationSession.lastMapHint;
        setState(() {
          _capturedPosition = null;
          _selectedCheckoutLat = active?.latitude ?? hint?.latitude;
          _selectedCheckoutLng = active?.longitude ?? hint?.longitude;
          _deliveryFee = -1;
          _isCalculatingFees = false;
          _locationMessage = 'حدد عنوان التوصيل من الخريطة أو استخدم موقعك الحالي.';
        });
        return;
      }
      final destination = fix;
      final lat = destination.latitude;
      final lng = destination.longitude;
      if (DeliveryLocationSession.selected != destination) {
        await DeliveryLocationSession.select(destination);
      }
      if (!mounted || request != _pricingSequence) return;
      if (DeliveryLocationSession.selected != destination) {
        setState(() {
          _capturedPosition = null; _deliveryFee = -1; _isCalculatingFees = false;
          _locationMessage = 'يرجى اختيار عنوان التوصيل مجدداً.';
        });
        return;
      }
      DeliveryLocationSession.lockQuote();
      _selectedCheckoutLat = lat;
      _selectedCheckoutLng = lng;
      _selectedCheckoutSource = destination.source;
      if (previousQuote != null && mounted) {
        // إبقاء السعر الذي شاهده المستخدم ظاهرًا أثناء التحقق من التسعير الجديدة.
        setState(() {
          _deliveryFee = (previousQuote['display_fee'] as num?)?.toDouble() ?? -1;
          _originalDeliveryFee = (previousQuote['original_fee'] as num?)?.toDouble() ?? _deliveryFee;
          _serviceFee = (previousQuote['service_fee'] as num?)?.toDouble() ?? 0;
          _cashbackAmount = (previousQuote['cashback'] as num?)?.toDouble() ?? 0;
          _deliveryDiscountAmount = (previousQuote['discount_amount'] as num?)?.toDouble() ?? 0;
          _hasDeliveryDiscount = previousQuote['has_discount'] == true;
          _isOutsideDeliveryPolygon = previousQuote['is_outside_polygon'] == true;
          _deliveryDiscountMessage = (previousQuote['discount_message'] ?? '').toString();
          _locationMessage = '${previousQuote['message'] ?? 'موقع التوصيل المعتمد من المنيو'}';
        });
      }
      final configProvider = Provider.of<DeliveryConfigProvider>(context, listen: false);
      final premium = Provider.of<PremiumCampaignProvider>(context, listen: false);
      // تحديث ملف التسعير والعرض للحصول على أحدث شروط السيرفر قبل إرسال الطلب.
      await Future.wait<void>([
        configProvider.fetchAndCacheConfig(),
        premium.fetchCampaignConfig(areaId),
        Provider.of<CustomerProvider>(context, listen: false).fetchJointRestaurantOffers(areaId),
      ]);
      if (!mounted || request != _pricingSequence) return;
      if (configProvider.cachedConfig == null) {
        setState(() {
          _isCalculatingFees = false;
          _capturedPosition = null;
          _deliveryFee = -1;
          _locationMessage = 'تعذر التأكد من تسعيرة السيرفر. أعد المحاولة.';
        });
        return;
      }
      final feeDetails = configProvider.calculateFeeDetails(
        userLat: lat, userLng: lng, restaurantId: restaurantId,
        areaId: areaId, areaName: areaName,
      );
      final baseFee = (feeDetails['fee'] as num?)?.toDouble() ?? -1;
      if (baseFee < 0) throw StateError('Pricing unavailable');
      final deal = _discountForDestination(premium, lat, lng, baseFee, restaurantId);
      final newFee = (deal['display_fee'] as num?)?.toDouble() ?? baseFee;
      final newService = (feeDetails['service_fee'] as num?)?.toDouble() ?? 0;
      final discountAmount = (deal['discount_amount'] as num?)?.toDouble() ?? 0;
      if (previousQuote != null) {
        final oldFee = (previousQuote['display_fee'] as num?)?.toDouble() ?? -1;
        final oldService = (previousQuote['service_fee'] as num?)?.toDouble() ?? 0;
        if ((newFee - oldFee).abs() > 0.01 || (newService - oldService).abs() > 0.01) {
          // السعر لم يعد مطابقاً للمنيو. لا نستبدله بصمت إطلاقاً.
          final accepted = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              title: const Text('تحديث تسعيرة التوصيل'),
              content: Text('تغيرت التسعيرة منذ فتح المنيو (مثلاً بسبب تحديث أسعار المنطقة أو الحملة).\n'
                  'في المنيو: ${NumberFormat('#,###').format(oldFee + oldService)} د.ع\n'
                  'الآن: ${NumberFormat('#,###').format(newFee + newService)} د.ع\n'
                  'هل توافق على السعر الجديد؟'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('رجوع للسلة')),
                FilledButton(onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('موافق على السعر الجديد')),
              ],
            ),
          );
          if (!mounted || request != _pricingSequence) return;
          if (accepted != true) {
            Navigator.pop(context);
            return;
          }
        }
      }
      _checkLandmarkAfterGps(lat, lng);
      final newQuote = <String, dynamic>{
        'restaurant_id': restaurantId, 'lat': lat, 'lng': lng,
        'source': _selectedCheckoutSource,
        'area_id': areaId, 'area_name': areaName,
        'original_fee': baseFee, 'display_fee': newFee,
        'service_fee': newService,
        'cashback': (feeDetails['cashback_amount'] as num?)?.toDouble() ?? 0,
        'discount_amount': discountAmount,
        'has_discount': deal['has_discount'] == true,
        'is_outside_polygon': deal['is_outside_polygon'] == true,
        'discount_message': (deal['message'] ?? '').toString(),
        'message': (feeDetails['message'] ?? '').toString(),
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };
      if (!mounted || request != _pricingSequence) return;
      if (DeliveryLocationSession.selected != destination) {
        setState(() {
          _capturedPosition = null; _deliveryFee = -1; _isCalculatingFees = false;
          _locationMessage = 'تغيّر العنوان أثناء الحساب. يرجى اختيار العنوان.';
        });
        return;
      }
      _lastCheckoutQuote = newQuote;
      DeliveryLocationSession.saveQuote(restaurantId, newQuote);
      setState(() {
        _isCalculatingFees = false;
        _deliveryFee = newFee;
        _originalDeliveryFee = baseFee;
        _serviceFee = newService;
        _cashbackAmount = (feeDetails['cashback_amount'] as num?)?.toDouble() ?? 0;
        _deliveryDiscountAmount = discountAmount;
        _hasDeliveryDiscount = deal['has_discount'] == true;
        _isOutsideDeliveryPolygon = deal['is_outside_polygon'] == true;
        _deliveryDiscountMessage = (deal['message'] ?? '').toString();
        _locationMessage = destination.isManual ? 'عنوان التوصيل المؤكد من الخريطة' : 'موقع التوصيل المعتمد تلقائياً';
        _capturedPosition = destination;
        _pricedAreaId = areaId;
      });
    } catch (e) {
      debugPrint('Checkout quote calculation failed: $e');
      if (mounted && request == _pricingSequence) setState(() {
        _isCalculatingFees = false;
        _capturedPosition = null;
        _deliveryFee = -1;
        _locationMessage = 'فشل احتساب التسعيرة. حاول تغيير الموقع أو أعد المحاولة.';
      });
    }
  }

  Future<void> _chooseCheckoutAddress() async {
    if (!mounted || _isSubmitting || _isCalculatingFees ||
        _isLoadingLocationGps || _checkoutAddressDialogOpen) return;
    _checkoutAddressDialogOpen = true;
    String? action;
    try {
      action = await DeliveryLocationUi.chooseAddress(context);
    } finally {
      _checkoutAddressDialogOpen = false;
    }
    if (!mounted || action == null) return;
    if (action == 'gps') {
      await _useCurrentGpsInCheckout();
    } else if (action == 'map') {
      await _openMapPicker();
    } else {
      final fix = action.startsWith('saved:')
        ? await DeliveryLocationSession.chooseSaved(action.substring(6))
        : action.startsWith('name:')
          ? await DeliveryLocationSession.saveSelectedAs(action.substring(5)) : null;
      if (mounted && fix != null) await _calculateInitialFees(verifiedLocation: fix);
    }
  }

  Future<void> _openMapPicker({bool duringSubmit = false}) async {
    if (!mounted || (_isSubmitting && !duringSubmit) ||
        _isLoadingLocationGps || _isCalculatingFees) return;
    ++_pricingSequence;
    setState(() => _isCalculatingFees = true);
    try {
      final hint = DeliveryLocationSession.lastMapHint;
      final result = await Navigator.push(context, MaterialPageRoute(
        builder: (_) => MapLocationPicker(
          mapStyleUrl: 'https://tiles.openfreemap.org/styles/liberty',
          initialLat: _selectedCheckoutLat ?? hint?.latitude,
          initialLng: _selectedCheckoutLng ?? hint?.longitude,
        ),
      ));
      if (!mounted) return;
      if (result is Map && result['lat'] != null && result['lng'] != null) {
        final fix = DeliveryLocationSession.selected;
        if (fix != null && fix.isManual) {
          await _calculateInitialFees(verifiedLocation: fix);
          return;
        }
      }
      setState(() => _isCalculatingFees = false);
    } catch (_) {
      if (mounted) {
        setState(() => _isCalculatingFees = false);
        _deliveryMessage('تعذر فتح الخريطة. حاول مرة أخرى.', error: true);
      }
    }
  }

  Future<void> _useCurrentGpsInCheckout() async {
    if (_isLoadingLocationGps || _isSubmitting || _isCalculatingFees || !mounted) return;
    setState(() => _isLoadingLocationGps = true);
    DeliveryGpsResult? result;
    try {
      result = await DeliveryLocationUi.requestCurrent(context,
        onSettings: () => _resumeCheckoutGps = true);
      if (!mounted) return;
      if (result.fix != null) await _calculateInitialFees(verifiedLocation: result.fix);
    } catch (_) {
      if (mounted) _deliveryMessage('تعذر تحديث الموقع. استخدم الخريطة.', error: true);
    } finally {
      if (mounted) setState(() => _isLoadingLocationGps = false);
    }
    if (!mounted || result == null) return;
    if (result.action != DeliveryGpsAction.settings) _resumeCheckoutGps = false;
    if (result.action == DeliveryGpsAction.map) await _openMapPicker();
  }

  Future<void> _resumeCheckoutGpsFromSettings() async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted || _isSubmitting) return;
    final fix = await DeliveryLocationSession.measure(force: true);
    if (!mounted) return;
    if (fix != null) {
      await _calculateInitialFees(verifiedLocation: fix);
    } else {
      _deliveryMessage('لم يتوفر موقع دقيق بعد. يمكنك تحديد عنوانك من الخريطة.', error: true);
    }
  }

  Future<bool> _verifyDestinationBeforeSubmit() async {
    final priced = _capturedPosition;
    if (priced == null || !mounted || widget.cart.items.isEmpty) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    await DeliveryLocationSession.load();
    if (!mounted) return false;
    final areaId = prefs.getInt('selectedAreaId') ?? 0;
    final active = DeliveryLocationSession.selected;
    if (areaId != _pricedAreaId || active != priced) {
      await _calculateInitialFees(verifiedLocation: active);
      return false;
    }
    if (priced.isManual) return priced.isUsableAt(DateTime.now());
    final age = DateTime.now().difference(priced.capturedAt);
    final fresh = await DeliveryLocationSession.measure(
      force: age.isNegative || age > const Duration(seconds: 15));
    if (!mounted || widget.cart.items.isEmpty) return false;
    if (DeliveryLocationSession.selected != priced) {
      await _calculateInitialFees();
      return false;
    }
    if (fresh == null) {
      final choice = await DeliveryLocationUi.reviewMovement(context, previous: priced);
      if (!mounted) return false;
      if (choice == 'map') await _openMapPicker(duringSubmit: true);
      else _deliveryMessage('لم يتم إرسال الطلب. أكد العنوان أو أعد المحاولة.', error: true);
      return false;
    }
    final meters = priced.distanceTo(fresh);
    final uncertainty = (priced.accuracyMeters ?? 0) + (fresh.accuracyMeters ?? 0);
    if (meters > max(VerifiedDeliveryLocation.movementReviewMeters, uncertainty)) {
      final choice = await DeliveryLocationUi.reviewMovement(context,
        previous: priced, current: fresh);
      if (!mounted) return false;
      if (choice == 'current') {
        await _calculateInitialFees(verifiedLocation: fresh);
        if (mounted) _deliveryMessage('راجع عنوان التوصيل ثم أكد الطلب.');
      } else if (choice == 'map') {
        await _openMapPicker(duringSubmit: true);
      }
      return false;
    }
    // Compare the price for the actual measured coordinates, using the same
    // calculation as the displayed checkout. Never send a different quote.
    final restaurantId = widget.cart.items.first.categoryId;
    final config = Provider.of<DeliveryConfigProvider>(context, listen: false);
    final premium = Provider.of<PremiumCampaignProvider>(context, listen: false);
    bool samePrice = false;
    if (config.cachedConfig != null) {
      final fee = config.calculateFeeDetails(
        userLat: fresh.latitude, userLng: fresh.longitude,
        restaurantId: restaurantId, areaId: areaId,
        areaName: prefs.getString('selectedAreaName') ?? 'المنطقة',
      );
      final base = (fee['fee'] as num?)?.toDouble() ?? -1;
      final deal = _discountForDestination(premium, fresh.latitude,
          fresh.longitude, base, restaurantId);
      bool same(double a, double b) => (a - b).abs() <= 0.01;
      samePrice = base >= 0 &&
          same(base, _originalDeliveryFee) &&
          same((deal['display_fee'] as num?)?.toDouble() ?? base, _deliveryFee) &&
          same((fee['service_fee'] as num?)?.toDouble() ?? 0, _serviceFee) &&
          same((fee['cashback_amount'] as num?)?.toDouble() ?? 0, _cashbackAmount) &&
          same((deal['discount_amount'] as num?)?.toDouble() ?? 0, _deliveryDiscountAmount) &&
          (deal['has_discount'] == true) == _hasDeliveryDiscount &&
          (deal['is_outside_polygon'] == true) == _isOutsideDeliveryPolygon;
    }
    if (!samePrice) {
      await _calculateInitialFees(verifiedLocation: fresh);
      if (mounted && _capturedPosition != null && _deliveryFee >= 0) {
        _deliveryMessage('تم تحديث موقع التوصيل. راجع العنوان والسعر ثم أكد الطلب.');
      }
      return false;
    }
    // Same complete price and no meaningful movement: use the real fix.
    if (fresh != priced) {
      await DeliveryLocationSession.select(fresh);
      if (!mounted || DeliveryLocationSession.selected != fresh) return false;
      final previous = _lastCheckoutQuote;
      if (previous != null) {
        final updated = <String, dynamic>{...previous,
          'lat': fresh.latitude, 'lng': fresh.longitude, 'source': fresh.source,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        };
        _lastCheckoutQuote = updated;
        DeliveryLocationSession.saveQuote(restaurantId, updated);
      }
    }
    setState(() {
      _capturedPosition = fresh;
      _selectedCheckoutLat = fresh.latitude;
      _selectedCheckoutLng = fresh.longitude;
      _selectedCheckoutSource = fresh.source;
    });
    _checkLandmarkAfterGps(fresh.latitude, fresh.longitude);
    return !_requiresLandmarkConfirmation;
  }

  @override
  Widget build(BuildContext context) {
    // 🌟 1. جلب بيانات العرض المميز وحساب الخصم محلياً
    final premium = Provider.of<PremiumCampaignProvider>(context);
    final wallet = Provider.of<SmartWalletProvider>(context);
    int restaurantId = widget.cart.items.isNotEmpty ? widget.cart.items.first.categoryId : 0;
    final jointFeed=Provider.of<CustomerProvider>(context).jointRestaurantOffers;
    BeyteiJointRestaurantOffer? jointPromotion;
    // No coupon, loyalty, box or mixed-restaurant stacking.
    if (restaurantId>0 && !widget.cart.hasBoxReward &&
        widget.cart.appliedCoupon == null && widget.cart.totalDiscountAmount <= 0 &&
        widget.cart.items.every((i)=>i.categoryId==restaurantId && !i.hasIndividualSale)) {
      for (final deal in jointFeed) {
        if (deal.restaurantId==restaurantId && deal.checkoutReady) {
          jointPromotion=deal;break;
        }
      }
    }
    final foodBeforeMarkup=(widget.cart.totalPrice-widget.cart.totalPlatformMarkup)
        .clamp(0.0,double.infinity).toDouble();
    final jointPlatformFood=jointPromotion==null?0.0:
    (foodBeforeMarkup*jointPromotion.platformPercent/100).roundToDouble();
    final jointMerchantFood=jointPromotion==null?0.0:
    (foodBeforeMarkup*jointPromotion.merchantPercent/100).roundToDouble();
    final jointFoodDiscount=jointPlatformFood+jointMerchantFood;
    // The expiry timer rebuilds this screen. Never submit an expired delivery
    // promotion from a previously cached checkout quote.
    final legacyDeliveryActive = _campaignIncludesRestaurant(premium, restaurantId) &&
        premium.config?['discount_type'] == 'delivery_fee';
    final expiredDeliveryQuote = !legacyDeliveryActive && _deliveryDiscountAmount > 0;
    final effectiveDeliveryFee = expiredDeliveryQuote && _deliveryFee >= 0 &&
        _originalDeliveryFee >= 0 ? _originalDeliveryFee : _deliveryFee;
    final effectiveDeliveryDiscount = expiredDeliveryQuote ? 0.0 : _deliveryDiscountAmount;
    final originalDeliveryForPromo=_originalDeliveryFee>0?_originalDeliveryFee:
    (_deliveryFee>0?_deliveryFee:0.0);
    final deliveryQuoteReady = _capturedPosition != null &&
        _deliveryFee >= 0 && !_isCalculatingFees;
    final feeShownToCustomer=jointPromotion==null?(effectiveDeliveryFee>0?effectiveDeliveryFee:0.0):
    (jointPromotion.freeDelivery?0.0:originalDeliveryForPromo);

    double premiumDiscount = 0.0;
    bool usedPremium = false;
    bool hasFreeItem = false;

    if (premium.config != null) {
      if (_campaignIncludesRestaurant(premium, restaurantId)) {
        premiumDiscount = premium.calculateActualDiscount(widget.cart.items, restaurantId);
        String type = premium.config!['discount_type'] ?? 'percent';

        if (type == 'free_item' && premiumDiscount == 0) {
          hasFreeItem = true;
          usedPremium = true;
        } else if (premiumDiscount > 0) {
          usedPremium = true;
        }
      }
    }

    if (jointPromotion!=null) {premiumDiscount=0;usedPremium=false;hasFreeItem=false;}
    // Joint promotions replace, NOT stack, with legacy premium campaigns.
    double couponDiscount = (usedPremium || jointPromotion!=null) ? 0.0 : widget.cart.totalDiscountAmount;
    String? finalCouponCode = (usedPremium || jointPromotion!=null) ? null : widget.cart.appliedCoupon;

    // 🔥 3. خصم الصندوق (مع التحقق من الصلاحية)
    double boxRewardDiscount = 0.0;
    String? boxRewardTitle;
    bool isBoxRewardValid = false;

    if (widget.cart.hasBoxReward) {
      isBoxRewardValid = widget.cart.isBoxRewardValidForCurrentRestaurant();
      if (isBoxRewardValid) {
        boxRewardDiscount = widget.cart.boxRewardDiscount;
        boxRewardTitle = widget.cart.boxRewardTitle;
      }
    }

    // 💰 4. حساب الإجمالي النهائي
    double total = widget.cart.totalPrice - couponDiscount;
    double grandTotal = total - premiumDiscount - boxRewardDiscount
        - jointFoodDiscount + feeShownToCustomer + _serviceFee;
    if (grandTotal < 0) grandTotal = 0;

    // 🔥 المجموع الكلي للخصومات لإرساله للسيرفر (يشمل خصم التوصيل)
    // V47 WordPress independently reserves/verifies the finance quote.
    double totalDiscountSent = jointPromotion!=null ? 0.0 :
    couponDiscount + premiumDiscount + boxRewardDiscount + effectiveDeliveryDiscount;

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        title: const Text('إتمام الدفع', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0, backgroundColor: Colors.white, foregroundColor: Colors.black,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // 🔥 تحذير إذا كان الصندوق لمطعم آخر
            if (widget.cart.hasBoxReward && !isBoxRewardValid)
              Container(
                margin: const EdgeInsets.only(bottom: 15),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber, color: Colors.orange.shade700, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '⚠️ هذه الجائزة مخصصة لـ "${widget.cart.boxRewardRestaurantName}" فقط',
                        style: TextStyle(
                          color: Colors.orange.shade900,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // 📍 الموقع
            Card(
              elevation: 2, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              child: ListTile(
                leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.blue.shade50, shape: BoxShape.circle), child: const Icon(Icons.location_on, color: Colors.blue)),
                title: const Text("موقع التوصيل", style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: _isCalculatingFees
                    ? const Row(children: [SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 8), Text("جاري الحساب...", style: TextStyle(color: Colors.blue, fontSize: 12))])
                    : Text(_locationMessage, style: TextStyle(color: _deliveryFee < 0 ? Colors.red.shade700 : Colors.grey.shade600, fontSize: 12)),
                trailing: TextButton.icon(onPressed: (_isSubmitting || _isCalculatingFees || _isLoadingLocationGps) ? null : _chooseCheckoutAddress, icon: const Icon(Icons.map), label: const Text("تعديل")),
              ),
            ),
            const SizedBox(height: 15),
            if (_capturedPosition == null)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: const Color(0xFFFFF7E8),
                    border: Border.all(color: const Color(0xFFFFDB9E)),
                    borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_capturedPosition?.isManual == true
                      ? '📍 موقع التوصيل محدد يدوياً' : '📍 التحقق من موقع التوصيل',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 5),
                  const Text('يمكنك استخدام موقعك الحالي أو تأكيد نقطة التوصيل من الخريطة.',
                      style: TextStyle(fontSize: 12)),
                  const SizedBox(height: 8),
                  TextButton.icon(onPressed: (_isLoadingLocationGps || _isCalculatingFees || _isSubmitting) ? null : _useCurrentGpsInCheckout,
                      icon: const Icon(Icons.my_location), label: const Text('استخدم موقعي الحالي')),
                ]),
              ),
            // 🔥 الرسالة الوهمية إذا كان الزبون خارج مضلع خصم التوصيل
            if (legacyDeliveryActive && jointPromotion==null && _isOutsideDeliveryPolygon && _deliveryDiscountMessage.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 15),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.amber.shade800, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _deliveryDiscountMessage,
                        style: TextStyle(
                          color: Colors.amber.shade900,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // 🎁 كاش باك
            if (_cashbackAmount > 0 && _deliveryFee != -1.0)
              ScaleTransition(
                scale: Tween<double>(begin: 0.98, end: 1.02).animate(_pulseController),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 20), padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(gradient: LinearGradient(colors: [Colors.red.shade50, Colors.white]), borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.red.shade200, width: 1.5)),
                  child: Column(children: [
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.favorite, color: Colors.red.shade600, size: 24),
                      const SizedBox(width: 8),
                      Text("ولأنك غالي وعزيز علينا ❤️", style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.bold, fontSize: 18)),
                    ]),
                    const SizedBox(height: 10),
                    const Text("منصة بيتي راح ترجعلك للمحفظة عند اكمال الطلب:", style: TextStyle(fontSize: 14, color: Colors.black87)),
                    const SizedBox(height: 10),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8), decoration: BoxDecoration(color: Colors.green.shade100, borderRadius: BorderRadius.circular(20)),
                      child: Text("+ ${NumberFormat('#,###').format(_cashbackAmount)} د.ع", style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.bold, fontSize: 20)),
                    )
                  ]),
                ),
              ),

            // ✍️ حفظ بيانات التوصيل مرة واحدة مع عرض مختصر وزر تعديل
            _buildDeliveryProfileCard(),
            const SizedBox(height: 20),

            // 🎟️ كود الخصم
            const Text("كود الخصم (Promo Code)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),
            if (usedPremium && widget.cart.appliedCoupon != null)
              Container(
                margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.orange.shade200)),
                child: Row(children: [
                  Icon(Icons.info_outline, color: Colors.orange.shade700, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text("تم تعطيل كود الخصم العادي لأنك تستفيد من العرض المميز 🔥", style: TextStyle(color: Colors.orange.shade800, fontSize: 12, fontWeight: FontWeight.bold))),
                ]),
              ),
            Container(
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: usedPremium ? Colors.grey.shade200 : Colors.grey.shade300)),
              child: Row(children: [
                const SizedBox(width: 10),
                Icon(Icons.local_offer_outlined, color: usedPremium ? Colors.grey : Colors.orange),
                Expanded(child: TextFormField(
                    controller: _couponController,
                    enabled: !usedPremium && !_isApplyingCoupon,
                    decoration: InputDecoration(hintText: usedPremium ? 'العرض مفعل تلقائياً' : 'ادخل كود الخصم هنا', border: InputBorder.none, contentPadding: const EdgeInsets.symmetric(horizontal: 10))
                )),
                TextButton(
                  onPressed: (usedPremium || _isApplyingCoupon) ? null : () async {
                    final code = _couponController.text.trim();
                    if (code.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('⛔ الرجاء إدخال كود الخصم أولاً'), backgroundColor: Colors.red),
                      );
                      return;
                    }

                    setState(() {
                      _isApplyingCoupon = true;
                    });

                    Map<String, dynamic> res;

                    try {
                      res = await widget.cart.applyCoupon(code);
                    } catch (e) {
                      res = {
                        'valid': false,
                        'message': '⚠️ خطأ في الاتصال بالخادم، يمكنك إتمام الطلب بدون كود خصم',
                      };
                    }

                    if (!mounted) return;

                    setState(() {
                      _isApplyingCoupon = false;
                    });

                    if (res['valid'] == true) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(res['message'] ?? 'تم تطبيق الخصم بنجاح ✅'),
                          backgroundColor: Colors.green,
                          duration: const Duration(seconds: 3),
                        ),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            res['message'] ?? '⛔ عذراً، هذا الكود غير صالح أو مستخدم.',
                            style: const TextStyle(fontSize: 14),
                          ),
                          backgroundColor: Colors.red,
                          duration: const Duration(seconds: 4),
                        ),
                      );
                      _couponController.clear();
                      widget.cart.removeCoupon();
                    }
                  },
                  child: _isApplyingCoupon
                      ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.orange)
                  )
                      : const Text("تطبيق", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange)),
                ),
              ]),
            ),
            const Divider(height: 40, thickness: 1),

            // 🧾 تفاصيل الفاتورة
            const Text("تفاصيل الفاتورة", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 15),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.grey.shade200)),
              child: Column(children: [
                _buildSummaryRow("سعر الطلبات:", widget.cart.totalPrice),
                if (couponDiscount > 0) _buildSummaryRow("الخصم (البروموكود):", -couponDiscount, isDiscount: true),
                if (premiumDiscount > 0) _buildSummaryRow("خصم العرض المميز 🔥:", -premiumDiscount, isDiscount: true),
                if (jointFoodDiscount>0) _buildSummaryRow('خصم العرض:',-jointFoodDiscount,isDiscount:true),
                if (deliveryQuoteReady && jointPromotion?.freeDelivery==true) _buildSummaryRow('خصم التوصيل:',
                    -originalDeliveryForPromo,isDiscount:true),

                // عرض خصم الصندوق
                if (boxRewardDiscount > 0 && isBoxRewardValid)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 6.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.card_giftcard, color: Colors.amber.shade800, size: 16),
                            const SizedBox(width: 6),
                            Text(
                              "${boxRewardTitle ?? 'جائزة الصندوق'} 🎁:",
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.amber.shade900),
                            ),
                          ],
                        ),
                        Text("- ${NumberFormat('#,###').format(boxRewardDiscount)} د.ع",
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Colors.amber.shade900)),
                      ],
                    ),
                  ),

                if (hasFreeItem) Padding(padding: const EdgeInsets.symmetric(vertical: 6.0), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text("هدية العرض:", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const Text("بيبسي مجاني 🎁", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.green)),
                ])),

                if (_isCalculatingFees)
                  _buildSummaryRow('رسوم التوصيل:', 0, isLoading: true)
                else if (!deliveryQuoteReady)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 5),
                    child: Row(children: [
                      Expanded(child: Text('رسوم التوصيل:')),
                      Text('تحدد بعد اختيار العنوان', style: TextStyle(color: Colors.orange)),
                    ]),
                  )
                else
                  _buildSummaryRow('رسوم التوصيل:', jointPromotion==null?effectiveDeliveryFee:originalDeliveryForPromo),

                // 🔥 عرض تفاصيل خصم التوصيل (السعر الأصلي مشطوب + قيمة الخصم)
                if (deliveryQuoteReady && jointPromotion==null && _hasDeliveryDiscount && effectiveDeliveryDiscount > 0) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("  السعر الأصلي للتوصيل:", style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                        Text("${NumberFormat('#,###').format(_originalDeliveryFee)} د.ع",
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600, decoration: TextDecoration.lineThrough)),
                      ],
                    ),
                  ),
                  _buildSummaryRow("  🚚 خصم التوصيل:", -effectiveDeliveryDiscount, isDiscount: true),
                ],

                if (deliveryQuoteReady && _serviceFee > 0) _buildSummaryRow("رسوم الخدمة:", _serviceFee),
                const Divider(height: 20, thickness: 1),
                if (deliveryQuoteReady || _isCalculatingFees)
                  _buildSummaryRow("الإجمالي الكلي:", grandTotal, isTotal: true, isLoading: _isCalculatingFees)
                else
                  const Text('سيظهر الإجمالي النهائي بعد تحديد عنوان التوصيل.',
                    style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w500)),
              ]),
            ),
            const SizedBox(height: 30),

            // 🔘 زر التأكيد
            SizedBox(
              height: 55,
              child: ElevatedButton(
                onPressed: (_isSubmitting || _isDeliveryProfileLoading || _isCalculatingFees ||
                    _isLoadingLocationGps || _capturedPosition == null || _deliveryFee < 0 ||
                    widget.cart.items.isEmpty) ? null : () async {
                  if (_isSubmitting) return;
                  setState(() => _isSubmitting = true);
                  try {
                  if (_requiresLandmarkConfirmation) {
                    setState(() => _isEditingDeliveryProfile = true);
                    _deliveryMessage('راجع نقطة الدلالة واضغط حفظ قبل تأكيد الطلب.', error: true);
                    return;
                  }
                  if (_isEditingDeliveryProfile && !(_formKey.currentState?.validate() ?? false)) return;
                  if (!await _confirmUnusualPhoneIfNeeded()) return;
                  if (!mounted || !await _verifyDestinationBeforeSubmit()) return;
                  if (_requiresLandmarkConfirmation || !mounted) return;
                  if (!await _saveDeliveryProfile(showMessage: false)) return;
                  if (!mounted) return;
                  if ((jointPromotion?.isCurrent == false) ||
                      (usedPremium && premium.config == null) ||
                      (effectiveDeliveryDiscount > 0 &&
                          (!_campaignIncludesRestaurant(premium, restaurantId) ||
                              premium.config?['discount_type'] != 'delivery_fee'))) {
                    await _calculateInitialFees();
                    return;
                  }
                    final prefs = await SharedPreferences.getInstance();
                    final int currentZoneId = prefs.getInt('selectedAreaId') ?? 0;
                    if (currentZoneId != _pricedAreaId ||
                        DeliveryLocationSession.selected != _capturedPosition) {
                      await _calculateInitialFees();
                      return;
                    }
                    final int? firstRestaurantId = widget.cart.items.isNotEmpty ? widget.cart.items.first.categoryId : null;

                    // Single final request: WooCommerce order creation validates current
                    // restaurant/meal availability and prices using V3 server hooks.
                    // Do not re-download the full menu at checkout.
                    // 🚀 إرسال الطلب النهائي للسيرفر
                    BeyteiGrowth.instance.record('order_submit_started', restaurantId: firstRestaurantId, cartCount: widget.cart.cartCount);
                    final createdOrder = await ApiService().submitOrder(
                      name: _nameController.text,
                      phone: _normalizePhone(_phoneController.text),
                      address: _addressController.text,
                      cartItems: widget.cart.items,
                      couponCode: finalCouponCode,
                      deliveryLocation: _capturedPosition,
                      deliveryFee: jointPromotion==null?effectiveDeliveryFee:feeShownToCustomer,
                      // Original fee remains the amount owed to the driver.
                      originalDeliveryFee: _originalDeliveryFee > 0 ? _originalDeliveryFee : _deliveryFee, // للسائق
                      zoneId: currentZoneId,
                      restaurantId: firstRestaurantId,
                      regionId: currentZoneId,
                      platformMarkupTotal: widget.cart.totalPlatformMarkup,
                      checkoutSessionId: _checkoutSessionId,
                      discountAmount: totalDiscountSent,
                      finalTotal: grandTotal,
                      usedPremiumCampaign: (usedPremium || effectiveDeliveryDiscount > 0) && jointPromotion==null,
                      deliveryDiscountAmount: jointPromotion==null && effectiveDeliveryDiscount>0
                          ?effectiveDeliveryDiscount:null,
                      jointPromotion:jointPromotion,
                      expectedPromotionTotalIqd:jointPromotion!=null?grandTotal.round():null,
                    );

                    if (!mounted) return;
                    if (createdOrder == null) throw Exception('فشل إنشاء الطلب.');
                    // Only this device can read the Laravel-adjusted amount for
                    // this checkout, including guest orders. Store it securely.
                    try {
                      await const FlutterSecureStorage().write(
                        key: 'beytei_customer_order_key_v42_' +
                            createdOrder.id.toString(),
                        value: _checkoutSessionId,
                      );
                    } catch (_) {
                      debugPrint('Checkout token could not be saved locally; order was created.');
                    }

                    // Confirmed Woo order: never create another order because local
                    // cleanup, navigation or history refresh failed.
                    if (!mounted) return;
                    final main = context.findAncestorStateOfType<_MainScreenState>();
                    final navigation = context.read<NavigationProvider>();
                    final notifications = context.read<NotificationProvider>();
                    final cartNavigator = Navigator.of(context);
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      widget.cart.removeBoxReward();
                      wallet.clearBoxReward();
                      widget.cart.clearCart();
                      await prefs.remove(_checkoutQuoteKey);
                    } catch (_) {
                      debugPrint('Confirmed order; local checkout cleanup incomplete.');
                    }
                    if (!mounted) return;
                    messenger.showSnackBar(const SnackBar(
                      content: Text('تم استلام طلبك بنجاح'),
                      backgroundColor: Colors.green,
                    ));
                    if (main != null && main.mounted) {
                      main.showOrdersAfterCheckout();
                    } else {
                      navigation.changeTab(2);
                      notifications.triggerRefresh();
                      cartNavigator.popUntil((route) => route.isFirst);
                    }
                  } on _BeyteiPromotionException catch (e) {
                    if (mounted) {
                      // Woo rejected the order before insertion and released its reservation.
                      // Do not rotate on timeouts or uncertain submission failures.
                      if (e.code == 'promo_price_changed') {
                        _checkoutSessionId = const Uuid().v4();
                      }
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(e.message), backgroundColor: Colors.red,
                      ));
                      await _calculateInitialFees();
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('خطأ: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  } finally {
                    if (mounted) setState(() => _isSubmitting = false);
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).primaryColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                child: _isSubmitting
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text("تأكيد وإتمام الطلب", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String title, double amount, {bool isDiscount = false, bool isTotal = false, bool isLoading = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: TextStyle(fontSize: isTotal ? 18 : 15, fontWeight: isTotal ? FontWeight.bold : FontWeight.w600)),
          isLoading
              ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(
            amount < 0 && !isDiscount ? 'غير متوفر'
                : amount == 0 && !isTotal ? "مجاناً"
                : "${NumberFormat('#,###').format(amount)} د.ع",
            style: TextStyle(fontSize: isTotal ? 20 : 15, fontWeight: FontWeight.bold, color: isDiscount ? Colors.red : (isTotal ? Theme.of(context).primaryColor : Colors.black87)),
          ),
        ],
      ),
    );
  }
}
class OrdersHistoryScreen extends StatefulWidget {
  const OrdersHistoryScreen({super.key});

  @override
  State<OrdersHistoryScreen> createState() => _OrdersHistoryScreenState();
}

class _OrdersHistoryScreenState extends State<OrdersHistoryScreen> with WidgetsBindingObserver {
  late Future<List<Order>> _ordersFuture;
  bool _isSyncing = false; // حالة المزامنة الحالية
  StreamSubscription<RemoteMessage>? _orderUpdatesSubscription;
  late final NotificationProvider _notificationProvider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadOrders();
    _orderUpdatesSubscription = FirebaseMessaging.onMessage.listen((message) {
      final data = message.data;
      if (data['order_id'] != null &&
          (data['new_status'] != null || data['status'] != null ||
              data['driver_name'] != null)) {
        _refreshOrders();
      }
    });

    // 🔥 الاستماع لتنبيهات التحديث (من السلة أو الإشعارات)
    _notificationProvider = Provider.of<NotificationProvider>(context, listen: false);
    _notificationProvider.addListener(_refreshOrders);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshOrders();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _orderUpdatesSubscription?.cancel();
    _notificationProvider.removeListener(_refreshOrders);
    super.dispose();
  }

  // دالة المساعدة لتحديث الواجهة
  void _refreshOrders() {
    if (mounted) {
      _loadOrders();
    }
  }

  // ============================================================
  // 🔥 دالة التحميل المحسنة: عرض فوري + مزامنة ذكية
  // ============================================================
  Future<void> _loadOrders() async {
    if (!mounted) return;

    // 1. ✅ العرض الفوري: جلب البيانات من الذاكرة المحلية فوراً
    setState(() {
      _ordersFuture = OrderHistoryService().getOrders();
    });

    // 2. 🔄 المزامنة الخلفية: تصحيح الطلبات النشطة من السيرفر
    // ننتظر قليلاً لضمان استقرار الواجهة ثم نبدأ المزامنة
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) {
      await _syncActiveOrdersWithServer();
    }
  }

  // ============================================================
  // 🔥 دالة المزامنة مع سيرفر التاكسي (نفس منطق التتبع)
  // ============================================================
  Future<void> _syncActiveOrdersWithServer() async {
    if (_isSyncing || !mounted) return;
    setState(() => _isSyncing = true);
    try {
      final localOrders = await OrderHistoryService().getOrders();
      if (!mounted || localOrders.isEmpty) return;
      final activeStatuses = <String>{
        'pending', 'processing', 'on-hold', 'accepted', 'at_store',
        'at-store', 'picked_up', 'picked-up', 'out-for-delivery',
        'out_for_delivery', 'driver-assigned',
      };
      // Limit the number of concurrent calls for large history lists.
      final activeOrders = localOrders
          .where((o) => activeStatuses.contains(o.status.toLowerCase()))
          .take(20).toList();
      if (activeOrders.isEmpty) return;
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final token = auth.taxiToken;
      bool hasChanges = false;
      for (var i = 0; i < activeOrders.length; i += 4) {
        final batch = activeOrders.skip(i).take(4).toList();
        // Download concurrently, but write SharedPreferences SEQUENTIALLY.
        // Parallel writes to the one order_history key can lose status changes.
        final results = await Future.wait(batch.map((order) async {
          final info = await DriverRatingAccess.fetchDriverStatus(
            order.id, taxiToken: token,
          );
          return (order: order, info: info);
        }));
        for (final result in results) {
          final info = result.info;
          if (info == null) continue;
          final order = result.order;
          final next = info.status.toLowerCase();
          final prev = order.status.toLowerCase();
          final nextProgress = DriverRatingAccess.progress(next);
          final prevProgress = DriverRatingAccess.progress(prev);
          if (next != prev && (DriverRatingAccess.isEnded(next) ||
              (nextProgress >= 0 && nextProgress >= prevProgress))) {
            await OrderHistoryService().updateOrderStatusLocally(order.id, next);
            hasChanges = true;
          }
          if (info.driverName?.trim().isNotEmpty ?? false) {
            hasChanges = true;
          }
        }
      }
      if (hasChanges && mounted) {
        setState(() => _ordersFuture = OrderHistoryService().getOrders());
      }
    } catch (e) {
      debugPrint('Failed to refresh orders for rating: $e');
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('سجل طلباتي'),
        centerTitle: true,
        actions: [
          // 🔥 مؤشر المزامنة الذكي
          if (_isSyncing)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              ),
            ),
          // زر التحديث اليدوي
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isSyncing ? null : _loadOrders,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadOrders,
        child: FutureBuilder<List<Order>>(
          future: _ordersFuture,
          builder: (context, snapshot) {
            // الحالة 1: الانتظار الأولي
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            // الحالة 2: وجود خطأ
            if (snapshot.hasError) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(height: MediaQuery.of(context).size.height * 0.4),
                  Center(child: Text('حدث خطأ: ${snapshot.error}')),
                ],
              );
            }

            final orders = snapshot.data;

            // الحالة 3: القائمة فارغة
            if (orders == null || orders.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(height: MediaQuery.of(context).size.height * 0.3),
                  const Icon(Icons.history_toggle_off, size: 80, color: Colors.grey),
                  const SizedBox(height: 20),
                  const Center(
                    child: Text(
                      'لا يوجد لديك طلبات سابقة',
                      style: TextStyle(fontSize: 18, color: Colors.grey),
                    ),
                  )
                ],
              );
            }

            // الحالة 4: عرض البيانات
            return ListView.builder(
              padding: const EdgeInsets.all(8),
              itemCount: orders.length,
              itemBuilder: (context, index) => OrderHistoryCard(order: orders[index]),
            );
          },
        ),
      ),
    );
  }
}

// Shared eligibility, rating status and driver details for Tracking and Order History.
// A driver can be rated after ACCEPTANCE, never merely after restaurant processing.
class DriverRatingAccess {
  static const String _ratedPrefix = 'beytei_driver_rating_sent_order_';
  static const String _driverPrefix = 'beytei_delivery_driver_name_order_';

  static bool canRate(String? rawStatus) {
    final status = (rawStatus ?? '').toLowerCase().trim().replaceAll('_', '-');
    return const {
      'accepted', 'at-store', 'picked-up', 'out-for-delivery',
      'on-the-way', 'delivered', 'completed',
    }.contains(status);
  }

  static bool isEnded(String? rawStatus) {
    final status = (rawStatus ?? '').toLowerCase().trim();
    return const {'cancelled', 'canceled', 'failed', 'refunded', 'trash'}.contains(status);
  }

  static int progress(String? rawStatus) {
    switch ((rawStatus ?? '').toLowerCase().trim().replaceAll('_', '-')) {
      case 'pending': return 0;
      case 'on-hold': return 1;
      case 'processing': return 2;
      case 'driver-assigned': return 3;
      case 'accepted': return 4;
      case 'at-store': return 5;
      case 'picked-up': return 6;
      case 'out-for-delivery':
      case 'on-the-way': return 7;
      case 'delivered': return 8;
      case 'completed': return 9;
      default: return -1;
    }
  }

  static Future<bool> isRated(int orderId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('$_ratedPrefix$orderId') ?? false;
  }

  static Future<void> markRated(int orderId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_ratedPrefix$orderId', true);
  }

  static Future<String?> cachedDriverName(int orderId) async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('$_driverPrefix$orderId');
    return name == null || name.trim().isEmpty ? null : name.trim();
  }

  static Future<void> cacheDriverName(int orderId, String? driverName) async {
    if (driverName == null || driverName.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_driverPrefix$orderId', driverName.trim());
  }

  // Same taxi status API already used by OrderTrackingScreen, with the
  // former history endpoint as a compatibility fallback.
  static Future<DriverRatingServerStatus?> fetchDriverStatus(
      int orderId, {String? taxiToken}
      ) async {
    final urls = [
      'https://de.beytei.com/api/taxi/v2/delivery/status-by-source/$orderId',
      'https://banner.beytei.com/wp-json/taxi/v2/delivery/status-by-source/$orderId',
    ];
    for (final url in urls) {
      try {
        final response = await http.get(
          Uri.parse(url),
          headers: {
            'Accept': 'application/json',
            if (taxiToken != null && taxiToken.isNotEmpty)
              'Authorization': 'Bearer $taxiToken',
          },
        ).timeout(const Duration(seconds: 7));
        if (response.statusCode != 200) continue;
        final decoded = jsonDecode(response.body);
        if (decoded is! Map) continue;
        final data = decoded['data'] is Map ? decoded['data'] as Map : decoded;
        final rawStatus = data['status'] ?? data['order_status'] ?? data['delivery_status'];
        if (rawStatus == null || rawStatus.toString().trim().isEmpty) continue;
        final driverName = (data['driver_name'] ?? data['driverName'])?.toString();
        if (driverName != null && driverName.trim().isNotEmpty) {
          await cacheDriverName(orderId, driverName);
        }
        return DriverRatingServerStatus(
          status: rawStatus.toString().toLowerCase().trim(),
          driverName: driverName,
        );
      } catch (e) {
        debugPrint('Delivery rating status lookup failed: $e');
      }
    }
    return null;
  }
}

class DriverRatingServerStatus {
  final String status;
  final String? driverName;
  const DriverRatingServerStatus({required this.status, this.driverName});
}

class OrderTrackingScreen extends StatefulWidget {
  final dynamic order;
  const OrderTrackingScreen({super.key, required this.order});

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  late String _currentStatus;
  String? _driverName;
  bool _isSyncing = false;
  int? _confirmedCollectedIqd;
  bool _ratingAlreadySubmitted = false;
  StreamSubscription<RemoteMessage>? _fcmSubscription;

  // متغير لمنع منح الصندوق مرتين لنفس الطلب في الجلسة الواحدة
  bool _boxAlreadyClaimedThisSession = false;

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.order.status ?? 'pending';
    _driverName = widget.order.driverName;

    _syncWithServers();
    _listenToTaxiUpdates();
    _refreshRatingState();
  }

  Future<void> _refreshRatingState() async {
    try {
      final rated = await DriverRatingAccess.isRated(widget.order.id);
      if (mounted) setState(() => _ratingAlreadySubmitted = rated);
    } catch (e) {
      debugPrint('Could not load rating state: $e');
    }
  }

  Future<void> _syncWithServers() async {
    if (!mounted) return;
    setState(() => _isSyncing = true);

    await _syncWithTaxiServer();

    if (mounted) setState(() => _isSyncing = false);
  }

  // Read the SAME accepted-status source used by the Orders History list.
  Future<bool> _syncWithTaxiServer() async {
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final info = await DriverRatingAccess.fetchDriverStatus(
        widget.order.id, taxiToken: auth.taxiToken,
      );
      if (info == null || !mounted) return false;
      setState(() {
        _currentStatus = info.status;
        if (info.driverName != null && info.driverName!.isNotEmpty) {
          _driverName = info.driverName;
        }
      });
      await _updateLocalStorage(widget.order.id, info.status);
      await _checkAndClaimBoxOnDelivery(info.status);
      return true;
    } catch (e) {
      debugPrint('Tracking status refresh failed: $e');
      return false;
    }
  }

  Future<void> _updateLocalStorage(int orderId, String newStatus) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? ordersString = prefs.getString('order_history');

      if (ordersString != null) {
        List<dynamic> orders = json.decode(ordersString);
        bool isChanged = false;

        for (var i = 0; i < orders.length; i++) {
          if (orders[i]['id'].toString() == orderId.toString()) {
            orders[i]['status'] = newStatus;
            isChanged = true;
            break;
          }
        }

        if (isChanged) {
          await prefs.setString('order_history', json.encode(orders));
          print("💾 تم تحديث الكاش المحلي إلى: $newStatus");
        }
      }
    } catch (e) {
      print("❌ فشل تحديث الذاكرة المحلية: $e");
    }
  }

  Future<void> _checkAndClaimBoxOnDelivery(String status) async {
    if (status.toLowerCase() != 'delivered' && status.toLowerCase() != 'completed') {
      return;
    }

    if (_boxAlreadyClaimedThisSession) return;

    final hasClaimed = await _hasClaimedBoxForOrder(widget.order.id);
    if (hasClaimed) {
      _boxAlreadyClaimedThisSession = true;
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final int areaId = prefs.getInt('selectedAreaId') ?? 0;

    if (areaId == 84) {
      print("ℹ️ منطقة الكوت (84) - نظام الكاش باك فقط، لا صناديق.");
      return;
    }

    try {
      print("🎁 جاري منح صندوق فضي للطلب #${widget.order.id}...");

      if (mounted) {
        final wallet = Provider.of<SmartWalletProvider>(context, listen: false);
        await wallet.claimBoxOnDelivery(areaId);

        await _markOrderAsBoxClaimed(widget.order.id);
        _boxAlreadyClaimedThisSession = true;

        print("✅ تم منح الصندوق الفضي بنجاح للطلب #${widget.order.id}");

        if (mounted) {
          _showBoxRewardSnackbar();
        }
      }
    } catch (e) {
      print("❌ فشل منح الصندوق: $e");
    }
  }

  Future<bool> _hasClaimedBoxForOrder(int orderId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> claimedOrders = prefs.getStringList('claimed_box_orders') ?? [];
      return claimedOrders.contains(orderId.toString());
    } catch (e) {
      return false;
    }
  }

  Future<void> _markOrderAsBoxClaimed(int orderId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> claimedOrders = prefs.getStringList('claimed_box_orders') ?? [];
      if (!claimedOrders.contains(orderId.toString())) {
        claimedOrders.add(orderId.toString());
        await prefs.setStringList('claimed_box_orders', claimedOrders);
      }
    } catch (e) {
      print("❌ فشل حفظ حالة المنح: $e");
    }
  }

  void _showBoxRewardSnackbar() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.inventory_2, color: Colors.white),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                "🎁 مبروك! حصلت على صندوق فضي جديد!",
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF00BCD4),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _listenToTaxiUpdates() {
    _fcmSubscription = FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final msgOrderId = message.data['order_id']?.toString();
      final targetOrderId = widget.order.id.toString();

      if (msgOrderId == targetOrderId) {
        String? newStatus = (message.data['new_status'] ?? message.data['status'])?.toString();
        String? driver = message.data['driver_name'];

        if (mounted) {
          setState(() {
            if (newStatus != null) _currentStatus = newStatus;
            if (driver != null && driver.isNotEmpty) _driverName = driver;
          });
        }

        if (driver != null && driver.isNotEmpty) {
          DriverRatingAccess.cacheDriverName(widget.order.id, driver);
        }
        if (newStatus != null) {
          _updateLocalStorage(widget.order.id, newStatus);
          _checkAndClaimBoxOnDelivery(newStatus);
        }
      }
    });
  }

  @override
  void dispose() {
    _fcmSubscription?.cancel();
    super.dispose();
  }

  int _getStepIndex(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
      case 'on-hold': return 0;
      case 'accepted':
      case 'processing':
      case 'driver-assigned': return 1;
      case 'at_store':
      case 'at-store': return 2;
      case 'picked_up':
      case 'picked-up':
      case 'out-for-delivery':
      case 'out_for_delivery': return 3;
      case 'delivered':
      case 'completed': return 4;
      default: return 0;
    }
  }

  // فتح نفس نافذة التقييم، ولكن بعد التأكد من قبول السائق.
  Future<void> _openRatingBottomSheet() async {
    if (_ratingAlreadySubmitted || await DriverRatingAccess.isRated(widget.order.id)) {
      if (mounted) setState(() => _ratingAlreadySubmitted = true);
      return;
    }
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final lookup = await DriverRatingAccess.fetchDriverStatus(
      widget.order.id, taxiToken: auth.taxiToken,
    );
    if (!mounted) return;
    if (lookup == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('تعذّر التحقق من قبول المندوب. حاول مرة أخرى.'),
      ));
      return;
    }
    if (!DriverRatingAccess.canRate(lookup.status)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('يمكن تقييم المندوب بعد قبوله الطلب فقط.'),
      ));
      return;
    }
    final name = (lookup.driverName?.trim().isNotEmpty ?? false)
        ? lookup.driverName!
        : (_driverName ?? await DriverRatingAccess.cachedDriverName(widget.order.id) ?? 'المندوب');
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DriverRatingBottomSheet(orderId: widget.order.id, driverName: name),
    );
    if (!mounted) return;
    if (result == true) setState(() => _ratingAlreadySubmitted = true);
  }

  @override
  Widget build(BuildContext context) {
    int currentStep = _getStepIndex(_currentStatus);
    bool isCancelled = _currentStatus == 'cancelled' || _currentStatus == 'failed';
    final bool canRateDriver = DriverRatingAccess.canRate(_currentStatus)
        && !_ratingAlreadySubmitted && !isCancelled;

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text('تتبع الطلب #${widget.order.id}'),
        centerTitle: true,
        actions: [
          _isSyncing
              ? const Center(
              child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 15),
                  child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)
                  )
              )
          )
              : IconButton(icon: const Icon(Icons.refresh), onPressed: _syncWithServers)
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _syncWithServers,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            children: [
              // قسم التايم لاين
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 15),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 15)],
                ),
                child: isCancelled
                    ? const Column(
                  children: [
                    Icon(Icons.cancel_outlined, color: Colors.red, size: 60),
                    SizedBox(height: 10),
                    Text("تم إلغاء الطلب", style: TextStyle(color: Colors.red, fontSize: 20, fontWeight: FontWeight.bold)),
                  ],
                )
                    : _buildCustomTimeline(currentStep),
              ),

              // التقييم متاح بعد قبول المندوب وحتى بعد التسليم.
              if (canRateDriver)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                  child: SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton.icon(
                      onPressed: _openRatingBottomSheet,
                      icon: const Icon(Icons.star_rate_rounded, color: Colors.white, size: 28),
                      label: const Text(
                        "قيّم المندوب الآن",
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber.shade600,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                        elevation: 4,
                      ),
                    ),
                  ),
                ),

              if (_ratingAlreadySubmitted && DriverRatingAccess.canRate(_currentStatus))
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Chip(
                    avatar: Icon(Icons.check_circle, color: Colors.green),
                    label: Text('تم تقييم المندوب لهذا الطلب'),
                  ),
                ),

              // معلومات المندوب
              if (currentStep >= 1 && _driverName != null && !isCancelled)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade800,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: Colors.blue.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))],
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: Colors.white24,
                        radius: 25,
                        child: Icon(Icons.motorcycle, color: Colors.white, size: 28),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("المندوب المسؤول", style: TextStyle(color: Colors.white70, fontSize: 12)),
                            Text(_driverName!, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CustomerChatPage(
                                orderId: widget.order.id.toString(),
                                driverName: _driverName ?? 'المندوب',
                                customerName: widget.order.customerName ?? 'الزبون',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.chat_bubble_rounded),
                        color: Colors.white,
                        iconSize: 28,
                        tooltip: "محادثة المندوب",
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.green.shade600,
                          padding: const EdgeInsets.all(10),
                        ),
                      ),
                    ],
                  ),
                ),

              // ملخص الطلب والأسعار
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 15)],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("ملخص الطلب", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const Divider(height: 30),
                    CustomerOrderEditsPanel(
                      sourceOrderId: int.tryParse(widget.order.id.toString()) ?? 0,
                      wpJwt: Provider.of<AuthProvider>(context, listen: false).token,
                      onTotalChanged: (amount) {
                        if (mounted && _confirmedCollectedIqd != amount) {
                          setState(() => _confirmedCollectedIqd = amount);
                          if (amount != null) {
                            OrderHistoryService().updateOrderTotalLocally(
                                widget.order.id, amount);
                          }
                        }
                      },
                    ),
                    _buildPriceRow("حالة الطلب الحالية", _currentStatus.toUpperCase()),
                    const SizedBox(height: 15),

                    // عرض السعر المشطوب والإجمالي بعد الخصم
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("الإجمالي المطلوب", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        Builder(
                          builder: (context) {
                            final double finalTotal = _confirmedCollectedIqd?.toDouble() ??
                                double.tryParse(widget.order.total.toString()) ?? 0.0;
                            final double discountAmount = widget.order.discountAmount != null
                                ? double.tryParse(widget.order.discountAmount.toString()) ?? 0.0
                                : 0.0;
                            final double originalTotal = widget.order.originalTotal != null
                                ? double.tryParse(widget.order.originalTotal.toString()) ?? 0.0
                                : (finalTotal + discountAmount);

                            if (discountAmount > 0 && _confirmedCollectedIqd == null) {
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.red.shade50,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      "${NumberFormat('#,###', 'ar_IQ').format(finalTotal)} د.ع",
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.red),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    "${NumberFormat('#,###', 'ar_IQ').format(originalTotal)} د.ع",
                                    style: TextStyle(
                                      decoration: TextDecoration.lineThrough,
                                      color: Colors.grey.shade500,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              );
                            } else {
                              return Text(
                                "${NumberFormat('#,###', 'ar_IQ').format(finalTotal)} د.ع",
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPriceRow(String title, String value, {bool isBold = false, Color? color}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: TextStyle(fontSize: isBold ? 18 : 15, fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
        Text(value, style: TextStyle(fontSize: isBold ? 18 : 15, fontWeight: FontWeight.bold, color: color ?? Colors.black87)),
      ],
    );
  }

  Widget _buildCustomTimeline(int currentStep) {
    return Column(
      children: [
        _buildTimelineStep(0, "تم استلام الطلب", Icons.receipt_long, currentStep),
        _buildTimelineStep(1, "جاري تحضير الطلب", Icons.soup_kitchen, currentStep),
        _buildTimelineStep(2, "المندوب وصل للمطعم", Icons.storefront, currentStep),
        _buildTimelineStep(3, "المندوب في الطريق إليك", Icons.delivery_dining, currentStep),
        _buildTimelineStep(4, "تم توصيل الطلب بنجاح", Icons.check_circle_outline, currentStep),
      ],
    );
  }

  Widget _buildTimelineStep(int stepIndex, String title, IconData icon, int currentStep) {
    bool isCompleted = currentStep >= stepIndex;
    bool isActive = currentStep == stepIndex;

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: isCompleted ? Colors.green : Colors.grey.shade200,
            shape: BoxShape.circle,
            border: isActive ? Border.all(color: Colors.green.shade200, width: 3) : null,
          ),
          child: Icon(icon, color: isCompleted ? Colors.white : Colors.grey, size: 24),
        ),
        const SizedBox(width: 15),
        Text(
            title,
            style: TextStyle(
                fontSize: isActive ? 17 : 15,
                fontWeight: isCompleted ? FontWeight.bold : FontWeight.normal,
                color: isCompleted ? Colors.black87 : Colors.grey
            )
        ),
      ],
    );
  }
}

// ==========================================
// شاشة التقييم السفلية الذكية (Smart Bottom Sheet)
// ==========================================
class DriverRatingBottomSheet extends StatefulWidget {
  final int orderId;
  final String driverName;

  const DriverRatingBottomSheet({
    Key? key,
    required this.orderId,
    required this.driverName,
  }) : super(key: key);

  @override
  State<DriverRatingBottomSheet> createState() => _DriverRatingBottomSheetState();
}

class _DriverRatingBottomSheetState extends State<DriverRatingBottomSheet> {
  int _rating = 0;
  final List<String> _selectedTags = [];
  final TextEditingController _commentController = TextEditingController();
  bool _isSubmitting = false;

  // الخيارات الإيجابية تظهر عند التقييم (4 أو 5 نجوم)
  final List<String> _positiveTags = [
    'معاملة جيدة',
    'احترام الموعد',
    'يرتدي زي المنصة ',
    'سياقة آمنة',
    'يحترم الخصوصية'
  ];

  // الخيارات السلبية تظهر عند التقييم (1 إلى 3 نجوم)
  final List<String> _negativeTags = [
    'معاملة سيئة',
    'طلب الدفع نقداً',
    'أخذ مبلغ إضافي',
    'القيادة بتهور',
    'عدم لبس الزي المنصة',
    'مشكلة بالانطلاق/الوصول'
  ];

  void _toggleTag(String tag) {
    setState(() {
      if (_selectedTags.contains(tag)) {
        _selectedTags.remove(tag);
      } else {
        _selectedTags.add(tag);
      }
    });
  }

  Future<void> _submitRating() async {
    if (_isSubmitting) return;

    if (await DriverRatingAccess.isRated(widget.orderId)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('تم تقييم هذا المندوب لهذا الطلب مسبقاً'),
      ));
      Navigator.of(context).pop(true);
      return;
    }

    if (_rating < 1 || _rating > 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى تحديد عدد النجوم أولاً'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final response = await http.post(
        Uri.parse(
          'https://de.beytei.com/api/taxi/v2/rate-driver',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'order_id': widget.orderId,
          'rating': _rating,
          'tags': _selectedTags,
          'comment': _commentController.text.trim(),
        }),
      ).timeout(const Duration(seconds: 20));

      Map<String, dynamic> data = {};

      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          data = decoded;
        }
      } catch (_) {}

      if (!mounted) return;

      if (response.statusCode == 200 &&
          data['success'] == true) {

        // The two entry points use this one local success marker.
        try {
          await DriverRatingAccess.markRated(widget.orderId);
        } catch (e) {
          debugPrint('Rating succeeded but local marker could not be saved: $e');
        }
        if (!mounted) return;
        final messenger = ScaffoldMessenger.of(context);

        Navigator.of(context).pop(true);

        messenger.showSnackBar(
          SnackBar(
            content: Text(
              data['message']?.toString() ??
                  'تم إرسال التقييم بنجاح',
            ),
            backgroundColor: Colors.green,
          ),
        );

        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            data['message']?.toString() ??
                'فشل إرسال التقييم (${response.statusCode})',
          ),
          backgroundColor: Colors.red,
        ),
      );

    } on TimeoutException {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'انتهت مهلة الاتصال. يرجى التحقق من حالة التقييم قبل إعادة المحاولة.',
          ),
          backgroundColor: Colors.orange,
        ),
      );

    } catch (e) {
      if (!mounted) return;

      debugPrint('Rating error: $e');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر الاتصال بسيرفر التقييم'),
          backgroundColor: Colors.red,
        ),
      );

    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }
  @override
  Widget build(BuildContext context) {
    // تحديد قائمة الأزرار (Tags) بناءً على النجوم
    List<String> currentTags = _rating >= 4 ? _positiveTags : (_rating > 0 ? _negativeTags : []);

    return Container(
      // تحديد هامش سفلي استجابة لظهور الكيبورد
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 15
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // شريط السحب العلوي (مؤشر بصري)
            Container(
                width: 50,
                height: 5,
                decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10)
                )
            ),
            const SizedBox(height: 20),

            Text("تقييم السائق", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey.shade800)),
            const SizedBox(height: 5),
            Text(widget.driverName, style: TextStyle(fontSize: 16, color: Colors.blue.shade700, fontWeight: FontWeight.w600)),
            const SizedBox(height: 20),

            // صف النجوم الديناميكي
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                return IconButton(
                  icon: Icon(
                    index < _rating ? Icons.star_rounded : Icons.star_border_rounded,
                    color: index < _rating ? Colors.amber : Colors.grey.shade400,
                    size: 45,
                  ),
                  onPressed: () {
                    setState(() {
                      _rating = index + 1;
                      _selectedTags.clear(); // تفريغ الاختيارات السابقة عند تغيير التقييم
                    });
                  },
                );
              }),
            ),

            // ظهور الخيارات (Tags) فقط بعد اختيار النجوم
            if (_rating > 0) ...[
              const SizedBox(height: 15),
              Text(
                  _rating >= 4 ? "المميزات" : "المساوئ",
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)
              ),
              const SizedBox(height: 12),

              Wrap(
                spacing: 8.0,
                runSpacing: 8.0,
                alignment: WrapAlignment.center,
                children: currentTags.map((tag) {
                  bool isSelected = _selectedTags.contains(tag);
                  bool isNegative = _rating < 4; // تحديد ما إذا كان التقييم سلبياً
                  return ChoiceChip(
                    label: Text(tag, style: TextStyle(color: isSelected ? Colors.white : Colors.black87)),
                    selected: isSelected,
                    selectedColor: isNegative ? Colors.red.shade500 : Colors.blue.shade600,
                    backgroundColor: Colors.grey.shade100,
                    onSelected: (bool selected) => _toggleTag(tag),
                  );
                }).toList(),
              ),

              const SizedBox(height: 20),

              // حقل النص للملاحظات الإضافية
              TextField(
                controller: _commentController,
                decoration: InputDecoration(
                  hintText: "أخبرنا برأيك بخصوص الرحلة (اختياري)...",
                  prefixIcon: const Icon(Icons.comment_outlined, color: Colors.grey),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade100,
                ),
                maxLines: 2,
              ),
            ],

            const SizedBox(height: 25),

            // زر إرسال التقييم
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submitRating,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade700,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 2,
                ),
                child: _isSubmitting
                    ? const SizedBox(height: 25, width: 25, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text("إرسال التقييم", style: TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

class RestaurantLoginScreen extends StatefulWidget {
  const RestaurantLoginScreen({super.key});
  @override
  State<RestaurantLoginScreen> createState() => _RestaurantLoginScreenState();
}

// في ملف re.dart (تحت class _RestaurantLoginScreenState)


class _RestaurantLoginScreenState extends State<RestaurantLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _latController = TextEditingController();
  final _lngController = TextEditingController();
  bool _isLoading = false;
  String _locationStatus = 'لم يتم تحديد موقع المطعم';
  final ApiService _apiService = ApiService();

  // دالة تحديد الموقع الحالي
  Future<void> _getCurrentLocation() async {
    setState(() => _locationStatus = 'جاري تحديد الموقع...');

    try {
      // 1. استخدام خدمة الصلاحيات الشاملة (التي تتحقق من تفعيل GPS ومن الإذن)
      // (تأكد من استيراد PermissionService إذا كان في ملف آخر)
      final hasPermission = await PermissionService.handleLocationPermission(context);

      if (!hasPermission) {
        // الرسالة ستظهر للزبون من داخل handleLocationPermission
        throw Exception('صلاحية الوصول للموقع مرفوضة أو الخدمة معطلة.');
      }
      // --- [ نهاية التصحيح ] ---

      // 2. الحصول على الموقع (الآن نحن متأكدون أن الخدمة تعمل)
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high
      );

      // 3. حفظ الإحداثيات في المتحكمات
      _latController.text = position.latitude.toString();
      _lngController.text = position.longitude.toString();

      setState(() {
        _locationStatus = 'تم التحديد: (خط عرض: ${position.latitude.toStringAsFixed(4)}, خط طول: ${position.longitude.toStringAsFixed(4)})';
      });

    } catch (e) {
      setState(() {
        _locationStatus = 'خطأ في تحديد الموقع: ${e.toString().replaceAll("Exception: ", "")}';
        _latController.clear();
        _lngController.clear();
      });
      // لا داعي لإظهار SnackBar هنا، لأن PermissionService تقوم بذلك بالفعل
    }
  }
  // ------------------------------------------

  Future<void> _login() async {
    // تحقق من صحة الحقول العامة
    if (!_formKey.currentState!.validate()) return;

    // التحقق من تحديد الموقع
    if (_latController.text.isEmpty || _lngController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الرجاء تحديد موقع المطعم أولاً.')));
      return;
    }

    setState(() => _isLoading = true);

    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    // 1. محاولة تسجيل الدخول
    final success = await authProvider.login(
      _usernameController.text,
      _passwordController.text,
      'owner', // 👈 [هام جداً] أضف هذا السطر هنا لتحديد الرتبة
      restaurantLat: _latController.text,
      restaurantLng: _lngController.text,
    );

    if (!mounted) return;

    // 2. إذا نجح تسجيل الدخول...
    if (success) {
      // ✨ --- [ التعديل الأهم: التوجيه للوحة التحكم ] ---
      try {
        final token = authProvider.token!; // التوكن موجود لأن success = true
        final lat = _latController.text;
        final lng = _lngController.text;

        // استدعاء الدالة الجديدة التي أضفناها لـ ApiService
        await _apiService.updateMyLocation(token, lat, lng);

        // نجح كل شيء، انتقل للوحة التحكم بدلاً من الرجوع للخلف
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const RestaurantDashboardScreen()),
        );

      } catch (e) {
        // (في حال فشل إرسال الموقع، ولكن تسجيل الدخول نجح)
        if(mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('تم تسجيل الدخول، لكن فشل حفظ الموقع على الخادم: $e'),
                backgroundColor: Colors.orange,
              )
          );

          // انتقل للوحة التحكم على أي حال (لأن الدخول نجح)
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const RestaurantDashboardScreen()),
          );
        }
      }
      // --- [ نهاية التعديل ] ---

    } else {
      // (إذا فشل تسجيل الدخول من الأساس)
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('فشل تسجيل الدخول. الرجاء التأكد من البيانات.')));
    }

    if(mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('دخول مدير المطعم')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.store_mall_directory, size: 80, color: Colors.teal),
              const SizedBox(height: 20),
              TextFormField( controller: _usernameController, decoration: const InputDecoration( labelText: 'اسم المستخدم أو البريد الإلكتروني'), validator: (v) => v!.isEmpty ? 'الحقل مطلوب' : null),
              const SizedBox(height: 20),
              TextFormField( controller: _passwordController, decoration: const InputDecoration(labelText: 'كلمة المرور'), obscureText: true, validator: (v) => v!.isEmpty ? 'الحقل مطلوب' : null),

              // -----------------------------------------
              // واجهة تحديد الموقع
              // -----------------------------------------
              const SizedBox(height: 40),
              Text('تحديد موقع المطعم الحالي (لنقاط الانطلاق في التوصيل)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
              const SizedBox(height: 10),

              OutlinedButton.icon(
                icon: const Icon(Icons.location_on),
                label: const Text('تحديد موقع المطعم الآن'),
                onPressed: _getCurrentLocation,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                ),
              ),
              const SizedBox(height: 10),

              // عرض حالة الموقع (تم تحديده أم لا)
              Text(
                _locationStatus,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _latController.text.isEmpty ? Colors.red : Colors.green,
                  fontWeight: FontWeight.w600,
                ),
              ),
              // -----------------------------------------

              const SizedBox(height: 40),
              _isLoading ? const CircularProgressIndicator() : ElevatedButton( onPressed: _login, style: ElevatedButton.styleFrom( minimumSize: const Size(double.infinity, 50), textStyle: const TextStyle(fontSize: 18)), child: const Text('تسجيل الدخول'))
            ]),
          ),
        ),
      ),
    );
  }
}




















class InAppMapScreen extends StatelessWidget {
  final double latitude;
  final double longitude;
  final String title;

  const InAppMapScreen({
    super.key,
    required this.latitude,
    required this.longitude,
    this.title = 'موقع على الخريطة'
  });

  @override
  Widget build(BuildContext context) {
    // تحويل الإحداثيات إلى النوع الذي يتطلبه flutter_map
    final LatLng point = LatLng(latitude, longitude);

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
      ),
      body: FlutterMap(
        options: MapOptions(
          initialCenter: point,
          initialZoom: 16.0,
          // إعدادات توفير الرصيد (هام جداً)
          maxZoom: 18.0,
          minZoom: 10.0,
          // لون الخلفية لتقليل الوميض الأبيض
          backgroundColor: const Color(0xFFE5E5E5),
        ),
        children: [
          // 1. طبقة خريطة Mapbox مع الكاش
          TileLayer(
            urlTemplate: 'https://api.mapbox.com/styles/v1/{id}/tiles/{z}/{x}/{y}?access_token={accessToken}',

            // 🔥 تفعيل الكاش (هام جداً لعدم إعادة تحميل الصور)

            additionalOptions: const {
              'accessToken': 'pk.eyJ1IjoicmUtYmV5dGVpMzIxIiwiYSI6ImNtaTljbzM4eDBheHAyeHM0Y2Z0NmhzMWMifQ.ugV8uRN8pe9MmqPDcD5XcQ',
              'id': 'mapbox/streets-v12',
            },
            userAgentPackageName: 'com.beytei.restaurantmodule',

            // إعدادات السلاسة
            panBuffer: 2,
            keepBuffer: 5,
          ),
          // 2. طبقة الماركر (كما هي)
          MarkerLayer(
            markers: [
              Marker(
                point: point,
                width: 80,
                height: 80,
                child: Icon(
                  Icons.location_pin,
                  color: Colors.red.shade700,
                  size: 50,
                ),
              ),
            ],
          ),
        ],
      ),    );
  }
}





// =======================================================================
// --- Restaurant Dashboard Screen (Complete) ---
// =======================================================================
class RestaurantDashboardScreen extends StatefulWidget {
  const RestaurantDashboardScreen({super.key});

  @override
  State<RestaurantDashboardScreen> createState() => _RestaurantDashboardScreenState();
}

class _RestaurantDashboardScreenState extends State<RestaurantDashboardScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    // 1. تهيئة التبويبات (5 تبويبات)
    _tabController = TabController(length: 5, vsync: this);

    // 2. المنطق التسلسلي (جلب الموقع + الأتمتة + الحيلة التسويقية)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final token = Provider.of<AuthProvider>(context, listen: false).token;

      if (token != null) {
        // أ) جلب إعدادات المطعم (الموقع) وتشغيل التحديث التلقائي
        Provider.of<RestaurantSettingsProvider>(context, listen: false)
            .fetchSettings(token)
            .then((_) {
          if (mounted) {
            Provider.of<DashboardProvider>(context, listen: false).startAutoRefresh(token);
          }
        });

        // 🔥 ب) الحيلة التسويقية: فحص الرصيد وعرض الإعلان (الترحيب)
        _checkWalletAndShowPromo(token);
      }
    });
  }

  // دالة الحيلة التسويقية (عند فتح التطبيق)
  Future<void> _checkWalletAndShowPromo(String token) async {
    try {
      final walletData = await _apiService.getWalletData(token);
      final dynamic rawBalance = walletData['wallet_balance'];
      double balance = 0.0;
      if (rawBalance is int) balance = rawBalance.toDouble();
      if (rawBalance is double) balance = rawBalance;
      if (rawBalance is String) balance = double.tryParse(rawBalance) ?? 0.0;

      // إذا كان الرصيد يسمح بإرسال إشعار
      if (balance >= 5000 && mounted) {
        // هنا يمكنك إظهار نافذة ترويجية إذا أردت، أو الاكتفاء بالزر العائم
      }
    } catch (e) {
      print("Promo check failed: $e");
    }
  }

  @override
  void dispose() {
    Provider.of<DashboardProvider>(context, listen: false).stopAutoRefresh();
    _tabController.dispose();
    super.dispose();
  }

  // =======================================================================
  // --- 1. نافذة إرسال عرض جديد (التصميم العصري + منطق الخصم) ---
  // =======================================================================
  void _showModernOfferDialog(BuildContext context) {
    final titleController = TextEditingController();
    final bodyController = TextEditingController();
    final imageController = TextEditingController(); // اختياري للصورة
    bool isSending = false;
    double currentBalance = 0.0;
    bool isLoadingBalance = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {

          // دالة داخلية لجلب الرصيد عند فتح النافذة
          if (isLoadingBalance) {
            final token = Provider.of<AuthProvider>(context, listen: false).token!;
            _apiService.getWalletData(token).then((data) {
              if (mounted) {
                setState(() {
                  currentBalance = double.tryParse(data['wallet_balance'].toString()) ?? 0.0;
                  isLoadingBalance = false;
                });
              }
            }).catchError((e) {
              if (mounted) setState(() => isLoadingBalance = false);
            });
            isLoadingBalance = false; // لمنع التكرار
          }

          return Container(
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            ),
            padding: EdgeInsets.only(
              left: 20, right: 20, top: 20,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- رأس النافذة ---
                  Center(child: Container(width: 50, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10)))),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: Colors.purple.shade50, shape: BoxShape.circle),
                        child: const Icon(Icons.campaign_rounded, color: Colors.purple, size: 30),
                      ),
                      const SizedBox(width: 15),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("إرسال إشعار ترويجي", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            Text("سيتم إنشاء طلب بالخدمة ليظهر لدى الإدارة", style: TextStyle(fontSize: 12, color: Colors.grey)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 30),

                  // --- عرض التكلفة والرصيد ---
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: currentBalance >= AD_COST ? Colors.green.shade50 : Colors.red.shade50,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: currentBalance >= AD_COST ? Colors.green.shade200 : Colors.red.shade200),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("تكلفة الخدمة", style: TextStyle(fontSize: 12)),
                            Text("${NumberFormat('#,###').format(AD_COST)} د.ع", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          ],
                        ),
                        Container(height: 30, width: 1, color: Colors.grey.shade300),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text("رصيدك الحالي", style: TextStyle(fontSize: 12)),
                            Text("${NumberFormat('#,###').format(currentBalance)} د.ع",
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: currentBalance >= AD_COST ? Colors.green : Colors.red)),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // رسالة تنبيه إذا الرصيد غير كافي
                  if (currentBalance < AD_COST)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.red, size: 16),
                          const SizedBox(width: 5),
                          const Text("رصيدك غير كافي. يرجى الشحن أولاً.", style: TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold)),
                          const Spacer(),
                          TextButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()));
                              },
                              child: const Text("شحن المحفظة")
                          )
                        ],
                      ),
                    ),

                  const SizedBox(height: 20),

                  // --- الحقول ---
                  const Text("عنوان العرض", style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: titleController,
                    decoration: InputDecoration(
                      hintText: "مثال: عرض الغداء المميز! 🔥",
                      filled: true, fillColor: Colors.grey[50],
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                    ),
                  ),

                  const SizedBox(height: 15),
                  const Text("تفاصيل العرض", style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: bodyController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: "اكتب تفاصيل الخصم أو الوجبة الجديدة...",
                      filled: true, fillColor: Colors.grey[50],
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                    ),
                  ),

                  const SizedBox(height: 30),

                  // --- زر الإرسال ---
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      onPressed: (isSending || currentBalance < AD_COST)
                          ? null
                          : () async {
                        if (titleController.text.isEmpty || bodyController.text.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("الرجاء إدخال العنوان والتفاصيل")));
                          return;
                        }

                        setState(() => isSending = true);
                        try {
                          final token = Provider.of<AuthProvider>(context, listen: false).token!;

                          // 🔥 استدعاء الدالة التي تنشئ الطلب في ووكومرس
                          await _apiService.createMarketingOrder(
                            token: token,
                            title: titleController.text,
                            body: bodyController.text,
                            imageUrl: imageController.text,
                          );

                          if (mounted) {
                            Navigator.pop(ctx);
                            showDialog(
                              context: context,
                              builder: (_) => AlertDialog(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                title: const Icon(Icons.check_circle_outline, color: Colors.green, size: 70),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text("تم الإرسال بنجاح!", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 10),
                                    Text("تم إنشاء طلب خدمة بقيمة ${NumberFormat('#,###').format(AD_COST)} د.ع\nسيظهر الطلب لدى الإدارة والتيم ليدر للموافقة والنشر.",
                                        textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
                                  ],
                                ),
                                actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text("حسناً"))],
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: ${e.toString().replaceAll('Exception:', '')}"), backgroundColor: Colors.red));
                            setState(() => isSending = false);
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purple.shade700,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      ),
                      child: isSending
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Text("دفع ${NumberFormat('#,###').format(AD_COST)} د.ع وإرسال", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // =======================================================================
  // --- 2. نافذة طلب التوصيل الخاص (كما هي) ---
  // =======================================================================
  void _showPrivateDeliveryRequestDialog(BuildContext context) {
    final _formKey = GlobalKey<FormState>();
    final _pickupNameController = TextEditingController();
    final _destAddressController = TextEditingController();
    final _feeController = TextEditingController();
    final _phoneController = TextEditingController();
    final _notesController = TextEditingController();
    final _destLatController = TextEditingController();
    final _destLngController = TextEditingController();
    bool isSubmitting = false;

    SharedPreferences.getInstance().then((prefs) {
      final savedName = prefs.getString('saved_restaurant_name') ?? '';
      _pickupNameController.text = savedName;
    });

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('إنشاء طلب توصيل خاص'),
              content: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("سيتم إرسال الطلب من موقع مطعمك المسجل.", style: Theme.of(context).textTheme.bodySmall),
                      const Divider(height: 20),
                      TextFormField(controller: _pickupNameController, decoration: const InputDecoration(labelText: 'اسم المطعم/المصدر (الاستلام)'), validator: (v) => v!.isEmpty ? 'الحقل مطلوب' : null),
                      const SizedBox(height: 12),
                      TextFormField(controller: _destAddressController, decoration: const InputDecoration(labelText: 'عنوان الزبون (الوجهة)'), validator: (v) => v!.isEmpty ? 'الحقل مطلوب' : null),
                      const SizedBox(height: 12),
                      TextFormField(controller: _phoneController, decoration: const InputDecoration(labelText: 'رقم هاتف الزبون'), keyboardType: TextInputType.phone, validator: (v) => v!.isEmpty ? 'الحقل مطلوب' : null),
                      const SizedBox(height: 12),
                      TextFormField(controller: _feeController, decoration: const InputDecoration(labelText: 'أجرة التوصيل', suffixText: 'د.ع'), keyboardType: TextInputType.number, validator: (v) => v!.isEmpty ? 'الحقل مطلوب' : null),
                      const SizedBox(height: 12),
                      TextFormField(controller: _notesController, decoration: const InputDecoration(labelText: 'ملاحظات (اسم الزبون، تفاصيل)'), maxLines: 2),
                      const SizedBox(height: 12),
                      Text("إحداثيات الوجهة (اختياري)", style: Theme.of(context).textTheme.bodySmall),
                      Row(
                        children: [
                          Expanded(child: TextFormField(controller: _destLatController, decoration: const InputDecoration(labelText: 'Lat'), keyboardType: TextInputType.number)),
                          const SizedBox(width: 8),
                          Expanded(child: TextFormField(controller: _destLngController, decoration: const InputDecoration(labelText: 'Lng'), keyboardType: TextInputType.number)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(onPressed: isSubmitting ? null : () => Navigator.of(dialogContext).pop(), child: const Text('إلغاء')),
                ElevatedButton(
                  onPressed: isSubmitting ? null : () async {
                    if (_formKey.currentState!.validate()) {
                      setDialogState(() => isSubmitting = true);
                      try {
                        final prefs = await SharedPreferences.getInstance();
                        final token = prefs.getString('jwt_token');
                        final pickupLat = prefs.getDouble('restaurant_lat');
                        final pickupLng = prefs.getDouble('restaurant_lng');

                        if (token == null || pickupLat == null || pickupLng == null) throw Exception("بيانات المطعم غير كاملة.");

                        final pickupName = _pickupNameController.text;
                        await prefs.setString('saved_restaurant_name', pickupName);

                        final double? destLat = double.tryParse(_destLatController.text);
                        final double? destLng = double.tryParse(_destLngController.text);

                        final result = await _apiService.createUnifiedDeliveryRequest(
                          token: token, sourceType: 'restaurant', pickupName: pickupName,
                          pickupLat: pickupLat, pickupLng: pickupLng,
                          destinationAddress: _destAddressController.text, destinationLat: destLat, destinationLng: destLng,
                          deliveryFee: _feeController.text, orderDescription: _notesController.text, endCustomerPhone: _phoneController.text,
                          sourceOrderId: 'private_${DateTime.now().millisecondsSinceEpoch}',
                        );

                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop();
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result['message'] ?? 'تم إرسال الطلب بنجاح!'), backgroundColor: Colors.green));
                        }
                      } catch (e) {
                        if (dialogContext.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: ${e.toString()}'), backgroundColor: Colors.red));
                      } finally {
                        if (dialogContext.mounted) setDialogState(() => isSubmitting = false);
                      }
                    }
                  },
                  child: isSubmitting ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('إرسال الطلب'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة تحكم المطعم'),
        actions: [
          IconButton(
            icon: const Icon(Icons.account_balance_wallet, color: Colors.green),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen())),
            tooltip: 'المحفظة والأرباح',
          ),
          IconButton(icon: const Icon(Icons.notifications_active_outlined), onPressed: () async {
            final scaffoldMessenger = ScaffoldMessenger.of(context);
            try {
              final success = await _apiService.testNotification();
              if (success) scaffoldMessenger.showSnackBar(const SnackBar(content: Text("تم إرسال إشعار تجريبي بنجاح."), backgroundColor: Colors.green));
            } catch (e) {
              scaffoldMessenger.showSnackBar(SnackBar(content: Text("فشل إرسال الإشعار: ${e.toString()}"), backgroundColor: Colors.red));
            }
          }, tooltip: 'اختبار الإشعارات'),
          IconButton(icon: const Icon(Icons.logout), onPressed: () => auth.logout(context), tooltip: 'تسجيل الخروج')
        ],
        bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabs: const [
              Tab(icon: Icon(Icons.list_alt), text: 'الطلبات'),
              Tab(icon: Icon(Icons.history), text: 'المكتملة'),
              Tab(icon: Icon(Icons.fastfood_outlined), text: 'المنتجات'),
              Tab(icon: Icon(Icons.star_rate), text: 'التقييمات'),
              Tab(icon: Icon(Icons.settings), text: 'الإعدادات'),
            ]
        ),
      ),

      body: TabBarView(
        controller: _tabController,
        children: [
          OrdersListScreen(status: 'active'),
          OrdersListScreen(status: 'completed'),
          const ProductManagementTab(),
          const RatingsDashboardScreen(),
          const RestaurantSettingsScreen(),
        ],
      ),

      // =========================================================
      // 🔥🔥🔥 الزر العائم المزدوج (عروض + توصيل خاص) 🔥🔥🔥
      // =========================================================
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // 1. زر إرسال العروض (الجديد - البنفسجي)
          FloatingActionButton.extended(
            heroTag: "btn_offer",
            onPressed: () => _showModernOfferDialog(context),
            icon: const Icon(Icons.campaign_rounded),
            label: const Text('إرسال عرض'),
            backgroundColor: Colors.purple.shade700,
            foregroundColor: Colors.white,
          ),

          const SizedBox(height: 12),

          // 2. زر طلب التوصيل الخاص (القديم - البرتقالي)
          FloatingActionButton.extended(
            heroTag: "btn_delivery",
            onPressed: () => _showPrivateDeliveryRequestDialog(context),
            icon: const Icon(Icons.two_wheeler_outlined),
            label: const Text('طلب توصيل خاص'),
            backgroundColor: Colors.orange.shade700,
            foregroundColor: Colors.white,
          ),
        ],
      ),
    );
  }
}

// --- ✨ شاشة جديدة: تبويب إدارة المنتجات ---
// =======================================================================
// استبدل كلاس ProductManagementTab بهذا الكود
class ProductManagementTab extends StatefulWidget {
  const ProductManagementTab({super.key});

  @override
  State<ProductManagementTab> createState() => _ProductManagementTabState();
}

class _ProductManagementTabState extends State<ProductManagementTab> {
  final TextEditingController _searchController = TextEditingController();
  bool _showOffersOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _navigateToEditScreen(FoodItem product) async {
    final productProvider = Provider.of<RestaurantProductsProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    final bool? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditProductScreen(
          product: product,
          productProvider: productProvider,
          authProvider: authProvider,
        ),
      ),
    );

    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("تم تحديث المنتج بنجاح"), backgroundColor: Colors.green),
      );
    }
  }

  void _navigateToAddScreen() async {
    final productProvider = Provider.of<RestaurantProductsProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    final bool? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddProductScreen(
          productProvider: productProvider,
          authProvider: authProvider,
        ),
      ),
    );

    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("تم إضافة المنتج بنجاح"), backgroundColor: Colors.green),
      );
    }
  }

  // 🔥 نافذة إضافة قسم جديد
  void _showAddCategoryDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final iconCtrl = TextEditingController();
    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              title: const Row(
                children: [
                  Icon(Icons.create_new_folder, color: Colors.orange),
                  SizedBox(width: 8),
                  Text("إضافة قسم جديد"),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: "اسم القسم (مثال: بركر)", border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 15),
                  TextField(
                    controller: iconCtrl,
                    decoration: const InputDecoration(labelText: "أيقونة القسم (مثال: 🍔)", border: OutlineInputBorder()),
                  ),
                ],
              ),
              actions: [
                TextButton(onPressed: isSubmitting ? null : () => Navigator.pop(ctx), child: const Text("إلغاء")),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.orange.shade700, foregroundColor: Colors.white),
                  onPressed: isSubmitting ? null : () async {
                    if (nameCtrl.text.isEmpty) return;
                    setState(() => isSubmitting = true);
                    final token = Provider.of<AuthProvider>(context, listen: false).token!;

                    final success = await ApiService().createSubcategory(token, nameCtrl.text, iconCtrl.text);

                    if (mounted) {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text(success ? "تم إضافة القسم '${nameCtrl.text}' بنجاح" : "فشل إضافة القسم"),
                              backgroundColor: success ? Colors.green : Colors.red
                          )
                      );
                    }
                  },
                  child: isSubmitting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text("حفظ القسم"),
                )
              ],
            );
          }
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context, listen: false);

    return Consumer<RestaurantProductsProvider>(
      builder: (context, provider, child) {
        List<FoodItem> displayedProducts = provider.products;
        if (_showOffersOnly) {
          displayedProducts = provider.products.where((p) => p.salePrice != null && p.salePrice! > 0).toList();
        }

        return Scaffold(
          floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _navigateToAddScreen,
            label: const Text("إضافة وجبة"),
            icon: const Icon(Icons.fastfood),
            backgroundColor: Theme.of(context).primaryColor,
            foregroundColor: Colors.white,
          ),
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'ابحث عن منتج...',
                prefixIcon: Icon(Icons.search),
                border: InputBorder.none,
              ),
              onChanged: (query) => provider.search(query),
            ),
            actions: [
              IconButton(
                tooltip: 'إدارة أقسام الماركت والبنرات',
                icon: const Icon(Icons.dashboard_customize_outlined),
                onPressed: auth.token == null ? null : () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => BeyteiMarketManagerScreen(token: auth.token!))),
              ),
              // 🔥 أيقونة إضافة القسم في الأعلى
              Padding(
                padding: const EdgeInsets.only(left: 8.0),
                child: IconButton(
                  icon: const Icon(Icons.create_new_folder, color: Colors.orange, size: 28),
                  tooltip: "إضافة قسم جديد",
                  onPressed: () => _showAddCategoryDialog(context),
                ),
              )
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(60.0),
              child: Column(
                children: [
                  if (provider.isLoading) const LinearProgressIndicator(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                    child: Row(
                      children: [
                        _buildFilterChip("الكل", !_showOffersOnly, () => setState(() => _showOffersOnly = false)),
                        const SizedBox(width: 10),
                        _buildFilterChip("العروض النشطة 🔥", _showOffersOnly, () => setState(() => _showOffersOnly = true)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          body: RefreshIndicator(
            onRefresh: () => provider.fetchProducts(auth.token),
            child: () {
              if (provider.isLoading && provider.products.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              if (provider.errorMessage != null && provider.products.isEmpty) {
                return NetworkErrorWidget(message: provider.errorMessage!, onRetry: () => provider.fetchProducts(auth.token));
              }
              if (displayedProducts.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(_showOffersOnly ? Icons.local_fire_department_outlined : Icons.fastfood_outlined, size: 60, color: Colors.grey),
                      const SizedBox(height: 10),
                      Text(
                        _showOffersOnly ? "لا توجد عروض نشطة حالياً." : "لم يتم العثور على منتجات. أضف منتجك الأول!",
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.grey, fontSize: 16),
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.only(bottom: 80, top: 10),
                itemCount: displayedProducts.length,
                itemBuilder: (context, index) {
                  final product = displayedProducts[index];
                  final bool isOffer = product.salePrice != null && product.salePrice! > 0;

                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    elevation: isOffer ? 3 : 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: isOffer ? const BorderSide(color: Colors.amber, width: 1) : BorderSide.none,
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: CachedNetworkImage(
                          imageUrl: product.imageUrl,
                          width: 60, height: 60, fit: BoxFit.cover,
                          errorWidget: (c, u, e) => Container(color: Colors.grey[200], child: const Icon(Icons.fastfood, color: Colors.grey)),
                        ),
                      ),
                      title: Row(
                        children: [
                          Expanded(child: Text(product.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                          if (isOffer)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(4)),
                              child: const Text("عرض", style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                            )
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          isOffer
                              ? Row(
                            children: [
                              Text("${NumberFormat('#,###').format(product.price)} د.ع", style: const TextStyle(decoration: TextDecoration.lineThrough, color: Colors.grey, fontSize: 12)),
                              const SizedBox(width: 8),
                              Text("${NumberFormat('#,###').format(product.salePrice)} د.ع", style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 14)),
                            ],
                          )
                              : Text("السعر: ${NumberFormat('#,###').format(product.price)} د.ع", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        ],
                      ),
                      trailing: IconButton(icon: const Icon(Icons.edit_outlined, color: Colors.blue), onPressed: () => _navigateToEditScreen(product)),
                      onTap: () => _navigateToEditScreen(product),
                    ),
                  );
                },
              );
            }(),
          ),
        );
      },
    );
  }

  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.amber : Colors.grey[200],
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? Colors.amber.shade700 : Colors.transparent),
        ),
        child: Text(label, style: TextStyle(color: isSelected ? Colors.black : Colors.grey[700], fontWeight: FontWeight.bold)),
      ),
    );
  }
}
// =======================================================================
// --- ✨ شاشة جديدة: تعديل المنتج ---
// =======================================================================
// استبدل كلاس EditProductScreen بهذا الكود

class EditProductScreen extends StatefulWidget {
  final FoodItem product;
  final RestaurantProductsProvider productProvider;
  final AuthProvider authProvider;

  const EditProductScreen({
    super.key,
    required this.product,
    required this.productProvider,
    required this.authProvider,
  });

  @override
  State<EditProductScreen> createState() => _EditProductScreenState();
}

class _EditProductScreenState extends State<EditProductScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _priceController;
  late TextEditingController _salePriceController;
  File? _selectedImage; // لتخزين الصورة الجديدة
  bool _isLoading = false;
  late bool _sellByKg;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _sellByKg = widget.product.isSoldByWeight;
    _nameController = TextEditingController(text: widget.product.name);
    _priceController = TextEditingController(text: widget.product.price.toStringAsFixed(0));
    _salePriceController = TextEditingController(text: widget.product.salePrice?.toStringAsFixed(0) ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _salePriceController.dispose();
    super.dispose();
  }

  // دالة اختيار الصورة
  Future<void> _pickImage() async {
    // قمنا بإضافة maxWidth و maxHeight لتقليل حجم الصورة بشكل كبير
    final XFile? pickedFile = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 60, // تقليل الجودة قليلاً
      maxWidth: 800,    // تحديد أقصى عرض
      maxHeight: 800,   // تحديد أقصى ارتفاع
    );

    if (pickedFile != null) {
      setState(() {
        _selectedImage = File(pickedFile.path);
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    // نمرر الصورة الجديدة (_selectedImage) للدالة
    final success = await widget.productProvider.updateProduct(
      widget.authProvider.token!,
      widget.product.id,
      _nameController.text,
      _priceController.text,
      _salePriceController.text,
      _selectedImage,
      unitType: _sellByKg ? 'kg' : 'piece',
    );

    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.productProvider.errorMessage ?? "فشل التحديث"), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("تعديل: ${widget.product.name}")),
      body: Stack(
        children: [
          Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16.0),
              children: [
                // منطقة الصورة
                GestureDetector(
                  onTap: _pickImage,
                  child: Center(
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: _selectedImage != null
                              ? Image.file(_selectedImage!, height: 200, width: double.infinity, fit: BoxFit.cover)
                              : CachedNetworkImage(
                            imageUrl: widget.product.imageUrl,
                            height: 200,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorWidget: (c, u, e) => Container(color: Colors.grey[300], child: const Icon(Icons.fastfood, size: 80)),
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.all(10),
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: const Icon(Icons.camera_alt, color: Colors.blue),
                        )
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text("اضغط على الصورة لتغييرها", textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 20),

                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'اسم المنتج', border: OutlineInputBorder()),
                  validator: (v) => v!.isEmpty ? 'الحقل مطلوب' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _priceController,
                  decoration: const InputDecoration(labelText: 'السعر العادي (د.ع)', border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                  validator: (v) => v!.isEmpty ? 'الحقل مطلوب' : null,
                ),
                const SizedBox(height: 16),
                SwitchListTile.adaptive(
                  title: const Text('يُباع حسب الوزن (بالكيلو)'),
                  subtitle: const Text('لا تفعّلها للبسكويت أو المشروبات أو المنتجات المعبأة'),
                  value: _sellByKg,
                  onChanged: _isLoading ? null : (v) => setState(() => _sellByKg = v),
                ),
                TextFormField(
                  controller: _salePriceController,
                  decoration: const InputDecoration(labelText: 'سعر الخصم (اختياري)', border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 30),
                ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Theme.of(context).primaryColor,
                      foregroundColor: Colors.white,
                      textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)
                  ),
                  child: const Text('حفظ التعديلات'),
                ),
              ],
            ),
          ),
          if (_isLoading)
            Container(color: Colors.black.withOpacity(0.3), child: const Center(child: CircularProgressIndicator())),
        ],
      ),
    );
  }
}




















bool _beyteiIsEmptyBoxPrize(Map<String, dynamic> prize) {
  final type = (prize['type'] ?? prize['prize_type'] ?? '').toString().toLowerCase();
  if (const {'none', 'no_prize', 'better_luck', 'lose', 'loss', 'empty', 'no_win', 'try_again'}.contains(type)) return true;
  const discountTypes = {'coupon_fixed', 'coupon_percent', 'discount', 'fixed', 'percent', 'coupon'};
  final value = double.tryParse('${prize['value'] ?? prize['prize_value'] ?? ''}');
  final percent = double.tryParse('${prize['discount_percentage'] ?? ''}') ?? 0;
  final hasCode = (prize['coupon_code'] ?? '').toString().isNotEmpty;
  if (type == 'free_item') return false;
  return (discountTypes.contains(type) || hasCode) && value != null && value <= 0 && percent <= 0;
}

class SmartWalletProvider with ChangeNotifier {
  // ========== بيانات منطقة الكوت (84) - الكاش باك ==========
  int _currentOrders = 0;
  double _accumulatedDiscount = 0.0;
  String? _lastCouponCode;

  // ========== بيانات المناطق الأخرى - نظام الصناديق ==========
  int _silverBoxes = 0;
  int _goldBoxes = 0;
  int _diamondBoxes = 0;
  int _ordersProgressForGold = 0;
  bool _isStreakActive = false;
  int _streakDaysLeft = 0;

  // ========== حالة الفتح والإشعارات ==========
  bool _isOpening = false;
  bool _pendingSilverReward = false;
  Map<String, dynamic>? _currentPrize;
  String? _lastWonPrizeName;

  // ========== 🔥 الجديد: بيانات جائزة الصندوق الحالية ==========
  Map<String, dynamic>? _activeBoxReward;
  bool _hasUnclaimedBoxReward = false;

  // ========== 🔥 🔥 🔥 الجديد: حفظ الكود بشكل دائم ==========
  String? _savedCouponCode; // الكود المحفوظ
  String? _savedCouponTitle; // عنوان الجائزة
  String? _savedCouponType; // نوع الخصم
  double _savedCouponValue = 0.0; // قيمة الخصم
  String? _savedCouponRestaurant; // المطعم المحدد
  DateTime? _savedCouponExpiry; // تاريخ الانتهاء
  int? _savedRewardId; // معرف الجائزة النشطة

  // ========== Getters ==========
  int get currentOrders => _currentOrders;
  double get accumulatedDiscount => _accumulatedDiscount;
  String? get lastCouponCode => _lastCouponCode;
  int get silverBoxes => _silverBoxes;
  int get goldBoxes => _goldBoxes;
  int get diamondBoxes => _diamondBoxes;
  int get ordersProgressForGold => _ordersProgressForGold;
  bool get isStreakActive => _isStreakActive;
  int get streakDaysLeft => _streakDaysLeft;
  bool get isPendingSilverReward => _pendingSilverReward;
  Map<String, dynamic>? get currentPrize => _currentPrize;
  String? get lastWonPrizeName => _lastWonPrizeName;
  bool get isLoading => _isLoading;
  bool get isClaiming => _isClaiming;

  // 🔥 Getters الجديدة للكود المحفوظ
  String? get savedCouponCode => _savedCouponCode;
  String? get savedCouponTitle => _savedCouponTitle;
  String? get savedCouponType => _savedCouponType;
  double get savedCouponValue => _savedCouponValue;
  String? get savedCouponRestaurant => _savedCouponRestaurant;
  DateTime? get savedCouponExpiry => _savedCouponExpiry;
  int? get savedRewardId => _savedRewardId;
  bool get hasSavedCoupon => _savedCouponCode != null && _savedCouponCode!.isNotEmpty;

  // 🔥 Getters للجائزة النشطة
  Map<String, dynamic>? get activeBoxReward => _activeBoxReward;
  bool get hasUnclaimedBoxReward => _hasUnclaimedBoxReward;

  bool _isLoading = false;
  bool _isClaiming = false;
  final String baseUrl = 'https://re.beytei.com/wp-json/restaurant-app/v1';

  // ========== 🔥 الجديد: التحقق من صلاحية الجائزة لمطعم معين ==========
  Map<String, dynamic> validateBoxRewardForRestaurant(int restaurantId) {
    if (_activeBoxReward == null) {
      return {'can_use': false, 'reason': 'لا توجد جائزة نشطة'};
    }
    final allowedRestaurantId = _activeBoxReward!['restaurant_id'];
    final allowedRestaurantName = _activeBoxReward!['restaurant_name'];

    if (allowedRestaurantId == null || allowedRestaurantId == 0) {
      return {'can_use': true, 'reason': ''};
    }

    if (allowedRestaurantId == restaurantId) {
      return {'can_use': true, 'reason': ''};
    }

    return {
      'can_use': false,
      'reason': 'هذه الجائزة مخصصة لـ "$allowedRestaurantName" فقط',
      'allowed_restaurant_name': allowedRestaurantName,
      'allowed_restaurant_id': allowedRestaurantId,
    };
  }

  // ========== 🔥 الجديد: تطبيق الجائزة على السلة ==========
  bool applyBoxRewardToCart(double cartTotal, int restaurantId) {
    if (_activeBoxReward == null) return false;

    final validation = validateBoxRewardForRestaurant(restaurantId);
    if (!validation['can_use']) {
      print("⚠️ [BoxReward] الجائزة غير صالحة لهذا المطعم: ${validation['reason']}");
      return false;
    }

    final minOrder = double.tryParse(_activeBoxReward!['min_order']?.toString() ?? '0') ?? 0.0;
    if (cartTotal < minOrder) {
      print("⚠️ [BoxReward] السلة أقل من الحد الأدنى: $minOrder");
      return false;
    }

    _hasUnclaimedBoxReward = true;
    notifyListeners();
    return true;
  }

  // ========== 🔥 الجديد: حساب قيمة الخصم ==========
  double getBoxRewardDiscountAmount(double cartTotal) {
    if (_activeBoxReward == null || !_hasUnclaimedBoxReward) return 0.0;

    final type = _activeBoxReward!['type'];
    final value = double.tryParse(_activeBoxReward!['value']?.toString() ?? '0') ?? 0.0;

    double discount = 0.0;
    if (type == 'coupon_fixed' || type == 'discount') {
      discount = value;
    } else if (type == 'coupon_percent') {
      discount = cartTotal * (value / 100);
    } else if (type == 'free_item') {
      discount = 0;
    }

    if (discount > cartTotal) discount = cartTotal;
    return discount;
  }

  // ========== 🔥 الجديد: الحصول على اسم الجائزة للعرض ==========
  String get boxRewardDisplayName {
    if (_activeBoxReward == null) return '';
    return _activeBoxReward!['title'] ?? 'جائزة الصندوق';
  }

  // ========== 🔥 الجديد: مسح الجائزة ==========
  void clearBoxReward() {
    _activeBoxReward = null;
    _hasUnclaimedBoxReward = false;
    notifyListeners();
  }

  // ========== 🔥 🔥 🔥 الجديد: حفظ الكود محلياً ==========
  Future<void> saveCouponLocally({
    required String code,
    required String title,
    required String type,
    required double value,
    String? restaurant,
    DateTime? expiry,
    int? rewardId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('saved_coupon_code', code);
      await prefs.setString('saved_coupon_title', title);
      await prefs.setString('saved_coupon_type', type);
      await prefs.setDouble('saved_coupon_value', value);
      if (restaurant != null) await prefs.setString('saved_coupon_restaurant', restaurant);
      if (expiry != null) await prefs.setInt('saved_coupon_expiry', expiry.millisecondsSinceEpoch);
      if (rewardId != null) await prefs.setInt('saved_reward_id', rewardId);

      // تحديث المتغيرات
      _savedCouponCode = code;
      _savedCouponTitle = title;
      _savedCouponType = type;
      _savedCouponValue = value;
      _savedCouponRestaurant = restaurant;
      _savedCouponExpiry = expiry;
      _savedRewardId = rewardId;

      print("💾 [SmartWallet] تم حفظ الكود محلياً: $code");
      notifyListeners();
    } catch (e) {
      print("⚠️ [SmartWallet] خطأ في حفظ الكود: $e");
    }
  }

  // ========== 🔥 🔥 🔥 الجديد: تحميل الكود المحفوظ ==========
  Future<void> loadSavedCoupon() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _savedCouponCode = prefs.getString('saved_coupon_code');
      _savedCouponTitle = prefs.getString('saved_coupon_title');
      _savedCouponType = prefs.getString('saved_coupon_type');
      _savedCouponValue = prefs.getDouble('saved_coupon_value') ?? 0.0;
      _savedCouponRestaurant = prefs.getString('saved_coupon_restaurant');

      final expiryTimestamp = prefs.getInt('saved_coupon_expiry');
      if (expiryTimestamp != null) {
        _savedCouponExpiry = DateTime.fromMillisecondsSinceEpoch(expiryTimestamp);
      }

      _savedRewardId = prefs.getInt('saved_reward_id');

      if (_savedCouponCode != null && _beyteiIsEmptyBoxPrize({
        'type': _savedCouponType, 'value': _savedCouponValue, 'coupon_code': _savedCouponCode,
      })) {
        await clearSavedCoupon();
        return;
      }
      // التحقق من انتهاء الصلاحية
      if (_savedCouponExpiry != null && _savedCouponExpiry!.isBefore(DateTime.now())) {
        print("⏰ [SmartWallet] الكود منتهي الصلاحية، سيتم حذفه");
        await clearSavedCoupon();
      } else if (_savedCouponCode != null) {
        print("✅ [SmartWallet] تم تحميل الكود المحفوظ: $_savedCouponCode");
      }

      notifyListeners();
    } catch (e) {
      print("⚠️ [SmartWallet] خطأ في تحميل الكود: $e");
    }
  }

  // ========== 🔥 🔥 🔥 الجديد: حذف الكود المحفوظ ==========
  Future<void> clearSavedCoupon() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('saved_coupon_code');
      await prefs.remove('saved_coupon_title');
      await prefs.remove('saved_coupon_type');
      await prefs.remove('saved_coupon_value');
      await prefs.remove('saved_coupon_restaurant');
      await prefs.remove('saved_coupon_expiry');
      await prefs.remove('saved_reward_id');

      _savedCouponCode = null;
      _savedCouponTitle = null;
      _savedCouponType = null;
      _savedCouponValue = 0.0;
      _savedCouponRestaurant = null;
      _savedCouponExpiry = null;
      _savedRewardId = null;

      print("🗑️ [SmartWallet] تم حذف الكود المحفوظ");
      notifyListeners();
    } catch (e) {
      print("⚠️ [SmartWallet] خطأ في حذف الكود: $e");
    }
  }

  // ========== جلب حالة المحفظة ==========
  Future<void> fetchWalletStatus(int areaId) async {
    if (_isLoading) {
      print("⏳ [SmartWallet] جاري التحميل بالفعل، تجاهل الطلب الجديد");
      return;
    }
    _isLoading = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      String? deviceId = prefs.getString('unique_device_id');

      if (deviceId == null || deviceId.isEmpty) {
        deviceId = const Uuid().v4();
        await prefs.setString('unique_device_id', deviceId);
        print("🆕 [SmartWallet] تم إنشاء Device ID جديد: $deviceId");
      }

      print("📱 [SmartWallet] جلب البيانات - Device: $deviceId, Area: $areaId");

      final response = await http.get(
        Uri.parse('$baseUrl/smart-wallet-guest?device_id=$deviceId&area_id=$areaId&_nocache=${DateTime.now().millisecondsSinceEpoch}'),
        headers: {
          'Cache-Control': 'no-cache, no-store, must-revalidate',
          'Pragma': 'no-cache',
          'Expires': '0',
        },
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print("✅ [SmartWallet] البيانات المستلمة: $data");

        _currentOrders = data['current_orders'] ?? 0;
        _accumulatedDiscount = double.tryParse(data['accumulated_discount']?.toString() ?? '0') ?? 0.0;
        _lastCouponCode = data['active_coupon']?.toString();
        _silverBoxes = data['silver_boxes'] ?? 0;
        _goldBoxes = data['gold_boxes'] ?? 0;
        _diamondBoxes = data['diamond_boxes'] ?? 0;
        _ordersProgressForGold = data['orders_progress'] ?? 0;
        _isStreakActive = data['is_streak_active'] ?? false;
        _streakDaysLeft = data['streak_days_left'] ?? 0;
        _lastWonPrizeName = data['last_won_prize']?.toString();

        final activeReward = data['active_box_reward'];
        if (activeReward is Map && !_beyteiIsEmptyBoxPrize(Map<String, dynamic>.from(activeReward))) {
          _activeBoxReward = Map<String, dynamic>.from(activeReward);
          _hasUnclaimedBoxReward = true;
          print("🎁 [SmartWallet] تم استرجاع جائزة نشطة: ${_activeBoxReward!['title']}");

          // 🔥 حفظ الكود محلياً إذا كان موجوداً
          if (_activeBoxReward!['coupon_code'] != null && _activeBoxReward!['coupon_code'].toString().isNotEmpty) {
            final expiryStr = _activeBoxReward!['expires_at'];
            DateTime? expiry;
            if (expiryStr != null) {
              try {
                expiry = DateTime.parse(expiryStr);
              } catch (e) {
                print("⚠️ [SmartWallet] خطأ في تحليل تاريخ الانتهاء: $e");
              }
            }

            await saveCouponLocally(
              code: _activeBoxReward!['coupon_code'].toString(),
              title: _activeBoxReward!['title']?.toString() ?? 'جائزة الصندوق',
              type: _activeBoxReward!['type']?.toString() ?? 'discount',
              value: (double.tryParse('${_activeBoxReward!['value'] ?? ''}') ?? 0) > 0
                  ? double.parse('${_activeBoxReward!['value']}')
                  : (double.tryParse('${_activeBoxReward!['discount_percentage'] ?? ''}') ?? 0.0),
              restaurant: _activeBoxReward!['restaurant_name']?.toString(),
              expiry: expiry,
              rewardId: _activeBoxReward!['id'] is int ? _activeBoxReward!['id'] : int.tryParse(_activeBoxReward!['id']?.toString() ?? '0'),
            );
          }
        } else {
          if (activeReward is Map && _beyteiIsEmptyBoxPrize(Map<String, dynamic>.from(activeReward))) {
            final losingCode = (activeReward['coupon_code'] ?? '').toString();
            if (losingCode.isNotEmpty && losingCode == _savedCouponCode) await clearSavedCoupon();
            if (losingCode.isNotEmpty && losingCode == _lastCouponCode) _lastCouponCode = null;
            _lastWonPrizeName = 'حظ أوفر';
          }
          _activeBoxReward = null;
          _hasUnclaimedBoxReward = false;
        }

        await _saveToLocalStorage();
        print("💰 [SmartWallet] الصناديق: فضي=$_silverBoxes, ذهبي=$_goldBoxes, ألماسي=$_diamondBoxes");
      } else {
        print("❌ [SmartWallet] فشل جلب البيانات: HTTP ${response.statusCode}");
        await _loadFromLocalStorage();
      }
    } catch (e) {
      print("⚠️ [SmartWallet] خطأ في جلب البيانات: $e");
      await _loadFromLocalStorage();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ========== حفظ البيانات محلياً ==========
  Future<void> _saveToLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('silver_boxes', _silverBoxes);
      await prefs.setInt('gold_boxes', _goldBoxes);
      await prefs.setInt('diamond_boxes', _diamondBoxes);
      await prefs.setInt('orders_progress', _ordersProgressForGold);
      await prefs.setDouble('accumulated_discount', _accumulatedDiscount);
      await prefs.setInt('current_orders', _currentOrders);
      if (_lastCouponCode != null) {
        await prefs.setString('last_coupon_code', _lastCouponCode!);
      }
      if (_lastWonPrizeName != null) {
        await prefs.setString('last_won_prize', _lastWonPrizeName!);
      }
      print("💾 [SmartWallet] تم حفظ البيانات محلياً");
    } catch (e) {
      print("⚠️ [SmartWallet] خطأ في حفظ البيانات محلياً: $e");
    }
  }

  // ========== تحميل البيانات من التخزين المحلي ==========
  Future<void> _loadFromLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _silverBoxes = prefs.getInt('silver_boxes') ?? 0;
      _goldBoxes = prefs.getInt('gold_boxes') ?? 0;
      _diamondBoxes = prefs.getInt('diamond_boxes') ?? 0;
      _ordersProgressForGold = prefs.getInt('orders_progress') ?? 0;
      _accumulatedDiscount = prefs.getDouble('accumulated_discount') ?? 0.0;
      _currentOrders = prefs.getInt('current_orders') ?? 0;
      _lastCouponCode = prefs.getString('last_coupon_code');
      _lastWonPrizeName = prefs.getString('last_won_prize');

      // 🔥 تحميل الكود المحفوظ
      await loadSavedCoupon();

      print("📂 [SmartWallet] تم تحميل البيانات من التخزين المحلي");
    } catch (e) {
      print("⚠️ [SmartWallet] خطأ في تحميل البيانات محلياً: $e");
    }
  }

  // ========== استلام صندوق فضي ==========
  Future<void> claimBoxOnDelivery(int areaId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final deviceId = prefs.getString('unique_device_id') ?? '';
      final response = await http.post(
        Uri.parse('$baseUrl/box-system/claim-on-delivery'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'device_id': deviceId, 'area_id': areaId}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          _silverBoxes = data['new_silver_count'] ?? _silverBoxes;
          _ordersProgressForGold = data['orders_progress'] ?? _ordersProgressForGold;
          _pendingSilverReward = true;
          notifyListeners();
          Future.delayed(const Duration(minutes: 2), () {
            _pendingSilverReward = false;
            notifyListeners();
          });
        }
      }
    } catch (e) {
      print('❌ خطأ في استلام الصندوق: $e');
    }
  }

  // ========== فتح صندوق ==========
  Future<Map<String, dynamic>?> openBox(String boxType, int areaId) async {
    if (_isOpening) return null;
    if (boxType == 'silver' && _silverBoxes <= 0) return null;
    if (boxType == 'gold' && _goldBoxes <= 0) return null;
    if (boxType == 'diamond' && _diamondBoxes <= 0) return null;

    _isOpening = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final deviceId = prefs.getString('unique_device_id') ?? '';
      final response = await http.post(
        Uri.parse('$baseUrl/box-system/open'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'device_id': deviceId,
          'box_type': boxType,
          'area_id': areaId,
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          _silverBoxes = data['remaining_silver'] ?? _silverBoxes;
          _goldBoxes = data['remaining_gold'] ?? _goldBoxes;
          _diamondBoxes = data['remaining_diamond'] ?? _diamondBoxes;
          final rawPrize = data['prize'];
          _currentPrize = rawPrize is Map ? Map<String, dynamic>.from(rawPrize) : null;
          if (_currentPrize != null && _beyteiIsEmptyBoxPrize(_currentPrize!)) {
            // Keep any unrelated valid reward; do not store or display a zero coupon.
            final losingCode = (_currentPrize!['coupon_code'] ?? '').toString();
            if (losingCode.isNotEmpty && losingCode == _savedCouponCode) await clearSavedCoupon();
            if (losingCode.isNotEmpty && losingCode == _lastCouponCode) _lastCouponCode = null;
            _currentPrize = <String, dynamic>{'type':'no_prize','title':'حظ أوفر','value':0};
          } else if (_currentPrize == null &&
              (data['won'] == false || data['has_prize'] == false)) {
            _currentPrize = <String, dynamic>{'type':'no_prize','title':'حظ أوفر','value':0};
          }
          _lastWonPrizeName = _currentPrize?['title'];

          if (_currentPrize != null && !_beyteiIsEmptyBoxPrize(_currentPrize!)) {
            final prizeType = _currentPrize!['type'] ?? '';
            if (prizeType == 'coupon_fixed' ||
                prizeType == 'coupon_percent' ||
                prizeType == 'discount' ||
                prizeType == 'free_item') {
              _activeBoxReward = _currentPrize;
              _hasUnclaimedBoxReward = true;
              print("🎁 تم حفظ جائزة الصندوق: ${_currentPrize!['title']}");
              print("🏪 المطعم المحدد: ${_currentPrize!['restaurant_name'] ?? 'جميع المطاعم'}");

              // 🔥 حفظ الكود محلياً فوراً
              if (_currentPrize!['coupon_code'] != null && _currentPrize!['coupon_code'].toString().isNotEmpty) {
                final expiryStr = _currentPrize!['expires_at'];
                DateTime? expiry;
                if (expiryStr != null) {
                  try {
                    expiry = DateTime.parse(expiryStr);
                  } catch (e) {
                    print("⚠️ خطأ في تحليل تاريخ الانتهاء: $e");
                  }
                }

                await saveCouponLocally(
                  code: _currentPrize!['coupon_code'].toString(),
                  title: _currentPrize!['title']?.toString() ?? 'جائزة الصندوق',
                  type: prizeType,
                  value: (double.tryParse('${_currentPrize!['value'] ?? ''}') ?? 0) > 0
                      ? double.parse('${_currentPrize!['value']}')
                      : (double.tryParse('${_currentPrize!['discount_percentage'] ?? ''}') ?? 0.0),
                  restaurant: _currentPrize!['restaurant_name']?.toString(),
                  expiry: expiry,
                  rewardId: _currentPrize!['id'] is int ? _currentPrize!['id'] : int.tryParse(_currentPrize!['id']?.toString() ?? '0'),
                );
              }
            }
          }

          _isOpening = false;
          notifyListeners();
          return _currentPrize;
        }
      }
    } catch (e) {
      print('❌ خطأ في فتح الصندوق: $e');
    }
    _isOpening = false;
    notifyListeners();
    return null;
  }

  // ========== المطالبة بالكاش باك ==========
  Future<bool> claimCashback() async {
    _isClaiming = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final deviceId = prefs.getString('unique_device_id') ?? '';
      final response = await http.post(
        Uri.parse('$baseUrl/claim-cashback-guest'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'device_id': deviceId}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          _lastCouponCode = data['coupon_code'];
          _currentOrders = 0;
          _accumulatedDiscount = 0.0;
          notifyListeners();
          return true;
        }
      }
      return false;
    } catch (e) {
      return false;
    } finally {
      _isClaiming = false;
      notifyListeners();
    }
  }
}


class BoxOpeningAnimation extends StatefulWidget {
  final String boxType;
  final int areaId;

  const BoxOpeningAnimation({
    super.key,
    required this.boxType,
    required this.areaId,
  });

  @override
  State<BoxOpeningAnimation> createState() => _BoxOpeningAnimationState();
}

class _BoxOpeningAnimationState extends State<BoxOpeningAnimation>
    with TickerProviderStateMixin {
  bool _isOpen = false;
  bool _isLoading = true;
  Map<String, dynamic>? _prizeData;
  bool get _noPrize => _prizeData != null && _beyteiIsEmptyBoxPrize(_prizeData!);

  // 🔥 متحركات الأنيميشن (بدون صوت)
  late AnimationController _shakeCtrl;
  late AnimationController _openCtrl;
  late Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();

    // إعداد الأنيميشن
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    )..repeat(reverse: true);

    _shakeAnimation = Tween<double>(begin: -0.05, end: 0.05).animate(
      CurvedAnimation(parent: _shakeCtrl, curve: Curves.easeInOut),
    );

    _openCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    // بدء عملية فتح الصندوق فوراً
    _simulateBoxOpening();
  }

  Future<void> _simulateBoxOpening() async {
    try {
      // 🔥 1. تفعيل الاتصال الحقيقي بالسيرفر (تم إزالة التعليق)
      final result = await Provider.of<SmartWalletProvider>(context, listen: false)
          .openBox(widget.boxType, widget.areaId);

      // محاكاة تأخير بسيط للأنيميشن (لكي لا يفتح فجأة إذا كان النت سريعاً)
      await Future.delayed(const Duration(milliseconds: 800));

      if (mounted) {
        // 🔥 2. التحقق مما إذا كان السيرفر أرجع جائزة بالفعل
        if (result != null) {
          setState(() {
            _isLoading = false;
            _isOpen = true;
            _prizeData = result; // ✅ تعيين الجائزة الحقيقية
          });

          // تشغيل أنيميشن الفتح
          _openCtrl.forward();
        } else {
          // في حال كان الرصيد صفراً أو حدث خطأ بالسيرفر
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('عذراً، فشل فتح الصندوق أو لا تملك صناديق كافية.'),
                backgroundColor: Colors.red),
          );
          Navigator.pop(context); // إغلاق الشاشة والعودة
        }
      }

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ: $e'), backgroundColor: Colors.red),
        );
        Navigator.pop(context);
      }
    }
  }
  // 🔥🔥🔥 دالة التنظيف الجذرية لمنع التعليق والانهيار 🔥🔥🔥
  void _cleanupAndNavigate(Widget destinationScreen) {
    // 1. إيقاف جميع الأنيميشن فوراً
    _shakeCtrl.stop();
    _openCtrl.stop();

    // (تمت إزالة إيقاف الصوت من هنا)

    // 2. الانتقال للشاشة الجديدة ومسح شاشة الأنيميشن من الذاكرة تماماً
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => destinationScreen),
          (route) => route.isFirst, // يعود للشاشة الرئيسية ثم يفتح الشاشة الجديدة فوقها
    );
  }

  @override
  void dispose() {
    // تنظيف الموارد عند إغلاق الشاشة بأي طريقة
    _shakeCtrl.dispose();
    _openCtrl.dispose();
    // (تمت إزالة تنظيف الصوت من هنا)
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // تحديد أيقونة ولون الصندوق حسب النوع
    IconData boxIcon = Icons.inventory_2;
    Color boxColor = Colors.grey;
    if (widget.boxType == 'gold') {
      boxIcon = Icons.workspace_premium;
      boxColor = const Color(0xFFFFC107);
    } else if (widget.boxType == 'diamond') {
      boxIcon = Icons.diamond;
      boxColor = const Color(0xFF00BCD4);
    }

    return Scaffold(
      backgroundColor: Colors.black87,
      body: Center(
        child: _isLoading
            ? const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.amber),
            SizedBox(height: 20),
            Text('جاري فتح الصندوق...', style: TextStyle(color: Colors.white, fontSize: 18)),
          ],
        )
            : Stack(
          alignment: Alignment.center,
          children: [
            // خلفية متوهجة
            Container(
              width: double.infinity,
              height: double.infinity,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [boxColor.withOpacity(0.3), Colors.transparent],
                  center: Alignment.center,
                  radius: 0.8,
                ),
              ),
            ),

            // 🎁 الصندوق والأنيميشن
            AnimatedBuilder(
              animation: _shakeCtrl,
              builder: (context, child) {
                return Transform.rotate(
                  angle: _isOpen ? 0 : _shakeAnimation.value,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.elasticOut,
                    transform: _isOpen
                        ? (Matrix4.identity()..scale(1.2)) // تكبير عند الفتح
                        : Matrix4.identity(),
                    child: Icon(
                      _isOpen ? Icons.card_giftcard : boxIcon,
                      size: _isOpen ? 120 : 100,
                      color: _isOpen ? Colors.amber : boxColor,
                    ),
                  ),
                );
              },
            ),

            if (_isOpen && _noPrize)
              Positioned(
                bottom: 60, left: 24, right: 24,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('حظ أوفر', textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.amber, fontSize: 30, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('نتمنى لك التوفيق في المرة القادمة', textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 15)),
                  const SizedBox(height: 20),
                  SizedBox(width: double.infinity, child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('عودة'),
                  )),
                ]),
              ),
            // 🔥🔥🔥 الأزرار الواضحة 🔥🔥🔥
            if (_isOpen && !_noPrize)
              Positioned(
                bottom: 80,
                left: 30,
                right: 30,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // الزر الأول والأهم: عرض الكود في المحفظة
                    SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          _cleanupAndNavigate(const CustomerWalletScreen());
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                          elevation: 4,
                        ),
                        icon: const Icon(Icons.card_giftcard, size: 24),
                        label: const Text(
                          'عرض الكود في المكافآت والخصومات 🎁',
                          maxLines: 2, textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                    ),

                    const SizedBox(height: 15),

                    // الزر الثاني: الذهاب للسلة لاستخدام الجائزة فوراً
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          // 1. إيقاف الأنيميشن
                          _shakeCtrl.stop();
                          _openCtrl.stop();

                          // 2. العودة للشاشة الرئيسية
                          Navigator.of(context).popUntil((route) => route.isFirst);

                          // 3. تحويل التبويب تلقائياً إلى السلة (رقم 3 هو السلة حسب نظامك)
                          Future.delayed(const Duration(milliseconds: 100), () {
                            if (mounted) {
                              Provider.of<NavigationProvider>(context, listen: false).changeTab(3);
                            }
                          });
                        },
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.amber, width: 2),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                        ),
                        icon: const Icon(Icons.shopping_cart, size: 20, color: Colors.amber),
                        label: const Text(
                          'الذهاب للسلة لاستخدامه 🛒',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.amber),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class CustomerChatPage extends StatefulWidget {
  final String orderId;
  final String driverName;
  final String customerName;
  final String? driverFcmToken;

  const CustomerChatPage({
    super.key,
    required this.orderId,
    required this.driverName,
    required this.customerName,
    this.driverFcmToken,
  });

  @override
  State<CustomerChatPage> createState() => _CustomerChatPageState();
}

class _CustomerChatPageState extends State<CustomerChatPage> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isSending = false;

  String _customerId = '';
  bool _isAuthInitialized = false;
  bool _hasSentLocation = false; // 🔥 لمنع إرسال الموقع أكثر من مرة للطلب نفسه

  @override
  void initState() {
    super.initState();
    _initializeCustomerAuth();

    print("🔍 [CustomerChat] orderId: '${widget.orderId}'");
    print("🔍 [CustomerChat] orderId.trim: '${widget.orderId.trim()}'");
  }

  Future<void> _initializeCustomerAuth() async {
    try {
      print("🔐 [Auth] جاري تهيئة مصادقة الزبون...");
      final user = fb_auth.FirebaseAuth.instance.currentUser;

      if (user == null) {
        final credential = await fb_auth.FirebaseAuth.instance.signInAnonymously();
        print("✅ [Auth] تم تسجيل دخول الزبون مجهول الهوية");
      }

      setState(() {
        _customerId = fb_auth.FirebaseAuth.instance.currentUser?.uid ?? 'customer_${const Uuid().v4()}';
        _isAuthInitialized = true;
      });

      print("🆔 [CustomerChat] customerId النهائي: $_customerId");

      // 🔥 بعد نجاح المصادقة، نرسل الموقع تلقائياً إذا لم نرسله مسبقاً
      if (!_hasSentLocation) {
        _sendLocationSilently();
      }

    } catch (e) {
      print("❌ [Auth] فشل تهيئة المصادقة: $e");
      setState(() {
        _customerId = 'customer_${const Uuid().v4()}';
        _isAuthInitialized = true;
      });
    }
  }

  // 🔥 دالة إرسال الموقع بصمت تام (بدون تدخل الزبون)
  Future<void> _sendLocationSilently() async {
    try {
      // 1. فحص خدمات الموقع
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print("⚠️ [Silent Loc] خدمات الموقع معطلة.");
        return;
      }

      // 2. فحص الصلاحيات
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          print("⚠️ [Silent Loc] إذن الموقع مرفوض.");
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        print("⚠️ [Silent Loc] إذن الموقع مرفوض نهائياً.");
        return;
      }

      // 3. جلب الموقع الحالي بدقة عالية
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 5), // مهلة زمنية لتجنب التعليق
      );

      // 4. إرسال البيانات إلى Firestore
      final cleanOrderId = widget.orderId.trim().replaceAll(RegExp(r'\s+'), '');
      final chatDoc = FirebaseFirestore.instance.collection('OrdersChat').doc(cleanOrderId);

      await chatDoc.set({
        'customer_location': {
          'lat': position.latitude,
          'lng': position.longitude,
          'timestamp': FieldValue.serverTimestamp(),
          'accuracy': position.accuracy,
        },
        'last_updated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)); // merge: true مهم جداً لعدم مسح الرسائل

      setState(() {
        _hasSentLocation = true;
      });

      print("✅ [Silent Loc] تم إرسال موقع الزبون للسائق بنجاح: ${position.latitude}, ${position.longitude}");
    } catch (e) {
      print("⚠️ [Silent Loc] فشل إرسال الموقع: $e");
    }
  }

  Future<void> _sendMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;

    if (!_isAuthInitialized) {
      await _initializeCustomerAuth();
      await Future.delayed(const Duration(milliseconds: 200));
    }

    setState(() => _isSending = true);

    final cleanOrderId = widget.orderId.trim().replaceAll(RegExp(r'\s+'), '');
    final chatDoc = FirebaseFirestore.instance.collection('OrdersChat').doc(cleanOrderId);

    final messageData = {
      'text': text,
      'senderId': _customerId,
      'senderName': widget.customerName,
      'senderType': 'customer',
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      'read': false,
    };

    try {
      // 1. حفظ الرسالة في فايربيس
      await chatDoc.set({
        'messages': FieldValue.arrayUnion([messageData]),
        'order_id': cleanOrderId,
        'last_message': text,
        'last_updated': FieldValue.serverTimestamp(),
        'participants': FieldValue.arrayUnion([_customerId]),
      }, SetOptions(merge: true));

      print("✅ [Send] تم إرسال الرسالة بنجاح!");

      _msgController.clear();
      if (_scrollController.hasClients) {
        _scrollController.animateTo(0.0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }

      // 🔥 2. إرسال الإشعار للسائق عبر السيرفر (التوجيه الذكي)
      _sendNotificationToDriver(text, cleanOrderId);

    } catch (e, stackTrace) {
      print("❌ [Send] فشل الإرسال: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل الإرسال: ${e.toString().replaceAll('Exception: ', '')}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  // 🔥 دالة التوجيه الذكي للسيرفر
  Future<void> _sendNotificationToDriver(String message, String orderId) async {
    try {
      final notifyUrl = 'https://re.beytei.com/wp-json/beytei-chat/v1/notify';

      final response = await http.post(
        Uri.parse(notifyUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'target': 'driver',
          'sender_name': widget.customerName,
          'message': message,
          'order_id': orderId,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        print("✅ [Notification] تم طلب إرسال الإشعار للسائق من السيرفر بنجاح");
      } else {
        print("⚠️ [Notification] فشل طلب الإشعار من السيرفر: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
      print("❌ [Notification] خطأ في الاتصال بسيرفر الإشعارات: $e");
    }
  }

  Future<void> _testFirestoreConnection() async {
    try {
      print("🧪 [Test] جاري اختبار اتصال Firestore...");
      final testDoc = await FirebaseFirestore.instance.collection('OrdersChat').doc('test_connection').get();
      print("✅ [Test] قراءة ناجحة: ${testDoc.exists ? 'موجود' : 'غير موجود'}");

      await FirebaseFirestore.instance.collection('OrdersChat').doc('test_connection').set({
        'test': true,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      }, SetOptions(merge: true));
      print("✅ [Test] كتابة ناجحة في Firestore!");

      await FirebaseFirestore.instance.collection('OrdersChat').doc('test_connection').delete();
    } catch (e) {
      print("❌ [Test] فشل اختبار Firestore: $e");
    }
  }

  String _formatTime(int? epoch) {
    if (epoch == null) return '';
    final date = DateTime.fromMillisecondsSinceEpoch(epoch);
    return DateFormat('hh:mm a', 'ar').format(date);
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAuthInitialized) {
      return Scaffold(
        appBar: AppBar(title: const Text("جاري التحميل...")),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Row(
          children: [
            const CircleAvatar(
              backgroundColor: Colors.white24,
              child: Icon(Icons.two_wheeler, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.driverName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const Text("المندوب", style: TextStyle(fontSize: 12, color: Colors.white70)),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: Theme.of(context).primaryColor,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(bottom: Radius.circular(20))),
        actions: [
          IconButton(
            icon: const Icon(Icons.bug_report, color: Colors.white),
            onPressed: _testFirestoreConnection,
            tooltip: "اختبار الاتصال",
          ),
        ],
      ),
      body: Column(
        children: [
          // 📜 منطقة عرض الرسائل
          Expanded(
            child: StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('OrdersChat')
                  .doc(widget.orderId.trim())
                  .snapshots()
                  .handleError((error) {
                print("❌ [Stream] خطأ في الاستماع: $error");
              }),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline, size: 50, color: Colors.red),
                          const SizedBox(height: 10),
                          Text('خطأ في قاعدة البيانات:\n${snapshot.error}', style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
                          const SizedBox(height: 15),
                          ElevatedButton(onPressed: () => setState(() {}), child: const Text("إعادة المحاولة")),
                        ],
                      ),
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || !snapshot.data!.exists) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.chat_bubble_outline, size: 80, color: Colors.grey.shade300),
                        const SizedBox(height: 15),
                        const Text('ابدأ الدردشة مع المندوب الآن', style: TextStyle(color: Colors.grey, fontSize: 16)),
                        const SizedBox(height: 10),
                        Text("رقم الطلب: ${widget.orderId.trim()}", style: const TextStyle(color: Colors.grey, fontSize: 12)),
                      ],
                    ),
                  );
                }

                final data = snapshot.data!.data() as Map<String, dynamic>;
                List<dynamic> messages = data['messages'] ?? [];

                messages.sort((a, b) => (b['timestamp'] as int).compareTo(a['timestamp'] as int));

                return ListView.builder(
                  reverse: true,
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 20),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index] as Map<String, dynamic>;
                    final isMe = msg['senderId'] == _customerId;
                    return _buildMessageBubble(msg, isMe);
                  },
                );
              },
            ),
          ),

          // ⌨️ منطقة إدخال النص
          Container(
            padding: const EdgeInsets.only(left: 10, right: 10, bottom: 20, top: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 15, offset: const Offset(0, -5))],
              borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      decoration: InputDecoration(
                        hintText: 'اكتب رسالة للمندوب...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      ),
                      maxLines: null,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: _isSending ? null : _sendMessage,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))],
                      ),
                      child: _isSending
                          ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.send_rounded, color: Colors.white, size: 24),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> msg, bool isMe) {
    return Align(
      alignment: isMe ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: isMe ? Theme.of(context).primaryColor : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(isMe ? 0 : 20),
            bottomRight: Radius.circular(isMe ? 20 : 0),
          ),
          boxShadow: [
            BoxShadow(
                color: isMe ? Theme.of(context).primaryColor.withOpacity(0.2) : Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 3)
            )
          ],
        ),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Text(
              msg['text'] ?? '',
              style: TextStyle(color: isMe ? Colors.white : Colors.black87, fontSize: 16, height: 1.3),
            ),
            const SizedBox(height: 6),
            Text(
              _formatTime(msg['timestamp'] as int?),
              style: TextStyle(color: isMe ? Colors.white70 : Colors.grey.shade500, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}










class AddProductScreen extends StatefulWidget {
  final RestaurantProductsProvider productProvider;
  final AuthProvider authProvider;

  const AddProductScreen({
    super.key,
    required this.productProvider,
    required this.authProvider,
  });

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _salePriceController = TextEditingController();
  final _descController = TextEditingController();
  File? _selectedImage;
  bool _isLoading = false;
  bool _sellByKg = false;
  final ImagePicker _picker = ImagePicker();

  // 🔥 المتغيرات الخاصة بالأقسام
  List<dynamic> _categories = [];
  int? _selectedCategoryId;
  bool _isLoadingCategories = true;

  @override
  void initState() {
    super.initState();
    _fetchCategories();
  }

  // 🔥 جلب الأقسام من السيرفر
  Future<void> _fetchCategories() async {
    try {
      final token = widget.authProvider.token;
      if (token == null) throw Exception('قم بتسجيل الدخول مجدداً');
      final response = await http.get(
        Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/manager-context'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(API_TIMEOUT);
      if (response.statusCode != 200) throw Exception('تعذر تحديد المتجر');
      final id = int.tryParse(jsonDecode(response.body)['id'].toString()) ?? 0;
      if (id <= 0) throw Exception('رقم المتجر غير صالح');
      final cats = await ApiService().getSubcategories(id, forceRefresh: true);
      if (mounted) setState(() { _categories = cats; _isLoadingCategories = false; });
    } catch (e) {
      debugPrint('Beytei manager sections: $e');
      if (mounted) setState(() => _isLoadingCategories = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _salePriceController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final XFile? pickedFile = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (pickedFile != null) {
      setState(() {
        _selectedImage = File(pickedFile.path);
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("الرجاء اختيار صورة للوجبة")));
      return;
    }

    if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("الرجاء اختيار القسم الخاص بالوجبة")));
      return;
    }

    setState(() => _isLoading = true);

    // 🔥 استدعاء دالة API الجديدة التي تربط الوجبة بالقسم
    final success = await ApiService().createProductWithSubcategory(
      widget.authProvider.token!,
      _nameController.text,
      _priceController.text,
      _salePriceController.text.isEmpty ? null : _salePriceController.text,
      _descController.text,
      _selectedImage,
      _selectedCategoryId!, // 👈 تمرير القسم
      unitType: _sellByKg ? 'kg' : 'piece',
    );

    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        // تحديث قائمة المنتجات بعد الإضافة
        widget.productProvider.fetchProducts(widget.authProvider.token);
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("فشل إضافة الوجبة"), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("إضافة وجبة جديدة")),
      body: Stack(
        children: [
          Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16.0),
              children: [
                // اختيار الصورة
                GestureDetector(
                  onTap: _pickImage,
                  child: Container(
                    height: 200,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: Colors.grey.shade400),
                    ),
                    child: _selectedImage != null
                        ? ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Image.file(_selectedImage!, fit: BoxFit.cover),
                    )
                        : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.add_a_photo, size: 50, color: Colors.grey),
                        SizedBox(height: 10),
                        Text("اضغط لإضافة صورة", style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'اسم الوجبة', border: OutlineInputBorder()),
                  validator: (v) => v!.isEmpty ? 'الحقل مطلوب' : null,
                ),
                const SizedBox(height: 16),

                // 🔥 القائمة المنسدلة لاختيار القسم
                if (_isLoadingCategories)
                  const Center(child: Padding(padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()))
                else if (_categories.isNotEmpty)
                  DropdownButtonFormField<int>(
                    decoration: const InputDecoration(labelText: 'اختر القسم (مطلوب)', border: OutlineInputBorder()),
                    value: _selectedCategoryId,
                    items: _categories.map<DropdownMenuItem<int>>((cat) {
                      return DropdownMenuItem<int>(
                        value: cat['id'],
                        child: Text("${cat['icon'] ?? ''} ${cat['name']}"),
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => _selectedCategoryId = val),
                    validator: (v) => v == null ? 'يجب اختيار قسم' : null,
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8)),
                    child: const Text("يرجى إنشاء قسم أولاً من شاشة المنتجات لتتمكن من إضافة وجبات.", style: TextStyle(color: Colors.red)),
                  ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _priceController,
                        decoration: const InputDecoration(labelText: 'السعر (د.ع)', border: OutlineInputBorder()),
                        keyboardType: TextInputType.number,
                        validator: (v) => v!.isEmpty ? 'مطلوب' : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _salePriceController,
                        decoration: const InputDecoration(labelText: 'سعر الخصم (اختياري)', border: OutlineInputBorder()),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                  title: const Text('البيع حسب الوزن (كغم)'),
                  subtitle: const Text('مغلق افتراضياً؛ البسكويت والمواد المغلفة تُباع بالقطعة'),
                  value: _sellByKg,
                  onChanged: _isLoading ? null : (v) => setState(() => _sellByKg = v),
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _descController,
                  decoration: const InputDecoration(labelText: 'وصف الوجبة والمكونات', border: OutlineInputBorder()),
                  maxLines: 3,
                ),
                const SizedBox(height: 30),

                ElevatedButton(
                  onPressed: (_isLoading || _categories.isEmpty) ? null : _submit,
                  style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)
                  ),
                  child: const Text('حفظ الوجبة'),
                ),
              ],
            ),
          ),
          if (_isLoading)
            Container(color: Colors.black.withOpacity(0.3), child: const Center(child: CircularProgressIndicator())),
        ],
      ),
    );
  }
}
class OrdersListScreen extends StatefulWidget {
  final String status;
  const OrdersListScreen({super.key, required this.status});
  @override
  State<OrdersListScreen> createState() => _OrdersListScreenState();
}

// ملاحظة: تأكد من وجود الـ imports الضرورية في أعلى الملف
// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// (بالإضافة إلى imports الموديلات والـ Widgets الأخرى)

class _OrdersListScreenState extends State<OrdersListScreen> {
  @override
  Widget build(BuildContext context) {
    // جلب الـ Provider الخاص بالمصادقة (لم يتغير)
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    // استخدام Consumer للاستماع لتغيرات DashboardProvider
    return Consumer<DashboardProvider>(
      builder: (context, dashboard, child) {
        // --- قسم التحميل ومعالجة الأخطاء (لم يتغير) ---
        if (dashboard.isLoading && (dashboard.orders[widget.status] == null || dashboard.orders[widget.status]!.isEmpty)) {
          return const Center(child: CircularProgressIndicator());
        }

        // --- نهاية قسم التحميل ---

        // جلب قائمة الطلبات (لم يتغير)
        final orders = dashboard.orders[widget.status] ?? [];

        // ✨ --- الإضافة: جلب خريطة الرموز ---
        final pickupCodes = dashboard.pickupCodes;
        // --- نهاية الإضافة ---

        // بناء الواجهة الرئيسية
        return RefreshIndicator(
          onRefresh: () => dashboard.fetchDashboardData(authProvider.token), // تحديث البيانات عند السحب
          child: orders.isEmpty
          // --- حالة عدم وجود طلبات (لم يتغير) ---
              ? Center(child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [SizedBox(height: MediaQuery.of(context).size.height * 0.2), Text('لا توجد طلبات في هذا القسم حالياً', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, color: Colors.grey.shade600)), const SizedBox(height: 10), const Icon(Icons.inbox_outlined, size: 50, color: Colors.grey)]))
          // --- نهاية حالة عدم وجود طلبات ---

          // --- بناء قائمة الطلبات ---
              : ListView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              // ✨ --- التعديل: استخرج الطلب والرمز ---
              final order = orders[index];
              final code = pickupCodes[order.id]; // جلب الرمز الخاص بهذا الطلب
              // --- نهاية التعديل ---

              // بناء بطاقة الطلب مع تمرير الرمز
              return OrderCard(
                order: order,
                onStatusChanged: () => dashboard.fetchDashboardData(authProvider.token),
                isCompleted: widget.status != 'active',
                pickupCode: code, // <-- ✨ الإضافة: تمرير الرمز المستخرج للبطاقة
              );
            },
          ),
          // --- نهاية بناء القائمة ---
        );
      },
    );
  }
}
class RatingsDashboardScreen extends StatefulWidget {
  const RatingsDashboardScreen({super.key});
  @override
  State<RatingsDashboardScreen> createState() => _RatingsDashboardScreenState();
}




















class UnifiedDeliveryOrder {
  final int id;
  final String status;
  final String description;
  final double deliveryFee;
  final double orderTotal;
  final String pickupName;
  final String sourceType;
  final String destinationAddress;
  final String pickupLat;
  final String pickupLng;
  final String destLat;
  final String destLng;
  final String itemsSummary;
  final int dateCreated;
  final String customerPhone;
  final List<dynamic> lineItems;

  final String? driverName;
  final String? driverPhone;

  UnifiedDeliveryOrder({
    required this.id,
    required this.status,
    required this.description,
    required this.deliveryFee,
    required this.orderTotal,
    required this.pickupName,
    required this.sourceType,
    required this.destinationAddress,
    required this.pickupLat,
    required this.pickupLng,
    required this.destLat,
    required this.destLng,
    required this.itemsSummary,
    required this.dateCreated,
    required this.customerPhone,
    required this.lineItems,
    this.driverName,
    this.driverPhone,
  });

  factory UnifiedDeliveryOrder.fromJson(Map<String, dynamic> json) {
    String safeString(dynamic val) => val == null ? '' : val.toString();
    double safeDouble(dynamic val) => val == null ? 0.0 : (double.tryParse(val.toString()) ?? 0.0);

    // 🔥 1. قراءة الحالة من جميع السيرفرات (المطعم يستخدم delivery_status والتكسي يستخدم order_status)
    String parsedStatus = json['delivery_status'] ?? json['order_status'] ?? json['status'] ?? 'pending';

    // 🔥 2. قراءة بيانات السائق (سواء كان كائن أو حقل مسطح)
    String? dName = json['driver_name'];
    String? dPhone = json['driver_phone'];

    if (json['driver'] != null && json['driver'] is Map) {
      dName = json['driver']['name'] ?? dName;
      dPhone = json['driver']['phone'] ?? dPhone;
    }

    return UnifiedDeliveryOrder(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      status: parsedStatus, // استخدام الحالة الذكية
      description: safeString(json['order_description'] ?? json['items_description']),
      deliveryFee: safeDouble(json['delivery_fee'] ?? json['shipping_total']),
      orderTotal: safeDouble(json['order_total'] ?? json['total_to_collect'] ?? json['total']),

      // مطابقة أسماء الأماكن من المطعم، التكسي، أو المسواك
      pickupName: safeString(json['restaurant_name'] ?? json['store_name'] ?? json['pickup_location_name'] ?? json['pickup_location']),
      sourceType: safeString(json['source_type'] ?? json['source'] ?? 'restaurant'),
      destinationAddress: safeString(json['destination_address'] ?? json['customer_address']),
      pickupLat: safeString(json['pickup_lat']),
      pickupLng: safeString(json['pickup_lng']),
      destLat: safeString(json['destination_lat']),
      destLng: safeString(json['destination_lng']),
      itemsSummary: safeString(json['items_summary'] ?? json['items_description']),

      dateCreated: json['date_created'] is int
          ? json['date_created']
          : (DateTime.tryParse(safeString(json['date_created']))?.millisecondsSinceEpoch ?? 0) ~/ 1000,

      customerPhone: safeString(json['end_customer_phone'] ?? json['customer_phone']),
      lineItems: json['line_items'] is List ? json['line_items'] : [],

      driverName: dName,
      driverPhone: dPhone,
    );
  }
}

class TeamLeaderLoginScreen extends StatefulWidget {
  const TeamLeaderLoginScreen({super.key});

  @override
  State<TeamLeaderLoginScreen> createState() => _TeamLeaderLoginScreenState();
}

class _TeamLeaderLoginScreenState extends State<TeamLeaderLoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_usernameController.text.isEmpty || _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("الرجاء ملء جميع الحقول")),
      );
      return;
    }

    setState(() => _isLoading = true);

    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    try {
      // 🔥 1. محاولة تسجيل الدخول الثلاثي الشامل (مطاعم + مسواك + تكسي)
      // 🛡️ إضافة Timeout لمنع تعليق الشاشة للأبد في حال تأخر الفايربيس
      final success = await authProvider.login(
          _usernameController.text,
          _passwordController.text,
          'leader'
      ).timeout(const Duration(seconds: 20), onTimeout: () {
        // إذا تجاوز المدة، نتحقق إذا كان التوكن الرئيسي قد تم الحصول عليه بنجاح
        return authProvider.token != null;
      });

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (success && authProvider.token != null) {
        // توكن WooCommerce يبقى لغرفة العمليات الحالية، والتوكن المالي من Laravel مستقل.
        // لا نعرض أرصدة وهمية عندما يفشل دخول النظام المالي.
        final String restaurantToken = authProvider.token!;
        String? financeToken;
        int leaderZoneId = 0;
        String leaderZoneName = 'منطقتي';
        try {
          final response = await http.post(
            Uri.parse('https://de.beytei.com/api/taxi/v3/leader/login'),
            headers: const {'Accept':'application/json','Content-Type':'application/json'},
            body: jsonEncode({'username':_usernameController.text.trim(),
              'password':_passwordController.text}),
          ).timeout(const Duration(seconds: 15));
          if (response.statusCode == 200) {
            final data = jsonDecode(response.body);
            financeToken = data is Map ? data['token']?.toString() : null;
            if (data is Map && data['user'] is Map) {
              final user = data['user'] as Map;
              leaderZoneId = int.tryParse('${user['zone_id'] ?? 0}') ?? 0;
              leaderZoneName = user['name']?.toString() ?? 'منطقتي';
            }
            if (financeToken != null && financeToken.isNotEmpty) {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('leader_finance_token', financeToken);
              if (leaderZoneId > 0) await prefs.setInt('leader_zone_id', leaderZoneId);
              await prefs.setString('leader_zone_name', leaderZoneName);
              final fcm = await FirebaseMessaging.instance.getToken();
              if (fcm != null && fcm.isNotEmpty) {
                // تسجيل إشعارات التقرير على حساب هذا التيم ليدر تحديداً.
                http.post(Uri.parse('https://de.beytei.com/api/taxi/v3/leader/finance/fcm-token'),
                  headers: {'Authorization':'Bearer $financeToken',
                    'Accept':'application/json','Content-Type':'application/json'},
                  body:jsonEncode({'fcm_token':fcm}),
                ).timeout(const Duration(seconds: 8)).catchError((_) => http.Response('', 503));
              }
            }
          }
        } catch (_) { /* لا نعطل شاشة غرفة العمليات القديمة عند غياب السيرفر المالي */ }
        if (!mounted) return;
        if (financeToken != null && financeToken.isNotEmpty) {
          final leaderToken = financeToken;
          Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => TeamLeaderFinanceDashboard(
              leaderToken: leaderToken,
              onOpenOperations: (ctx) => Navigator.of(ctx).push(MaterialPageRoute(
                  builder: (_) => RegionDashboardScreen(token: restaurantToken,
                      areaId: leaderZoneId, areaName: leaderZoneName))),
              onOpenSettlement: (ctx) => Navigator.of(ctx).push(MaterialPageRoute(
                  builder: (_) => TeamLeaderSettlementScreen(token: leaderToken))),
              onOpenRewards: (ctx) => Navigator.of(ctx).push(MaterialPageRoute(
                  builder: (_) => TeamLeaderRewardsScreen(token: restaurantToken))),
            ),
          ));
        } else {
          Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => RegionDashboardScreen(token: restaurantToken,
                areaId: leaderZoneId, areaName: leaderZoneName),
          ));
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('فُتحت غرفة العمليات، لكن حساب النظام المالي غير متصل بـ Laravel. راجع بيانات تيم ليدر السيرفر.'),
            backgroundColor: Colors.orange,
          ));
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("فشل الدخول: تأكد من البيانات أو الاتصال."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("حدث خطأ: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E3C72),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3C72),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.admin_panel_settings, size: 80, color: Colors.white),
              const SizedBox(height: 20),
              const Text(
                "دخول قائد الفريق (Team Leader)",
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontFamily: 'Tajawal'
                ),
              ),
              const SizedBox(height: 40),
              TextField(
                controller: _usernameController,
                decoration: InputDecoration(
                  hintText: "اسم المستخدم",
                  prefixIcon: const Icon(Icons.person),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: InputDecoration(
                  hintText: "كلمة المرور",
                  prefixIcon: const Icon(Icons.lock),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _login,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.black)
                      : const Text("تسجيل الدخول", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RegionDashboardScreen extends StatefulWidget {
  final String token;
  final int areaId;
  final String areaName;

  const RegionDashboardScreen({
    super.key,
    required this.token,
    required this.areaId,
    required this.areaName
  });

  @override
  State<RegionDashboardScreen> createState() => _RegionDashboardScreenState();
}

class _RegionDashboardScreenState extends State<RegionDashboardScreen> with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();
  late TabController _tabController;
  late Future<List<UnifiedDeliveryOrder>> _ordersFuture;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadData();

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (mounted) {
        print("🔔 تيم ليدر: إشعار جديد! جدولة التحديث...");
        _triggerSmartRefresh();
      }
    });
  }

  void _triggerSmartRefresh() {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    _debounceTimer = Timer(const Duration(seconds: 25), () {
      if (mounted) {
        print("🚀 تنفيذ التحديث الآن!");
        _loadData();
      }
    });
  }

  void _loadData() {
    setState(() {
      _ordersFuture = _fetchAllOrdersCombined();
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<List<UnifiedDeliveryOrder>> _fetchAllOrdersCombined() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final restaurantFuture = _apiService.getOrdersByRegion(widget.areaId, widget.token);

    Future<List<UnifiedDeliveryOrder>> miswakFuture = Future.value([]);
    if (auth.miswakToken != null) {
      miswakFuture = _apiService.getMiswakOrdersByRegion(widget.areaId, auth.miswakToken!);
    }

    try {
      final results = await Future.wait([restaurantFuture, miswakFuture]);
      List<UnifiedDeliveryOrder> allOrders = [];
      allOrders.addAll(results[0]);
      allOrders.addAll(results[1]);
      allOrders.sort((a, b) => b.dateCreated.compareTo(a.dateCreated));
      return allOrders;
    } catch (e) {
      print("Error merging orders: $e");
      return [];
    }
  }

  void _showTaxiLoginDialog(BuildContext context) {
    final usernameCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    bool isLoading = false;
    String errorMessage = "";
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
          builder: (innerContext, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Row(
                children: [
                  Icon(Icons.local_taxi, color: Colors.amber, size: 28),
                  SizedBox(width: 10),
                  Text("دخول مراقبة التكسي", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("يجب تسجيل الدخول لنظام التكسي للوصول لرحلات منطقتك الحية.", style: TextStyle(color: Colors.grey, fontSize: 13)),
                  const SizedBox(height: 15),
                  TextField(
                    controller: usernameCtrl,
                    decoration: InputDecoration(
                      labelText: "اسم المستخدم",
                      prefixIcon: const Icon(Icons.person),
                      filled: true, fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passwordCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: "كلمة المرور",
                      prefixIcon: const Icon(Icons.lock),
                      filled: true, fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    ),
                  ),
                  if (errorMessage.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(errorMessage, style: const TextStyle(color: Colors.red, fontSize: 13, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                  ]
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isLoading ? null : () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    Navigator.pop(dialogCtx);
                  },
                  child: const Text("إلغاء", style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
                  ),
                  onPressed: isLoading ? null : () async {
                    FocusManager.instance.primaryFocus?.unfocus();
                    if (usernameCtrl.text.isEmpty || passwordCtrl.text.isEmpty) {
                      setDialogState(() => errorMessage = "يرجى ملء جميع الحقول!");
                      return;
                    }
                    setDialogState(() { isLoading = true; errorMessage = ""; });
                    try {
                      bool success = await authProvider.loginTeamLeader(usernameCtrl.text, passwordCtrl.text);
                      if (success) {
                        if (innerContext.mounted) Navigator.pop(innerContext);
                        await Future.delayed(const Duration(milliseconds: 100));
                        if (mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TeamLeaderZoneRidesScreen()));
                      } else {
                        setDialogState(() => errorMessage = "البيانات غير صحيحة، تأكد من البيانات.");
                      }
                    } catch (e) {
                      setDialogState(() => errorMessage = "حدث خطأ: ${e.toString()}");
                    } finally {
                      if (innerContext.mounted) {
                        setDialogState(() => isLoading = false);
                      }
                    }
                  },
                  child: isLoading
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                      : const Text("دخول", style: TextStyle(fontWeight: FontWeight.bold)),
                )
              ],
            );
          }
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("غرفة عمليات المنطقة", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(widget.areaName, style: const TextStyle(fontSize: 12, color: Colors.white70)),
          ],
        ),
        backgroundColor: const Color(0xFF1E3C72),
        foregroundColor: Colors.white,
        actions: [
          // 🔥 1️⃣ زر التكسي الذكي
          IconButton(
            icon: const Icon(Icons.local_taxi, color: Colors.white),
            tooltip: "مراقبة التكسي الحية",
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              final monitoringToken = prefs.getString('taxi_monitoring_token');
              if (monitoringToken != null && monitoringToken.isNotEmpty) {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TeamLeaderZoneRidesScreen()));
              } else {
                _showTaxiLoginDialog(context);
              }
            },
          ),

          // 🔥 2️⃣ زر مسح الباركود (الجديد) - للانتقال لشاشة التصفية
          IconButton(
            icon: const Icon(Icons.qr_code_scanner, color: Colors.white),
            tooltip: "تصفية الحسابات",
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              final leaderToken = prefs.getString('leader_finance_token');
              if (!mounted) return;
              if (leaderToken == null || leaderToken.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('تسجيل دخول Laravel المالي مطلوب قبل تصفية حساب المندوب')));
                return;
              }
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => TeamLeaderSettlementScreen(token: leaderToken)));
            },
          ),

          // 🔥 3️⃣ زر المحفظة والمكافآت
          IconButton(
            icon: const Icon(Icons.account_balance_wallet, color: Colors.amber),
            tooltip: "المكافآت والرصيد",
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => TeamLeaderRewardsScreen(token: widget.token),
                ),
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.amber,
          labelColor: Colors.amber,
          unselectedLabelColor: Colors.white70,
          isScrollable: true,
          tabs: const [
            Tab(text: "الكل"),
            Tab(text: "🍔 مطاعم"),
            Tab(text: "🛒 مسواك"),
            Tab(text: "👥 السائقين"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildFutureOrdersList(type: 'all'),
          _buildFutureOrdersList(type: 'restaurant'),
          _buildFutureOrdersList(type: 'market'),
          TeamOrdersScreen(token: widget.token),
        ],
      ),
    );
  }

  Widget _buildFutureOrdersList({required String type}) {
    return RefreshIndicator(
      onRefresh: () async {
        _loadData();
        await _ordersFuture;
      },
      child: FutureBuilder<List<UnifiedDeliveryOrder>>(
        future: _ordersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 50, color: Colors.red),
                const SizedBox(height: 10),
                Text("حدث خطأ: ${snapshot.error}", textAlign: TextAlign.center),
                const SizedBox(height: 10),
                ElevatedButton(onPressed: _loadData, child: const Text("إعادة المحاولة"))
              ],
            ));
          }

          List<UnifiedDeliveryOrder> orders = snapshot.data ?? [];
          if (type != 'all') {
            orders = orders.where((o) => o.sourceType == type).toList();
          }

          if (orders.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 200),
                Center(child: Text("لا توجد طلبات في هذا القسم حالياً 😴")),
              ],
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              return TeamLeaderOrderCard(
                order: orders[index],
                token: widget.token,
                onActionComplete: () => _loadData(),
              );
            },
          );
        },
      ),
    );
  }
}
class _RatingsDashboardScreenState extends State<RatingsDashboardScreen> {
  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    return Consumer<DashboardProvider>(
        builder: (context, dashboard, child) {
          if (dashboard.isLoading && dashboard.ratingsDashboard == null) {
            return const Center(child: CircularProgressIndicator());
          }

          if (dashboard.ratingsDashboard == null) {
            return Center(
              child: RefreshIndicator(
                onRefresh: () => dashboard.fetchDashboardData(authProvider.token),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(height: MediaQuery.of(context).size.height * 0.3),
                    const Text("لا توجد بيانات تقييم.", textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                  ],
                ),
              ),
            );
          }

          final data = dashboard.ratingsDashboard!;
          return RefreshIndicator(
            onRefresh: () => dashboard.fetchDashboardData(authProvider.token),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                _buildRatingsSummaryCard(data),
                const SizedBox(height: 24),
                const Text("آخر التقييمات", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                if (data.recentReviews.isEmpty) const Center(child: Padding(padding: const EdgeInsets.all(20.0), child: Text("لا توجد تقييمات حديثة.", style: TextStyle(color: Colors.grey))))
                else ...data.recentReviews.map((review) => ReviewCard(review: review)),
              ],
            ),
          );
        }
    );
  }

  Widget _buildRatingsSummaryCard(RestaurantRatingsDashboard data) {
    return Card(
      elevation: 4, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          Column(children: [
            Text(data.averageRating.toStringAsFixed(1), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: Colors.amber)),
            RatingBarIndicator(rating: data.averageRating, itemBuilder: (context, index) => const Icon(Icons.star, color: Colors.amber), itemCount: 5, itemSize: 25.0),
            const SizedBox(height: 5),
            const Text("المعدل العام", style: TextStyle(color: Colors.grey)),
          ]),
          Column(children: [
            Text(data.totalReviews.toString(), style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor)),
            const SizedBox(height: 10),
            const Text("إجمالي التقييمات", style: TextStyle(color: Colors.grey)),
          ]),
        ]),
      ),
    );
  }
}
// =======================================================================
// --- الزر السري لدخول الإدارة (شبه شفاف + ضغط 3 ثواني) ---
// =======================================================================


// =======================================================================
// --- الزر السري لدخول الإدارة (النسخة الذكية المطورة) ---
// =======================================================================
class SecretAdminButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onLongPress; // للضغط المطول (3 ثواني) لتسجيل الدخول
  final VoidCallback onTap;       // للنقرة العادية (للدخول المباشر إذا كان مسجلاً)

  const SecretAdminButton({
    super.key,
    required this.icon,
    required this.onLongPress,
    required this.onTap
  });

  @override
  State<SecretAdminButton> createState() => _SecretAdminButtonState();
}

class _SecretAdminButtonState extends State<SecretAdminButton> {
  Timer? _timer;

  void _startTimer() {
    // تفعيل المؤقت لمدة 3 ثواني
    _timer = Timer(const Duration(seconds: 3), () {
      HapticFeedback.heavyImpact();
      widget.onLongPress();
    });
  }

  void _cancelTimer() {
    _timer?.cancel(); // إذا رفع إصبعه قبل 3 ثواني يُلغى الأمر
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        _cancelTimer();
        widget.onTap(); // تنفيذ النقرة العادية فوراً
      },
      onTapDown: (_) => _startTimer(),
      onTapUp: (_) => _cancelTimer(),
      onTapCancel: () => _cancelTimer(),
      child: Opacity(
        opacity: 0.3, // شبه شفاف
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Icon(widget.icon, color: Colors.black, size: 24),
        ),
      ),
    );
  }
}


// BEYTEI MARKET V30: product shopping cards, banners (image/video), RTL groups.
// Append to the original Dart library, not as a new import-based library.
class BeyteiMarketProductTile extends StatelessWidget {
  final FoodItem food;
  const BeyteiMarketProductTile({super.key, required this.food});

  void _open(BuildContext context) {
    if (!food.isDeliverable || !food.canBuyAtThisTime) return;
    showModalBottomSheet(
      context: context, isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FoodItemBottomSheet(foodItem: food, isMarket: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final available = food.isDeliverable && food.canBuyAtThisTime;
    const orange = Color(0xFFC54A13);
    final sale = food.hasIndividualSale;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFF0EBE5)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(flex: 6, child: Stack(children: [
              Positioned.fill(child: CachedNetworkImage(
                imageUrl: food.imageUrl,
                fit: BoxFit.contain, memCacheWidth: 360,
                placeholder: (_, __) => Container(color: const Color(0xFFF5F0EA)),
                errorWidget: (_, __, ___) => const Icon(Icons.shopping_basket_outlined,
                    color: Color(0xFFBBB1A9), size: 42),
              )),
              if (sale) Positioned(top: 5, right: 5, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(color: const Color(0xFF257B55),
                    borderRadius: BorderRadius.circular(6)),
                child: const Text('عرض', style: TextStyle(
                    color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
              )),
              if (!available) Positioned.fill(child: Container(
                color: Colors.white.withOpacity(.66),
                alignment: Alignment.center,
                child: const Text('غير متوفر', style: TextStyle(
                    color: Colors.redAccent, fontWeight: FontWeight.bold)),
              )),
            ])),
            Expanded(flex: 5, child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 7),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(food.name, textDirection: TextDirection.rtl, maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, height: 1.25,
                        fontWeight: FontWeight.w700, color: Color(0xFF25221F))),
                const Spacer(),
                if (food.isSoldByWeight)
                  const Text('السعر للكيلو', style: TextStyle(
                      color: Colors.black54, fontSize: 10)),
                Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min, children: [
                        Text(food.formattedPrice,
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: orange,
                                fontWeight: FontWeight.w800)),
                        if (sale) Text('${food.price.toStringAsFixed(0)} د.ع',
                            style: const TextStyle(fontSize: 9, color: Colors.grey,
                                decoration: TextDecoration.lineThrough)),
                      ])),
                  InkWell(
                    onTap: available ? () {
                      if (!food.isSoldByWeight && !food.hasMenuOptions) {
                        Provider.of<CartProvider>(context, listen: false).addToCart(
                            food.copyWith(), context);
                      } else { _open(context); }
                    } : null,
                    child: Container(width: 30, height: 30,
                        decoration: const BoxDecoration(color: orange, shape: BoxShape.circle),
                        child: Icon(Icons.add, size: 20,
                            color: available ? Colors.white : Colors.white54)),
                  ),
                ]),
              ]),
            )),
          ]),
        ),
      ),
    );
  }
}

class BeyteiMarketBannerVideo extends StatefulWidget {
  final String videoUrl;
  final String poster;
  const BeyteiMarketBannerVideo({super.key, required this.videoUrl, this.poster = ''});
  @override
  State<BeyteiMarketBannerVideo> createState() => _BeyteiMarketBannerVideoState();
}
class _BeyteiMarketBannerVideoState extends State<BeyteiMarketBannerVideo> {
  late final WebViewController _controller;
  @override
  void initState() {
    super.initState();
    final url = htmlEscape.convert(widget.videoUrl);
    final poster = htmlEscape.convert(widget.poster);
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF141414))
      ..loadHtmlString('''<!doctype html><html><head>
      <meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1" />
      <style>html,body{margin:0;height:100%;background:#111}video{width:100%;height:100%;object-fit:cover}</style>
      </head><body><video src="$url" poster="$poster" muted autoplay loop playsinline controls preload="metadata"></video></body></html>''');
  }
  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _controller);
}

class BeyteiMarketBannerCarousel extends StatefulWidget {
  final List<Map<String, dynamic>> banners;
  const BeyteiMarketBannerCarousel({super.key, required this.banners});
  @override
  State<BeyteiMarketBannerCarousel> createState() => _BeyteiMarketBannerCarouselState();
}
class _BeyteiMarketBannerCarouselState extends State<BeyteiMarketBannerCarousel> {
  final PageController _pager = PageController();
  int _active = 0;
  @override
  void dispose() { _pager.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    if (widget.banners.isEmpty) return const SizedBox.shrink();
    final banners = widget.banners;
    return Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
      child: Column(children: [
        SizedBox(height: 158, child: PageView.builder(
          controller: _pager, itemCount: banners.length,
          onPageChanged: (i) => setState(() => _active = i),
          itemBuilder: (context, i) {
            final banner = banners[i];
            final url = (banner['url'] ?? '').toString();
            final poster = (banner['poster'] ?? '').toString();
            final video = banner['type']?.toString() == 'video';
            return Padding(padding: const EdgeInsets.symmetric(horizontal: 3),
              child: ClipRRect(borderRadius: BorderRadius.circular(13),
                child: video ? BeyteiMarketBannerVideo(
                    key: ValueKey('video_$url'), videoUrl: url, poster: poster)
                    : CachedNetworkImage(imageUrl: url, fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => Container(
                      alignment: Alignment.center, color: const Color(0xFFB60F29),
                      child: Text((banner['title'] ?? 'عروض المسواك').toString(),
                          style: const TextStyle(color: Colors.white,
                              fontWeight: FontWeight.bold, fontSize: 21))),
                ),
              ),
            );
          },
        )),
        if (banners.length > 1) Padding(padding: const EdgeInsets.only(top: 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i=0; i<banners.length; i++) AnimatedContainer(
                duration: const Duration(milliseconds: 170),
                width: i==_active ? 19 : 6, height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(color: i==_active ? const Color(0xFFB60F29)
                    : Colors.grey.shade300, borderRadius: BorderRadius.circular(8)),
              ),
            ])),
      ]),
    );
  }
}


// V30 manager module: section create/edit/delete, section images, image/video banners.
class BeyteiMarketManagerScreen extends StatefulWidget {
  final String token;
  const BeyteiMarketManagerScreen({super.key, required this.token});
  @override
  State<BeyteiMarketManagerScreen> createState() => _BeyteiMarketManagerScreenState();
}

class _BeyteiMarketManagerScreenState extends State<BeyteiMarketManagerScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _loading = true;
  bool _busy = false;
  int _storeId = 0;
  List<Map<String,dynamic>> _sections = [];
  List<Map<String,dynamic>> _banners = [];

  @override
  void initState() { super.initState(); _load(); }
  Future<Map<String,dynamic>> _request(String method, String endpoint,
      [Map<String,dynamic>? data]) async {
    final uri = Uri.parse('$BEYTEI_URL/wp-json/restaurant-app/v1/$endpoint');
    final headers = {'Authorization':'Bearer ${widget.token}',
      'Content-Type':'application/json'};
    final http.Response response = method == 'GET'
        ? await http.get(uri,headers:headers).timeout(API_TIMEOUT)
        : await http.post(uri,headers:headers,body:jsonEncode(data??{})).timeout(API_TIMEOUT);
    final decoded = jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(decoded is Map ? (decoded['message'] ?? 'خطأ ${response.statusCode}')
          : 'خطأ ${response.statusCode}');
    }
    if (decoded is! Map) throw Exception('استجابة غير صحيحة من السيرفر');
    return Map<String,dynamic>.from(decoded);
  }
  Future<void> _load() async {
    if (mounted) setState(() => _loading=true);
    try {
      final ctx=await _request('GET','manager-context');
      final storeId=int.tryParse(ctx['id'].toString())??0;
      final sections=await ApiService().getSubcategories(storeId,forceRefresh:true);
      final layout=await _request('GET','manager-market-layout');
      if (!mounted) return;
      setState(() {
        _storeId=storeId;
        _sections=sections.whereType<Map>()
            .map((x)=>Map<String,dynamic>.from(x)).toList();
        _banners=(layout['banners'] as List? ?? [])
            .whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList();
        _loading=false;
      });
    } catch(e) {
      if (mounted) { setState(() => _loading=false); _message('$e',error:true); }
    }
  }
  void _message(String value,{bool error=false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(value),
        backgroundColor:error?Colors.red:Colors.green));
  }
  Future<void> _saveSection({Map<String,dynamic>? section}) async {
    final name=TextEditingController(text:section?['name']?.toString()??'');
    final icon=TextEditingController(text:section?['icon']?.toString()??'🛒');
    final order=TextEditingController(text:section?['display_order']?.toString()??'0');
    final description=TextEditingController(text:section?['description']?.toString()??'');
    int parentId = int.tryParse('${section?['parent'] ?? _storeId}') ?? _storeId;
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title:Text(section==null?'إضافة قسم داخل المسواك':'تعديل القسم'),
          content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
            TextField(controller:name,decoration:const InputDecoration(labelText:'اسم القسم (مثلاً: ماركت)')),
            TextField(controller:icon,decoration:const InputDecoration(labelText:'أيقونة القسم')),
            TextField(controller:description,decoration:const InputDecoration(labelText:'الوصف الصغير أسفل العنوان')),
            TextField(controller:order,keyboardType:TextInputType.number,
                decoration:const InputDecoration(labelText:'ترتيب ظهور القسم')),
            DropdownButtonFormField<int>(value: parentId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'القسم الأب'),
                items: [DropdownMenuItem(value:_storeId,child:const Text('المتجر - قسم رئيسي')),
                  for (final c in _sections)
                    if (c['id'] != section?['id'])
                      DropdownMenuItem(value:int.tryParse('${c['id']}')??0,
                          child:Text('${c['name']}',overflow:TextOverflow.ellipsis))],
                onChanged:(value) => setDialog(() => parentId=value??_storeId)),
          ])),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
            FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حفظ'))],
        )));
    if (confirmed!=true) { name.dispose();icon.dispose();order.dispose();description.dispose(); return; }
    try {
      if (!mounted) return;
      setState(()=>_busy=true);
      await _request('POST',section==null?'create-subcategory':'update-subcategory',{
        if(section!=null)'term_id':section['id'],
        'name':name.text.trim(),'icon':icon.text.trim(),
        'description':description.text.trim(), 'parent_id':parentId,
        'display_order':int.tryParse(order.text.trim())??0,
      });
      _message('تم حفظ القسم');
      await _load();
    } catch(e) { _message('$e',error:true); }
    finally { name.dispose();icon.dispose();order.dispose();description.dispose(); if(mounted)setState(()=>_busy=false); }
  }
  Future<void> _deleteSection(Map<String,dynamic> section) async {
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('حذف القسم؟'),
      content:Text('سيتم حذف ${section['name']} فقط إذا كان خالياً من المنتجات والأقسام الفرعية.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
        TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حذف',
            style:TextStyle(color:Colors.red)))],
    ));
    if (confirmed!=true) return;
    try { setState(()=>_busy=true);
    await _request('POST','delete-subcategory',{'term_id':section['id']});
    _message('تم حذف القسم'); await _load();
    } catch(e) { _message('$e',error:true); }
    finally { if(mounted)setState(()=>_busy=false); }
  }
  Future<Map<String,dynamic>> _upload(XFile file) async {
    final bytes=await File(file.path).readAsBytes();
    return _request('POST','manager-market-media',{'base64':base64Encode(bytes)});
  }
  Future<void> _changeSectionImage(Map<String,dynamic> section) async {
    final file=await _picker.pickImage(source:ImageSource.gallery,
        imageQuality:75,maxWidth:1000,maxHeight:1000);
    if(file==null)return;
    try {setState(()=>_busy=true);
    final media=await _upload(file);
    await _request('POST','manager-section-image',{
      'term_id':section['id'],'attachment_id':media['id']});
    _message('تم تغيير صورة القسم');await _load();
    } catch(e) { _message('$e',error:true); }
    finally {if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _saveBanners(List<Map<String,dynamic>> banners) async {
    await _request('POST','manager-market-layout',{'banners':banners});
    if (!mounted)return;
    setState(()=>_banners=banners);
  }
  Future<void> _addBanner(bool video) async {
    final XFile? file=video
        ? await _picker.pickVideo(source:ImageSource.gallery)
        : await _picker.pickImage(source:ImageSource.gallery,
        imageQuality:85,maxWidth:1600,maxHeight:1000);
    if(file==null)return;
    try {setState(()=>_busy=true);
    final media=await _upload(file);
    final next=[..._banners,{'type':video?'video':'image',
      'url':media['url'],'poster':'','title':'',
      'placement':'hero','after_category_id':0}];
    await _saveBanners(next);
    _message(video?'تمت إضافة بنر فيديو':'تمت إضافة بنر صورة');
    } catch(e) {_message('$e',error:true);}
    finally {if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _setBannerPlacement(int index, String placement) async {
    try { setState(()=>_busy=true);
    final next=_banners.map((x) => Map<String,dynamic>.from(x)).toList();
    next[index]['placement']=placement;
    next[index]['after_category_id']=0;
    await _saveBanners(next);
    _message('تم تحديث موقع البنر');
    } catch(e) {_message('$e',error:true);}
    finally {if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _setBannerAfter(int index, int categoryId) async {
    try { setState(()=>_busy=true);
    final next=_banners.map((x) => Map<String,dynamic>.from(x)).toList();
    next[index]['after_category_id']=categoryId;
    await _saveBanners(next);
    _message('تم تحديد القسم الذي يظهر بعده البنر');
    } catch(e) {_message('$e',error:true);}
    finally {if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _deleteBanner(int index) async {
    try {setState(()=>_busy=true);
    final next=[..._banners]..removeAt(index);
    await _saveBanners(next);
    _message('تم حذف البنر من العرض');
    } catch(e) {_message('$e',error:true);}
    finally {if(mounted)setState(()=>_busy=false);}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar:AppBar(title:const Text('إدارة ماركت المسواك'),actions:[
        IconButton(onPressed:_busy?null:_load,icon:const Icon(Icons.refresh))]),
      body:_loading?const Center(child:CircularProgressIndicator())
          :RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.all(14),children:[
        if(_busy)const LinearProgressIndicator(),
        Text('المتجر رقم $_storeId',style:const TextStyle(color:Colors.grey)),
        const SizedBox(height:8),
        Row(children:[const Expanded(child:Text('الأقسام والتصنيفات',
            style:TextStyle(fontSize:17,fontWeight:FontWeight.bold))),
          IconButton(onPressed:_busy?null:()=>_saveSection(),
              icon:const Icon(Icons.add_circle,color:Colors.green))]),
        for (final sec in _sections)
          Card(child:ListTile(
            leading:CircleAvatar(backgroundColor:const Color(0xFFF6EEE4),
                child:Text((sec['icon']??'🛒').toString())),
            title:Text((sec['name']??'').toString()),
            subtitle:Text('ترتيب ${sec['display_order']??0}'),
            trailing:Wrap(spacing:0,children:[
              IconButton(tooltip:'صورة القسم',icon:const Icon(Icons.image_outlined),
                  onPressed:_busy?null:()=>_changeSectionImage(sec)),
              IconButton(tooltip:'تعديل',icon:const Icon(Icons.edit_outlined),
                  onPressed:_busy?null:()=>_saveSection(section:sec)),
              IconButton(tooltip:'حذف',icon:const Icon(Icons.delete_outline,color:Colors.red),
                  onPressed:_busy?null:()=>_deleteSection(sec)),
            ]),
          )),
        const SizedBox(height:22),
        const Text('بنرات العروض',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
        const Text('تظهر الصور والفيديوهات داخل الماركت حسب ترتيبها في هذه القائمة.'),
        const SizedBox(height:8),
        Wrap(spacing:10,children:[
          OutlinedButton.icon(onPressed:(_busy||_banners.length>=12)?null:()=>_addBanner(false),
              icon:const Icon(Icons.image),label:const Text('إضافة صورة')),
          OutlinedButton.icon(onPressed:(_busy||_banners.length>=12)?null:()=>_addBanner(true),
              icon:const Icon(Icons.movie),label:const Text('إضافة فيديو MP4')),
        ]),
        for(var i=0;i<_banners.length;i++)
          Card(child:ListTile(
            leading:Icon(_banners[i]['type']=='video'?Icons.play_circle:Icons.image),
            title:Text(_banners[i]['type']=='video'?'بنر فيديو ${i+1}':'بنر صورة ${i+1}'),
            subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text((_banners[i]['url']??'').toString(),maxLines:1,
                  overflow:TextOverflow.ellipsis),
              Row(children:[
                Expanded(child:DropdownButton<String>(
                    isExpanded:true, value:(_banners[i]['placement']??'hero').toString(),
                    items:const [DropdownMenuItem(value:'hero',child:Text('بنر رئيسي')),
                      DropdownMenuItem(value:'inline',child:Text('بين الأقسام'))],
                    onChanged:_busy?null:(value){if(value!=null)_setBannerPlacement(i,value);})),
                if(_banners[i]['placement']=='inline')
                  Expanded(child:DropdownButton<int>(isExpanded:true,
                      value:int.tryParse('${_banners[i]['after_category_id']??0}')??0,
                      items:[const DropdownMenuItem(value:0,child:Text('تلقائي')),
                        for(final cat in _sections)
                          DropdownMenuItem(value:int.tryParse('${cat['id']}')??0,
                              child:Text('${cat['name']}',overflow:TextOverflow.ellipsis))],
                      onChanged:_busy?null:(value){if(value!=null)_setBannerAfter(i,value);}))
              ]),
            ]),
            trailing:IconButton(icon:const Icon(Icons.delete_outline,color:Colors.red),
                onPressed:_busy?null:()=>_deleteBanner(i)),
          )),
        const SizedBox(height:70),
      ])),
    );
  }
}


// Beytei V31 - Market storefront based on the 60.8s, 384x832 reference video.
// This is a part of the existing Flutter library. Do not add imports here.
// It uses the existing FoodItem, Restaurant, CartProvider and FoodItemBottomSheet.
// Brand-consistent V36 market palette. This is a view-only change; cart prices
// continue to be calculated by CartProvider and the existing checkout server.
class BeyteiMarketPalette {
  static const Color brand=Color(0xFFBB101B);
  static const Color light=Color(0xFFFFF1F1);
}

// The nested market/category routes show the SAME platform cart, not a second cart.
class BeyteiMarketCartSummary extends StatelessWidget {
  final VoidCallback onCart;
  const BeyteiMarketCartSummary({super.key,required this.onCart});
  @override Widget build(BuildContext context) => Consumer<CartProvider>(
    builder:(context,cart,_) {
      if(cart.cartCount==0)return const SizedBox.shrink();
      return SafeArea(top:false,child:Padding(padding:const EdgeInsets.all(10),
        child:FilledButton(onPressed:onCart,
          style:FilledButton.styleFrom(backgroundColor:BeyteiMarketPalette.brand,
              foregroundColor:Colors.white,minimumSize:const Size.fromHeight(48)),
          child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
            Text('${cart.cartCount}',style:const TextStyle(fontWeight:FontWeight.w800)),
            const Text('عرض السلة',style:TextStyle(fontWeight:FontWeight.w800)),
            Text('${NumberFormat('#,###','ar_IQ').format(cart.totalPrice)} د.ع',
                style:const TextStyle(fontWeight:FontWeight.w800)),
          ]),
        ),
      ));
    },
  );
}

class BeyteiVideoMarketStorefront extends StatefulWidget {
  final Restaurant store;
  final int? rootCategoryId;
  final String? headerName;
  final List<FoodItem> products;
  final List<dynamic> categories;
  final List<Map<String, dynamic>> banners;
  final Future<void> Function() onRefresh;
  final VoidCallback onBack;
  final VoidCallback onCart;
  final VoidCallback? onLocationEdit;
  const BeyteiVideoMarketStorefront({super.key, required this.store,
    this.rootCategoryId, this.headerName, this.onLocationEdit,
    required this.products, required this.categories, required this.banners,
    required this.onRefresh, required this.onBack, required this.onCart});
  @override
  State<BeyteiVideoMarketStorefront> createState() => _BeyteiVideoMarketStorefrontState();
}

class _BeyteiVideoMarketStorefrontState extends State<BeyteiVideoMarketStorefront> {
  static const red = BeyteiMarketPalette.brand;
  final _queryController = TextEditingController();
  String _query = '';
  final _scroll = ScrollController();

  @override
  void dispose() { _queryController.dispose(); _scroll.dispose(); super.dispose(); }

  String _normalized(String s) => s.toLowerCase()
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
      .replaceAll(RegExp(r'[أإآٱ]'), 'ا').replaceAll('ة','ه')
      .replaceAll('ى','ي');

  List<Map<String, dynamic>> get _cats => widget.categories.whereType<Map>()
      .map((x) => Map<String, dynamic>.from(x))
      .where((x) => int.tryParse('${x['id']}') != null &&
      (x['parent'] == null || int.tryParse('${x['parent']}') ==
          (widget.rootCategoryId ?? widget.store.id)))
  // A parent with products in its descendants stays visible; a fully empty
  // category (including an empty «ماركت») disappears from the customer UI.
      .where((x) => _productsOf(int.parse('${x['id']}')).isNotEmpty).toList();

  Set<int> _selfAndDescendants(int catId) {
    final ids = <int>{catId};
    var changed = true;
    while (changed) {
      changed = false;
      for (final section in widget.categories.whereType<Map>()) {
        final id = int.tryParse('${section['id']}');
        final parent = int.tryParse('${section['parent']}');
        if (id != null && parent != null && ids.contains(parent) && ids.add(id)) {
          changed = true;
        }
      }
    }
    return ids;
  }

  List<FoodItem> _productsOf(int catId) {
    final ids = _selfAndDescendants(catId);
    return widget.products.where((f) =>
        f.allCategoryIds.any(ids.contains)).toList();
  }

  void _openCategory(Map<String, dynamic> category) {
    final catId = int.tryParse('${category['id']}') ?? 0;
    if (catId <= 0) return;
    final products = _productsOf(catId);
    if (products.isEmpty) return; // Never navigate to an empty category.
    final hasChildren = widget.categories.whereType<Map>().any((child) =>
    int.tryParse('${child['parent']}') == catId);
    final categoryName = '${category['name'] ?? ''}';
    // Opening the Market section displays its OWN full video-style storefront,
    // not the two-column listing intended for a leaf category.
    if ((hasChildren || products.isEmpty) && (categoryName.contains('ماركت') ||
        categoryName.toLowerCase().contains('market') ||
        '${category['slug'] ?? ''}'.toLowerCase().contains('market'))) {
      Navigator.of(context).push(MaterialPageRoute(builder: (nestedContext) =>
          Scaffold(backgroundColor:Colors.white,
            bottomNavigationBar:BeyteiMarketCartSummary(onCart:(){
              Navigator.of(nestedContext).pop();widget.onCart();
            }),
            body:BeyteiVideoMarketStorefront(store: widget.store,
                rootCategoryId: catId, headerName: categoryName,
                products: products, categories: widget.categories,
                banners: widget.banners, onRefresh: widget.onRefresh,
                onLocationEdit: widget.onLocationEdit,
                onBack: () => Navigator.of(nestedContext).pop(),
                onCart:(){Navigator.of(nestedContext).pop();widget.onCart();}),
          )));
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) =>
        BeyteiVideoMarketCategoryPage(name: '${category['name'] ?? 'المنتجات'}',
            products: products, store: widget.store,
            categoryId: catId, allCategories: widget.categories.whereType<Map>()
                .map((x)=>Map<String,dynamic>.from(x)).toList())));
  }

  @override
  Widget build(BuildContext context) {
    final matches = _query.trim().isEmpty ? const <FoodItem>[] : widget.products
        .where((item) => _normalized('${item.name} ${item.description}').contains(_normalized(_query.trim())))
        .toList();
    final cats = _cats;
    final heroBanners = widget.banners.where((b) =>
    (b['placement'] ?? 'hero') == 'hero').toList();
    final inlineBanners = widget.banners.where((b) => b['placement'] == 'inline').toList();
    return Directionality(textDirection: TextDirection.rtl,
      child: RefreshIndicator(onRefresh: widget.onRefresh,
        child: CustomScrollView(controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(), slivers: [
            SliverAppBar(
              pinned: true, backgroundColor: red, foregroundColor: Colors.white,
              surfaceTintColor: red, elevation: 0, scrolledUnderElevation: 0,
              toolbarHeight: 60, automaticallyImplyLeading: false,
              shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(17))),
              leadingWidth: 40,
              leading: IconButton(icon: const Icon(Icons.arrow_forward_rounded, size: 22),
                  onPressed: widget.onBack),
              titleSpacing: 0,
              title: Row(children: [
                ClipOval(child: SizedBox(height: 36, width: 36,
                    child: CachedNetworkImage(imageUrl: widget.store.imageUrl,
                        fit: BoxFit.cover, errorWidget: (_,__,___) =>
                        const ColoredBox(color: Color(0xFFDB4E52),
                            child: Icon(Icons.storefront_rounded, size: 20, color: Colors.white))))),
                const SizedBox(width: 7),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min, children: [
                      Text(widget.headerName ?? widget.store.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white,
                              fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Row(children: [
                        const Icon(Icons.star_rounded, size: 12, color: Colors.white),
                        const SizedBox(width: 3),
                        Text('${widget.store.averageRating.toStringAsFixed(1)} '
                            '(${widget.store.ratingCount})',
                            style: const TextStyle(color: Colors.white, fontSize: 10)),
                        const SizedBox(width: 5),
                        Flexible(child: Text(widget.rootCategoryId != null
                            ? 'أقسام الماركت' : widget.store.storeType == 'market'
                            ? 'المسواك · خضروات وماركت' : 'مرطبات · مواد غذائية',
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 10))),
                        const SizedBox(width: 5),
                        Flexible(child: Text(widget.store.isOpen ? 'مفتوح' : 'مغلق',
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 10))),
                      ]),
                    ])),
              ]),
              actions: [
                Consumer<CartProvider>(builder: (context, cart, _) => IconButton(
                    tooltip: 'سلة منصة بيتي', onPressed: widget.onCart,
                    icon: Badge(isLabelVisible: cart.cartCount > 0,
                        label: Text('${cart.cartCount}'),
                        child: const Icon(Icons.shopping_cart_outlined, size: 22)))),
              ],
              bottom: PreferredSize(preferredSize: const Size.fromHeight(55),
                child: Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 13),
                  child: Container(height: 42,
                    decoration: BoxDecoration(color: Colors.white.withOpacity(.13),
                        borderRadius: BorderRadius.circular(24)),
                    child: Row(children: [
                      const Padding(padding: EdgeInsets.only(right: 12),
                          child: Icon(Icons.search_rounded, color: Colors.white, size: 19)),
                      Expanded(child: TextField(controller: _queryController,
                          onChanged: (s) => setState(() => _query=s),
                          cursorColor: Colors.white,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(isDense: true, border: InputBorder.none,
                              hintText: 'ابحث في ${widget.headerName ?? widget.store.name}',
                              hintStyle: const TextStyle(color: Color(0xFFFFD4D7), fontSize: 13))),
                      ),
                      if (_queryController.text.isNotEmpty)
                        IconButton(icon: const Icon(Icons.close_rounded, size: 18, color: Colors.white),
                            onPressed: () => setState(() {
                              _queryController.clear(); _query='';
                              FocusScope.of(context).unfocus();
                            }))
                      else const Padding(padding: EdgeInsets.only(left: 14),
                          child: Icon(Icons.tune_rounded, color: Colors.white70, size: 19)),
                    ]),
                  ),
                ),
              ),
            ),
            if (widget.onLocationEdit != null)
              SliverToBoxAdapter(child: ValueListenableBuilder<int>(
                valueListenable: DeliveryLocationSession.changes,
                builder: (context, _, __) {
                  final quote = DeliveryLocationSession.quoteFor(widget.store.id);
                  final fee = (quote?['display_fee'] as num?)?.toDouble();
                  return ListTile(
                    dense: true, leading: const Icon(Icons.place_outlined),
                    title: Text(fee == null || fee < 0 ? 'حدد عنوان التوصيل لحساب الأجرة' :
                      fee == 0 ? 'التوصيل مجاني' : 'التوصيل ${NumberFormat('#,###').format(fee)} د.ع'),
                    trailing: const Icon(Icons.edit_location_alt_outlined),
                    onTap: widget.onLocationEdit,
                  );
                },
              )),
            if (!widget.store.isOpen)
              const SliverToBoxAdapter(child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 8, horizontal: 14),
                  child: Text('المتجر مغلق حالياً، يمكنك تصفح المنتجات ولكن لا يمكن تأكيد الطلب',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.red)))),
            if (_query.trim().isNotEmpty) ...[
              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(14),
                  child: Text('${matches.length} نتيجة بحث',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)))),
              SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 11),
                  sliver: SliverGrid(delegate: SliverChildBuilderDelegate((context, i) =>
                      BeyteiVideoMarketTile(food: matches[i], store: widget.store,
                          related: widget.products), childCount: matches.length),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2, childAspectRatio: .72,
                          mainAxisSpacing: 9, crossAxisSpacing: 9))),
            ] else ...[
              if (heroBanners.isNotEmpty)
                SliverToBoxAdapter(child: BeyteiVideoBannerStrip(
                    banners: heroBanners, large: true)),
              if (cats.isNotEmpty) SliverToBoxAdapter(child: _categoryGrid(cats)),
              if (cats.isEmpty && widget.products.isNotEmpty)
                SliverToBoxAdapter(child: _productRail('تسوق المنتجات', widget.products)),
              if (cats.isEmpty && widget.products.isEmpty)
                const SliverToBoxAdapter(child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 55, horizontal: 22),
                    child: Column(children: [
                      Icon(Icons.inventory_2_outlined, size: 52, color: Colors.black26),
                      SizedBox(height: 12),
                      Text('المنتجات والأقسام ستظهر هنا بعد إضافتها من المدير',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black54, fontSize: 13)),
                    ]))),
              for (var i = 0; i < cats.length; i++) ...[
                if (_productsOf(int.parse('${cats[i]['id']}')).isNotEmpty)
                  SliverToBoxAdapter(child: _productRail('${cats[i]['name']}',
                      _productsOf(int.parse('${cats[i]['id']}')),
                      description: '${cats[i]['description'] ?? ''}',
                      special: cats[i]['featured'] == true ||
                          (i == 0 && cats[i]['background_color'] == null),
                      category: cats[i])),
                for (final inline in inlineBanners)
                  if (int.tryParse('${inline['after_category_id'] ?? 0}') ==
                      int.tryParse('${cats[i]['id']}') ||
                      (int.tryParse('${inline['after_category_id'] ?? 0}') == 0 &&
                          i > 0 && (i + 1) % 3 == 0 &&
                          inlineBanners.indexOf(inline) == (((i + 1) ~/ 3 - 1) % inlineBanners.length)))
                    SliverToBoxAdapter(child: BeyteiVideoBannerStrip(
                        banners: [inline], large: true)),
              ],
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 110)),
          ],
        ),
      ),
    );
  }

  Widget _categoryGrid(List<Map<String, dynamic>> cats) => Container(
      color: const Color(0xFFFEFEFE),
      padding: const EdgeInsets.fromLTRB(12, 15, 12, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.symmetric(vertical: 11, horizontal: 6),
            child: Row(children: [
              Icon(Icons.shopping_cart_outlined, size: 17, color: Color(0xFFBF8B2D)),
              SizedBox(width: 7),
              Text('تسوق حسب القسم', style: TextStyle(fontWeight: FontWeight.w800,
                  fontSize: 17, color: Color(0xFF232323))),
            ])),
        GridView.builder(shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero, itemCount: cats.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4, childAspectRatio: .91, mainAxisSpacing: 6, crossAxisSpacing: 5),
            itemBuilder: (_, i) {
              final cat = cats[i];
              final image = '${cat['image_url'] ?? cat['image'] ?? ''}';
              return InkWell(onTap: () => _openCategory(cat), child: Column(children: [
                Container(width: 67, height: 67,
                    decoration: BoxDecoration(color: const Color(0xFFF8EDE2),
                        borderRadius: BorderRadius.circular(13)),
                    clipBehavior: Clip.antiAlias,
                    child: image.isEmpty ? Center(child: Text('${cat['icon'] ?? '🛒'}',
                        style: const TextStyle(fontSize: 27)))
                        : CachedNetworkImage(imageUrl: image, fit: BoxFit.cover,
                        errorWidget: (_,__,___) => const Icon(Icons.storefront_outlined))),
                const SizedBox(height: 4),
                Expanded(child: Text('${cat['name'] ?? ''}', maxLines: 2,
                    overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10, color: Color(0xFF222222), height: 1.1))),
              ]));
            }),
      ]));

  Widget _productRail(String title, List<FoodItem> products,
      {String description = '', bool special = false, Map<String,dynamic>? category}) {
    Color sectionColor = special ? const Color(0xFFFFF4D6) : Colors.white;
    final hex = '${category?['background_color'] ?? ''}'.replaceAll('#', '');
    if (RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(hex)) {
      sectionColor = Color(int.parse('FF$hex', radix: 16));
    }
    return Container(color: sectionColor,
      padding: const EdgeInsets.only(top: 16, bottom: 13),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.fromLTRB(13, 0, 13, 10), child: Row(children: [
          Container(width: 29, height: 29, alignment: Alignment.center,
              decoration: BoxDecoration(color: special ? const Color(0xFFF7DE9F) : const Color(0xFFFFEEEE),
                  borderRadius: BorderRadius.circular(6)),
              child: Text('${category?['icon'] ?? (special ? '🛍️' : '🛒')}',
                  style: const TextStyle(fontSize: 17))),
          const SizedBox(width: 7),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            if (description.isNotEmpty) Text(description, maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, color: Colors.black54)),
          ])),
          if (category != null) TextButton(
              onPressed: () => _openCategory(category),
              child: const Text('عرض الكل', style: TextStyle(fontSize: 11,
                  color: Color(0xFF444444)))),
        ])),
        SizedBox(height: 206,
            child: ListView.separated(padding: const EdgeInsets.symmetric(horizontal: 10),
                scrollDirection: Axis.horizontal, itemCount: products.length,
                separatorBuilder: (_,__) => const SizedBox(width: 6),
                itemBuilder: (_, i) => SizedBox(width: 116,
                    child: BeyteiVideoMarketTile(food: products[i], store: widget.store,
                        related: widget.products, compact: true)))),
      ]),
    );
  }
}

class BeyteiVideoBannerStrip extends StatefulWidget {
  final List<Map<String, dynamic>> banners;
  final bool large;
  const BeyteiVideoBannerStrip({super.key, required this.banners, this.large = false});
  @override State<BeyteiVideoBannerStrip> createState() => _BeyteiVideoBannerStripState();
}
class _BeyteiVideoBannerStripState extends State<BeyteiVideoBannerStrip> {
  int index = 0;
  @override Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(13, 16, 13, 0),
        child: ClipRRect(borderRadius: BorderRadius.circular(10),
            child: SizedBox(height: widget.large ? 192 : 145,
              child: PageView.builder(itemCount: widget.banners.length,
                  onPageChanged: (v) => setState(() => index=v),
                  itemBuilder: (_, i) {
                    final data = widget.banners[i];
                    final url = '${data['url'] ?? ''}';
                    return data['type'] == 'video'
                        ? BeyteiMarketBannerVideo(key: ValueKey(url), videoUrl: url,
                        poster: '${data['poster'] ?? ''}')
                        : CachedNetworkImage(imageUrl: url, fit: BoxFit.cover,
                        errorWidget: (_,__,___) => Container(color: const Color(0xFFBA151C),
                            alignment: Alignment.center, child: Text('${data['title'] ?? 'عروض المسواك'}',
                                style: const TextStyle(color: Colors.white,
                                    fontWeight: FontWeight.w800, fontSize: 18))));
                  }),
            ))),
    if (widget.banners.length > 1) Padding(padding: const EdgeInsets.only(top: 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i=0;i<widget.banners.length;i++) Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              height: 5, width: index==i?18:5,
              decoration: BoxDecoration(color: index==i ? BeyteiMarketPalette.brand :
              Colors.grey.shade300, borderRadius: BorderRadius.circular(8))),
        ])),
  ]);
}

class BeyteiVideoMarketTile extends StatelessWidget {
  final FoodItem food;
  final Restaurant store;
  final List<FoodItem> related;
  final bool compact;
  const BeyteiVideoMarketTile({super.key, required this.food,
    required this.store, required this.related, this.compact = false});
  void _show(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (_) =>
        BeyteiVideoMarketProductPage(food: food, store: store, related: related)));
  }
  void _add(BuildContext context) {
    if (!food.isDeliverable || !food.canBuyAtThisTime || !store.isOpen) return;
    if (food.isSoldByWeight || food.hasMenuOptions) { _show(context); return; }
    Provider.of<CartProvider>(context, listen: false).addToCart(food.copyWith(quantity: 1), context);
  }
  @override Widget build(BuildContext context) {
    final valid = food.isDeliverable && food.canBuyAtThisTime && store.isOpen;
    return InkWell(onTap: () => _show(context),
        child: Container(color: Colors.white, child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(flex: 6, child: Stack(children: [
            Positioned.fill(child: CachedNetworkImage(imageUrl: food.imageUrl,
                fit: BoxFit.contain,
                errorWidget: (_,__,___) => Container(color: const Color(0xFFF1E8E0),
                    child: const Icon(Icons.shopping_basket_outlined, color: Colors.black26)))),
            if (food.hasIndividualSale) Positioned(top: 1, right: 2,
                child: Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    decoration: BoxDecoration(color: const Color(0xFF238152),
                        borderRadius: BorderRadius.circular(3)),
                    child: const Text('عرض', style: TextStyle(fontSize: 8, color: Colors.white)))),
            if (!valid) Positioned.fill(child: ColoredBox(
                color: Color(0x88FFFFFF),
                child: Center(child: Text(store.isOpen ? 'غير متوفر' : 'مغلق',
                    style: const TextStyle(fontSize: 11, color: Colors.red))))),
            Positioned(bottom: 3, left: 4, child: InkWell(onTap: valid ? () => _add(context) : null,
                child: Container(width: 28, height: 28,
                    decoration: const BoxDecoration(color: BeyteiMarketPalette.brand,
                        shape: BoxShape.circle),
                    child: const Icon(Icons.add, color: Colors.white, size: 17)))),
          ])),
          Expanded(flex: 4, child: Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 3),
              child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Text(food.name, maxLines: 2, textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: compact ? 10.5 : 12.0, height: 1.15,
                        fontWeight: FontWeight.w600, color: const Color(0xFF292929))),
                const SizedBox(height: 4),
                Text(food.formattedPrice, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                        color: BeyteiMarketPalette.brand)),
              ]))),
        ])));
  }
}

class BeyteiVideoMarketCategoryPage extends StatefulWidget {
  final String name; final Restaurant store; final List<FoodItem> products;
  final int categoryId; final List<Map<String,dynamic>> allCategories;
  const BeyteiVideoMarketCategoryPage({super.key, required this.name,
    required this.store, required this.products, required this.categoryId,
    required this.allCategories});
  @override State<BeyteiVideoMarketCategoryPage> createState() => _BeyteiVideoMarketCategoryPageState();
}
class _BeyteiVideoMarketCategoryPageState extends State<BeyteiVideoMarketCategoryPage> {
  final ctrl = TextEditingController(); String query=''; int filterId=0;
  @override void dispose() { ctrl.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final shown = widget.products.where((x) =>
    (filterId == 0 || x.allCategoryIds.contains(filterId)) &&
        (query.isEmpty || x.name.toLowerCase().contains(query.toLowerCase())))
        .toList();
    final nested = widget.allCategories.where((c) =>
    int.tryParse('${c['parent'] ?? 0}') == widget.categoryId).toList();
    return Directionality(textDirection: TextDirection.rtl,
        child: Scaffold(backgroundColor: Colors.white,
            bottomNavigationBar:BeyteiMarketCartSummary(onCart:()=>Navigator.push(
                context,MaterialPageRoute(builder:(_)=>const CartScreen()))),
            appBar: AppBar(centerTitle: true, backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF222222), elevation: 0,
                title: Text(widget.name, style: const TextStyle(fontSize: 16,
                    fontWeight: FontWeight.w800))),
            body: Column(children: [
              SizedBox(height: 50, child: ListView(scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  children: [
                    ChoiceChip(selected: filterId==0,
                        selectedColor: BeyteiMarketPalette.brand,
                        label: Text('الكل', style: TextStyle(fontSize: 11,
                            color: filterId==0 ? Colors.white : Colors.black87)),
                        onSelected: (_) => setState(() => filterId=0)),
                    for (final c in nested) ...[
                      const SizedBox(width: 6),
                      ChoiceChip(selected: filterId==int.tryParse('${c['id']}'),
                          selectedColor: BeyteiMarketPalette.brand,
                          label: Text('${c['name']}', style: TextStyle(fontSize: 11,
                              color: filterId==int.tryParse('${c['id']}') ? Colors.white : Colors.black87)),
                          onSelected: (_) => setState(() => filterId=int.tryParse('${c['id']}') ?? 0)),
                    ],
                  ])),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: TextField(
                  controller: ctrl, onChanged: (s) => setState(() => query=s),
                  decoration: InputDecoration(isDense: true, hintText: 'ابحث في ${widget.name}',
                      prefixIcon: const Icon(Icons.search, size: 19),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(20))))),
              const SizedBox(height: 8),
              Expanded(child: shown.isEmpty
                  ? const Center(child: Padding(padding: EdgeInsets.all(24),
                  child: Text('لا توجد منتجات في هذا التصنيف حالياً',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54))))
                  : GridView.builder(padding: const EdgeInsets.all(11),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2, childAspectRatio: .76,
                      mainAxisSpacing: 10, crossAxisSpacing: 10),
                  itemCount: shown.length,
                  itemBuilder: (_,i) => BeyteiVideoMarketTile(food: shown[i],
                      store: widget.store, related: widget.products))),
            ])));
  }
}

class BeyteiVideoMarketProductPage extends StatefulWidget {
  final FoodItem food; final Restaurant store; final List<FoodItem> related;
  const BeyteiVideoMarketProductPage({super.key, required this.food,
    required this.store, required this.related});
  @override State<BeyteiVideoMarketProductPage> createState() => _BeyteiVideoMarketProductPageState();
}
class _BeyteiVideoMarketProductPageState extends State<BeyteiVideoMarketProductPage> {
  int count = 1;
  void _addSelectedProduct(BuildContext context) {
    final food=widget.food;
    if(food.isSoldByWeight || food.hasMenuOptions) {
      showModalBottomSheet(context:context,isScrollControlled:true,
          backgroundColor:Colors.transparent,
          builder:(_)=>FoodItemBottomSheet(foodItem:food,isMarket:true,
              initialQuantity:count));
      return;
    }
    Provider.of<CartProvider>(context,listen:false).addToCart(
        food.copyWith(quantity:1),context,quantity:count);
  }
  @override Widget build(BuildContext context) {
    final food = widget.food;
    final related = widget.related.where((f)=>f.id!=food.id).toList()
      ..sort((a,b) {
        final aSame=a.allCategoryIds.any(food.allCategoryIds.contains)?0:1;
        final bSame=b.allCategoryIds.any(food.allCategoryIds.contains)?0:1;
        return aSame.compareTo(bSame);
      });
    if(related.length>12) related.removeRange(12,related.length);
    final available = widget.store.isOpen && food.isDeliverable && food.canBuyAtThisTime;
    return Directionality(textDirection: TextDirection.rtl,
        child: Scaffold(backgroundColor: Colors.white,
            body: SafeArea(child: Column(children: [
              Expanded(child: ListView(children: [
                Stack(children: [
                  SizedBox(height: MediaQuery.of(context).size.width * .96,
                      width: double.infinity,
                      child: CachedNetworkImage(imageUrl: food.imageUrl, fit: BoxFit.contain,
                          errorWidget: (_,__,___) => const Icon(Icons.image_outlined, size: 75))),
                  Positioned(top: 12, right: 12, child: _circle(Icons.arrow_forward_rounded,
                          () => Navigator.pop(context))),
                  Positioned(top: 12, left: 12, child: _circle(Icons.shopping_cart_outlined,
                          () => Navigator.push(context, MaterialPageRoute(
                          builder: (_) => const CartScreen())))),
                ]),
                const SizedBox(height: 17),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 15),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(food.name, style: const TextStyle(fontSize: 24,
                          color: Color(0xFF202020), fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text(food.formattedPrice, style: const TextStyle(fontSize: 21,
                          fontWeight: FontWeight.w800, color: BeyteiMarketPalette.brand)),
                      const SizedBox(height: 8),
                      Text('من ${widget.store.name}',
                          style: const TextStyle(color: Colors.black54, fontSize: 12)),
                      if (food.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(food.description, style: const TextStyle(
                            fontSize: 13, color: Colors.black54, height: 1.45)),
                      ],
                    ])),
                const SizedBox(height: 18), const Divider(height: 1),
                if (related.isNotEmpty) ...[
                  const Padding(padding: EdgeInsets.fromLTRB(13, 17, 13, 10),
                      child: Text('عادةً ما يتم شراؤها مع',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                  SizedBox(height: 200, child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      scrollDirection: Axis.horizontal, itemCount: related.length,
                      separatorBuilder: (_,__) => const SizedBox(width: 5),
                      itemBuilder: (_,i) => SizedBox(width: 115, child: BeyteiVideoMarketTile(
                          food: related[i], store: widget.store, related: widget.related,
                          compact: true)))),
                ],
              ])),
              Container(color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
                  child: Row(children: [
                    Expanded(flex: 3, child: ElevatedButton(
                        onPressed: available ? () => _addSelectedProduct(context) : null,
                        style: ElevatedButton.styleFrom(backgroundColor: BeyteiMarketPalette.brand,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 46),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                        child: Text(food.isSoldByWeight || food.hasMenuOptions
                            ? 'اختيار الوزن والإضافات'
                            : 'إضافة · ${NumberFormat('#,###', 'ar_IQ').format(food.finalPrice*count)} د.ع',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)))),
                    const SizedBox(width: 9),
                    Container(width: 118, height: 46,
                        decoration: BoxDecoration(color: const Color(0xFFF0F0F0),
                            borderRadius: BorderRadius.circular(9)),
                        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                          IconButton(onPressed: count < 99 ? () => setState(() => count++) : null,
                              icon: const Icon(Icons.add, size: 17)),
                          Text('$count', style: const TextStyle(fontWeight: FontWeight.w800)),
                          IconButton(onPressed: count > 1 ? () => setState(() => count--) : null,
                              icon: const Icon(Icons.remove, size: 17)),
                        ])),
                  ])),
              BeyteiMarketCartSummary(onCart:()=>Navigator.push(context,
                  MaterialPageRoute(builder:(_)=>const CartScreen()))),
            ]))));
  }
  Widget _circle(IconData icon, VoidCallback onTap) => InkWell(onTap: onTap,
      child: Container(width: 42, height: 42,
          decoration: const BoxDecoration(color: Color(0xAE303030), shape: BoxShape.circle),
          child: Icon(icon, color: Colors.white, size: 21)));
}
