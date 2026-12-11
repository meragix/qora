import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/source/timeline_recorder.dart';
import 'package:qora_devtools_overlay/src/model/timeline_event.dart';

/// State of the Timeline tab: the recorded events, the filter and the pause.
///
/// Pausing freezes the shown list: events that arrive while paused wait in
/// a buffer and join the list on resume, which then keeps the newest
/// [maxEvents]. The buffer holds the newest [maxEvents] too, and
/// [pendingCount] counts every event received while paused.
class TimelineNotifier extends ChangeNotifier {
  final TimelineRecorder _tracker;
  late final StreamSubscription<TimelineEvent> _sub;

  /// How many events the list keeps, and the pause buffer.
  static const maxEvents = 200;

  final _events = ListQueue<TimelineEvent>();
  final _pending = ListQueue<TimelineEvent>();
  int _pendingCount = 0;
  bool _paused = false;
  String _filter = '';

  bool get paused => _paused;
  String get filter => _filter;

  /// Events received since the pause, not shown until resume.
  int get pendingCount => _pendingCount;

  /// Shown events, newest first, matching [filter] on the key or the event
  /// type, ignoring case.
  List<TimelineEvent> get filteredEvents {
    final reversed = _events.toList().reversed;
    if (_filter.isEmpty) return reversed.toList();
    final f = _filter.toLowerCase();
    return reversed
        .where(
          (e) =>
              (e.key?.toLowerCase().contains(f) ?? false) ||
              e.type.name.toLowerCase().contains(f),
        )
        .toList();
  }

  /// Events of the query whose encoded key is [key], newest first.
  ///
  /// Includes the buffered events: the pause freezes the Timeline tab, not
  /// the history in the query details.
  List<TimelineEvent> eventsFor(String key) => [
        for (final e in [..._events, ..._pending].reversed)
          if (e.key == key) e,
      ];

  TimelineNotifier(this._tracker) {
    _events.addAll(_tracker.timelineHistory);
    _trim(_events);
    _sub = _tracker.onTimeline.listen((event) {
      if (_paused) {
        _pending.add(event);
        _pendingCount++;
        _trim(_pending);
      } else {
        _events.add(event);
        _trim(_events);
      }
      notifyListeners();
    });
  }

  static void _trim(ListQueue<TimelineEvent> events) {
    while (events.length > maxEvents) {
      events.removeFirst();
    }
  }

  /// Pauses, or resumes and shows the buffered events.
  void togglePause() {
    _paused = !_paused;
    if (!_paused) {
      _events.addAll(_pending);
      _trim(_events);
      _pending.clear();
      _pendingCount = 0;
    }
    notifyListeners();
  }

  void setFilter(String v) {
    _filter = v;
    notifyListeners();
  }

  void clear() {
    _events.clear();
    _pending.clear();
    _pendingCount = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
