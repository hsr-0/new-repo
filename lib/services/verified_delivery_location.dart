import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A destination is a measured GPS fix or a pin confirmed by the customer.
/// Never manufacture GPS accuracy or use a pricing timestamp as a fix time.
class VerifiedDeliveryLocation {
  static const maxGpsAge = Duration(seconds: 60);
  static const maxAccuracyMeters = 50.0;
  static const movementReviewMeters = 50.0;
  static const majorMovementMeters = 150.0;
  final double latitude;
  final double longitude;
  final DateTime capturedAt;
  final double? accuracyMeters;
  final bool isManual;

  const VerifiedDeliveryLocation._(
    this.latitude, this.longitude, this.capturedAt,
    this.accuracyMeters, this.isManual,
  );

  String get source => isManual ? 'manual_map' : 'auto_gps';

  static bool validCoordinates(double lat, double lng) =>
      lat.isFinite && lng.isFinite &&
      lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180 &&
      lat != 0 && lng != 0;

  static VerifiedDeliveryLocation? fromGps(Position? p, {DateTime? now}) {
    if (p == null) return null;
    final fix = VerifiedDeliveryLocation._(
      p.latitude, p.longitude, p.timestamp, p.accuracy, false,
    );
    return fix.isUsableAt(now ?? DateTime.now()) ? fix : null;
  }

  static VerifiedDeliveryLocation? confirmedPin(
      double lat, double lng, {DateTime? now}) {
    if (!validCoordinates(lat, lng)) return null;
    return VerifiedDeliveryLocation._(
      lat, lng, now ?? DateTime.now(), null, true,
    );
  }

  bool isUsableAt(DateTime now) {
    if (!validCoordinates(latitude, longitude)) return false;
    if (isManual) return true;
    final a = accuracyMeters;
    final age = now.difference(capturedAt);
    return a != null && a.isFinite && a > 0 &&
        a <= maxAccuracyMeters && !age.isNegative && age <= maxGpsAge;
  }

  double distanceTo(VerifiedDeliveryLocation other) =>
      Geolocator.distanceBetween(latitude, longitude,
          other.latitude, other.longitude);

  Map<String, dynamic> toSavedPin() => {
    'lat': latitude, 'lng': longitude, 'confirmed_at': capturedAt.toUtc().toIso8601String(),
  };

  static VerifiedDeliveryLocation? readSavedPin(Object? raw) {
    if (raw is! Map) return null;
    final lat = (raw['lat'] is num) ? (raw['lat'] as num).toDouble() : null;
    final lng = (raw['lng'] is num) ? (raw['lng'] as num).toDouble() : null;
    final stamp = DateTime.tryParse(raw['confirmed_at']?.toString() ?? '');
    if (lat == null || lng == null || stamp == null ||
        stamp.isAfter(DateTime.now().add(const Duration(minutes: 1)))) return null;
    return confirmedPin(lat, lng, now: stamp);
  }

  // Compatibility with the first patch. All live callers now use one session.
  static Future<VerifiedDeliveryLocation?> capture({bool requestPermission = false}) async {
    if (requestPermission) {
      try {
        if (await Geolocator.checkPermission() == LocationPermission.denied) {
          await Geolocator.requestPermission();
        }
      } catch (_) { return null; }
    }
    return DeliveryLocationSession.measure(force: true);
  }
}

/// One foreground session for sections, menus, cart and checkout.
/// Only manually confirmed addresses are restored from disk. Automatic fixes
/// and quotes live in memory; an old shared_preferences GPS fix is never trusted.
class DeliveryLocationSession {
  static final changes = ValueNotifier<int>(0);
  static VerifiedDeliveryLocation? _selected;
  static VerifiedDeliveryLocation? lastDevice;
  static Position? _lastMapHint;
  static Position? get lastMapHint {
    final hint = _lastMapHint;
    if (hint == null) return null;
    final age = DateTime.now().difference(hint.timestamp);
    return !age.isNegative && age <= VerifiedDeliveryLocation.maxGpsAge ? hint : null;
  }
  static Future<VerifiedDeliveryLocation?>? _measuring;
  static Future<void>? _loading;
  static int? _area;
  static int _revision = 0;
  static bool _locked = false;
  static final Map<int, Map<String, dynamic>> _quotes = {};
  static Map<String, VerifiedDeliveryLocation> _saved = {};
  static Future<void> _writes = Future<void>.value();

  static VerifiedDeliveryLocation? get selected => _selected;
  static bool get priceLocked => _locked;
  static Map<String, VerifiedDeliveryLocation> get savedAddresses =>
      Map.unmodifiable(_saved);

