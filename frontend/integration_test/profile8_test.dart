import 'dart:convert';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:fresh_guard/src/core/auth_client.dart';
import 'package:fresh_guard/src/features/auth/server_auth.dart';
import 'package:fresh_guard/src/features/account/account_screen.dart';
import 'package:fresh_guard/src/features/settings/settings_screen.dart';
import 'package:fresh_guard/src/features/settings/edit_screen.dart';
import 'package:fresh_guard/src/features/settings/preferences.dart';
import 'package:fresh_guard/src/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TestStore implements SessionStore {
  String? raw;
  @override
  Future<String?> read() async => raw;
  @override
  Future<void> save(String? value) async {
    raw = value;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Server profile edits, session revocation, avatar and restore', (
    t,
  ) async {
    expect(ApiClient.base, 'http://10.0.2.2:8054');
    final store = TestStore();
    final auth = ServerAuth(ApiClient(() => 'en'), store);
    final other = ServerAuth(ApiClient(() => 'ar'), TestStore());
    const old = 'DemoPassword!1234',
        newPassword = 'UpdatedDemo!2026Test',
        email = 'phase5h1@example.org',
        changed = 'updated8@example.org';
    await other.login(email, old, remember: false);
    final user = await auth.login(email, old, remember: true);
    final prefs = Preferences(SharedPreferencesAsync());
    Widget shell(Widget home) => PreferencesScope(
      notifier: prefs,
      child: MaterialApp(
        theme: appTheme,
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          CountryLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: home,
      ),
    );
    await t.pumpWidget(shell(SettingsScreen(profile: user, auth: auth)));
    await t.pumpAndSettle();
    Future<void> save(Edit edit, List<String> values) async {
      final option = find.text(edit.en);
      await t.ensureVisible(option);
      await t.pumpAndSettle();
      await t.tap(option);
      await t.pumpAndSettle();
      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(values.length));
      for (final (i, v) in values.indexed) {
        final f = fields.at(i);
        await t.ensureVisible(f);
        await t.enterText(f, v);
        await t.pump();
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      final button = find.text('Save changes');
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      await t.tap(button);
      for (
        int i = 0;
        i < 120 && find.byType(EditScreen).evaluate().isNotEmpty;
        i++
      ) {
        await t.pump(const Duration(milliseconds: 150));
      }
      expect(find.byType(EditScreen), findsNothing);
      await t.pumpAndSettle();
      debugPrint('PASS ${edit.name}');
    }

    await save(Edit.business, ['Irbid', 'Main Street 12', old]);
    expect(user.data.city, 'Irbid');
    await save(Edit.email, [changed, changed, old]);
    expect(user.data.email, changed);
    await expectLater(
      other.profile(),
      throwsA(isA<AuthFailure>().having((e) => e.code, 'code', 'session')),
    );
    await save(Edit.phone, ['0791234568', old]);
    await save(Edit.password, [old, newPassword, newPassword]);
    await auth.saveAvatar(
      user,
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      ),
    );
    final restored = ServerAuth(ApiClient(() => 'ar'), store);
    final profile = await restored.restore();
    expect(profile!.avatar, user.avatar);
    expect(profile.data.phone, '+962791234568');
    expect(profile.data.address, 'Main Street 12');
    expect(await restored.logout(), isTrue);
    expect(store.raw, isNull);
    final next = await other.login(changed, newPassword, remember: false);
    expect(next.avatar, user.avatar);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(
      shell(
        Scaffold(
          body: AccountScreen(profile: next, server: other),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text(changed), findsWidgets);
    await t.pump(const Duration(seconds: 5));
    expect(await other.logout(), isTrue);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
