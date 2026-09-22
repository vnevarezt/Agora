import 'package:flutter_test/flutter_test.dart';
import 'package:agora/data/sync/pull_policy.dart';

void main() {
  PullUrgency decide({
    Map<String, String> scopes = const {},
    String? cursor,
    String? openProjectId,
    bool peopleScopeVisible = false,
    bool positionsScopeVisible = false,
    bool fromOwnDevice = false,
    bool heartbeatExists = true,
  }) => decidePull(
    scopes: scopes,
    cursor: cursor,
    openProjectId: openProjectId,
    peopleScopeVisible: peopleScopeVisible,
    positionsScopeVisible: positionsScopeVisible,
    fromOwnDevice: fromOwnDevice,
    heartbeatExists: heartbeatExists,
  );

  test('own device pushes never trigger a pull', () {
    expect(
      decide(scopes: {'p1': '9'}, cursor: '1', fromOwnDevice: true),
      PullUrgency.none,
    );
  });

  test('nothing newer than the cursor → none', () {
    expect(
      decide(scopes: {'p1': '5', 'people': '3'}, cursor: '5'),
      PullUrgency.none,
    );
  });

  test('open project changed → immediate', () {
    expect(
      decide(scopes: {'p1': '9'}, cursor: '5', openProjectId: 'p1'),
      PullUrgency.immediate,
    );
  });

  test('people changed while a people-scope screen is visible → immediate', () {
    expect(
      decide(scopes: {'people': '9'}, cursor: '5', peopleScopeVisible: true),
      PullUrgency.immediate,
    );
  });

  test('the catalogue changed while settings is open → immediate', () {
    expect(
      decide(
        scopes: {'positions': '9'},
        cursor: '5',
        positionsScopeVisible: true,
      ),
      PullUrgency.immediate,
    );
  });

  // The two scopes are independent: a participants screen must not be woken
  // by a peer pruning the catalogue, and vice versa.
  test('a visible scope does not answer for the other one', () {
    expect(
      decide(scopes: {'positions': '9'}, cursor: '5', peopleScopeVisible: true),
      PullUrgency.lazy,
    );
    expect(
      decide(scopes: {'people': '9'}, cursor: '5', positionsScopeVisible: true),
      PullUrgency.lazy,
    );
  });

  test('off-screen changes → lazy (coalescing window)', () {
    expect(
      decide(scopes: {'p2': '9'}, cursor: '5', openProjectId: 'p1'),
      PullUrgency.lazy,
    );
    expect(decide(scopes: {'people': '9'}, cursor: '5'), PullUrgency.lazy);
    expect(
      decide(scopes: {'congregation': '9'}, cursor: '5'),
      PullUrgency.lazy,
    );
  });

  test('null cursor: a never-pulled congregation restores immediately', () {
    expect(
      decide(scopes: {'p1': '1'}, openProjectId: 'p1'),
      PullUrgency.immediate,
    );
    // Even for off-screen scopes — a fresh device is 100% out of date, so
    // there is nothing to gain by deferring the first pull.
    expect(decide(scopes: {'p2': '1'}), PullUrgency.immediate);
  });

  test('own-device heartbeat holds off only once we have pulled once', () {
    // Deliberately the opposite of what this asserted before. The two facts
    // are independent: the device id is persisted, so "the last push was
    // mine" can be true on a device that has never read the congregation
    // back — a browser profile that pushed once and then lost its local rows
    // was told there was nothing to fetch, permanently.
    expect(
      decide(scopes: {'p1': '1'}, fromOwnDevice: true),
      PullUrgency.immediate,
    );
    expect(
      decide(scopes: {'p1': '9'}, fromOwnDevice: true, cursor: '5'),
      PullUrgency.none,
    );
  });

  test('missing heartbeat doc: first-ever sync pulls, an already-synced '
      'device waits', () {
    expect(decide(heartbeatExists: false), PullUrgency.immediate);
    expect(decide(heartbeatExists: false, cursor: '5'), PullUrgency.none);
  });
}
