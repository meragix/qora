import 'dart:async';

import 'package:qora/qora.dart';
import 'package:qora_devtools_extension/qora_devtools_extension.dart';
import 'package:test/test.dart';

void main() {
  late QoraClient client;
  late Completer<int> pending;

  setUp(() {
    client = QoraClient();
    pending = Completer<int>();
    client.registerMutation<int, int>(
      'todos.create',
      mutator: (v, _) => pending.future,
      variables:
          QoraSerializer<int>(toJson: (v) => v, fromJson: (j) => j as int),
    );
  });

  tearDown(() {
    pending.complete(0);
    client.dispose();
  });

  Future<String> runningKey(MutationController<int, int, void> c) async {
    unawaited(c.mutate(1));
    await Future<void>.delayed(Duration.zero);
    return QoraClientTrackingGateway(client)
        .getCacheSnapshot()
        .mutations
        .single
        .key;
  }

  test('a running registered mutation is named by its mutationKey', () async {
    final key = await runningKey(MutationController<int, int, void>(
      options: const MutationOptions(mutationKey: 'todos.create'),
      registry: client.mutationRegistry,
      tracker: client,
    ));

    expect(key, 'todos.create');
  });

  test('a list queryKey in metadata is JSON encoded, not a cast error',
      () async {
    final key = await runningKey(MutationController<int, int, void>(
      mutator: (v) => pending.future,
      tracker: client,
      metadata: const {
        'queryKey': ['users'],
      },
    ));

    expect(key, '["users"]');
  });
}
