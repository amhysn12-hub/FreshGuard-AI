import 'package:flutter/material.dart';
import 'package:country_picker/country_picker.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/features/auth/registration_data.dart';
import 'package:fresh_guard/src/features/export/export_center.dart';
import 'package:fresh_guard/src/features/export/models/export_draft.dart';
import 'package:fresh_guard/src/features/export/models/market_city.dart';
import 'package:fresh_guard/src/features/export/repositories/in_memory_export_repository.dart';
import 'package:fresh_guard/src/features/export/repositories/in_memory_offer_repository.dart';
import 'package:fresh_guard/src/features/import_requests/import_requests.dart';
import 'package:fresh_guard/src/features/offers/models/offer_view_status.dart';
import 'package:fresh_guard/src/theme/app_theme.dart';

ExportDraft sample(DateTime now) {
  final d = ExportDraft()
    ..fruit = Fruit.banana
    ..quantity = '12.5'
    ..origin = Country.parse('SA')
    ..packing = Packing.cartons
    ..step = 2;
  d.shipping
    ..departure = Country.parse('SA')
    ..destination = Country.parse('JO')
    ..fromCity = MarketCity.load('SA').first
    ..toCity = MarketCity.load('JO').first
    ..ship = now.add(const Duration(days: 6))
    ..arrival = now.add(const Duration(days: 9))
    ..price = '520';
  return d;
}

void main() {
  final repo = InMemoryExportRepository.instance;
  test(
    'Separate drafts, revisions, publication and retention after expiry',
    () {
      var now = DateTime.now();
      final offers = InMemoryOfferRepository(clock: () => now);
      final a = MerchantProfile(RegistrationData(), 'a');
      final b = MerchantProfile(
        RegistrationData()
          ..company = 'Market'
          ..names.setAll(0, ['Ahmad', 'Omar', 'Ali', 'Test'])
          ..phone = '0790000000',
        'b',
      );
      final first = sample(now);
      final other = sample(now)..fruit = Fruit.apple;
      expect(repo.save(a, first), true);
      expect(repo.save(a, other), true);
      expect(repo.all(a).length, 2);
      expect(repo.read(b, first.key), isNull);
      expect(repo.remove(b, first), false);
      expect(offers.publish(b, first, confirmed: true), isNull);
      final old = first.copy();
      first.quantity = '15';
      expect(repo.save(a, first), true);
      expect(repo.save(a, old), false);
      expect(offers.publish(a, old, confirmed: true), isNull);
      expect(repo.all(a).length, 2);
      final post = offers.publish(
        a,
        repo.read(a, first.key)!,
        confirmed: true,
      )!;
      expect(repo.all(a).single.draft.fruit, Fruit.apple);
      expect(offers.publish(a, first, confirmed: true), isNull);
      expect(repo.save(a, first), false);
      expect(offers.publishedBy(b), isEmpty);
      final requests = ImportRequests();
      expect(requests.submit(post, b, confirmed: true, now: now), isNull);
      expect(requests.requestCount(post), 1);
      expect(
        requests.decide(
          requests.find(post, b.code)!,
          a,
          accept: true,
          now: now,
        ),
        true,
      );
      final expired = offers.publish(a, other, confirmed: true)!;
      now = expired.expiresAt;
      offers.refresh();
      expect(offers.visible, isEmpty);
      expect(offers.publishedBy(a), [expired, post]);
      expect(requests.publicationStatus(expired, now), OfferViewStatus.expired);
      expect(requests.publicationStatus(post, now), OfferViewStatus.accepted);
      offers.dispose();
    },
  );
  for (final ar in [true, false]) {
    testWidgets('Export center owner details, resume and delete ar=$ar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final a = MerchantProfile(
        RegistrationData()..company = 'Farm',
        'owner$ar',
      );
      final d = sample(DateTime.now());
      repo.save(a, d);
      final o = InMemoryOfferRepository.instance.publish(
        a,
        sample(DateTime.now()),
        confirmed: true,
      )!;
      await tester.pumpWidget(
        MaterialApp(
          theme: ar ? appTheme : darkTheme,
          locale: Locale(ar ? 'ar' : 'en'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            CountryLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: ExportCenter(owner: a),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(find.text(o.id));
      expect(find.byType(FilledButton), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(find.textContaining(ar ? 'المسودات' : 'Drafts'));
      await tap(find.text(ar ? 'استكمال' : 'Resume'));
      expect(find.byType(CheckboxListTile), findsOneWidget);
      await tap(find.text(ar ? 'حفظ كمسودة' : 'Save draft'));
      expect(repo.all(a).length, 1);
      await tap(find.byIcon(Icons.delete_outline));
      await tap(find.text(ar ? 'إلغاء' : 'Cancel'));
      expect(repo.all(a).length, 1);
      await tap(find.byIcon(Icons.delete_outline));
      await tap(find.text(ar ? 'حذف' : 'Delete'));
      expect(repo.all(a), isEmpty);
      expect(repo.save(a, d), false);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
