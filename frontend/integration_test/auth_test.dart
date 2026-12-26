import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fresh_guard/main.dart';
import 'package:fresh_guard/src/core/auth_client.dart';
import 'package:fresh_guard/src/features/settings/preferences.dart';
import 'package:fresh_guard/src/features/auth/server_auth.dart';
import 'package:fresh_guard/src/features/auth/register_screen.dart';
import 'package:fresh_guard/src/features/home/home_screen.dart';
import 'package:fresh_guard/src/features/account/account_screen.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Demo server only: register, sign in, restore, renew, logout', (
    t,
  ) async {
    expect(ApiClient.base, 'http://10.0.2.2:8054');
    final prefs = Preferences(SharedPreferencesAsync());
    const email = 'flutter5e@example.org', password = 'FreshDemo!2026Test';
    final store = DeviceStore();
    expect(await store.read(), isNull);
    Future<void> settle() async {
      await t.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 24),
      );
    }

    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await settle();
      await t.tap(f);
      await settle();
    }

    Future<void> fill(List<String> values) async {
      for (final (i, v) in values.indexed) {
        final field = find.byType(TextFormField).at(i);
        await t.ensureVisible(field);
        await t.enterText(field, v);
        await t.pump();
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await settle();
    }

    final filled = find.byWidgetPredicate((w) => w is FilledButton);
    await t.pumpWidget(MainApp(preferences: prefs));
    await settle();
    await tap(find.text('إنشاء حساب جديد'));
    final draft = t.widget<RegisterScreen>(find.byType(RegisterScreen)).draft;
    draft.birthDate = DateTime(1997, 2, 9);
    t
        .state<FormFieldState<DateTime>>(find.byType(FormField<DateTime>))
        .didChange(draft.birthDate);
    draft.type = 2;
    await fill([
      'Dana',
      'Khaled',
      'Sami',
      'Mansour',
      '0000007001',
      email,
      '0791234567',
    ]);
    await tap(filled.last);
    await fill(['Demo Harvest JO 001', 'FGJO001', 'Amman', 'Orchard Street 1']);
    await tap(filled.last);
    await fill([password, password]);
    await tap(filled.last);
    expect(find.byType(RegisterScreen), findsNothing);
    final probe = ServerAuth(ApiClient(() => 'ar'), store);
    Matcher failure(String code) =>
        throwsA(isA<AuthFailure>().having((e) => e.code, 'code', code));
    await expectLater(probe.register(draft, password), failure('duplicate'));
    draft.registration = 'FGJO002';
    await expectLater(
      probe.register(draft, password),
      failure('registry_mismatch'),
    );
    draft.registration = 'FGJO001';
    await fill([email, 'IncorrectTest!42']);
    await tap(filled.last);
    expect(find.text('بيانات الدخول غير صحيحة'), findsOneWidget);
    expect(await store.read(), isNull);
    await fill([email, password]);
    await tap(find.byType(Checkbox));
    await tap(filled.last);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(
      t.widget<HomeScreen>(find.byType(HomeScreen)).profile.data.company,
      'Demo Harvest JO 001',
    );
    await tap(find.text('حسابي').last);
    expect(find.byType(AccountScreen), findsOneWidget);
    final before = await store.read();
    expect(before != null && !before.contains(password), isTrue);
    await t.pumpWidget(const SizedBox());
    await settle();
    final service = ServerAuth(ApiClient(() => 'en'), store);
    expect((await service.restore())?.data.email, email);
    await service.ensureSession(force: true);
    expect(await store.read() != before, isTrue);
    expect((await service.profile()).data.names.first, 'Dana');
    prefs.arabic = false;
    await t.pumpWidget(MainApp(preferences: prefs));
    await settle();
    expect(find.byType(HomeScreen), findsOneWidget);
    await tap(find.byIcon(Icons.settings_outlined));
    final signOut = find.byIcon(Icons.logout);
    await t.scrollUntilVisible(
      signOut,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(signOut);
    await tap(find.text('Sign out').last);
    await settle();
    expect(find.byType(HomeScreen), findsNothing);
    expect(await store.read(), isNull);
    await fill([email, 'IncorrectTest!42']);
    await tap(filled.last);
    expect(find.text('Incorrect sign-in details'), findsOneWidget);
    final temp = ServerAuth(ApiClient(() => 'ar'), store);
    await temp.login(email, password, remember: false);
    expect(await store.read(), isNull);
    expect(await temp.logout(), isTrue);
  });
}
