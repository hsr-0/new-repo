import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import '../../../../../data/controller/home/home_controller.dart';

/// Approximate, anonymous vehicles available around the visible map.
class NearbyTaxiPins {
  Timer? _timer;
  bool _busy = false;
  bool _disposed = false;
  final _pins = <ml.Symbol>[];

  Future<void> start(ml.MapLibreMapController map, ml.LatLng initialCenter) async {
    _timer?.cancel();
    try {
      for (final type in ['car','tuktuk']) {
        final asset = await rootBundle.load('assets/images/$type.png');
        if (_disposed) return;
        await map.addImage('${type}_icon', asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes));
      }
      if (_disposed) return;
      unawaited(_refresh(map, initialCenter));
      _timer = Timer.periodic(const Duration(seconds: 20), (_) => _refresh(map, initialCenter));
    } catch (e) { debugPrint('Taxi vehicle icons unavailable: $e'); }
  }

  Future<void> _refresh(ml.MapLibreMapController map, ml.LatLng initialCenter) async {
    if (_busy || _disposed) return;
    _busy = true;
    try {
      final center = map.cameraPosition?.target ?? initialCenter;
      final home = Get.find<HomeController>();
      final pins = await home.fetchNearbyDrivers(center.latitude, center.longitude);
      if (_disposed) return;
      for (final symbol in _pins) {
        await map.removeSymbol(symbol);
      }
      _pins.clear();
      for (final pin in pins.whereType<Map>()) {
        if (_disposed) return;
        final lat = double.tryParse(pin['lat'].toString());
        final lng = double.tryParse(pin['lng'].toString());
        if (lat == null || lng == null) continue;
        _pins.add(await map.addSymbol(ml.SymbolOptions(
          geometry: ml.LatLng(lat, lng), iconSize: 0.45,
          iconImage: pin['vehicle_type'] == 'tuktuk' ? 'tuktuk_icon' : 'car_icon',
        )));
      }
    } catch (e) {
      debugPrint('Nearby vehicles unavailable: $e');
    } finally { _busy = false; }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
  }
}
