import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import '../lib/services/verified_delivery_location.dart';

void main() {
  final now = DateTime.utc(2026, 12, 2, 9);
  Position sample({double accuracy = 15, int age = 0,
      double lat = 32.86169224416009, double lng = 45.00974371234354}) =>
      Position(latitude: lat, longitude: lng,
        timestamp: now.subtract(Duration(seconds: age)),
        accuracy: accuracy, altitude: 0, altitudeAccuracy: 0,
        heading: 0, headingAccuracy: 0, speed: 0, speedAccuracy: 0);

  test('accepts real recent GPS and retains measured metadata', () {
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
  test('manual pin has no invented GPS accuracy', () {
    final fix = VerifiedDeliveryLocation.confirmedPin(32.86,45.01,now:now)!;
    expect(fix.isManual, isTrue);
    expect(fix.accuracyMeters, isNull);
    expect(fix.isUsableAt(now.add(const Duration(hours: 1))), isTrue);
  });
  test('reported order discrepancy requires movement review', () {
    final a = VerifiedDeliveryLocation.confirmedPin(32.86169224416009,45.00974371234354)!;
    final b = VerifiedDeliveryLocation.confirmedPin(32.87518073038874,45.0386951629341)!;
    expect(a.distanceTo(b), greaterThan(3000));
    expect(a.distanceTo(b), greaterThan(VerifiedDeliveryLocation.movementReviewMeters));
  });
}
