import 'package:flutter_test/flutter_test.dart';
import 'package:qora_devtools_overlay/src/source/timeline_recorder.dart';
import 'package:qora_devtools_shared/qora_devtools_shared.dart';

void main() {
  group('TimelineRecorder', () {
    test('asks for no serialization', () {
      expect(TimelineRecorder().needsSerialization, isFalse);
    });

    test('tells a first fetch from a refetch', () {
      final recorder = TimelineRecorder();

      recorder.onQueryFetching('k');
      recorder.onQueryFetched('k', null, 'success');
      recorder.onQueryFetching('k');
      recorder.onQueryFetched('k', null, 'error');

      expect(recorder.timelineHistory.map((e) => e.type), [
        TimelineEventType.queryCreated,
        TimelineEventType.fetchSuccess,
        TimelineEventType.fetchStarted,
        TimelineEventType.fetchError,
      ]);
      expect(recorder.timelineHistory[1].duration, isNotNull);
    });

    test('keeps the mutation key from started to settled', () {
      final recorder = TimelineRecorder();
      final user = Object();

      recorder.onMutationStarted('m1', 'users', user);
      recorder.onMutationSettled('m1', true, {'id': 1});

      final events = recorder.mutationHistory;
      expect(events, hasLength(2));
      expect(events.first.variables, same(user));
      expect(events.last.key, 'users');
      expect(events.last.success, isTrue);
    });

    test('keeps the last maxEvents entries', () {
      final recorder = TimelineRecorder(maxEvents: 3);

      for (var i = 0; i < 5; i++) {
        recorder.onQueryInvalidated('k$i');
      }

      expect(recorder.timelineHistory.map((e) => e.key), ['k2', 'k3', 'k4']);
    });

    test('ignores calls after dispose', () {
      final recorder = TimelineRecorder()..onQueryInvalidated('k');
      recorder.dispose();

      expect(
          () => recorder.onQueryFetched('k', null, 'success'), returnsNormally);
      expect(() => recorder.onCacheCleared(), returnsNormally);
      expect(recorder.timelineHistory, isEmpty);
    });
  });
}
