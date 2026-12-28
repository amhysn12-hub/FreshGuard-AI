import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/theme/app_theme.dart';
import 'package:fresh_guard/src/features/shipments/apple_panel.dart';
import 'package:fresh_guard/src/features/notifications/server_inbox.dart';
import 'package:fresh_guard/src/features/notifications/server_notifications.dart';
import 'package:fresh_guard/src/localization/app_strings.dart';

void main() {
  test('three distinct notices in each locale', () {
    for (final ar in [true, false]) {
      final t = AppStrings(ar);
      final labels = {
        for (final k in ['watch', 'review', 'priority'])
          noticeTitle(
            Notice({
              'id': 'id',
              'request_id': 'rq',
              'offer_id': 'of',
              'type': 'monitor_apple_$k',
              'request_status': 'accepted',
              'offer_code': 'code',
              'request_code': 'req',
              'company': 'company',
              'product': 'apple',
              'quantity_tons': '12',
              'created_at': '2026-12-28T00:00:00Z',
              'can_delete': true,
            }),
            t,
          ),
      };
      expect(labels.length, 3);
      expect(labels.contains(t.alerts), isFalse);
    }
  });
  for (final ar in [true, false]) {
    for (final dark in [true, false]) {
      testWidgets('apple charts and alerts ar=$ar dark=$dark', (t) async {
        t.view.physicalSize = const Size(360, 740);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final rows = List.generate(
          25,
          (i) => <String, dynamic>{
            'elapsed_seconds': i * 5,
            'simulated_minutes': i * 180,
            'detected_count': i == 0 ? 0 : 86,
            'uncertain_count': i == 0 ? 0 : 1,
            'quality_status': i == 0 ? 'insufficient' : 'ok',
            'disease_counts': {
              'Healthy': i == 0 ? 0 : 70,
              'Black Pox': i == 0 ? 0 : 9,
              'Anthracnose': i == 0 ? 0 : 6,
              'Powdery Mildew': 0,
            },
            'apple_assessment': {
              'status': i == 0 ? 'unknown' : 'priority',
              'known': i == 0 ? 0 : 85,
              'suspected': i == 0 ? 0 : 15,
              'ratio': i == 0 ? null : 15 / 85,
            },
          },
        );
        int selected = 24;
        await t.pumpWidget(
          MaterialApp(
            theme: dark ? darkTheme : appTheme,
            locale: Locale(ar ? 'ar' : 'en'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: SingleChildScrollView(
                child: StatefulBuilder(
                  builder: (context, update) => ApplePanel(
                    rows: rows,
                    index: selected,
                    alarms: const [
                      {'type': 'apple_watch', 'start_second': 25},
                    ],
                    report: const {
                      'highest': 'priority',
                      'peak': 15 / 85,
                      'usable_frames': 24,
                    },
                    onSelect: (i) => update(() => selected = i),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('17.65%'), findsWidgets);
        Future<void> tap(Finder f) async {
          await Scrollable.ensureVisible(t.element(f), alignment: .4);
          await t.pumpAndSettle();
          await t.tap(f);
          await t.pumpAndSettle();
        }

        for (final k in [
          'apple-ring',
          'apple-types',
          'apple-count',
          'apple-why',
        ]) {
          await tap(
            find.descendant(
              of: find.byKey(ValueKey(k)),
              matching: find.byType(ExpansionTile),
            ),
          );
        }
        await tap(find.byKey(const ValueKey('alert-25')));
        expect(selected, 5);
        await tap(find.byKey(const ValueKey('ratio')));
        expect(selected, inInclusiveRange(9, 12));
        expect(applePercent(rows.first), '—');
        expect(t.takeException(), isNull);
      });
    }
  }
}
