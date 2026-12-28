import 'package:fresh_guard/src/features/notifications/notifications_screen.dart';
import 'package:fresh_guard/src/features/shipments/shipments_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:fresh_guard/src/features/offers/offer_details_screen.dart';
import 'package:fresh_guard/src/theme/app_theme.dart';
import 'package:country_picker/country_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/features/auth/registration_data.dart';
import 'package:fresh_guard/src/features/export/models/export_draft.dart';
import 'package:fresh_guard/src/features/export/models/market_city.dart';
import 'package:fresh_guard/src/features/export/repositories/in_memory_offer_repository.dart';
import 'package:fresh_guard/src/features/import_requests/import_requests.dart';
import 'package:fresh_guard/src/features/offers/models/offer_view_status.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2027, 1, 1, 12);
  final seller = MerchantProfile(RegistrationData(), 'seller');
  final buyer = MerchantProfile(
    RegistrationData()
      ..company = 'Market'
      ..names.setAll(0, ['Ahmad', 'Omar', 'Ali', 'Test'])
      ..phone = '0790000000',
    'buyer',
  );
  final second = MerchantProfile(
    RegistrationData()
      ..company = 'Second'
      ..names.setAll(0, ['A', 'B', 'C', 'D'])
      ..phone = '0780000000',
    'other',
  );
  final offers = InMemoryOfferRepository(clock: () => now);
  final draft = ExportDraft()
    ..fruit = Fruit.apple
    ..origin = Country.parse('SA')
    ..quantity = '15'
    ..packing = Packing.cartons;
  setUpAll(() async {
    final jo = MarketCity.load('JO');
    final sa = MarketCity.load('SA');
    draft.shipping
      ..departure = Country.parse('SA')
      ..destination = Country.parse('JO')
      ..fromCity = sa.firstWhere((c) => c.en == 'Riyadh')
      ..toCity = jo.firstWhere((c) => c.en == 'Amman')
      ..ship = DateTime(2027, 1, 5)
      ..arrival = DateTime(2027, 1, 7)
      ..price = '520';
  });
  tearDownAll(offers.dispose);
  test('Regions isolated by country', () {
    const counts = {
      'JO': 12,
      'SA': 13,
      'AE': 7,
      'BH': 4,
      'KW': 6,
      'OM': 11,
      'QA': 8,
      'LB': 9,
      'PS': 16,
      'IQ': 19,
      'EG': 27,
      'TR': 81,
      'SY': 14,
    };
    for (final e in counts.entries) {
      final list = MarketCity.load(e.key);
      expect(list.map((v) => v.en).toSet().length, e.value);
      expect(list.map((v) => v.ar).toSet().length, e.value);
      expect(list.every((v) => v.iso == e.key), true);
      expect(list.any((v) => v.en == 'Amman'), e.key == 'JO');
      expect(list.any((v) => v.en == 'Cairo'), e.key == 'EG');
    }
    expect(
      MarketCity.load('JO').map((v) => v.en),
      unorderedEquals([
        'Amman',
        'Irbid',
        'Zarqa',
        'Balqa',
        'Madaba',
        'Karak',
        'Tafilah',
        "Ma'an",
        'Aqaba',
        'Jerash',
        'Ajloun',
        'Mafraq',
      ]),
    );
    expect(MarketCity.load('US'), isEmpty);
  });
  test('Seller decisions, private notices, one reservation and expiry', () {
    final repo = ImportRequests();
    final offer = offers.publish(seller, draft.copy(), confirmed: true)!;
    for (final profile in [buyer, second]) {
      expect(repo.submit(offer, profile, confirmed: true, now: now), isNull);
    }
    final a = repo.find(offer, buyer.code)!;
    final b = repo.find(offer, second.code)!;
    expect(repo.notices(seller.code).length, 2);
    expect(repo.notices(second.code), isEmpty);
    expect(repo.decide(a, second, accept: true, now: now), false);
    expect(repo.decide(a, seller, accept: true, now: offer.expiresAt), false);
    expect(repo.decide(a, seller, accept: true, now: now), true);
    expect(repo.decide(b, seller, accept: true, now: now), false);
    expect(repo.cancel(a, buyer, now), false);
    expect(repo.notices(buyer.code).single.status, OfferViewStatus.accepted);
    expect(repo.notices(second.code).single.status, OfferViewStatus.rejected);
    expect(repo.unread(buyer.code, now), 1);
    repo.readResults(buyer.code);
    expect(repo.unread(buyer.code, now), 0);
    expect(
      repo.shipments(buyer.code, true).single,
      repo.shipments(seller.code, false).single,
    );
    expect(repo.shipments(second.code, true), isEmpty);
    expect(repo.listedFor(offer, 'third'), false);
    expect(
      repo.check(offer, MerchantProfile(RegistrationData(), 'third'), now),
      RequestError.reserved,
    );
  });
  test('Bilingual names and search', () {
    expect(
      draft.shipping.fromCity!.matches(MarketCity.normalize('الرِّياض')),
      true,
    );
    expect(draft.shipping.toCity!.matches(MarketCity.normalize('AMMAN')), true);
    expect(draft.shipping.toLabel(true), 'عمان');
  });
  test('Registration country, expiry at submission, consent, recipient and seller checks', () {
    final repo = ImportRequests();
    final offer = offers.publish(seller, draft.copy(), confirmed: true)!;
    expect(repo.check(offer, seller, now), RequestError.own);
    final foreign = MerchantProfile(
      RegistrationData()..registrationCountry = Country.parse('SA'),
      'foreign',
    );
    expect(repo.check(offer, foreign, now), RequestError.region);
    expect(
      repo.submit(offer, buyer, confirmed: false, now: now),
      RequestError.invalid,
    );
    expect(
      repo.submit(offer, buyer, confirmed: true, now: offer.expiresAt),
      RequestError.expired,
    );
    expect(repo.find(offer, buyer.code), isNull);
    expect(
      repo.submit(
        offer,
        MerchantProfile(RegistrationData(), 'blank'),
        confirmed: true,
        now: now,
      ),
      RequestError.invalid,
    );
  });
  test(
    'Separate buyers, immutable terms, cancel once without resubmitting',
    () {
      final repo = ImportRequests();
      final offer = offers.publish(seller, draft.copy(), confirmed: true)!;
      RequestError? send(MerchantProfile profile) => repo.submit(
        offer,
        profile,
        confirmed: true,
        now: now.add(const Duration(hours: 47)),
      );
      expect(send(buyer), isNull);
      expect(send(buyer), RequestError.duplicate);
      final a = repo.find(offer, buyer.code)!;
      expect(a.status, OfferViewStatus.pending);
      expect(a.sellerId, seller.code);
      expect(a.phone, '+962790000000');
      expect(a.id, 'FG-RQ-100001');
      expect(repo.find(offer, second.code), isNull);
      expect(send(second), isNull);
      final b = repo.find(offer, second.code)!;
      expect(a.uuid, isNot(b.uuid));
      expect(a.id, isNot(b.id));
      offer.details.shipping.price = '10';
      expect(a.offer.details.shipping.price, '520');
      expect(repo.cancel(a, second, a.createdAt), false);
      expect(repo.cancel(a, buyer, offer.expiresAt), false);
      expect(repo.cancel(a, buyer, a.createdAt), true);
      expect(repo.cancel(a, buyer, a.createdAt), false);
      expect(send(buyer), RequestError.duplicate);
      expect(a.status, OfferViewStatus.cancelled);
      expect(b.status, OfferViewStatus.pending);
    },
  );
  for (final ar in [true, false]) {
    testWidgets('Notifications close reopen and resolve ar=$ar', (
      tester,
    ) async {
      final current = DateTime.now();
      final local = InMemoryOfferRepository(clock: () => current);
      final copy = draft.copy();
      copy.shipping
        ..ship = current.add(const Duration(days: 6))
        ..arrival = current.add(const Duration(days: 7));
      final publisher = MerchantProfile(
        RegistrationData()..company = 'Farm',
        'owner$ar',
      );
      final offer = local.publish(publisher, copy, confirmed: true)!;
      final repo = ImportRequests.instance;
      expect(repo.submit(offer, buyer, confirmed: true, now: current), isNull);
      Widget page(Widget child) => MaterialApp(
        theme: ar ? appTheme : darkTheme,
        locale: Locale(ar ? 'ar' : 'en'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          CountryLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(body: child),
      );
      await tester.pumpWidget(page(NotificationsScreen(profile: publisher)));
      await tester.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(find.byType(ListTile));
      expect(find.text('+962790000000'), findsOneWidget);
      await tap(find.byType(CloseButton));
      await tap(find.byType(ListTile));
      await tap(find.text(ar ? 'موافقة' : 'Reject'));
      await tester.pumpWidget(page(NotificationsScreen(profile: publisher)));
      await tester.pumpAndSettle();
      expect(tester.widget<ListTile>(find.byType(ListTile)).onTap, isNull);
      expect(
        repo.find(offer, buyer.code)!.status,
        ar ? OfferViewStatus.accepted : OfferViewStatus.rejected,
      );
      await tester.pumpWidget(page(ShipmentsScreen(viewer: publisher.code)));
      await tester.pumpAndSettle();
      expect(
        find.text(repo.find(offer, buyer.code)!.shipmentId),
        ar ? findsOneWidget : findsNothing,
      );
      expect(find.text(ar ? '1' : '0'), findsWidgets);
      expect(find.text('FG-0001'), findsNothing);
      local.dispose();
    });
    testWidgets('Request sheet consent and cancellation ar=$ar', (
      tester,
    ) async {
      final offer = offers.publish(seller, draft.copy(), confirmed: true)!;
      await tester.pumpWidget(
        MaterialApp(
          theme: ar ? appTheme : darkTheme,
          locale: Locale(ar ? 'ar' : 'en'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            CountryLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: OfferDetailsScreen(
            offer: offer,
            viewer: buyer.code,
            buyer: buyer,
            clock: () => now,
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(find.byType(FilledButton));
      expect(find.byType(TextField), findsNothing);
      await tap(find.text(ar ? 'إلغاء' : 'Cancel'));
      expect(ImportRequests.instance.find(offer, buyer.code), isNull);
      await tap(find.byType(FilledButton));
      await tap(find.text(ar ? 'تأكيد الطلب' : 'Confirm request'));
      expect(
        ImportRequests.instance.find(offer, buyer.code)?.status,
        OfferViewStatus.pending,
      );
      final cancel = find.text(ar ? 'إلغاء الطلب' : 'Cancel request');
      await tap(cancel);
      await tap(find.text(ar ? 'الاحتفاظ بالطلب' : 'Keep request'));
      await tap(cancel);
      await tap(cancel.last);
      expect(
        ImportRequests.instance.find(offer, buyer.code)?.status,
        OfferViewStatus.cancelled,
      );
      await tester.pumpWidget(const SizedBox());
    });
  }
}
