import 'package:flutter_test/flutter_test.dart';
import 'package:qora_devtools_overlay/src/source/timeline_recorder.dart';
import 'package:qora_devtools_overlay/src/model/mutation_view.dart';
import 'package:qora_devtools_overlay/src/model/timeline_event.dart';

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

      final calls = recorder.mutations;
      expect(calls, hasLength(1));
      expect(calls.single.variables, same(user));
      expect(calls.single.key, 'users');
      expect(calls.single.outcome, MutationOutcome.success);
      expect(calls.single.data, {'id': 1});
    });

    test('keeps the last maxEvents entries', () {
      final recorder = TimelineRecorder(maxEvents: 3);

      for (var i = 0; i < 5; i++) {
        recorder.onQueryInvalidated('k$i');
      }

      expect(recorder.timelineHistory.map((e) => e.key), ['k2', 'k3', 'k4']);
    });

    test('keeps the last maxEvents mutation calls, a settled one in place', () {
      final recorder = TimelineRecorder(maxEvents: 2)
        ..onMutationStarted('a', 'k', null)
        ..onMutationStarted('b', 'k', null)
        ..onMutationSettled('a', false, 'boom');

      expect(recorder.mutations.map((m) => m.id), ['a', 'b']);
      expect(recorder.mutations.first.error, 'boom');
      expect(recorder.mutations.first.elapsed, isNotNull);

      recorder.onMutationStarted('c', 'k', null);

      expect(recorder.mutations.map((m) => m.id), ['b', 'c']);
      expect(recorder.mutation('a'), isNull);
    });

    test('records a call first seen settled, without key or duration', () {
      final recorder = TimelineRecorder()..onMutationSettled('m', true, 1);

      final call = recorder.mutation('m')!;
      expect(call.key, '');
      expect(call.outcome, MutationOutcome.success);
      expect(call.startSeen, isFalse);
      expect(call.elapsed, isNull);
      expect(recorder.timelineHistory.single.duration, isNull);
      expect(recorder.timelineHistory.single.key, isNull);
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