  static bool hasPermission(LocationPermission permission) =>
      permission == LocationPermission.always ||
      permission == LocationPermission.whileInUse;

  static void _notify() => changes.value++;
  static String _key(int area) => 'beytei_confirmed_addresses_v2_$area';
  static String _activeKey(int area) => 'beytei_active_address_v2_$area';

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final area = prefs.getInt('selectedAreaId') ?? 0;
    if (_area == area && _loading == null) return;
    if (_loading != null) {
      await _loading;
      if (_area == area) return;
    }
    final generation = ++_revision;
    final task = _loadArea(prefs, area, generation);
    _loading = task;
    try {
      await task;
    } finally {
      if (identical(_loading, task)) _loading = null;
    }
  }

  static Future<void> _loadArea(SharedPreferences prefs, int area, int generation) async {
    final saved = <String, VerifiedDeliveryLocation>{};
    try {
      final raw = jsonDecode(prefs.getString(_key(area)) ?? '{}');
      if (raw is Map) {
        for (final name in const ['last', 'home', 'work']) {
          final pin = VerifiedDeliveryLocation.readSavedPin(raw[name]);
          if (pin != null) saved[name] = pin;
        }
      }
    } catch (_) {}
    if (generation != _revision) return;
    final previous = _selected;
    final previousArea = _area;
    // A GPS fix from this process is useful when the customer first selects a
    // city. A named address from a different city is not silently reused.
    _area = area;
    _saved = saved;
    _selected = saved[prefs.getString(_activeKey(area))] ??
        (previous != null && previous.isUsableAt(DateTime.now()) &&
            (!previous.isManual || (previousArea == 0 && area > 0)) ? previous : null);
    _locked = false;
    _quotes.clear();
    if (_selected?.isManual == true && previousArea == 0 && area > 0 &&
        !saved.containsKey(prefs.getString(_activeKey(area)))) {
      // The pin was confirmed before the customer chose their first city.
      saved['last'] = _selected!;
      final data = Map<String, dynamic>.fromEntries(
          saved.entries.map((e) => MapEntry(e.key, e.value.toSavedPin())));
      try {
        await prefs.setString(_key(area), jsonEncode(data));
        await prefs.setString(_activeKey(area), 'last');
      } catch (_) {}
    }
    _notify();
  }

  static Future<VerifiedDeliveryLocation?> measure({bool force = false}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled() ||
          !hasPermission(await Geolocator.checkPermission())) return null;
      if (!force && lastDevice?.isUsableAt(DateTime.now()) == true) {
        return lastDevice;
      }
      if (_measuring != null) return await _measuring;
      final task = _measureNew();
      _measuring = task;
      try {
        return await task;
      } finally {
        if (identical(_measuring, task)) _measuring = null;
      }
    } catch (_) { return null; }
  }

  static Future<VerifiedDeliveryLocation?> _measureNew() async {
    try {
      final start = DateTime.now();
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      ).timeout(const Duration(seconds: 13));
      final age = DateTime.now().difference(p.timestamp);
      if (!age.isNegative && age <= VerifiedDeliveryLocation.maxGpsAge &&
          VerifiedDeliveryLocation.validCoordinates(p.latitude, p.longitude) &&
          p.accuracy.isFinite && p.accuracy > 0) {
        _lastMapHint = p;
      }
      // A platform provider may return a cached fix. Reject an old timestamp
      // instead of changing it to the time when the result was received.
      if (p.timestamp.isBefore(start.subtract(const Duration(seconds: 10)))) {
        return null;
      }
      final fix = VerifiedDeliveryLocation.fromGps(p);
      if (fix != null) {
        lastDevice = fix;
        _notify();
      }
      return fix;
    } catch (_) { return null; }
  }

  static Future<void> select(VerifiedDeliveryLocation fix, {String label = 'last'}) async {
    if (!fix.isUsableAt(DateTime.now())) return;
    await load();
    final area = _area ?? 0;
    ++_revision;
    _selected = fix;
    _quotes.clear();
    if (fix.isManual) _saved[label] = fix;
    final saved = Map<String, dynamic>.fromEntries(
      _saved.entries.map((e) => MapEntry(e.key, e.value.toSavedPin())),
    );
    _notify();
    // Serialize compatibility writes so a late GPS result cannot overwrite a
    // map selection. The new flow never reads those legacy GPS keys as proof.
    final write = _writes.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(area), jsonEncode(saved));
      if (fix.isManual) {
        await prefs.setString(_activeKey(area), label);
      } else {
        await prefs.remove(_activeKey(area));
      }
      await prefs.setDouble('shared_user_latitude', fix.latitude);
      await prefs.setDouble('shared_user_longitude', fix.longitude);
      await prefs.setString('shared_location_source', fix.source);
      await prefs.setInt('shared_location_timestamp', fix.capturedAt.millisecondsSinceEpoch);
      if (area > 0) await prefs.setInt('shared_area_id', area);
    });
    _writes = write.catchError((Object _) {});
    try { await write; } catch (_) {
      // The in-memory destination remains usable; do not crash on storage errors.
    }
  }

  static Future<VerifiedDeliveryLocation?> chooseSaved(String label) async {
    await load();
    final fix = _saved[label];
    if (fix != null) await select(fix, label: label);
    return fix;
  }

  static Future<VerifiedDeliveryLocation?> saveSelectedAs(String label) async {
    await load();
    final current = selected;
    if (current == null || !current.isUsableAt(DateTime.now())) return null;
    final pin = VerifiedDeliveryLocation.confirmedPin(current.latitude, current.longitude);
    if (pin != null) await select(pin, label: label);
    return pin;
  }

  /// Called from the home screen / app resume. A measurement is independent
  /// of the selected delivery address and never replaces a confirmed pin.
  static Future<VerifiedDeliveryLocation?> warmUp({bool follow = false, bool force = false}) async {
    await load();
    final revision = _revision;
    final fix = await measure(force: force);
    if (fix != null && revision == _revision &&
        (_selected == null || (follow && !_locked && _selected?.isManual != true))) {
      await select(fix);
    }
    return fix;
  }

  static Future<void> clearSelection() async {
    await load();
    final area = _area ?? 0;
    ++_revision;
    _selected = null;
    lastDevice = null;
    _lastMapHint = null;
    _quotes.clear();
    _locked = false;
    _notify();
    final write = _writes.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_activeKey(area));
      for (final key in const ['shared_user_latitude', 'shared_user_longitude',
        'shared_location_source', 'shared_location_timestamp']) {
        await prefs.remove(key);
      }
    });
    _writes = write.catchError((Object _) {});
    try { await write; } catch (_) {}
  }

  static void lockQuote() { _locked = true; }
  static void releasePriceLock() {
    _locked = false;
    _quotes.clear();
    _notify();
  }

  static void saveQuote(int restaurantId, Map<String, dynamic> quote) {
    _quotes[restaurantId] = Map<String, dynamic>.from(quote);
    _locked = true;
    _notify();
  }

  static Map<String, dynamic>? quoteFor(int restaurantId) {
    final q = _quotes[restaurantId];
    final fix = _selected;
    if (q == null || fix == null ||
        q['area_id'] != _area || q['lat'] != fix.latitude ||
        q['lng'] != fix.longitude) return null;
    return Map<String, dynamic>.from(q);
  }
}

