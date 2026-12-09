import 'nearby_taxi_pins.dart';
import 'package:flutter/material.dart';

import 'package:get/get.dart';

import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import 'package:cosmetic_store/taxi/lib/core/utils/my_icons.dart';
import 'package:cosmetic_store/taxi/lib/core/utils/style.dart';
import 'package:cosmetic_store/taxi/lib/presentation/components/buttons/rounded_button.dart';
import 'package:cosmetic_store/taxi/lib/presentation/components/card/inner_shadow_container.dart';
import 'package:cosmetic_store/taxi/lib/presentation/components/image/custom_svg_picture.dart';
import '../../../../../core/utils/dimensions.dart';
import '../../../../../core/utils/my_color.dart';
import '../../../../../core/utils/my_strings.dart';
import '../../../../../data/controller/location/select_location_controller.dart';

class EditLocationPickerScreen extends StatefulWidget {
  const EditLocationPickerScreen({super.key, required this.selectedIndex, this.onMapReady});
  final ValueChanged<ml.MapLibreMapController>? onMapReady;
  final int selectedIndex; // 0 = Pickup, 1 = Destination

  @override
  State<EditLocationPickerScreen> createState() => _EditLocationPickerScreenState();
}

class _EditLocationPickerScreenState extends State<EditLocationPickerScreen> {
  ml.MapLibreMapController? mapLibreController;


  bool _isConfirming = false; // 🔥 حالة الدوران والحفظ

  // إحداثيات مبدئية سيتم تحديثها فوراً
  double _currentLat = 33.3152; // مركز بغداد كافتراضي
  double _currentLng = 44.3661;

  // ✅ متغير محلي لمعرفة الفهرس الحالي بشكل قاطع
  late int currentIndex;

  @override
  void initState() {
    super.initState();
    currentIndex = widget.selectedIndex;
    _setupInitialPosition();
  }

  Future<void> _setupInitialPosition() async {
    print("📍 [Setup] بدء تهيئة الموقعInitial...");
    final controller = Get.find<SelectLocationController>();
    controller.changeIndex(currentIndex);

    double? targetLat;
    double? targetLng;

    if (currentIndex == 0 && controller.pickupLatlong.latitude != 0) {
      targetLat = controller.pickupLatlong.latitude;
      targetLng = controller.pickupLatlong.longitude;
    } else if (currentIndex == 1 && controller.destinationLatlong.latitude != 0) {
      targetLat = controller.destinationLatlong.latitude;
      targetLng = controller.destinationLatlong.longitude;
    }

    _currentLat = targetLat ?? (controller.pickupLatlong.latitude != 0 ? controller.pickupLatlong.latitude : _currentLat);
    _currentLng = targetLng ?? (controller.pickupLatlong.longitude != 0 ? controller.pickupLatlong.longitude : _currentLng);
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<SelectLocationController>();
    return Scaffold(body: Stack(children: [
      ml.MapLibreMap(
        styleString: 'https://tiles.openfreemap.org/styles/bright',
        initialCameraPosition: ml.CameraPosition(target: ml.LatLng(_currentLat, _currentLng), zoom: 16),
        trackCameraPosition: true,
        onCameraMove: (camera) { _currentLat = camera.target.latitude; _currentLng = camera.target.longitude; },
        onMapCreated: (map) => mapLibreController = map,
        onStyleLoadedCallback: () {
          if (!mounted) return;
          setState(() => _ready = true);
          widget.onMapReady?.call(mapLibreController!);
          _vehicles.start(mapLibreController!, ml.LatLng(_currentLat, _currentLng));
        },
      ),
      IgnorePointer(child: Center(child: Transform.translate(
        offset: const Offset(0, -24),
        child: Icon(Icons.location_on, size: 48, color: currentIndex == 0 ? MyColor.primaryColor : Colors.redAccent),
      ))),
      _buildTopBar(),
      Align(alignment: Alignment.bottomCenter, child: _buildBottomPanel(controller)),
      if (_isConfirming) const Positioned.fill(child: ColoredBox(
        color: Colors.black38, child: Center(child: CircularProgressIndicator()),
      )),
    ]));
  }

  final _vehicles = NearbyTaxiPins();
  bool _ready = false;

  @override
  void dispose() {
    _vehicles.dispose();
    super.dispose();
  }

  Widget _buildTopBar() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _circleButton(Icons.arrow_back_ios_new, () => Get.back()),
            _circleButton(Icons.gps_fixed, () => _goToCurrentLocation()),
          ],
        ),
      ),
    );
  }

  Widget _circleButton(IconData icon, VoidCallback tap) => CircleAvatar(
    backgroundColor: Colors.white,
    child: IconButton(
        icon: Icon(icon, color: Colors.black, size: 20),
        onPressed: tap
    ),
  );

  Future<void> _goToCurrentLocation() async {
    try {
      final controller = Get.find<SelectLocationController>();
      final pos = await controller.requestPickupPosition();
      if (mounted && pos != null) {
        await mapLibreController?.animateCamera(ml.CameraUpdate.newLatLngZoom(ml.LatLng(pos.latitude, pos.longitude), 17));
      }
    } catch (_) {
      if (mounted) Get.snackbar('الموقع', 'تعذر تحديد موقعك. تقدر تحرّك الدبوس يدوياً.');
    }
  }

  Widget _buildBottomPanel(SelectLocationController controller) {
    return Container(
      padding: const EdgeInsets.all(Dimensions.space20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 15)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
                color: currentIndex == 0 ? MyColor.primaryColor.withOpacity(0.1) : Colors.redAccent.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10)
            ),
            child: Text(
              currentIndex == 0 ? "نقطة الانطلاق" : "وجهة التوصيل",
              style: boldDefault.copyWith(color: currentIndex == 0 ? MyColor.primaryColor : Colors.redAccent),
            ),
          ),
          const SizedBox(height: 15),
          InnerShadowContainer(
            padding: const EdgeInsets.all(15),
            backgroundColor: MyColor.neutral50,
            child: Row(
              children: [
                CustomSvgPicture(
                  image: currentIndex == 0 ? MyIcons.currentLocation : MyIcons.location,
                  color: MyColor.primaryColor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'حرّك الخريطة إلى أن يصير رأس الدبوس على الموقع المطلوب',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: regularDefault.copyWith(fontSize: 14, color: MyColor.colorBlack),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 25),
          RoundedButton(
            text: MyStrings.confirm.tr,
            press: () async => await _handleFinalConfirmation(controller),
          ),
        ],
      ),
    );
  }

  // 🔥🔥🔥 الدالة المعدلة والجذرية (نفس طريقة تطبيق المطعم + طباعات التشخيص) 🔥🔥🔥
  Future<void> _handleFinalConfirmation(SelectLocationController controller) async {
    if (_isConfirming || !_ready) return;
    setState(() => _isConfirming = true);
    try {
      final camera = mapLibreController?.cameraPosition;
      if (!mounted) return;
      await controller.openMap(camera?.target.latitude ?? _currentLat, camera?.target.longitude ?? _currentLng, targetIndex: currentIndex, isMapDrag: true);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) Get.snackbar('الموقع', 'تعذر حفظ الموقع. حاول مرة ثانية.');
    } finally {
      if (mounted) setState(() => _isConfirming = false);
    }
  }
}
