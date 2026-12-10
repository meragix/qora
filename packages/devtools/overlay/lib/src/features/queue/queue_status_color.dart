import 'package:flutter/painting.dart';
import 'package:qora_devtools_overlay/src/model/queue_entry_view.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

/// One color per queue status, shared by the row dot and the badge.
Color queueStatusColor(
  QueueEntryStatus status,
  DevtoolsColorTokens colors,
) =>
    switch (status) {
      QueueEntryStatus.queued => colors.statusInactive,
      QueueEntryStatus.sending => colors.statusFetching,
      QueueEntryStatus.held => colors.statusStale,
      QueueEntryStatus.blocked || QueueEntryStatus.failed => colors.statusError,
    };
