import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/model/query_view.dart';
import 'package:qora_devtools_overlay/src/features/settings/devtools_settings.dart';
import 'package:qora_devtools_overlay/src/source/query_source.dart';

QueryView _row(
  String key, {
  QoraState<Object?> state = const Initial<Object?>(),
  FetchStatus fetchStatus = FetchStatus.idle,
  int observers = 1,
  bool isStale = false,
}) =>
    queryViewOf(QueryDebugSnapshot(
      key: [key],
      state: state,
      fetchStatus: fetchStatus,
      observerCount: observers,
      isStale: isStale,
      createdAt: DateTime(2026),
      lastAccessedAt: DateTime(2026),
      gcTime: const Duration(minutes: 5),
    ));

Success<Object?> _data(int minute) =>
    Success<Object?>(data: 1, updatedAt: DateTime(2026, 1, 1, 0, minute));

void main() {
  final fresh = _row('fresh', state: _data(1));
  final stale = _row('stale', state: _data(3), isStale: true);
  final inactive = _row('inactive', state: _data(2), observers: 0);
  final error = _row('error', state: Failure<Object?>(error: 'x'));
  final paused = _row('paused', fetchStatus: FetchStatus.paused);
  final fetching = _row('fetching', fetchStatus: FetchStatus.fetching);
  final all = [fresh, stale, inactive, error, paused, fetching];

  List<String> keys(List<QueryView> rows) => [for (final r in rows) r.label];

  test('the rows have the statuses the fixtures claim', () {
    expect(
      [for (final r in all) r.status],
      [
        QueryStatus.fresh,
        QueryStatus.stale,
        QueryStatus.inactive,
        QueryStatus.error,
        QueryStatus.paused,
        QueryStatus.fetching,
      ],
    );
  });

  test('status sort puts the most urgent status first', () {
    expect(keys(arrangeQueries(all)), [
      'fetching',
      'paused',
      'error',
      'inactive',
      'stale',
      'fresh',
    ]);
  });

  test('updated sort puts recent data first and no data last', () {
    expect(keys(arrangeQueries(all, sort: QuerySort.updated)), [
      'stale',
      'inactive',
      'fresh',
      'error',
      'fetching',
      'paused',
    ]);
  });

  test('descending reverses the order', () {
    expect(
      keys(arrangeQueries(all, sort: QuerySort.key, descending: true)).first,
      'stale',
    );
  });

  test('chips narrow the list to their statuses', () {
    expect(
      keys(arrangeQueries(all,
          statuses: {QueryStatus.error, QueryStatus.stale})),
      ['error', 'stale'],
    );
  });

  test('hide inactive yields to the Inactive chip', () {
    expect(keys(arrangeQueries(all, hideInactive: true)),
        isNot(contains('inactive')));
    expect(
      keys(arrangeQueries(all,
          hideInactive: true, statuses: {QueryStatus.inactive})),
      ['inactive'],
    );
  });

  test('search matches the label without case', () {
    expect(keys(arrangeQueries(all, search: 'FRE')), ['fresh']);
  });

  test('toggling a status chip twice clears it', () {
    final settings = DevtoolsSettings();
    var notified = 0;
    settings.addListener(() => notified++);
    settings.toggleStatus(QueryStatus.error);
    expect(settings.statuses, {QueryStatus.error});
    settings.toggleStatus(QueryStatus.error);
    expect(settings.statuses, isEmpty);
    expect(notified, 2);
  });
}
