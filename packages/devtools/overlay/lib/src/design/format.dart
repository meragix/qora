import 'dart:convert';

/// Times as the panel prints them.
extension DevtoolsDateFormat on DateTime {
  /// `09:05:03.042`.
  String fmtDateTime() {
    final hh = hour.toString().padLeft(2, '0');
    final mm = minute.toString().padLeft(2, '0');
    final ss = second.toString().padLeft(2, '0');
    final ms = millisecond.toString().padLeft(3, '0');
    return '$hh:$mm:$ss.$ms';
  }

  /// `42s ago`, `3m ago`, `2h ago`.
  String fmtTimeAgo() {
    final seconds = DateTime.now().difference(this).inSeconds;
    if (seconds < 60) return '${seconds}s ago';
    final minutes = seconds ~/ 60;
    if (minutes < 60) return '${minutes}m ago';
    return '${minutes ~/ 60}h ago';
  }
}

/// Millisecond counts as the panel prints them.
extension DevtoolsMillisFormat on int {
  /// A countdown: `expired`, `< 1s`, `42s`, `2m 5s`.
  String fmtQueryTime([bool showExpired = true]) {
    if (showExpired && this <= 0) return 'expired';
    final duration = Duration(milliseconds: this);
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    if (this > 0 && this < 1000) return '< 1s';
    if (minutes == 0) return '${seconds}s';
    return '${minutes}m ${seconds}s';
  }
}

/// JSON-encoded keys, as trackers report them, made readable.
extension DevtoolsKeyFormat on String {
  /// `["users",{"id":1}]` becomes `users  ›  {"id":1}`. A string that is
  /// not a JSON list is returned as is.
  String fmtQueryKey() {
    final list = _decode();
    if (list is! Iterable) return isEmpty ? '' : (list?.toString() ?? this);
    return list.map((part) {
      if (part is Map || part is List) return jsonEncode(part);
      return part.toString();
    }).join('  ›  ');
  }

  /// `["user","42"]` becomes `[ "user", "42" ]`. A string that is not a
  /// JSON list is returned as is.
  String fmtKey() {
    final list = _decode();
    if (list is! List) return this;
    return '[ ${list.map((e) => e is String ? '"$e"' : '$e').join(', ')} ]';
  }

  Object? _decode() {
    if (isEmpty) return null;
    try {
      return jsonDecode(this);
    } on FormatException {
      return this;
    }
  }
}
