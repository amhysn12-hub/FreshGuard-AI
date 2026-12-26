import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fresh_guard/src/features/auth/in_memory_auth_repository.dart';
import 'package:fresh_guard/src/features/auth/registration_data.dart';
import 'package:fresh_guard/src/features/settings/edit_screen.dart';
import 'package:fresh_guard/src/features/settings/preferences.dart';
import 'package:fresh_guard/src/features/settings/settings_screen.dart';
import 'package:fresh_guard/src/features/settings/support.dart';
import 'package:fresh_guard/src/theme/app_theme.dart';
import 'package:fresh_guard/src/validators/input_validators.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

RegistrationData sample() => RegistrationData()
  ..names.setAll(0, ['Demo', 'Test', 'Omar', 'Family'])
  ..registration = 'TEST-01'
  ..birthDate = DateTime(2000, 1, 1)
  ..email = 'a@example.com'
  ..phone = '0790000000'
  ..nationalId = '1234567890'
  ..company = 'Test Farm'
  ..city = 'Irbid'
  ..address = 'Sample Street'
  ..type = 0;
const pw = 'TestPassword123!', next = 'UpdatedPassword456!';

class MemoryStore extends Fake implements SharedPreferencesAsync {
  final data = <String, Object>{};
  @override
  Future<bool?> getBool(String key) async => data[key] as bool?;
  @override
  Future<String?> getString(String key) async => data[key] as String?;
  @override
  Future<void> setBool(String key, bool value) async {
    data[key] = value;
  }

  @override
  Future<void> setString(String key, String value) async {
    data[key] = value;
  }
}

