import 'nearby_taxi_pins.dart';
import 'dart:async';
import 'dart:convert'; // ✅ ضروري لتحويل JSON

import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http; // ✅ ضروري لطلبات الشبكة

// مكتبات الخرائط
import 'package:maplibre_gl/maplibre_gl.dart' as ml;


import 'package:latlong2/latlong.dart' as ll;

import 'package:get/get.dart';
import 'package:cosmetic_store/taxi/lib/core/route/route.dart';
import 'package:cosmetic_store/taxi/lib/core/utils/debouncer.dart';
import 'package:cosmetic_store/taxi/lib/core/utils/my_icons.dart';
import 'package:cosmetic_store/taxi/lib/core/utils/style.dart';
import 'package:cosmetic_store/taxi/lib/core/utils/util.dart';
import 'package:cosmetic_store/taxi/lib/data/controller/home/home_controller.dart';
import 'package:cosmetic_store/taxi/lib/presentation/components/annotated_region/annotated_region_widget.dart';
import 'package:cosmetic_store/taxi/lib/presentation/components/buttons/rounded_button.dart';
import 'package:cosmetic_store/taxi/lib/presentation/components/divider/custom_spacer.dart';
import 'package:cosmetic_store/taxi/lib/presentation/components/image/custom_svg_picture.dart';
import 'package:cosmetic_store/taxi/lib/presentation/components/text-form-field/location_pick_text_field.dart';
import 'package:cosmetic_store/taxi/lib/presentation/components/text/label_text.dart';

import '../../../../../core/utils/dimensions.dart';
import '../../../../../core/utils/my_color.dart';
import '../../../../../core/utils/my_strings.dart';
import '../../../../../data/controller/location/select_location_controller.dart';
import '../../../../../data/repo/location/location_search_repo.dart';
import '../../../../../data/model/location/selected_location_info.dart';

