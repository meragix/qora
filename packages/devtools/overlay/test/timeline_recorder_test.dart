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

    test('a settle without start is a new call of the same mutation', () {
      // The core reuses a controller id for each call, and settles without
      // a start when onMutate throws or an optimistic result shows offline.
      final recorder = TimelineRecorder()
        ..onMutationStarted('m', 'posts', {'call': 1})
        ..onMutationSettled('m', true, 'first')
        ..onMutationStarted('other', 'k', null)
        ..onMutationSettled('m', false, 'onMutate failed');

      final call = recorder.mutation('m')!;
      expect(call.variables, isNull);
      expect(call.error, 'onMutate failed');
      expect(call.key, 'posts');
      expect(call.elapsed, isNull);
      expect(recorder.mutations.map((m) => m.id), ['other', 'm']);
      final settle = recorder.timelineHistory.last;
      expect(settle.key, 'posts');
      expect(settle.duration, isNull);
    });

    test('a full history drops a settled call before a running one', () {
      final recorder = TimelineRecorder(maxEvents: 2)
        ..onMutationStarted('a', 'k', null)
        ..onMutationStarted('b', 'k', null)
        ..onMutationSettled('b', true, null)
        ..onMutationStarted('c', 'k', null);

      expect(recorder.mutations.map((m) => m.id), ['a', 'c']);
    });

    test('a running call pushed out of the history keeps key and duration', () {
      final recorder = TimelineRecorder(maxEvents: 2)
        ..onMutationStarted('a', 'posts', 1)
        ..onMutationStarted('b', 'k', null)
        ..onMutationStarted('c', 'k', null);
      expect(recorder.mutation('a'), isNull);

      recorder.onMutationSettled('a', true, 'ok');

      final a = recorder.mutation('a')!;
      expect(a.key, 'posts');
      expect(a.variables, 1);
      expect(a.elapsed, isNotNull);
      expect(recorder.timelineHistory.last.key, 'posts');
      expect(recorder.timelineHistory.last.duration, isNotNull);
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
