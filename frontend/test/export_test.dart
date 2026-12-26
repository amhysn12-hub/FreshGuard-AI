import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/features/auth/registration_data.dart';
import 'package:fresh_guard/src/features/export/create_export_screen.dart';
import 'package:fresh_guard/src/features/export/models/export_draft.dart';
import 'package:fresh_guard/src/features/export/repositories/in_memory_export_repository.dart';
import 'package:fresh_guard/src/features/export/validators/export_validators.dart';
import 'package:fresh_guard/src/theme/app_theme.dart';

void main() {
  test('Weights', () {
    for (final value in [
      '0',
      '-1',
      '1.2.3',
      '3e4',
      'abc',
      '0.00',
      '١٥',
      '۲۵',
      '9.999',
      '40.001',
      '10.0000',
      '15,2',
      ' 20',
      '-10',
      '1e1',
      '',
    ]) {
      expect(ExportValidators.quantity(value), false);
    }
    for (final value in ['24', '10.125', '40']) {
      expect(ExportValidators.quantity(value), true);
    }
  });
  test(
    'Owner isolation, independent snapshots and automatic image selection',
    () {
      final a = MerchantProfile(RegistrationData(), 'FG-1'),
          b = MerchantProfile(RegistrationData(), 'FG-2');
      final repo = InMemoryExportRepository();
      final d = ExportDraft()..choose(Fruit.apple);
      repo.save(a, d);
      d.choose(Fruit.banana);
      expect(d.imageAsset, 'assets/images/shipments/banana.png');
      expect(repo.read(a)!.imageAsset, 'assets/images/shipments/apple.png');
      expect(repo.read(b), isNull);
      expect(repo.save(b, d), false);
      repo.save(b, ExportDraft()..choose(Fruit.banana));
      repo.read(a)!.choose(Fruit.banana);
      expect(repo.read(a)!.fruit, Fruit.apple);
      expect(repo.read(b)!.fruit, Fruit.banana);
    },
  );
  for (final ar in [true, false]) {
    testWidgets('Product form, validation, save and reopen ar=$ar', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final owner = MerchantProfile(RegistrationData(), 'FG-user');
      final repo = InMemoryExportRepository.instance;
      await tester.pumpWidget(
        MaterialApp(
          theme: ar ? appTheme : darkTheme,
          locale: Locale(ar ? 'ar' : 'en'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            CountryLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => Navigator.push<void>(
                c,
                MaterialPageRoute(
                  builder: (_) =>
                      CreateExportScreen(owner: owner, saved: repo.read(owner)),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      Future<void> tap(String label) async {
        final f = find.text(label).last;
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      Future<void> enter(String key, String value) async {
        final f = find.byKey(ValueKey(key));
        await tester.ensureVisible(f);
        await tester.enterText(f, value);
        await tester.pumpAndSettle();
      }

      final next = ar ? 'التالي' : 'Next',
          save = ar ? 'حفظ كمسودة' : 'Save draft';
      await tester.pumpAndSettle();
      await tap('open');
      await tap(next);
      expect(
        find.text(ar ? 'هذا الحقل مطلوب' : 'This field is required'),
        findsWidgets,
      );
      await tap(ar ? 'تفاح' : 'Apples');
      await tap(ar ? 'موز' : 'Bananas');
      await enter('quantity', '-1');
      await tap(save);
      expect(repo.read(owner), isNull);
      await enter('quantity', '12.5');
      await tap(ar ? 'نوع التعبئة' : 'Packaging');
      await tap(ar ? 'كراتين' : 'Cartons');
      await tap(save);
      final draft = repo.read(owner)!;
      expect(draft.quantity, '12.5');
      expect(draft.packing, Packing.cartons);

      expect(draft.origin, isNull);
      draft.origin = Country.parse('JO');
      repo.save(owner, draft);
      await tap('open');
      expect(find.text('12.5'), findsOneWidget);
      await tap(next);
      expect(find.byKey(const ValueKey('from')), findsOneWidget);
      expect(find.byType(CreateExportScreen), findsOneWidget);
    });
  }
}