class LocationPickerScreen extends StatefulWidget {
  final int pickupLocationForIndex;
  final http.Client? placesClient;
  const LocationPickerScreen({super.key, required this.pickupLocationForIndex, this.placesClient});

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> with TickerProviderStateMixin {
  ml.MapLibreMapController? mapLibreController;
  final _vehicles = NearbyTaxiPins();
  bool isMapReady = false;
  bool _markersUpdated = false;
  bool isFetchingCoords = false;

  ml.Symbol? pickupSymbol;
  ml.Symbol? destSymbol;

  final GlobalKey _secondContainerKey = GlobalKey();
  double? _secondContainerHeight;
  int index = 0;
  bool isFirstTime = true;

  final myDeBouncer = MyDeBouncer(delay: const Duration(milliseconds: 600));
  final FocusNode destinationFocusNode = FocusNode();

  // ✅ متغيرات التخزين المؤقت (Cache) لتسريع تحميل الأماكن وتجنب طلب السيرفر في كل مرة
  static Map<String, dynamic>? _cachedCustomPlaces;
  static bool _isFetchingPlaces = false;

  double get startLat {
    final c = Get.find<SelectLocationController>();
    if (c.pickupLatlong.latitude != 0) return c.pickupLatlong.latitude;
    if (c.selectedLatitude != 0) return c.selectedLatitude;
    return c.homeController.getSelectedLocationInfoAtIndex(0)?.latitude ?? 33.3152;
  }

  double get startLng {
    final c = Get.find<SelectLocationController>();
    if (c.pickupLatlong.longitude != 0) return c.pickupLatlong.longitude;
    if (c.selectedLongitude != 0) return c.selectedLongitude;
    return c.homeController.getSelectedLocationInfoAtIndex(0)?.longitude ?? 44.3661;
  }

  @override
  void initState() {
    index = widget.pickupLocationForIndex;
    super.initState();

    Get.put(LocationSearchRepo(apiClient: Get.find()));
    Get.put(SelectLocationController(locationSearchRepo: Get.find(), selectedLocationIndex: index));

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      final RenderBox? box = _secondContainerKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && mounted) {
        setState(() => _secondContainerHeight = box.size.height);
      }

      final controller = Get.find<SelectLocationController>();
      controller.initialize();
      controller.changeIndex(index);
      if (index == 0) {
        final result = await Get.toNamed(RouteHelper.editLocationPickUpScreen, arguments: 0);
        if (mounted && result == true) _refreshMapAfterEdit(0);
      }
    });
  }

  @override
  void dispose() {
    _vehicles.dispose();
    destinationFocusNode.dispose();
    if (mapLibreController != null) {
      mapLibreController!.onSymbolTapped.remove(_onSymbolTapped);
    }
    super.dispose();
  }

  Future<Uint8List> getBytesFromAsset(String path, int width) async {
    ByteData data = await rootBundle.load(path);
    ui.Codec codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: width);
    ui.FrameInfo fi = await codec.getNextFrame();
    return (await fi.image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  }

  Future<void> _getCurrentLocation() async {
    if (isFetchingCoords) return;
    setState(() => isFetchingCoords = true);
    final controller = Get.find<SelectLocationController>();
    try {
      final pos = await controller.requestPickupPosition();
      if (pos == null || !mounted) return;
      await controller.openMap(pos.latitude, pos.longitude, targetIndex: 0);
      _refreshMapAfterEdit(0);
    } finally {
      if (mounted) setState(() => isFetchingCoords = false);
    }
  }

  void _moveCameraTo(double lat, double lng) {
    Get.find<SelectLocationController>().pauseCameraIdle();
    if (mapLibreController != null) {
      mapLibreController!.animateCamera(ml.CameraUpdate.newLatLngZoom(ml.LatLng(lat, lng), 17.5));
    }
  }

  void _refreshMapAfterEdit(int index) {
    if (!mounted) return;
    final controller = Get.find<SelectLocationController>();
    if (index == 0 && controller.pickupLatlong.latitude != 0) {
      _moveCameraTo(controller.pickupLatlong.latitude, controller.pickupLatlong.longitude);
    } else if (index == 1 && controller.destinationLatlong.latitude != 0) {
      _moveCameraTo(controller.destinationLatlong.latitude, controller.destinationLatlong.longitude);
    }
    _markersUpdated = false;
    controller.update();
  }

  void _onSymbolTapped(ml.Symbol symbol) async {
    if (!mounted) return;
    if (symbol.id == pickupSymbol?.id) {
      final result = await Get.toNamed(RouteHelper.editLocationPickUpScreen, arguments: 0);
      if (result != null && mounted) _refreshMapAfterEdit(0);
    } else if (symbol.id == destSymbol?.id) {
      final result = await Get.toNamed(RouteHelper.editLocationPickUpScreen, arguments: 1);
      if (result != null && mounted) _refreshMapAfterEdit(1);
    }
  }

  Future<void> _updateStaticMarkers(SelectLocationController controller) async {
    if (!isMapReady || !mounted) return;

    if (mapLibreController != null) {
      try {
        if (pickupSymbol != null) await mapLibreController!.removeSymbol(pickupSymbol!);
        if (destSymbol != null) await mapLibreController!.removeSymbol(destSymbol!);
        pickupSymbol = null;
        destSymbol = null;
        if (controller.pickupLatlong.latitude != 0) {
          pickupSymbol = await mapLibreController!.addSymbol(ml.SymbolOptions(
            geometry: ml.LatLng(controller.pickupLatlong.latitude, controller.pickupLatlong.longitude),
            iconImage: "pickup_icon", iconSize: 1.0,
          ));
        }
        if (controller.destinationLatlong.latitude != 0) {
          destSymbol = await mapLibreController!.addSymbol(ml.SymbolOptions(
            geometry: ml.LatLng(controller.destinationLatlong.latitude, controller.destinationLatlong.longitude),
            iconImage: "dest_icon", iconSize: 1.0,
          ));
        }
      } catch (e) {
        print('❌ MapLibre Marker Error: $e');
      }
    }
  }

  Widget _buildModernShimmerLoader() {
    return SizedBox(
      height: context.height * .3,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: Dimensions.space10),
        itemCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemBuilder: (context, index) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 20.0, left: 8, right: 8),
            child: Row(
              children: [
                Container(width: 40, height: 40, decoration: BoxDecoration(color: Colors.grey.withOpacity(0.15), shape: BoxShape.circle)),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(height: 12, width: double.infinity, decoration: BoxDecoration(color: Colors.grey.withOpacity(0.15), borderRadius: BorderRadius.circular(5))),
                      const SizedBox(height: 10),
                      Container(height: 10, width: 150, decoration: BoxDecoration(color: Colors.grey.withOpacity(0.15), borderRadius: BorderRadius.circular(5))),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegionWidget(
      statusBarColor: MyColor.transparentColor,
      child: GetBuilder<SelectLocationController>(
        builder: (controller) {
          if (isMapReady && !_markersUpdated && mounted) {
            _updateStaticMarkers(controller);
            _markersUpdated = true;
          }

          return Scaffold(
            extendBody: true,
            extendBodyBehindAppBar: true,
            backgroundColor: MyColor.screenBgColor,
            resizeToAvoidBottomInset: true,
            body: Stack(
              clipBehavior: Clip.none,
              children: [
                SizedBox(
                  height: context.height - (_secondContainerHeight ?? 0) + 20,
                  child: _buildFreeMap(controller),
                ),

                if (isFetchingCoords)
                  Positioned.fill(
                    child: BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: 4.0, sigmaY: 4.0),
                      child: Container(
                        color: Colors.black.withOpacity(0.1),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 20),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 20, spreadRadius: 5)],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  height: 40, width: 40,
                                  child: CircularProgressIndicator(color: MyColor.primaryColor, strokeWidth: 3),
                                ),
                                const SizedBox(height: 15),
                                Text(
                                  "جاري تحديد الموقع بدقة...",
                                  style: boldDefault.copyWith(color: MyColor.colorBlack, fontSize: 14),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                Positioned(
                  top: 0, left: 0,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Dimensions.space12),
                      child: IconButton(
                        style: IconButton.styleFrom(backgroundColor: MyColor.colorWhite, elevation: 2),
                        color: MyColor.colorBlack,
                        onPressed: () => Get.back(),
                        icon: const Icon(Icons.arrow_back_ios_new_rounded),
                      ),
                    ),
                  ),
                )
              ],
            ),
            bottomSheet: buildConfirmDestination(controller),
          );
        },
      ),
    );
  }

  // ✅ الدالة المحسنة والجديدة: تجلب البيانات مرة واحدة فقط وتخزنها
  Future<void> _loadAndDrawCustomPlaces(ml.MapLibreMapController controller) async {
    // 1. إذا كانت البيانات مخزنة مسبقاً في الذاكرة، ارسمها فوراً (سرعة 0 مللي ثانية)
    if (_cachedCustomPlaces != null) {
      await _drawPlacesOnMap(controller, _cachedCustomPlaces!);
      return;
    }

    // 2. إذا كان هناك طلب جارٍ بالفعل، لا تقم بإنشاء طلب جديد
    if (_isFetchingPlaces) return;

    _isFetchingPlaces = true;
    try {
      final uri = Uri.parse('https://taxi.beytei.com/api/custom-places');
      final response = await (widget.placesClient?.get(uri) ?? http.get(uri));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is! Map<String, dynamic> ||
            data['type'] != 'FeatureCollection' || data['features'] is! List) {
          return;
        }
        _cachedCustomPlaces = data; // ✅ حفظ البيانات في الذاكرة للاستخدام المستقبلي

        if (mounted) {
          await _drawPlacesOnMap(controller, data);
        }
      }
    } catch (e) {
      print('❌ فشل في جلب أماكن الخريطة المخصصة: $e');
    } finally {
      _isFetchingPlaces = false;
    }
  }

  // ✅ دالة منفصلة للرسم فقط لضمان السلاسة والأداء العالي
  Future<void> _drawPlacesOnMap(ml.MapLibreMapController controller, Map<String, dynamic> geoJsonData) async {
    try {
      final int placesCount = geoJsonData['features']?.length ?? 0;

      await controller.addGeoJsonSource("custom_places_source", geoJsonData);
      if (!mounted) return;
      await controller.addLayer(
        "custom_places_source",
        "custom_places_layer",
        ml.SymbolLayerProperties(
          iconImage: "pickup_icon", // يمكن استخدام أيقونة صغيرة مخصصة للأماكن لاحقاً
          iconSize: 0.5,
          iconAnchor: "center",
          textField: ['get', 'name'],
          textSize: 13.0,
          textFont: ["Noto Sans Arabic Regular"],
          textAnchor: "top",
          textOffset: [0.0, 1.8],
          textHaloColor: "#000000",
          textHaloWidth: 2.5,
          textColor: [
            'match',
            ['get', 'type'],
            'street', '#FFD700', // ذهبي للشوارع
            '#FFFFFF', // أبيض للأماكن
          ],
        ),
      );
      print('✅ تم رسم $placesCount مكان بنجاح (من الذاكرة أو الشبكة)');
    } catch (e) {
      print('❌ خطأ في رسم طبقة الأماكن: $e');
    }
  }

  Widget _buildFreeMap(SelectLocationController controller) {
    return Stack(
      children: [
        ml.MapLibreMap(
          styleString: 'https://tiles.openfreemap.org/styles/bright',
          trackCameraPosition: true,
          initialCameraPosition: ml.CameraPosition(target: ml.LatLng(startLat, startLng), zoom: 17.5),
          onMapCreated: (c) {
            mapLibreController = c;
            controller.setMapLibreController(c);
            mapLibreController!.onSymbolTapped.add(_onSymbolTapped);
          },
          // ❌ تم إزالة onCameraMove و onCameraIdle لحماية الأجهزة الضعيفة
          onStyleLoadedCallback: () async {

            if (!mounted) return;
            try {
              final Uint8List pickupData = await getBytesFromAsset(MyIcons.mapMarkerPickUpIcon, 120);
              await mapLibreController!.addImage("pickup_icon", pickupData);
              final Uint8List destData = await getBytesFromAsset(MyIcons.mapMarkerIcon, 120);
              await mapLibreController!.addImage("dest_icon", destData);
            } catch(e) {
              print('❌ Image Load Error: $e');
            }
            if (mounted) {
              isMapReady = true;
              _markersUpdated = true;
              _updateStaticMarkers(controller);
              _loadAndDrawCustomPlaces(mapLibreController!);
              _vehicles.start(mapLibreController!, ml.LatLng(startLat, startLng));
            }
          },
          myLocationEnabled: false,
          myLocationRenderMode: ml.MyLocationRenderMode.normal,
          compassEnabled: false,
        ),

      ],
    );
  }
  Widget buildConfirmDestination(SelectLocationController controller) {
    return AnimatedContainer(
      key: _secondContainerKey,
      duration: const Duration(milliseconds: 600),
      height: null,
      padding: const EdgeInsets.all(Dimensions.space16),
      decoration: BoxDecoration(
        color: MyColor.getCardBgColor(),
        borderRadius: const BorderRadius.only(topLeft: Radius.circular(30), topRight: Radius.circular(30)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 15, spreadRadius: 2, offset: const Offset(0, -5))],
      ),
      child: AbsorbPointer(
        absorbing: isFetchingCoords,
        child: Opacity(
          opacity: isFetchingCoords ? 0.6 : 1.0,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: Container(height: 5, width: 50, decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: MyColor.colorGrey.withOpacity(0.2))),
                ),
                const SizedBox(height: Dimensions.space10),

                Container(
                  width: MediaQuery.of(context).size.width,
                  padding: const EdgeInsetsDirectional.symmetric(vertical: Dimensions.space3),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(Dimensions.mediumRadius)),
                  child: GetBuilder<HomeController>(
                    builder: (homeController) {
                      return Container(
                        color: Colors.transparent,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LabelText(text: MyStrings.pickUpLocation),
                            const SizedBox(height: Dimensions.space5),
                            GestureDetector(
                              onTap: () async {
                                FocusScope.of(context).unfocus();
                                controller.changeIndex(0);
                                final result = await Get.toNamed(RouteHelper.editLocationPickUpScreen, arguments: 0);
                                if (result == true && mounted) _refreshMapAfterEdit(0);
                              },
                              child: AbsorbPointer(
                                child: LocationPickTextField(
                                  fillColor: controller.selectedLocationIndex == 0 ? MyColor.colorWhite : MyColor.textFieldBgColor,
                                  shadowColor: controller.selectedLocationIndex == 0 ? MyColor.primaryColor.withOpacity(0.2) : MyColor.colorGrey.withOpacity(0.1),
                                  labelText: MyStrings.pickUpLocation,
                                  controller: controller.pickUpController,
                                  readOnly: true,
                                  onTap: () {},
                                  prefixIcon: Padding(
                                    padding: const EdgeInsetsDirectional.only(start: Dimensions.space12, end: Dimensions.space2),
                                    child: CustomSvgPicture(image: MyIcons.currentLocation, color: MyColor.primaryColor, height: Dimensions.space35),
                                  ),
                                  onSubmit: () {},
                                  onChanged: (text) {},
                                  hintText: MyStrings.pickUpLocation.tr,
                                  radius: Dimensions.moreRadius,
                                  inputAction: TextInputAction.next,
                                  suffixIcon: Padding(
                                    padding: const EdgeInsetsDirectional.only(end: Dimensions.space5),
                                    child: IconButton(
                                      onPressed: () async { controller.clearTextFiled(0); },
                                      icon: const Icon(Icons.close, size: Dimensions.space20, color: MyColor.bodyTextColor),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: Dimensions.space15),
                            TextButton.icon(onPressed: _getCurrentLocation, icon: const Icon(Icons.my_location),
                              label: const Text('تعال إلى موقعي الحالي')),
                            LabelText(text: MyStrings.destination),
                            const SizedBox(height: Dimensions.space5),
                            LocationPickTextField(
                              focusNode: destinationFocusNode,
                              fillColor: controller.selectedLocationIndex == 1 ? MyColor.colorWhite : MyColor.textFieldBgColor,
                              shadowColor: controller.selectedLocationIndex == 1 ? MyColor.primaryColor.withOpacity(0.2) : MyColor.colorGrey.withOpacity(0.1),
                              inputAction: TextInputAction.done,
                              labelText: MyStrings.whereToGo,
                              controller: controller.destinationController,
                              onTap: () {
                                controller.changeIndex(1);
                                if (controller.destinationLatlong.latitude != 0) {
                                  _moveCameraTo(controller.destinationLatlong.latitude, controller.destinationLatlong.longitude);
                                }
                              },
                              onChanged: (text) {
                                controller.destinationEdited();
                                if (isFirstTime == true) {
                                  isFirstTime = false;
                                  if (mounted) setState(() {});
                                }
                                myDeBouncer.run(() { controller.searchYourAddress(locationName: text); });
                              },
                              hintText: MyStrings.pickUpDestination.tr,
                              radius: Dimensions.mediumRadius,
                              prefixIcon: Padding(
                                padding: const EdgeInsetsDirectional.only(start: Dimensions.space12, end: Dimensions.space2),
                                child: CustomSvgPicture(image: MyIcons.location, color: MyColor.primaryColor, height: Dimensions.space35),
                              ),
                              suffixIcon: Padding(
                                padding: const EdgeInsetsDirectional.only(end: Dimensions.space5),
                                child: IconButton(
                                  onPressed: () async { controller.clearTextFiled(1); },
                                  icon: const Icon(Icons.close, size: Dimensions.space20, color: MyColor.bodyTextColor),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(height: Dimensions.space15),

                // ✅ تم إزالة شرط Platform.isIOS ليصبح الزر متاحاً لجميع المنصات (أندرويد وآيفون)
                InkWell(
                  onTap: () async {
                    controller.changeIndex(1);
                    final result = await Get.toNamed(RouteHelper.editLocationPickUpScreen, arguments: 1);
                    if (result != null && mounted) {
                      _refreshMapAfterEdit(1);
                    }
                  },
                  borderRadius: BorderRadius.circular(Dimensions.mediumRadius),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: Dimensions.space12, horizontal: Dimensions.space15),
                    decoration: BoxDecoration(
                      color: MyColor.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(Dimensions.mediumRadius),
                      border: Border.all(color: MyColor.primaryColor.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(color: MyColor.primaryColor, shape: BoxShape.circle),
                          child: const Icon(Icons.map_outlined, color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: Dimensions.space15),
                        Expanded(child: Text("تحديد الوجهة عبر الخريطة", style: boldDefault.copyWith(color: MyColor.primaryColor, fontSize: 15))),
                        const Icon(Icons.arrow_forward_ios, size: 16, color: MyColor.primaryColor),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Dimensions.space15),

                if (controller.searchMessage.isNotEmpty) Text(controller.searchMessage),
                controller.isSearched && controller.allPredictions.isEmpty
                    ? _buildModernShimmerLoader()
                    : controller.allPredictions.isNotEmpty
                    ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: Dimensions.space10, bottom: Dimensions.space5),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline, color: MyColor.primaryColor, size: 18),
                          const SizedBox(width: 8),
                          Text("يرجى اختيار أقرب نقطة دالة:", style: boldDefault.copyWith(color: MyColor.primaryColor, fontSize: 13)),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: context.height * .3,
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(vertical: Dimensions.space10),
                        itemCount: controller.allPredictions.length,
                        shrinkWrap: true,
                        itemBuilder: (context, index) {
                          var item = controller.allPredictions[index];
                          return InkWell(
                            radius: Dimensions.defaultRadius,
                            onTap: () async {
                              MyUtils.closeKeyboard();
                              controller.pauseCameraIdle();
                              setState(() { isFetchingCoords = true; });
                              ll.LatLng? latLng = await controller.getLangAndLatFromMap(item);
                              if (latLng != null && mounted) {
                                controller.updateSelectedAddressFromSearch(item.description ?? '');
                                _moveCameraTo(latLng.latitude, latLng.longitude);
                                controller.allPredictions = [];
                                controller.update();
                                controller.selectedLatitude = latLng.latitude;
                                controller.selectedLongitude = latLng.longitude;
                                await controller.openMap(latLng.latitude, latLng.longitude, targetIndex: 1, label: item.description);
                                _refreshMapAfterEdit(1);
                              }
                              if (mounted) setState(() { isFetchingCoords = false; });
                            },
                            child: Container(
                              width: MediaQuery.of(context).size.width,
                              padding: const EdgeInsetsDirectional.symmetric(vertical: Dimensions.space15, horizontal: Dimensions.space8),
                              decoration: BoxDecoration(borderRadius: BorderRadius.circular(Dimensions.mediumRadius)),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                mainAxisAlignment: MainAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(color: MyColor.primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                                    child: const Icon(Icons.location_on_rounded, size: 18.0, color: MyColor.primaryColor),
                                  ),
                                  const SizedBox(width: Dimensions.space12),
                                  Expanded(child: Text("${item.description}", style: regularDefault.copyWith(color: MyColor.colorBlack, fontSize: 14), maxLines: 2, overflow: TextOverflow.ellipsis)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                )
                    : const SizedBox.shrink(),

                const SizedBox(height: Dimensions.space15),

                RoundedButton(
                  text: MyStrings.confirmLocation,
                  bgColor: (controller.destinationLatlong.latitude != 0 && controller.allPredictions.isEmpty)
                      ? MyColor.primaryColor
                      : Colors.grey,
                  press: () async {
                    if (controller.allPredictions.isNotEmpty) {
                      Get.snackbar("تنبيه هام", "يرجى اختيار أقرب نقطة دالة من القائمة المقترحة", backgroundColor: Colors.redAccent.withOpacity(0.9), colorText: Colors.white, snackPosition: SnackPosition.TOP, icon: const Icon(Icons.location_off, color: Colors.white));
                      return;
                    }

                    if (controller.pickupLatlong.latitude == 0 || controller.destinationLatlong.latitude == 0) {
                      Get.snackbar('الموقع', 'حدد موقع الصعود والوجهة أولاً');
                      return;
                    }
                    final home = controller.homeController;
                    for (final i in [0, 1]) {
                      final point = i == 0 ? controller.pickupLatlong : controller.destinationLatlong;
                      final label = i == 0 ? controller.pickUpController.text : controller.destinationController.text;
                      await home.addLocationAtIndex(SelectedLocationInfo(latitude: point.latitude, longitude: point.longitude,
                        address: label, fullAddress: label), i);
                    }
                    if (mounted) Get.back(result: 'true');
                  },
                  isOutlined: false,
                )
              ],
            ),
          ),
        ),
      ),
    );
  }
}