enum DeliveryGpsAction { acquired, map, settings, cancelled }

class DeliveryGpsResult {
  final DeliveryGpsAction action;
  final VerifiedDeliveryLocation? fix;
  const DeliveryGpsResult(this.action, [this.fix]);
}

/// All explicit GPS buttons use the same recoverable permission dialog.
/// Silent location acquisition never requests permission or opens settings.
class DeliveryLocationUi {
  static Future<DeliveryGpsResult> requestCurrent(
    BuildContext context, {required VoidCallback onSettings,
      bool allowMap = true, bool requestPermission = true}
  ) async {
    String message = 'تعذّر تحديد موقع دقيق. يمكنك تحديد عنوانك من الخريطة.';
    bool gpsDisabled = false;
    try {
      gpsDisabled = !await Geolocator.isLocationServiceEnabled();
      if (gpsDisabled) {
        message = 'خدمة الموقع متوقفة. فعّل الموقع من الإعدادات ثم ارجع لإكمال طلبك.';
      } else {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied && requestPermission) {
          final prefs = await SharedPreferences.getInstance();
          const askedKey = 'beytei_location_prompted_once_v2';
          if (prefs.getBool(askedKey) != true) {
            await prefs.setBool(askedKey, true);
            permission = await Geolocator.requestPermission();
          }
        }
        if (!DeliveryLocationSession.hasPermission(permission)) {
          message = 'لم تسمح لمنصة بيتي باستخدام الموقع. افتح الإعدادات واختر السماح أثناء استخدام التطبيق، أو حدد عنوانك يدوياً.';
        } else {
          final fix = await DeliveryLocationSession.measure(force: true);
          if (fix != null) return DeliveryGpsResult(DeliveryGpsAction.acquired, fix);
          message = 'لم نحصل على موقع دقيق الآن. فعّل الموقع الدقيق إن كان متاحاً أو اختر عنوانك من الخريطة. يمكنك متابعة التصفح.';
        }
      }
    } catch (_) {
      message = 'تعذّر الوصول إلى موقع الهاتف. يمكنك فتح الإعدادات أو تحديد العنوان يدوياً.';
    }
    if (!context.mounted) return const DeliveryGpsResult(DeliveryGpsAction.cancelled);
    final action = await showDialog<DeliveryGpsAction>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تحديد موقع التوصيل'),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, DeliveryGpsAction.cancelled),
              child: const Text('لاحقاً')),
          TextButton(onPressed: () => Navigator.pop(ctx, DeliveryGpsAction.map),
              child: Text(allowMap ? 'من الخريطة' : 'تحديد يدوي')),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, DeliveryGpsAction.settings),
            icon: const Icon(Icons.settings_outlined),
            label: const Text('فتح الإعدادات'),
          ),
        ],
      ),
    );
    if (!context.mounted) return const DeliveryGpsResult(DeliveryGpsAction.cancelled);
    if (action == DeliveryGpsAction.settings) {
      onSettings();
      bool opened = false;
      try {
        opened = gpsDisabled ? await Geolocator.openLocationSettings()
            : await Geolocator.openAppSettings();
      } catch (_) {}
      if (!opened && context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
          content: Text('افتح إعدادات الهاتف ← التطبيقات ← منصة بيتي ← الأذونات ← الموقع.'),
        ));
      }
      return DeliveryGpsResult(opened ? DeliveryGpsAction.settings : DeliveryGpsAction.cancelled);
    }
    return DeliveryGpsResult(action ?? DeliveryGpsAction.cancelled);
  }

  static String addressLabel(String key) {
    switch (key) {
      case 'home': return 'المنزل';
      case 'work': return 'العمل';
      default: return 'آخر عنوان محفوظ';
    }
  }

  /// No login is needed. Named pins are local to this device and selected city.
  static Future<String?> chooseAddress(BuildContext context) async {
    await DeliveryLocationSession.load();
    if (!context.mounted) return null;
    final addresses = DeliveryLocationSession.savedAddresses;
    final active = DeliveryLocationSession.selected;
    return showDialog<String>(context: context, builder: (ctx) => SimpleDialog(
      title: const Text('وين نوصلك طلبك؟'),
      children: [
        for (final key in const ['home', 'work', 'last'])
          if (addresses.containsKey(key))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'saved:$key'),
              child: Row(children: [
                Icon(key == 'home' ? Icons.home_outlined :
                    key == 'work' ? Icons.work_outline : Icons.place_outlined),
                const SizedBox(width: 10), Expanded(child: Text(addressLabel(key))),
              ]),
            ),
        SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'gps'),
          child: const Row(children: [
            Icon(Icons.my_location), SizedBox(width: 10),
            Expanded(child: Text('استخدم موقعي الحالي')),
          ])),
        SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'map'),
          child: const Row(children: [
            Icon(Icons.map_outlined), SizedBox(width: 10),
            Expanded(child: Text('حدد العنوان من الخريطة')),
          ])),
        if (active != null && active.isUsableAt(DateTime.now())) ...[
          const Divider(),
          for (final key in const ['home', 'work'])
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'name:$key'),
                child: Text('حفظ عنوان التوصيل باسم ${addressLabel(key)}')),
        ],
        SimpleDialogOption(onPressed: () => Navigator.pop(ctx),
          child: const Text('متابعة التصفح')),
      ],
    ));
  }

  /// An automatically priced destination is not silently replaced after
  /// meaningful movement. The previous point may be explicitly confirmed.
  static Future<String?> reviewMovement(BuildContext context, {
    required VerifiedDeliveryLocation previous,
    VerifiedDeliveryLocation? current,
  }) async {
    if (!context.mounted) return null;
    final meters = current == null ? null : previous.distanceTo(current).round();
    final distance = meters == null ? '' :
        meters >= 1000 ? '${(meters / 1000).toStringAsFixed(1)} كم' : '$meters متر';
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(current == null ? 'تأكيد عنوان التوصيل' : 'هل تغير موقعك؟'),
        content: Text(current == null
            ? 'تعذّر التحقق من GPS الآن. اختر تأكيد العنوان من الخريطة أو حاول لاحقاً.'
            : 'موقع الهاتف يختلف عن عنوان التوصيل بمقدار $distance تقريباً. اختر العنوان المطلوب وسنحسب أجرته.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'map'),
              child: const Text('تأكيد العنوان من الخريطة')),
          if (current != null)
            FilledButton(onPressed: () => Navigator.pop(ctx, 'current'),
                child: const Text('استخدم موقعي الحالي')),
          TextButton(onPressed: () => Navigator.pop(ctx),
              child: const Text('لاحقاً')),
        ],
      ),
    );
  }
}
