import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/core/auth_client.dart';
import 'package:fresh_guard/src/features/auth/server_auth.dart';
import 'package:fresh_guard/src/features/shipments/server_shipments.dart';
import 'package:fresh_guard/src/features/shipments/monitor_dashboard.dart';
import 'package:fresh_guard/src/features/shipments/monitor_charts.dart';

import 'server_auth_test.dart' as f;

const id = '00000000-0000-0000-0000-000000000001';
const root = '/shipments/$id/monitoring';

class Link extends f.Fake {
  int starts = 0;
  bool offline = false;
  @override
  Future<Json> request(
    String action, {
    Json? body,
    String? access,
    String? method,
  }) async {
    if (offline) throw const AuthFailure('unavailable');
    if (action == '$root/start') {
      starts++;
      return {};
    }
    if (action == root) {
      return {
        'status': starts == 0 ? 'idle' : 'queued',
        'readings': [],
        'shipment': {'status': 'in_transit'},
      };
    }
    return super.request(action, body: body, access: access, method: method);
  }
}

void main() {
  test('monitor routes and invalid identifiers', () {
    checkRoute('GET', '$root/frames/120');
    checkRoute('POST', '$root/start');
    for (final path in [
      '$root/frames/../1',
      '$root/start',
      '$root/frames/-1',
    ]) {
      expect(() => checkRoute('GET', path), throwsA(isA<AuthFailure>()));
    }
  });
  testWidgets('polling survives disconnection without starting another job', (
    t,
  ) async {
    final link = Link();
    final auth = ServerAuth(
      link,
      f.Store(),
      clock: () => DateTime.utc(2026, 12, 26, 10),
    );
    await auth.login('a@example.org', 'not-stored', remember: false);
    final repo = ServerShipments(auth, () async {});
    await t.pumpWidget(
      MaterialApp(
        home: MonitorDashboard(repo, const {'id': id, 'code': 'FG-1'}),
      ),
    );
    await t.pump();
    await t.tap(find.byKey(const ValueKey('start-monitor')));
    await t.pump();
    expect(link.starts, 1);
    link.offline = true;
    await t.pump(const Duration(seconds: 6));
    await t.pump();
    expect(find.textContaining('Update failed'), findsOneWidget);
    link.offline = false;
    await t.pump(const Duration(seconds: 6));
    await t.pump();
    expect(find.textContaining('Update failed'), findsNothing);
    expect(link.starts, 1);
    await t.pumpWidget(const SizedBox());
    repo.dispose();
    await auth.clear();
  });
  testWidgets('missing intervals snap to saved points only', (t) async {
    int? selected;
    await t.pumpWidget(
      MaterialApp(
        home: HistoryChart(
          [
            for (int i in [0, 2, 24])
              {
                'simulated_minutes': i * 180,
                'elapsed_seconds': 5 * i,
                'air_temperature': 14.0,
                'new_target': 13.5,
              },
          ],
          0,
          (i) => selected = i,
          temperature: true,
        ),
      ),
    );
    await t.tapAt(const Offset(38 + 748 / 12, 80));
    expect(selected, 1);
  });
}
