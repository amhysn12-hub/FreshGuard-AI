import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:fresh_guard/src/core/auth_client.dart';
import 'package:fresh_guard/src/features/auth/registration_data.dart';
import 'package:fresh_guard/src/features/auth/server_auth.dart';
import 'package:fresh_guard/src/features/export/export_center.dart';
import 'package:fresh_guard/src/features/export/repositories/in_memory_export_repository.dart';
import 'package:fresh_guard/src/features/export/repositories/server_offers.dart';
import 'package:fresh_guard/src/features/home/home_screen.dart';
import 'package:fresh_guard/src/features/offers/offer_details_screen.dart';
import 'package:fresh_guard/src/theme/app_theme.dart';

import '../test/export_center_test.dart' show sample;

class Memory implements SessionStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> save(String? value) async {}
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Two merchants import requests on rollback server', (t) async {
    expect(ApiClient.base, 'http://10.0.2.2:8054');
    final a = ServerAuth(ApiClient(() => 'en'), Memory());
    final b = ServerAuth(ApiClient(() => 'ar'), Memory());
    Future<MerchantProfile> trader(ServerAuth api, int i) async {
      final d = RegistrationData()
        ..nationalId = '000000700$i'
        ..birthDate = DateTime(1996 + i, i + 1, i + 8)
        ..company = 'Demo Harvest JO 00$i'
        ..type = i + 1
        ..city = 'Amman'
        ..address = 'Orchard Street $i'
        ..registration = 'FGJO00$i'
        ..email = 'offers5g$i@example.org'
        ..phone = '077900050$i';
      d.names.setAll(
        0,
        i == 1
            ? ['Dana', 'Khaled', 'Sami', 'Mansour']
            : ['Zaid', 'Ibrahim', 'Hasan', 'Salem'],
      );
      const pw = 'OfferDemo!2026Test';
      await api.register(d, pw);
      return api.login(d.email, pw, remember: false);
    }

    final seller = await trader(a, 1), buyer = await trader(b, 2);
    final repo = InMemoryExportRepository.instance;
    final draft = sample(DateTime.now());
    draft.shipping.price = '520.25';
    expect(repo.save(seller, draft), isTrue);
    expect(repo.all(buyer), isEmpty);
    Future<void> settle() async {
      await t.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 15),
      );
    }

    Future<void> wait(Finder f) async {
      for (int i = 0; i < 70 && f.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(f, findsWidgets);
    }

    Future<void> tap(Finder f) async {
      await wait(f);
      await t.ensureVisible(f);
      await settle();
      await t.tap(f);
      await settle();
    }

    Future<void> home(
      ServerAuth api,
      MerchantProfile profile,
      String locale,
    ) async {
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: appTheme,
          locale: Locale(locale),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: const [
            CountryLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: HomeScreen(
            auth: api,
            profile: profile,
            onToggleLanguage: () {},
          ),
        ),
      );
      await settle();
    }

    await home(a, seller, 'en');
    await tap(find.text('Export').first);
    await tap(find.textContaining('Drafts  (1)'));
    await tap(find.text('Resume'));
    await tap(find.byType(CheckboxListTile));
    await tap(find.text('Publish offer').last);
    await tap(find.text('Publish offer').last);
    await wait(find.textContaining('My offers  (1)'));
    expect(repo.all(seller), isEmpty);
    final offers = t.widget<ExportCenter>(find.byType(ExportCenter)).server!;
    final offer = offers.mine.single;
    expect(offer.details.shipping.total('12.5'), '6,503.13');
    expect(
      offer.expiresAt.difference(offer.publishedAt),
      const Duration(hours: 48),
    );
    await tap(find.textContaining(offer.id).first);
    await wait(find.byType(OfferDetailsScreen));
    await t.pageBack();
    await settle();
    await t.pageBack();
    await settle();
    await tap(find.byKey(ValueKey(offer.uuid)));
    await wait(find.text('You cannot import your own shipment.'));
    await home(b, buyer, 'ar');
    await tap(find.byKey(ValueKey(offer.uuid)));
    await wait(find.byType(OfferDetailsScreen));
    final details = t.widget<OfferDetailsScreen>(
      find.byType(OfferDetailsScreen),
    );
    expect(details.offer.uuid, offer.uuid);
    expect(details.offer.merchantId, seller.code);
    expect(details.offer.details.shipping.fromLabel(true), 'الرياض');
    final endpoint = '/offers/${offer.uuid}/requests';
    Future<void> denied(ServerAuth auth, String path, String reason) async {
      await expectLater(
        auth.trade('POST', path, body: {'confirmed': true}),
        throwsA(isA<AuthFailure>().having((e) => e.code, 'code', reason)),
      );
    }

    await denied(a, endpoint, 'own_offer');
    await tap(find.text('تقديم طلب استيراد'));
    await tap(find.text('إلغاء'));
    expect((await a.offerRequest('/offers/${offer.uuid}'))['request_count'], 0);
    await tap(find.text('تقديم طلب استيراد'));
    await tap(find.text('تأكيد الطلب'));
    await wait(find.text('إلغاء الطلب'));
    final original = await b.offerRequest('/offers/${offer.uuid}');
    expect(original['my_request_status'], 'pending');
    await denied(b, endpoint, 'request_duplicate');
    expect((await a.offerRequest('/offers/${offer.uuid}'))['request_count'], 1);
    await tap(find.byType(BackButton));
    await wait(find.text('بانتظار الموافقة'));
    await home(a, seller, 'en');
    await tap(find.text('Export').first);
    await wait(find.textContaining('Import requests  ·  1'));
    await home(b, buyer, 'en');
    await tap(find.byKey(ValueKey(offer.uuid)));
    await tap(find.text('Cancel request'));
    await tap(find.text('Keep request'));
    await tap(find.text('Cancel request'));
    await tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Cancel request'),
      ),
    );
    await wait(find.text('Request import'));
    expect((await a.offerRequest('/offers/${offer.uuid}'))['request_count'], 0);
    await tap(find.text('Request import'));
    await tap(find.text('Confirm request'));
    await wait(find.text('Cancel request'));
    final latest = await b.offerRequest('/offers/${offer.uuid}');
    expect(latest['my_request_id'], isNot(original['my_request_id']));
    expect(latest['my_request_status'], 'pending');
    await t.pumpWidget(const SizedBox());
    await settle();
    final market = ServerOffers(b.offerRequest, buyer);
    await market.refresh(mine: true);
    expect(market.mineError, isNull);
    expect(market.mine, isEmpty);
    final next = sample(DateTime.now());
    final newOffer = await market.publish(next, confirmed: true);
    expect(newOffer!.merchantId, buyer.code);
    expect(newOffer.uuid, isNot(offer.uuid));
    await market.refresh();
    expect(
      market.visible.map((o) => o.uuid),
      containsAll([offer.uuid, newOffer.uuid]),
    );
    await market.refresh(mine: true);
    expect(market.mine.single.uuid, newOffer.uuid);
    final route = sample(DateTime.now());
    final trip = route.shipping;
    final city = trip.fromCity;
    final country = trip.departure;
    trip
      ..fromCity = trip.toCity
      ..departure = trip.destination
      ..destination = country
      ..toCity = city;
    final wrong = await b.offerRequest(
      '/offers',
      body: ServerOffers.payload(route),
    );
    await denied(a, "/offers/${wrong['id']}/requests", 'wrong_destination');
    market.dispose();
    expect(await a.logout(), isTrue);
    expect(await b.logout(), isTrue);
  });
}
