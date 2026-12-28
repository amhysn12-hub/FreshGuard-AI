import 'package:flutter/material.dart';
import 'settings_test.dart' show MemoryStore;
import 'package:fresh_guard/src/features/settings/preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/core/auth_client.dart';
import 'package:fresh_guard/src/features/auth/server_auth.dart';
import 'package:fresh_guard/src/features/shipments/monitor_dashboard.dart';
import 'package:fresh_guard/src/features/shipments/server_shipments.dart';

import 'server_auth_test.dart' as f;
import 'monitor_test.dart' show root, id;

class BananaLink extends f.Fake {
  @override
  Future<Json> request(
    String action, {
    Json? body,
    String? access,
    String? method,
  }) async {
    if (action == root) {
      return {
        'status': 'running',
        'mode': 'dynamic',
        'alerts': [],
        'readings': <Json>[
          {
            'elapsed_seconds': 0,
            'simulated_minutes': 0,
            'air_temperature': 14.0,
            'new_target': 13.8,
            'cooling_available': true,
            'reason': 'stable',
            'detected_count': 10,
            'ripe_count': 4,
            'unripe_count': 6,
            'rotten_count': 0,
            'overripe_count': 0,
            'uncertain_count': 0,
            'filtered_ripeness': 40.0,
          },
        ],
      };
    }
    if (action.startsWith('$root/frames/')) {
      throw const AuthFailure('unavailable');
    }
    return super.request(action, body: body, access: access, method: method);
  }
}

void main() {
  testWidgets('banana retains cooling and ripeness without apple flags', (
    t,
  ) async {
    final auth = ServerAuth(
      BananaLink(),
      f.Store(),
      clock: () => DateTime.utc(2026, 12, 26, 10),
    );
    await auth.login('a@example.org', 'not-stored', remember: false);
    final repo = ServerShipments(auth, () async {});
    final prefs = Preferences(MemoryStore());
    await t.pumpWidget(
      PreferencesScope(
        notifier: prefs,
        child: MaterialApp(
          home: MonitorDashboard(repo, const {
            'id': id,
            'code': 'FG-1',
            'product': 'banana',
          }),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('fruit-chart')), findsOneWidget);
    expect(find.byKey(const ValueKey('temp-chart')), findsOneWidget);
    expect(find.byKey(const ValueKey('apple-health')), findsNothing);
    expect(find.text('13.80°C'), findsWidgets);
    prefs.fahrenheit = true;
    await t.pumpWidget(
      PreferencesScope(
        notifier: prefs,
        child: MaterialApp(
          home: MonitorDashboard(repo, const {
            'id': id,
            'code': 'FG-1',
            'product': 'banana',
          }),
        ),
      ),
    );
    await t.pump();
    expect(find.text('56.84°F'), findsWidgets);
    expect(find.text('57.20°F'), findsWidgets);
    prefs.fahrenheit = false;
    await t.pumpWidget(
      PreferencesScope(
        notifier: prefs,
        child: MaterialApp(
          home: MonitorDashboard(repo, const {
            'id': id,
            'code': 'FG-1',
            'product': 'banana',
          }),
        ),
      ),
    );
    await t.pump();
    expect(find.text('13.80°C'), findsWidgets);
    await t.pumpWidget(const SizedBox());
    repo.dispose();
    await auth.clear();
  });
}

