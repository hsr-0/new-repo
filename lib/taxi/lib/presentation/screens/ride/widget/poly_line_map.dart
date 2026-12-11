import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import '../../../../data/controller/map/ride_map_controller.dart';

class PolyLineMapScreen extends StatefulWidget {
  const PolyLineMapScreen({super.key});
  @override
  State<PolyLineMapScreen> createState() => PolyLineMapScreenState();
}

class PolyLineMapScreenState extends State<PolyLineMapScreen> {
  final camera = MapController();
  bool ready = false;
  String? fitted;

  bool usable(LatLng p) => p.latitude.isFinite && p.longitude.isFinite &&
      p.latitude.abs() <= 85 && p.longitude.abs() <= 180 &&
      (p.latitude != 0 || p.longitude != 0);

  void fitRoute() {
    final ride = Get.find<RideMapController>();
    final points = <LatLng>[
      ...ride.polylineCoordinates,
      ride.pickupLatLng,
      ride.destinationLatLng,
      ride.driverLatLng,
    ].where(usable).toList();
    fit(points);
  }

  void fit(List<LatLng> points) {
    if (!mounted || !ready || points.isEmpty) return;
    if (points.length == 1 || points.every((p) => p == points.first)) {
      camera.move(points.first, 16);
    } else {
      camera.fitCamera(CameraFit.bounds(bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.fromLTRB(48, 72, 48, 100), maxZoom: 16));
    }
  }

  @override
  void dispose() {
    camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GetBuilder<RideMapController>(builder: (ride) {
    final driver = ride.driverLatLng;
    final hasDriver = usable(driver);
    final points = (hasDriver ? [driver, ride.driverTarget] :
        [ride.pickupLatLng, ride.destinationLatLng]).where(usable).toList();
    final route = ride.polylineCoordinates.where(usable).toList();
    final key = '${ride.displayedRide}/$hasDriver/${ride.driverTarget}';
    if (ready && points.isNotEmpty && fitted != key) {
      fitted = key;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (fitted == key) fit(points);
      });
    }
    return Stack(children: [
      FlutterMap(mapController: camera, options: MapOptions(
        initialCenter: points.isEmpty ? const LatLng(32.5, 45.3) : points.first,
        initialZoom: 14, onMapReady: () { if (mounted) setState(() => ready = true); },
      ), children: [
        TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.beytei.customer'),
        if (route.length > 1) TweenAnimationBuilder<double>(
          key: ObjectKey(ride.polylineCoordinates),
          tween: Tween(begin: 0, end: 1),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 1400),
          curve: Curves.easeInOut,
          builder: (_, progress, __) {
            final offset = progress * (route.length - 1);
            final index = offset.floor();
            final a = route[index];
            final b = route[math.min(index + 1, route.length - 1)];
            final fraction = offset - index;
            final tip = LatLng(a.latitude + (b.latitude - a.latitude) * fraction,
                a.longitude + (b.longitude - a.longitude) * fraction);
            return PolylineLayer(polylines: [
              Polyline(points: route, color: const Color(0xffcabbed), strokeWidth: 5),
              Polyline(points: [...route.take(index + 1), tip],
                  color: const Color(0xff7636ed), strokeWidth: 5),
            ]);
          },
        ),
        MarkerLayer(markers: [
          if (usable(ride.pickupLatLng)) Marker(point: ride.pickupLatLng,
              child: const Icon(Icons.trip_origin, color: Colors.green)),
          if (usable(ride.destinationLatLng)) Marker(point: ride.destinationLatLng,
              child: const Icon(Icons.location_pin, color: Colors.red)),
          if (hasDriver) Marker(point: driver, width: 44, height: 44,
              child: Semantics(label: 'موقع السائق', child: Transform.rotate(
                angle: ride.driverRotation * math.pi / 180,
                child: Image.asset(ride.activeServiceId == 2
                    ? 'assets/images/tuktuk.png' : 'assets/images/car.png',
                    errorBuilder: (_, __, ___) => const Icon(Icons.local_taxi, size: 36)),
              ))),
        ]),
        const Align(alignment: Alignment.bottomLeft, child: ColoredBox(color: Colors.white,
            child: Text('© مساهمو OpenStreetMap', style: TextStyle(fontSize: 10, color: Colors.black87)))),
      ]),
      PositionedDirectional(top: 60, end: 12, child: SafeArea(child: IconButton.filled(
        tooltip: 'توسيط خريطة الرحلة', onPressed: points.isEmpty ? null : () => fit(points),
        icon: const Icon(Icons.center_focus_strong),
      ))),
    ]);
  });
}
