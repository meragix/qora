import 'package:flutter_test/flutter_test.dart';
import 'package:qora_devtools_overlay/src/features/timeline/timeline_notifier.dart';
import 'package:qora_devtools_overlay/src/source/timeline_recorder.dart';

void main() {
  late TimelineRecorder recorder;
  late TimelineNotifier notifier;

  setUp(() {
    recorder = TimelineRecorder();
    notifier = TimelineNotifier(recorder);
  });

  tearDown(() {
    notifier.dispose();
    recorder.dispose();
  });

  Future<void> emit(List<String> keys) async {
    for (final k in keys) {
      recorder.onQueryInvalidated(k);
    }
    await pumpEventQueue();
  }

  List<String?> shown() => [for (final e in notifier.filteredEvents) e.key];

  test('buffers events while paused instead of dropping them', () async {
    await emit(['a']);
    notifier.togglePause();
    await emit(['b', 'c']);

    expect(shown(), ['a']);
    expect(notifier.pendingCount, 2);

    notifier.togglePause();

    expect(shown(), ['c', 'b', 'a']);
    expect(notifier.pendingCount, 0);
  });

  test('the shown list does not change while paused', () async {
    await emit([for (var i = 0; i < 200; i++) 'old$i']);
    notifier.togglePause();
    await emit([for (var i = 0; i < 250; i++) 'k$i']);

    expect(shown(), hasLength(200));
    expect(shown().first, 'old199');
    expect(notifier.pendingCount, 250);

    notifier.togglePause();

    expect(shown(), hasLength(200));
    expect(shown().first, 'k249');
    expect(shown().last, 'k50');
    expect(notifier.pendingCount, 0);
  });

  test('notifies once per buffered event, so the pill count updates', () async {
    notifier.togglePause();
    var calls = 0;
    notifier.addListener(() => calls++);

    await emit(['a', 'b']);

    expect(calls, 2);
  });

  test('clear drops the buffered events too', () async {
    notifier.togglePause();
    await emit(['a']);

    notifier.clear();
    notifier.togglePause();

    expect(shown(), isEmpty);
    expect(notifier.pendingCount, 0);
  });

  test('query history includes events buffered by the pause', () async {
    notifier.togglePause();
    await emit(['a']);

    expect(notifier.eventsFor('a'), hasLength(1));
  });

  test('filter ignores case on keys as on types', () async {
    await emit(['["Users",1]', 'posts']);

    notifier.setFilter('users');
    expect(shown(), ['["Users",1]']);

    notifier.setFilter('INVALID');
    expect(shown(), hasLength(2));
  });
}
