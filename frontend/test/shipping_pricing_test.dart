import 'package:fresh_guard/src/features/export/models/market_city.dart';
import 'package:fresh_guard/src/validators/markets.dart';
import 'package:fresh_guard/src/features/export/repositories/in_memory_offer_repository.dart';
import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/features/auth/registration_data.dart';
import 'package:fresh_guard/src/features/export/create_export_screen.dart';
import 'package:fresh_guard/src/features/export/models/export_draft.dart';
import 'package:fresh_guard/src/features/export/models/shipping_details.dart';
import 'package:fresh_guard/src/features/export/repositories/in_memory_export_repository.dart';
import 'package:fresh_guard/src/features/export/validators/export_validators.dart';
import 'package:fresh_guard/src/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MarketCity irbid, amman, riyadh, dubai;
  setUpAll(() {
    final jo = MarketCity.load('JO');
    irbid = jo.firstWhere((c) => c.en == 'Irbid');
    amman = jo.firstWhere((c) => c.en == 'Amman');
    riyadh = (MarketCity.load('SA')).firstWhere((c) => c.en == 'Riyadh');
    dubai = (MarketCity.load('AE')).firstWhere((c) => c.en == 'Dubai');
  });
  test('Same precision and no redundant zeros for every offer currency', () {
    for (final currency in Markets.currencies) {
      final d = ShippingDetails()..currency = currency;
      for (final e in {
        '520': '520',
        '520.00': '520',
        '520.50': '520.5',
        '520.25': '520.25',
        '1500.01': '1,500.01',
      }.entries) {
        d.price = e.key;
        expect(d.displayedPrice, e.value);
      }
      d.price = '520.125';
      expect(d.total('10'), isNull);
      d.price = '520.25';
      expect(d.total('12.5'), '6,503.13');
      d.price = '0.01';
      expect(d.total('10.499'), '0.1');
      expect(d.total('10.500'), '0.11');
    }
  });
  test('Exact amounts and unsupported prices', () {
    final d = ShippingDetails()..price = '520';
    expect(d.total('12.5'), '6,500');
    d.price = '0.001';
    expect(d.total('10.5'), isNull);
    d.currency = 'USD';
    expect(d.total('10'), isNull);
    d.price = '0.10';
    expect(d.total('10.15'), '1.02');
    d.price = '1000000';
    expect(d.total('40'), '40,000,000');
    for (final price in [
      '٠٫٠٠١',
      '۱۲',
      '0',
      '-3',
      'NaN',
      '2e4',
      'abc',
      '1.123',
      '1000000.01',
      '1,5',
      '1.2.3',
      'Infinity',
      ' 23',
      '',
    ]) {
      d.price = price;
      expect(d.total('10'), isNull, reason: price);
    }
    d.price = '500';
    d.currency = 'EUR';
    expect(d.total('12'), isNull);
  });
  test('Schedule, restricted destinations, consent, snapshot, deduplication and exact expiry', () async {
    var now = DateTime(2026, 12, 26, 15);
    final repo = InMemoryOfferRepository(clock: () => now);
    final owner = MerchantProfile(RegistrationData()..company = 'Farm', 'FG-1');
    final draft = ExportDraft()
      ..fruit = Fruit.apple
      ..quantity = '12.5'
      ..packing = Packing.crates
      ..origin = Country.parse('JO');
    final d = draft.shipping
      ..ship = DateTime(2026, 12, 28)
      ..arrival = DateTime(2026, 12, 31)
      ..fromCity = irbid
      ..toCity = amman
      ..price = '520'
      ..departure = Country.parse('JO')
      ..destination = Country.parse('JO');
    expect(repo.publish(owner, draft, confirmed: true), isNull);
    d.ship = DateTime(2026, 12, 29);
    expect(d.days, 2);
    expect(d.validDate(DateTime(2026, 12, 28), now, isArrival: true), false);
    expect(d.validDate(d.ship!, now, isArrival: true), true);
    for (final iso in 'SA AE KW QA BH OM JO PS SY LB IQ EG TR'.split(' ')) {
      d.destination = Country.parse(iso);
      d.toCity = (MarketCity.load(iso)).first;
      expect(draft.validAt(now), iso != 'JO', reason: iso);
    }
    d.destination = Country.parse('US');
    expect(draft.validAt(now), false);
    d.destination = Country.parse('SA');
    d.toCity = riyadh;
    expect(repo.publish(owner, draft, confirmed: false), isNull);
    InMemoryExportRepository.instance.save(owner, draft);
    final offer = repo.publish(owner, draft, confirmed: true)!;
    expect(InMemoryExportRepository.instance.read(owner), isNull);
    expect(offer.merchantId, owner.code);
    expect(offer.id, 'FG-OF-100001');
    expect(repo.publish(owner, draft, confirmed: true), isNull);
    d.price = '900';
    expect(offer.details.shipping.price, '520');
    now = now
        .add(const Duration(hours: 48))
        .subtract(const Duration(microseconds: 1));
    expect(repo.visible.single, offer);
    now = now.add(const Duration(microseconds: 1));
    repo.refresh();
    expect(repo.visible, isEmpty);
    expect(repo.showSamples, false);
    expect(repo.publish(owner, draft.copy(), confirmed: true), isNull);
    repo.dispose();
    for (final name in ['عمّان', 'New York']) {
      expect(ExportValidators.city(name), true);
    }
    for (final name in ['a', 'City2', '١٢', '--', '<script>']) {
      expect(ExportValidators.city(name), false);
    }
  });
  for (final ar in [true, false]) {
    testWidgets('Shipping navigation and save ar=$ar', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final owner = MerchantProfile(RegistrationData(), 'test');
      final repo = InMemoryExportRepository.instance;
      final draft = ExportDraft()
        ..fruit = Fruit.banana
        ..quantity = '12.5'
        ..packing = Packing.crates
        ..origin = Country.parse('JO');
      final date = ExportValidators.earliestShip(DateTime.now());
      draft.shipping
        ..departure = Country.parse('JO')
        ..destination = Country.parse('AE')
        ..fromCity = amman
        ..toCity = dubai
        ..ship = date
        ..arrival = date.add(const Duration(days: 3));
      repo.save(owner, draft);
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
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Future<void> label(String s) => tap(find.text(s).last);
      Future<void> enter(String key, String value) async {
        final f = find.byKey(ValueKey(key));
        await tester.ensureVisible(f);
        await tester.enterText(f, value);
        await tester.pumpAndSettle();
      }

      final next = ar ? 'التالي' : 'Next',
          save = ar ? 'حفظ كمسودة' : 'Save draft';
      await tester.pumpAndSettle();
      await label('open');
      await label(next);
      expect(find.text(ar ? 'سعر الطن' : 'Price per ton'), findsWidgets);
      await enter('price', '-1');
      await label(save);
      expect(repo.read(owner)!.shipping.price, isEmpty);
      expect(
        find.textContaining(ar ? 'أدخل سعرًا' : 'Use a positive price'),
        findsOneWidget,
      );
      await enter('price', '520.00');
      await enter('price', '520.005');
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: find.byKey(const ValueKey('price')),
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text,
        '520.00',
      );
      expect(find.text('520 JOD'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await enter('price', '520');
      expect(find.text('6,500 JOD'), findsOneWidget);
      await label(next);

      expect(find.byType(CheckboxListTile), findsOneWidget);
      await tap(find.byIcon(Icons.edit_outlined).first);
      await enter('quantity', '30');
      await label(next);
      expect(find.text('15,600 JOD'), findsWidgets);
      await label(next);
      await label(save);
      expect(repo.read(owner)!.step, 2);
      await label('open');
      expect(find.text('15,600 JOD'), findsWidgets);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
        isNull,
      );
      await tap(find.byType(CheckboxListTile));
      final publish = ar ? 'نشر العرض' : 'Publish offer';
      await label(publish);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(repo.read(owner), isNotNull);
      await label(publish);
      await label(publish);
      expect(repo.read(owner), isNull);
      expect(find.byType(CreateExportScreen), findsNothing);
    });
  }
}
