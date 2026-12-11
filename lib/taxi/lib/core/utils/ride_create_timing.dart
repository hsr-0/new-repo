import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

class RideCreateTiming {
  final Stopwatch clock = Stopwatch()..start();
  static RideCreateTiming? _waiting;
  String? _rideId;

  void mark(String stage) {
    debugPrint('TAXI_CREATE_TIMING ride=${_rideId ?? "-"} stage=$stage elapsed_ms=${clock.elapsedMilliseconds}');
  }

  void waitForDetails(String rideId) {
    _rideId = rideId;
    _waiting = this;
    mark('navigate');
  }

  static void detailsBuilt(String rideId) {
    final timing = _waiting;
    if (timing == null || timing._rideId != rideId) return;
    _waiting = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => timing.mark('details_frame'));
  }
}
