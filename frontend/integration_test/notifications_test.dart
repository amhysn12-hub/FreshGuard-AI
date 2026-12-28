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
import 'package:fresh_guard/src/features/notifications/server_inbox.dart';
import 'package:fresh_guard/src/theme/app_theme.dart';

import '../test/export_center_test.dart' show sample;
import 'offers_test.dart' show Memory;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Four isolated traders exchange notifications and decisions', (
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
    final offer = await seller.offerRequest(
      '/offers',
      body: ServerOffers.payload(sample(DateTime.now())),
    );
    final id = offer['id'];
    Future<Json> submit(int i) => users[i].trade(
      'POST',
      '/offers/$id/requests',
      body: {'confirmed': true},
    );
    Future<List> notices(int i) async =>
        (await users[i].trade('GET', '/notifications'))['items'];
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
    Finder card(Json r) => key('notice-${r["id"]}-request_received');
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

    int badge() => t
        .widget<HomeBottomNavigation>(find.byType(HomeBottomNavigation))
        .alerts;
    Future<void> open() async {
      await tap(find.byIcon(Icons.notifications_none_rounded));
      await until(
        () => t.widget<ServerInbox>(find.byType(ServerInbox)).store.loaded,
        'inbox',
      );
      await t.pumpAndSettle();
    }

    Future<void> decide(Json row, String action) async {
      await tap(card(row));
      await wait(find.text(row['buyer_phone']));
      await tap(key(action));
      await tap(key('confirm-inbox'));
      await until(
        () => t.widget<ListTile>(card(row)).onTap == null,
        'locked decision',
      );
      await t.pumpAndSettle();
    }

    await home(0, 'en');
    await wait(key(id));
    final x = await submit(1), y = await submit(2), z = await submit(3);
    await until(() => badge() == 3, 'poll for three unread');
    await open();
    await wait(find.text('3 awaiting decision'));
    await until(() => badge() == 0, 'read displayed');
    await wait(find.text('3 awaiting decision'));
    final original = (await notices(0))
        .firstWhere((e) => e['request_id'] == z['id']);
    expect(key('delete-${original["id"]}'), findsNothing);
    await tap(card(z));
    await wait(find.text(z['buyer_name']));
    await tap(find.byType(CloseButton));
    await tap(card(z));
    await wait(key('approve'));
    await users[3].trade('POST', '/import-requests/${z["id"]}/cancel');
    await until(
      () => key('approve').evaluate().isEmpty,
      'withdrawal closes decision',
    );
    await tap(find.byType(CloseButton));
    await wait(find.text('Importer cancelled the request'));
    final again = await submit(3);
    await wait(card(again));
    await until(() => badge() == 0, 'read new cards');
    await decide(x, 'reject');
    await decide(y, 'approve');
    await wait(find.text('0 awaiting decision'));
    expect(t.widget<ListTile>(card(again)).onTap, isNull);
    expect((await notices(1)).single['type'], 'request_rejected');
    expect((await notices(2)).single['type'], 'request_accepted');
    expect((await notices(3)).single['type'], 'request_auto_rejected');
    await tap(find.byIcon(Icons.home_rounded));
    expect(key(id), findsNothing);
    for (int i = 1; i <= 3; i++) {
      await home(i, i == 2 ? 'ar' : 'en');
      await until(() => badge() == 1, 'buyer result');
      await open();
      await until(() => badge() == 0, 'buyer read');
      final result = (await notices(i)).single;
      final tile = key('notice-${result["request_id"]}-${result["type"]}');
      expect(t.widget<ListTile>(tile).onTap, isNull);
      if (i == 2) {
        await wait(find.text('تمت الموافقة على طلبك'));
        await tap(key('delete-${result["id"]}'));
        await tap(find.text('إلغاء'));
        expect(tile, findsOneWidget);
        await tap(key('delete-${result["id"]}'));
        await tap(key('confirm-inbox'));
        await wait(find.text('لا توجد إشعارات بعد'));
        expect(await notices(i), isEmpty);
      }
    }
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
    for (final u in users) {
      expect(await u.logout(), isTrue);
    }
  });
}
