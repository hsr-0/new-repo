import 'package:geolocator/geolocator.dart';

/// A checkout destination is either a real GPS measurement or a pin explicitly
/// confirmed by the customer in this checkout. A price-cache timestamp is
/// never a GPS measurement timestamp.
class VerifiedDeliveryLocation {
  static const maxGpsAge = Duration(seconds: 60);
  static const maxAccuracyMeters = 50.0;
  static const movementReviewMeters = 50.0;
  final double latitude;
  final double longitude;
  final DateTime capturedAt;
  final double? accuracyMeters;
  final bool isManual;

  const VerifiedDeliveryLocation._(
    this.latitude, this.longitude, this.capturedAt,
    this.accuracyMeters, this.isManual,
  );

  String get source => isManual ? 'manual_checkout' : 'auto_checkout';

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
    if (isManual) return true; // scoped to the live checkout instance
    final a = accuracyMeters;
    final age = now.difference(capturedAt);
    return a != null && a.isFinite && a > 0 &&
        a <= maxAccuracyMeters && !age.isNegative && age <= maxGpsAge;
  }

  double distanceTo(VerifiedDeliveryLocation other) =>
      Geolocator.distanceBetween(latitude, longitude,
          other.latitude, other.longitude);

  static Future<VerifiedDeliveryLocation?> capture({
    bool requestPermission = false,
  }) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) return null;
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return fromGps(p);
    } catch (_) {
      return null;
    }
  }
}
