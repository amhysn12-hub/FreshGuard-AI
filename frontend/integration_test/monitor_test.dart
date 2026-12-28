import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:fresh_guard/src/core/auth_client.dart';
import 'package:fresh_guard/src/features/auth/server_auth.dart';
import 'package:fresh_guard/src/features/shipments/server_shipments.dart';
import 'package:fresh_guard/src/features/shipments/shipment_details.dart';
import 'package:fresh_guard/src/features/shipments/monitor_charts.dart';
import 'package:fresh_guard/src/theme/app_theme.dart';

import 'offers_test.dart' show Memory;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Both traders open saved telemetry and review selected frames', (
    t,
  ) async {
    expect(ApiClient.base, 'http://10.0.2.2:8054');
    for (int i = 0; i < 2; i++) {
      final lang = i == 0 ? 'ar' : 'en';
      final auth = ServerAuth(ApiClient(() => lang), Memory());
      await auth.login(
        'phase5h$i@example.org',
        'DemoPassword!1234',
        remember: false,
      );
      final list = await auth.trade(
        'GET',
        i == 0 ? '/shipments/exports' : '/shipments/imports',
      );
      final shipment = (list['items'] as List).firstWhere(
        (r) => r['number'] % 3 == 2,
      );
      final server = ServerShipments(auth, () async {});
      server.focus(shipment['id']);
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: appTheme,
          debugShowCheckedModeBanner: false,
          locale: Locale(lang),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: const [
            CountryLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: ShipmentDetails(server),
        ),
      );
      Future<void> wait(Finder f) async {
        for (int j = 0; j < 100 && f.evaluate().isEmpty; j++) {
          await t.pump(const Duration(milliseconds: 150));
        }
        expect(f, findsWidgets);
      }

      final button = find.byKey(const ValueKey('monitor'));
      await wait(button);
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      await t.tap(button);
      await t.pump(const Duration(milliseconds: 500));
      await wait(find.byType(HistoryChart));
      await wait(find.byKey(const ValueKey('frame-120')));
      await t.pumpAndSettle();
      debugPrint('CAPTURE top $lang');
      await t.pump(const Duration(seconds: 5));
      final chart = find.byType(HistoryChart).first;

      await t.pumpAndSettle();
      final rect = t.getRect(chart);
      await t.tapAt(
        Offset(rect.left + 38 + (rect.width - 52) / 3, rect.center.dy),
      );
      await wait(find.byKey(const ValueKey('frame-40')));
      await t.pumpAndSettle();
      expect(find.text('19.00°C'), findsWidgets);
      debugPrint('CAPTURE peak $lang');
      await t.pump(const Duration(seconds: 5));
      await t.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -555),
      );
      await t.pumpAndSettle();
      await wait(find.byKey(const ValueKey('green-life')));
      await Scrollable.ensureVisible(
        t.element(find.byKey(const ValueKey('green-life'))),
        alignment: 0.05,
      );
      await t.pumpAndSettle();
      debugPrint('SCIENCE life $lang');
      await t.pump(const Duration(seconds: 4));

      await Scrollable.ensureVisible(
        t.element(find.byKey(const ValueKey('factors'))),
        alignment: 0.05,
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('explain')));
      await t.pumpAndSettle();
      expect(find.textContaining('13.50°C'), findsWidgets);
      debugPrint('SCIENCE override $lang');
      await t.pump(const Duration(seconds: 4));
      final plot = t.getRect(find.byKey(const ValueKey('factor-plot')));
      await t.tapAt(Offset(plot.right - 20, plot.center.dy));
      await t.pumpAndSettle();
      expect(
        find.textContaining(i == 0 ? 'الوزن الفعلي' : 'Effective weight'),
        findsOneWidget,
      );
      debugPrint('SCIENCE detail $lang');
      debugPrint('CAPTURE charts $lang');
      await t.pump(const Duration(seconds: 5));
      await t.pumpWidget(const SizedBox.shrink());
      server.dispose();
      await auth.clear();
    }
  });
}
