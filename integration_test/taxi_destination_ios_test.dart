import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cosmetic_store/taxi/lib/core/route/route.dart';
import 'package:cosmetic_store/taxi/lib/data/controller/home/home_controller.dart';
import 'package:cosmetic_store/taxi/lib/data/controller/location/app_location_controller.dart';
import 'package:cosmetic_store/taxi/lib/data/controller/location/select_location_controller.dart';
import 'package:cosmetic_store/taxi/lib/data/model/location/selected_location_info.dart';
import 'package:cosmetic_store/taxi/lib/data/repo/home/home_repo.dart';
import 'package:cosmetic_store/taxi/lib/data/repo/location/location_search_repo.dart';
import 'package:cosmetic_store/taxi/lib/data/services/api_client.dart';
import 'package:cosmetic_store/taxi/lib/presentation/components/buttons/rounded_button.dart';
import 'package:cosmetic_store/taxi/lib/presentation/screens/location/screen/locationpicker/location_edit_screen.dart';
import 'package:cosmetic_store/taxi/lib/presentation/screens/location/screen/locationpicker/location_picker_screen.dart';

const pickup = ml.LatLng(32.9000, 45.0600);
const destination = ml.LatLng(32.9011, 45.0612);
const placeName = 'مدرسة الجاحظ الاختبارية';

class _Home extends HomeController {
  _Home({required super.homeRepo, required super.appLocationController});
  @override
  Future<List<dynamic>> fetchNearbyDrivers(double lat, double lng) async => [];
}

class _Addresses extends LocationSearchRepo {
  _Addresses({required super.apiClient});
  @override
  Future<String?> getActualAddress(double lat, double lng) async => 'وجهة الاختبار';
}

class _Selection extends SelectLocationController {
  _Selection(LocationSearchRepo repo)
      : super(locationSearchRepo: repo, selectedLocationIndex: 1);
  @override
  Future<List<ll.LatLng>> getPolylinePoints() async => [];
}

Future<void> waitFor(WidgetTester tester, String description,
    FutureOr<bool> Function() ready) async {
  final timer = Stopwatch()..start();
  do {
    await tester.pump(const Duration(milliseconds: 150));
    if (await ready()) return;
  } while (timer.elapsed < const Duration(seconds: 60));
  fail('Timed out waiting for $description');
}

bool at(ml.LatLng? actual, ml.LatLng expected) =>
    actual != null &&
    (actual.latitude - expected.latitude).abs() < 0.00002 &&
    (actual.longitude - expected.longitude).abs() < 0.00002;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('iPhone renders a named place and restores the confirmed destination',
      (tester) async {
    expect(Platform.isIOS, isTrue, reason: 'Run this test on an iPhone or iOS Simulator');
    SharedPreferences.setMockInitialValues({});
    await ApiClient.init();
    final api = Get.find<ApiClient>();
    final home = Get.put<HomeController>(_Home(
      homeRepo: HomeRepo(apiClient: api),
      appLocationController: AppLocationController(),
    ), permanent: true);
    home.selectedLocations.add(SelectedLocationInfo(latitude: pickup.latitude,
        longitude: pickup.longitude, address: 'الصعود', fullAddress: 'الصعود'));

    final selection = Get.put<SelectLocationController>(
        _Selection(_Addresses(apiClient: api)), permanent: true);
    var requests = 0;
    final places = MockClient((request) async {
      expect(request.url.path, '/api/custom-places');
      requests++;
      final fixture = {
        'type': 'FeatureCollection',
        'features': [
          {
            'type': 'Feature',
            'geometry': {'type': 'Point', 'coordinates': [45.06055, 32.90025]},
            'properties': {'name': placeName, 'type': 'place'},
          },
        ],
      };
      return http.Response.bytes(utf8.encode(jsonEncode(fixture)), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });
    addTearDown(places.close);
    ml.MapLibreMapController? editor;
    await tester.pumpWidget(GetMaterialApp(
      home: Scaffold(body: Center(child: TextButton(
        onPressed: () => Get.toNamed('/test-destination'),
        child: const Text('وين تريد تروح'),
      ))),
      getPages: [
        GetPage(name: '/test-destination', page: () =>
            LocationPickerScreen(pickupLocationForIndex: 1, placesClient: places)),
        GetPage(name: RouteHelper.editLocationPickUpScreen, page: () =>
            EditLocationPickerScreen(selectedIndex: Get.arguments as int,
                onMapReady: (map) => editor = map)),
      ],
    ));

    Future<void> openPicker() async {
      final previous = selection.mapLibreController;
      await tester.tap(find.text('وين تريد تروح'));
      await waitFor(tester, 'a new native picker map', () =>
          selection.mapLibreController != null &&
          selection.mapLibreController != previous);
      final map = selection.mapLibreController!;
      final size = tester.getSize(find.byType(ml.MapLibreMap));
      await waitFor(tester, 'the named feature rendered by custom_places_layer', () async {
        final features = await map.queryRenderedFeaturesInRect(
            Offset.zero & size, ['custom_places_layer'], null);
        return features.any((f) => f['properties']?['name'] == placeName);
      });
    }

    Future<void> openEditor() async {
      editor = null;
      final button = find.text('تحديد الوجهة عبر الخريطة');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await waitFor(tester, 'the native editor style', () => editor != null);
    }

    Future<void> confirm() async {
      final button = find.byType(RoundedButton);
      await tester.ensureVisible(button);
      await tester.tap(button);
    }

    await openPicker();
    await openEditor();
    await editor!.moveCamera(ml.CameraUpdate.newLatLng(destination));
    await waitFor(tester, 'the new pin position',
        () => at(editor!.cameraPosition?.target, destination));
    await confirm();
    await waitFor(tester, 'the confirmed destination on the picker', () =>
        find.byType(EditLocationPickerScreen).evaluate().isEmpty &&
        selection.destinationController.text == 'وجهة الاختبار');
    await confirm();
    await waitFor(tester, 'the saved destination on return', () =>
        find.text('وين تريد تروح').evaluate().isNotEmpty && home.selectedLocations.length == 2);
    final saved = home.selectedLocations[1];
    expect(at(ml.LatLng(saved.latitude!, saved.longitude!), destination), isTrue);
    expect(saved.fullAddress, 'وجهة الاختبار');
    final origin = home.selectedLocations.first;
    expect(at(ml.LatLng(origin.latitude!, origin.longitude!), pickup), isTrue);

    await openPicker();
    expect(requests, 1, reason: 'reopening must render the cached places');
    await openEditor();
    await waitFor(tester, 'the saved pin on the reopened map',
        () => at(editor!.cameraPosition?.target, destination));
    await tester.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(minutes: 6)));
}
