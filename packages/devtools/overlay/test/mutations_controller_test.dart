import 'package:flutter_test/flutter_test.dart';
import 'package:qora_devtools_overlay/src/features/mutations/mutations_controller.dart';
import 'package:qora_devtools_overlay/src/model/mutation_view.dart';
import 'package:qora_devtools_overlay/src/source/timeline_recorder.dart';

void main() {
  late TimelineRecorder recorder;
  late MutationsController controller;

  setUp(() {
    recorder = TimelineRecorder(maxEvents: 2);
    controller = MutationsController(recorder);
  });

  tearDown(() {
    controller.dispose();
    recorder.dispose();
  });

  test('shows calls recorded before it was created', () {
    final early = TimelineRecorder()..onMutationStarted('a', 'k', null);
    final c = MutationsController(early);
    addTearDown(early.dispose);
    addTearDown(c.dispose);

    expect(c.mutations.map((m) => m.id), ['a']);
  });

  test('the selection follows its call as it settles', () async {
    var notified = 0;
    controller.addListener(() => notified++);
    recorder.onMutationStarted('a', 'k', {'v': 1});
    controller.select(recorder.mutation('a')!);

    recorder.onMutationSettled('a', true, 'done');
    await pumpEventQueue();

    expect(controller.selected?.outcome, MutationOutcome.success);
    expect(controller.selected?.data, 'done');
    expect(notified, 3);
  });

  test('the selection is lost when its call leaves the history', () async {
    recorder.onMutationStarted('a', 'k', null);
    controller.select(recorder.mutation('a')!);

    recorder
      ..onMutationStarted('b', 'k', null)
      ..onMutationStarted('c', 'k', null);
    await pumpEventQueue();

    expect(controller.selectedId, 'a');
    expect(controller.selected, isNull);
    expect(controller.mutations.map((m) => m.id), ['b', 'c']);
  });

  test('stops listening once disposed', () async {
    final r = TimelineRecorder();
    final c = MutationsController(r);
    var notified = 0;
    c.addListener(() => notified++);
    c.dispose();

    r.onMutationStarted('a', 'k', null);
    await pumpEventQueue();

    expect(notified, 0);
    r.dispose();
  });
}
