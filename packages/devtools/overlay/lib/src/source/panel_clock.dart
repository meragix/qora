import 'dart:async';

import 'package:flutter/foundation.dart';

/// One clock for every relative time shown in the panel ("stale in 4s").
///
/// Only the small widgets that print a time listen to it, so a tick rebuilds
/// a few texts, not the lists. Lives while the panel is open.
class PanelClock extends ValueNotifier<DateTime> {
  /// Ticks every [period].
  PanelClock({Duration period = const Duration(seconds: 1)})
      : super(DateTime.now()) {
    _timer = Timer.periodic(period, (_) => value = DateTime.now());
  }

  late final Timer _timer;

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }
}
