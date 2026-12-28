import 'dart:io';
import 'dart:convert';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:fresh_guard/src/core/auth_client.dart';
import 'package:fresh_guard/src/features/auth/server_auth.dart';
import 'package:fresh_guard/src/features/shipments/server_shipments.dart';
import 'package:fresh_guard/src/features/shipments/shipment_details.dart';
import 'package:fresh_guard/src/features/shipments/apple_panel.dart';
import 'package:fresh_guard/src/theme/app_theme.dart';

import 'offers_test.dart' show Memory;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Apple live simulation and report', (t) async {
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
        (r) => r['product'] == 'apple' && r['number'] % 2 == i,
      );
      final server = ServerShipments(auth, () async {});
      server.focus(shipment['id']);
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: i == 0 ? appTheme : darkTheme,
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
        for (int j = 0; j < 200 && f.evaluate().isEmpty; j++) {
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
      final scene = i == 0 ? 'healthy' : 'mixed';
      final start = find.byKey(const ValueKey('start-monitor'));
      for (
        int step = 0;
        step < 100 &&
            start.evaluate().isEmpty &&
            find.byType(ApplePanel).evaluate().isEmpty;
        step++
      ) {
        await t.pump(const Duration(milliseconds: 150));
      }
      if (start.evaluate().isNotEmpty) {
        debugPrint('READY $scene');
        final client = HttpClient();
        var ready = false;
        for (int j = 0; j < 900; j++) {
          final query = await client.getUrl(
            Uri.parse('${ApiClient.base}/demo7k/gate/$scene'),
          );
          final res = await query.close();
          if (await res.transform(utf8.decoder).join() == 'go') {
            ready = true;
            break;
          }
          await t.pump(const Duration(seconds: 1));
        }
        client.close();
        expect(ready, isTrue);
        await t.ensureVisible(start);
        await t.tap(start);
        debugPrint('START $scene');
      }
      final report = find.byKey(const ValueKey('apple-report'));
      for (int j = 0; j < 210 && report.evaluate().isEmpty; j++) {
        await t.pump(const Duration(seconds: 1));
        if (j % 20 == 0 && find.byType(ApplePanel).evaluate().isNotEmpty) {
          debugPrint(
            '$scene readings ${t.widget<ApplePanel>(find.byType(ApplePanel)).rows.length}',
          );
        }
      }
      expect(report, findsOneWidget);
      await wait(find.byKey(const ValueKey('frame-120')));
      final panel = t.widget<ApplePanel>(find.byType(ApplePanel));
      expect(panel.rows.length, 25);
      expect(panel.alarms.length, i == 0 ? 0 : 3);
      expect(applePercent(panel.rows.last), i == 0 ? '0.00%' : '17.65%');
      debugPrint('COMPLETE $scene');
      await t.pump(const Duration(seconds: 6));
      Future<void> reveal(Finder f) async {
        await Scrollable.ensureVisible(t.element(f), alignment: .12);
        await t.pump(const Duration(milliseconds: 650));
      }

      await reveal(report);
      await t.pump(const Duration(seconds: 6));
      if (i == 1) {
        final alert = find.byKey(const ValueKey('alert-70'));
        await reveal(alert);
        await t.tap(alert);
        await wait(find.byKey(const ValueKey('frame-70')));
        await t.pump(const Duration(seconds: 3));
        expect(t.widget<ApplePanel>(find.byType(ApplePanel)).index, 14);
        await t.tap(find.text('Latest'));
        await wait(find.byKey(const ValueKey('frame-120')));
        final inbox = await auth.trade('GET', '/notifications');
        final types = (inbox['items'] as List).map((v) => v['type']).toList();
        for (final k in ['watch', 'review', 'priority']) {
          expect(types.where((v) => v == 'monitor_apple_$k').length, 1);
        }
        await reveal(find.byKey(const ValueKey('apple-trend')));
        await t.pump(const Duration(seconds: 6));
      }
      await t.pumpWidget(const SizedBox.shrink());
      server.dispose();
      await auth.clear();
    }
  }, timeout: const Timeout(Duration(minutes: 38)));
}