void main() {
  test('Only preferences survive a new preferences object', () async {
    final store = MemoryStore();
    Preferences(store)
      ..language(false)
      ..unit(true)
      ..theme(ThemeMode.dark);
    await Future<void>.delayed(Duration.zero);
    final loaded = Preferences(store);
    await loaded.load();
    expect(loaded.arabic, false);
    expect(loaded.fahrenheit, true);
    expect(loaded.mode, ThemeMode.dark);
    expect(store.data.keys, unorderedEquals(['arabic', 'fahrenheit', 'theme']));
  });

  test(
    'Password boundaries, missing character classes and invalid identifiers',
    () {
      for (final n in [14, 15, 32, 33]) {
        expect(
          InputValidators.validPassword("Aa1!${'x' * (n - 4)}"),
          n == 15 || n == 32,
        );
      }
      for (final v in [
        'aaaaaaaaaaaaaa1!',
        'AAAAAAAAAAAAAA1!',
        'AAAAAAAAaaaaaa!!',
        'AAAAAAAAaaaaaa11',
      ]) {
        expect(InputValidators.validPassword(v), false);
      }
      expect(InputValidators.normalizedPhone('٠٧٩٠٠٠٠٠٠٠', 'JO'), isNull);
      expect(InputValidators.phone('07900000000', 'JO'), false);
      expect(InputValidators.email('ab..c@example.com'), false);
    },
  );
  test('Credential changes protect both indexes and reject duplicate or invalid inputs', () async {
    final repo = InMemoryAuthRepository(), d = sample();
    expect(await repo.register(d, pw), true);
    expect(
      await repo.register(
        sample()
          ..email = 'b@example.com'
          ..phone = '0780000000'
          ..nationalId = '1111111111',
        pw,
      ),
      true,
    );
    final p = (await repo.login(d.email, pw))!;
    expect(
      await repo.updateCredentials(p, 'incorrect', email: 'new@example.com'),
      UpdateResult.wrongPassword,
    );
    expect(
      await repo.updateCredentials(p, pw, email: 'B@EXAMPLE.COM'),
      UpdateResult.duplicate,
    );
    expect(
      await repo.updateCredentials(
        p,
        pw,
        phone: '780000000',
        country: d.country,
      ),
      UpdateResult.duplicate,
    );
    expect(
      await repo.updateCredentials(
        p,
        pw,
        phone: '07900000000',
        country: d.country,
      ),
      UpdateResult.invalid,
    );
    expect(
      await repo.updateCredentials(p, pw, email: 'wrong'),
      UpdateResult.invalid,
    );
    expect(
      await repo.updateCredentials(p, pw, password: 'short'),
      UpdateResult.invalid,
    );
    expect(
      await repo.updateCredentials(p, pw, password: pw),
      UpdateResult.unchanged,
    );
    expect(await repo.login('a@example.com', pw), same(p));
    expect(
      await repo.updateCredentials(p, pw, email: 'NEW@example.com'),
      UpdateResult.saved,
    );
    expect(await repo.login('a@example.com', pw), null);
    expect(
      await repo.updateCredentials(
        p,
        pw,
        phone: '0770000000',
        country: d.country,
      ),
      UpdateResult.saved,
    );
    expect(await repo.login('0790000000', pw), null);
    expect(
      await repo.updateCredentials(p, pw, password: next),
      UpdateResult.saved,
    );
    expect(await repo.login('new@example.com', pw), null);
    expect(await repo.login('new@example.com', next), same(p));
    expect(await repo.login('+962770000000', next), same(p));
    expect(await repo.login('b@example.com', pw), isNot(same(p)));
    expect(repo.updateBusiness(p, sample()..city = '234'), false);
    expect(d.city, 'Irbid');
    expect(
      repo.updateBusiness(
        p,
        sample()
          ..city = 'عمّان'
          ..registration = 'other',
      ),
      true,
    );
    expect(d.city, 'عمّان');
    expect(d.registration, 'TEST-01');
  }, timeout: const Timeout(Duration(minutes: 3)));
  for (final ar in [true, false]) {
    testWidgets(
      'All pages, cancel edits, notification placeholder and sign out (ar=$ar)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final prefs = Preferences(MemoryStore())..arabic = ar;
        final profile = MerchantProfile(sample(), 'FG-1');
        final repo = InMemoryAuthRepository();
        int? result;
        await tester.pumpWidget(
          PreferencesScope(
            notifier: prefs,
            child: MaterialApp(
              theme: ar ? appTheme : darkTheme,
              locale: Locale(ar ? 'ar' : 'en'),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    result = await Navigator.push<int>(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            SettingsScreen(auth: repo, profile: profile),
                      ),
                    );
                  },
                  child: const Text('start'),
                ),
              ),
            ),
          ),
        );
        Future<void> tap(String text) async {
          final target = find.text(text).last;
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        await tester.pumpAndSettle();
        await tap('start');
        for (final e in Edit.values) {
          await tap(e.label(ar));
          expect(find.byType(EditScreen), findsOneWidget);
          if (e == Edit.business) {
            await tester.enterText(find.byType(TextFormField).first, 'Changed');
          }
          if (e == Edit.email) {
            await tester.enterText(find.byType(TextFormField).first, 'a@b.com');
            await tap(ar ? 'حفظ التغييرات' : 'Save changes');
            expect(
              find.text(ar ? 'البريد غير متطابق' : 'Emails do not match'),
              findsOneWidget,
            );
          }
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(profile.data.company, 'Test Farm');
        }
        for (final topic in Topic.values) {
          await tap(topic.label(ar));
          if (topic == Topic.alerts) {
            expect(find.text(ar ? 'قريبًا' : 'Coming Soon'), findsOneWidget);
          }
          if (topic == Topic.help) {
            await tester.tap(find.byType(ExpansionTile).first);
            await tester.pumpAndSettle();
          }
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }
        final exit = ar ? 'تسجيل الخروج' : 'Sign out';
        await tap(exit);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(result, isNull);
        await tap(exit);
        await tap(exit);
        expect(result, -1);
      },
    );
  }

  testWidgets('Submit all four forms and sign in with updated details', (
    tester,
  ) async {
    final repo = InMemoryAuthRepository(), d = sample();
    final profile = (await tester.runAsync(() async {
      await repo.register(d, pw);
      return repo.login(d.email, pw);
    }))!;
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final e in [Edit.business, Edit.phone, Edit.email, Edit.password]) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(e),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      EditScreen(edit: e, auth: repo, profile: profile),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final values = switch (e) {
        Edit.business => ['Replacement Farm'],
        Edit.phone => ['0770000000', pw],
        Edit.email => ['new@example.com', 'new@example.com', pw],
        Edit.password => [pw, next, next],
      };
      for (final (i, v) in values.indexed) {
        await tester.enterText(find.byType(TextFormField).at(i), v);
      }
      await tester.pumpAndSettle();
      final save = find.text('Save changes');
      await tester.ensureVisible(save);
      final callback =
          tester
                  .widget<FilledButton>(
                    find.widgetWithText(FilledButton, 'Save changes'),
                  )
                  .onPressed
              as Future<void> Function();
      await tester.runAsync(callback);
      await tester.pumpAndSettle();
      expect(find.byType(EditScreen), findsNothing, reason: e.name);
    }
    expect(d.company, 'Replacement Farm');
    expect(d.phone, '0770000000');
    expect(d.email, 'new@example.com');
    expect(
      await tester.runAsync(() => repo.login(d.email, next)),
      same(profile),
    );
  });
}
