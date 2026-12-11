import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import '../../../../core/utils/my_color.dart';
import '../../../../core/utils/my_icons.dart';
import '../../../../data/controller/map/ride_map_controller.dart';

class PolyLineMapScreen extends StatefulWidget {
  const PolyLineMapScreen({super.key});

  @override
  State<PolyLineMapScreen> createState() => _PolyLineMapScreenState();
}

class _PolyLineMapScreenState extends State<PolyLineMapScreen> with TickerProviderStateMixin {
  ml.MapLibreMapController? _freeMapController;
  bool isFreeMapStyleLoaded = false;

  ml.Line? _routeLine;
  ml.Symbol? _pickupMarker;
  ml.Symbol? _destMarker;

  ml.Symbol? _driver;
  bool _drawing = false;
  bool _dirty = false;
  List? _drawnRoute;
  bool _fitOnce = false;
  bool _showedDriver = false;

  Future<void> _loadMapLibreIcons() async {
    if (_freeMapController == null) return;
    final ByteData pickupBytes = await rootBundle.load(MyIcons.mapMarkerPickUpIcon);
    await _freeMapController!.addImage('pickup_icon', pickupBytes.buffer.asUint8List());
    final ByteData destBytes = await rootBundle.load(MyIcons.mapMarkerIcon);
    await _freeMapController!.addImage('dest_icon', destBytes.buffer.asUint8List());

    // 🔥 احتياطي: تحميل أيقونات السائق هنا أيضاً لضمان عدم فشل الرسم
    try {
      final ByteData carBytes = await rootBundle.load('assets/images/car.png');
      await _freeMapController!.addImage('car_icon', carBytes.buffer.asUint8List());
      final ByteData tuktukBytes = await rootBundle.load('assets/images/tuktuk.png');
      await _freeMapController!.addImage('tuktuk_icon', tuktukBytes.buffer.asUint8List());
    } catch (e) {
      print('⚠️ Error loading driver icons in PolyLineMapScreen: $e');
    }
  }

  Future<void> _updateMapUI(RideMapController controller) async {
    final map = _freeMapController;
    if (!mounted || map == null || !isFreeMapStyleLoaded) return;
    if (_drawing) { _dirty = true; return; }
    _drawing = true;
    try {
      do {
        _dirty = false;
        final points = controller.polylineCoordinates;
        if (!identical(_drawnRoute, points) && points.length >= 2) {
          final options = ml.LineOptions(geometry: points.map((p) => ml.LatLng(p.latitude, p.longitude)).toList(),
            lineColor: '#1682C4', lineWidth: 5);
          if (_routeLine == null) {
            _routeLine = await map.addLine(options);
          } else {
            await map.updateLine(_routeLine!, options);
          }
          _drawnRoute = points;
          if (!_fitOnce && mounted) { _fitCameraToBoundsUnified(points); _fitOnce = true; }
        }
        if (controller.pickupLatLng.latitude != 0) {
          final p = controller.pickupLatLng;
          _pickupMarker = await _pin(map, _pickupMarker, ml.LatLng(p.latitude,p.longitude), 'pickup_icon', 0.25);
        }
        if (controller.destinationLatLng.latitude != 0) {
          final p = controller.destinationLatLng;
          _destMarker = await _pin(map, _destMarker, ml.LatLng(p.latitude,p.longitude), 'dest_icon', 0.25);
        }
        final d = controller.driverLatLng;
        if (d.latitude != 0) {
          _driver = await _pin(map, _driver, ml.LatLng(d.latitude,d.longitude),
            controller.activeServiceId == 2 ? 'tuktuk_icon' : 'car_icon', 0.4, controller.driverRotation);
          if (!_showedDriver && mounted) {
            final target = controller.driverTarget;
            if (target == d || target.latitude == 0) {
              await map.animateCamera(ml.CameraUpdate.newLatLng(ml.LatLng(d.latitude, d.longitude)));
            } else {
              _fitCameraToBoundsUnified([d, target]);
            }
            _showedDriver = true;
            _fitOnce = true;
          }
        }
      } while (mounted && _dirty);
    } catch (e) {
      debugPrint('Trip map unavailable: $e');
    } finally { _drawing = false; }
  }

  Future<ml.Symbol> _pin(ml.MapLibreMapController map, ml.Symbol? previous, ml.LatLng point,
    String icon, double size, [double rotation = 0]) async {
    final options = ml.SymbolOptions(geometry: point, iconImage: icon, iconSize: size, iconRotate: rotation);
    if (previous == null) return map.addSymbol(options);
    await map.updateSymbol(previous, options);
    return previous;
  }

  void _fitCameraToBoundsUnified(List points) {
    if (points.isEmpty) return;
    double minLat = 90.0, maxLat = -90.0, minLng = 180.0, maxLng = -180.0;
    for (var p in points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }

    if (_freeMapController != null && isFreeMapStyleLoaded) {
      _freeMapController!.animateCamera(ml.CameraUpdate.newLatLngBounds(
          ml.LatLngBounds(southwest: ml.LatLng(minLat, minLng), northeast: ml.LatLng(maxLat, maxLng)),
          left: 70, right: 70, top: 70, bottom: 70));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GetBuilder<RideMapController>(
        builder: (controller) {
          final initialLat = (controller.pickupLatLng.latitude == 0) ? 33.3152 : controller.pickupLatLng.latitude;
          final initialLng = (controller.pickupLatLng.longitude == 0) ? 44.3661 : controller.pickupLatLng.longitude;

          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _updateMapUI(controller);
          });

          return Stack(
            children: [
              ml.MapLibreMap(
                styleString: 'https://tiles.openfreemap.org/styles/bright',
                initialCameraPosition: ml.CameraPosition(target: ml.LatLng(initialLat, initialLng), zoom: 14),
                onMapCreated: (c) {
                  _freeMapController = c;

                  // 🔥 تمرير الـ Controller لـ RideMapController ليتمكن من رسم السائق فقط
                  controller.setMapLibreController(c);
                },
                onStyleLoadedCallback: () async {
                  await _freeMapController?.setSymbolIconAllowOverlap(true);
                  if (!mounted) return;
                  await _loadMapLibreIcons();
                  if (!mounted) return;
                  isFreeMapStyleLoaded = true;
                  _updateMapUI(controller);
                },
                myLocationEnabled: false,
                myLocationRenderMode: ml.MyLocationRenderMode.normal,
              ),
              Positioned(
                bottom: 20, right: 20,
                child: FloatingActionButton(
                  mini: true, backgroundColor: Colors.white,
                  child: const Icon(Icons.center_focus_strong, color: Colors.black),
                  onPressed: () { if (controller.polylineCoordinates.isNotEmpty) _fitCameraToBoundsUnified(controller.polylineCoordinates); },
                ),
              )
            ],
          );
        },
      ),
    );
  }
}
