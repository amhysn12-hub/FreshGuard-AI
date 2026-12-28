import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:fresh_guard/src/core/auth_client.dart';
import 'package:fresh_guard/src/features/auth/server_auth.dart';
import 'package:fresh_guard/src/features/export/repositories/server_offers.dart';
import 'package:fresh_guard/src/features/home/home_screen.dart';
import 'package:fresh_guard/src/features/home/widgets/home_bottom_navigation.dart';
import 'package:fresh_guard/src/features/shipments/shipments_screen.dart';
import 'package:fresh_guard/src/theme/app_theme.dart';

import '../test/export_center_test.dart' show sample;
import 'offers_test.dart' show Memory;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Four traders share shipments, events and account totals', (
    t,
  ) async {
    expect(ApiClient.base, 'http://10.0.2.2:8054');
    final users = List.generate(
      4,
      (_) => ServerAuth(ApiClient(() => 'en'), Memory()),
    );
    final profiles = [
      for (int i = 0; i < 4; i++)
        await users[i].login(
          'inbox5kc${i + 1}@example.org',
          'InboxTest!Demo2026',
          remember: false,
        ),
    ];
    final seller = users.first;
    Future<void> until(bool Function() check, String name) async {
      for (int i = 0; i < 120; i++) {
        await t.pump(const Duration(milliseconds: 100));
        if (check()) return;
      }
      fail('Timed out: $name');
    }

    Future<void> wait(Finder f) =>
        until(() => f.evaluate().isNotEmpty, f.toString());
    Future<void> tap(Finder f) async {
      await wait(f);
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    Finder key(String k) => find.byKey(ValueKey(k));
    Future<void> home(int i, String lang) async {
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: appTheme,
          locale: Locale(lang),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: const [
            CountryLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: HomeScreen(
            auth: users[i],
            profile: profiles[i],
            onToggleLanguage: () {},
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    Future<Json> book(int buyer) async {
      final offer = await seller.offerRequest(
        '/offers',
        body: ServerOffers.payload(sample(DateTime.now())),
      );
      final req = await users[buyer].trade(
        'POST',
        '/offers/${offer['id']}/requests',
        body: {'confirmed': true},
      );
      await seller.trade('POST', '/import-requests/${req['id']}/accept');
      return (await seller.trade('GET', '/shipments/exports'))['items'].first
          as Json;
    }

    Future<void> nav(IconData icon) => tap(
      find.descendant(
        of: find.byType(HomeBottomNavigation),
        matching: find.byIcon(icon),
      ),
    );
    Future<void> count(int expected) async {
      await nav(Icons.person_outline_rounded);
      await until(
        () =>
            key('account-total').evaluate().isNotEmpty &&
            t.widget<Text>(key('account-total')).data == '$expected',
        'total $expected',
      );
    }

    Future<void> list({bool imports = false}) async {
      await nav(Icons.local_shipping_outlined);
      if (imports) await tap(find.byIcon(Icons.south_rounded));
    }

    Future<void> details(Json row) async {
      await tap(key(row['code']));
      await wait(key('event-created'));
      expect(find.textContaining('6,500'), findsOneWidget);
      expect(find.textContaining('°C'), findsNothing);
    }

    Future<void> action(String name, String event) async {
      await tap(key(name));
      await tap(key('confirm-shipment'));
      await wait(key('event-$event'));
      await t.pumpAndSettle();
    }

    final first = await book(1);
    await home(0, 'en');
    await count(1);
    await list();
    await details(first);
    expect(key('deliver'), findsNothing);
    await tap(key('dispatch'));
    await tap(find.text('Back'));
    await action('dispatch', 'dispatched');
    expect(key('cancel'), findsNothing);
    await home(1, 'ar');
    await list(imports: true);
    await details(first);
    expect(key('dispatch'), findsNothing);
    await action('deliver', 'delivered');
    expect(key('deliver'), findsNothing);
    await tap(find.byType(BackButton));
    await count(1);
    final second = await book(2);
    await home(2, 'en');
    await list(imports: true);
    await details(second);
    for (final name in ['dispatch', 'deliver', 'cancel']) {
      expect(key(name), findsNothing);
    }
    await seller.trade('POST', '/shipments/${second["id"]}/cancel');
    await wait(key('event-cancelled'));
    await tap(find.byType(BackButton));
    await wait(find.text('Cancelled'));
    await count(0);
    final third = await book(1);
    await home(0, 'ar');
    await list();
    await details(third);
    await action('cancel', 'cancelled');
    await tap(find.byType(BackButton));
    await count(1);
    final summary = await seller.trade('GET', '/shipments/summary');
    expect(summary, {'exports': 3, 'imports': 0, 'account_total': 1});
    await home(3, 'en');
    await list();
    await until(
      () =>
          t
              .widget<ShipmentsScreen>(find.byType(ShipmentsScreen))
              .server!
              .accountTotal ==
          0,
      'empty account',
    );
    await wait(find.text('No shipments in this section'));
    await count(0);
    for (final suffix in ['', '/events']) {
      await expectLater(
        users[3].trade('GET', '/shipments/${first["id"]}$suffix'),
        throwsA(
          isA<AuthFailure>().having((e) => e.code, 'code', 'shipment_missing'),
        ),
      );
    }
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
    for (final u in users) {
      expect(await u.logout(), isTrue);
    }
  });
}
