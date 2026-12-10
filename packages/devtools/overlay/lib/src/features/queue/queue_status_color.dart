import 'package:flutter/painting.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

/// One color per queue status, shared by the row dot and the badge.
Color queueStatusColor(
  QueuedMutationStatus status,
  DevtoolsColorTokens colors,
) =>
    switch (status) {
      QueuedMutationStatus.queued => colors.statusInactive,
      QueuedMutationStatus.sending => colors.statusFetching,
      QueuedMutationStatus.held => colors.statusStale,
      QueuedMutationStatus.blocked ||
      QueuedMutationStatus.failed =>
        colors.statusError,
    };
