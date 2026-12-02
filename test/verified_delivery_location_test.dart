import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../lib/services/verified_delivery_location.dart';

void main() {
  final now = DateTime.now().toUtc();
  Position sample({double accuracy = 15, int age = 0,
      double lat = 32.90, double lng = 45.05}) =>
      Position(latitude: lat, longitude: lng,
        timestamp: now.subtract(Duration(seconds: age)),
        accuracy: accuracy, altitude: 0, altitudeAccuracy: 0,
        heading: 0, headingAccuracy: 0, speed: 0, speedAccuracy: 0);

  test('retains actual measured GPS time and accuracy', () {
    final fix = VerifiedDeliveryLocation.fromGps(sample(age: 7), now: now)!;
    expect(fix.capturedAt, now.subtract(const Duration(seconds: 7)));
    expect(fix.accuracyMeters, 15);
    expect(fix.isManual, isFalse);
  });
  test('rejects stale, approximate, future and invalid fixes', () {
    expect(VerifiedDeliveryLocation.fromGps(sample(age: 61), now: now), isNull);
    expect(VerifiedDeliveryLocation.fromGps(sample(accuracy: 300), now: now), isNull);
    expect(VerifiedDeliveryLocation.fromGps(sample(accuracy: 0), now: now), isNull);
    expect(VerifiedDeliveryLocation.fromGps(sample(age: -1), now: now), isNull);
    expect(VerifiedDeliveryLocation.fromGps(sample(lat: 0), now: now), isNull);
  });
  test('saved pin is independent of GPS and has no invented accuracy', () {
    final fix = VerifiedDeliveryLocation.confirmedPin(32.90,45.05,now:now)!;
    final restored = VerifiedDeliveryLocation.readSavedPin(fix.toSavedPin())!;
    expect(restored.isManual, isTrue);
    expect(restored.capturedAt, now);
    expect(restored.accuracyMeters, isNull);
    expect(restored.isUsableAt(now.add(const Duration(hours: 1))), isTrue);
    expect(VerifiedDeliveryLocation.readSavedPin({'lat': 32.90, 'lng': 45.05}), isNull);
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  test('old automatic preference coordinates are not restored for pricing', () async {
    SharedPreferences.setMockInitialValues({
      'selectedAreaId': 42001,
      'shared_user_latitude': 32.90,
      'shared_user_longitude': 45.05,
      'shared_location_source': 'auto_gps',
      'shared_location_timestamp': 1,
    });
    await DeliveryLocationSession.load();
    expect(DeliveryLocationSession.selected, isNull);
    final pin = VerifiedDeliveryLocation.confirmedPin(32.90,45.05)!;
    await DeliveryLocationSession.select(pin, label: 'home');
    expect(DeliveryLocationSession.selected, same(pin));
    expect(DeliveryLocationSession.savedAddresses['home'], same(pin));
    DeliveryLocationSession.saveQuote(123, {
      'area_id': 42001, 'lat': pin.latitude, 'lng': pin.longitude,
      'display_fee': 1000.0,
    });
    expect(DeliveryLocationSession.quoteFor(123)?['display_fee'], 1000);
    final newPin = VerifiedDeliveryLocation.confirmedPin(32.92,45.08)!;
    await DeliveryLocationSession.select(newPin);
    expect(DeliveryLocationSession.quoteFor(123), isNull);
    await DeliveryLocationSession.clearSelection();
    expect(DeliveryLocationSession.selected, isNull);
  });
  test('meaningful movement needs review', () {
    final a = VerifiedDeliveryLocation.confirmedPin(32.90,45.05)!;
    final b = VerifiedDeliveryLocation.confirmedPin(32.92,45.08)!;
    expect(a.distanceTo(b), greaterThan(3000));
    expect(a.distanceTo(b), greaterThan(VerifiedDeliveryLocation.majorMovementMeters));
  });
}
