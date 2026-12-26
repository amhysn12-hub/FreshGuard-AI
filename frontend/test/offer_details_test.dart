import 'package:fresh_guard/src/features/export/models/market_city.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:country_picker/country_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/features/auth/registration_data.dart';
import 'package:fresh_guard/src/features/export/models/export_draft.dart';
import 'package:fresh_guard/src/features/export/repositories/in_memory_offer_repository.dart';
import 'package:fresh_guard/src/features/home/models/shipment_post.dart';
import 'package:fresh_guard/src/features/offers/models/offer_view_status.dart';
import 'package:fresh_guard/src/features/offers/offer_details_screen.dart';
import 'package:fresh_guard/src/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MarketCity irbid, riyadh;
  setUpAll(() {
    final jo = MarketCity.load('JO');
    irbid = jo.firstWhere((c) => c.en == 'Irbid');

    riyadh = (MarketCity.load('SA')).firstWhere((c) => c.en == 'Riyadh');
  });
  final now = DateTime(2027, 1, 1, 12);
  final owner = MerchantProfile(
    RegistrationData()
      ..names.setAll(0, ['Test', 'Private', 'Hidden', 'Seller'])
      ..company = 'Test Farm'
      ..nationalId = '1234567890'
      ..email = 'hidden@test.com'
      ..phone = '0790000000',
    'FG-1',
  );
  ExportDraft draft() {
    final d = ExportDraft()
      ..fruit = Fruit.apple
      ..origin = Country.parse('JO')
      ..quantity = '12.5'
      ..packing = Packing.cartons;
    d.shipping
      ..departure = Country.parse('JO')
      ..destination = Country.parse('SA')
      ..fromCity = irbid
      ..toCity = riyadh
      ..ship = DateTime(2027, 1, 5)
      ..arrival = DateTime(2027, 1, 7)
      ..price = '520';
    return d;
  }

  test(
    'Distinct and stable public and internal identifiers, personal statuses',
    () {
      final repo = InMemoryOfferRepository(clock: () => now);
      final a = repo.publish(owner, draft(), confirmed: true)!;
      final b = repo.publish(owner, draft(), confirmed: true)!;
      expect(a.uuid, isNot(b.uuid));
      expect(a.id, isNot(b.id));
      expect(
        ShipmentPost.samples.first.offer(true, repo.samplesEnd).uuid,
        ShipmentPost.samples.first.offer(false, repo.samplesEnd).uuid,
      );
      final states = {(a.uuid, 'buyer'): OfferViewStatus.pending};
      expect(OfferViewStatus.resolve(a, 'FG-1', now), OfferViewStatus.own);
      expect(
        OfferViewStatus.resolve(a, 'buyer', now, requests: states),
        OfferViewStatus.pending,
      );
      expect(
        OfferViewStatus.resolve(a, 'other', now, requests: states),
        OfferViewStatus.available,
      );
      expect(
        OfferViewStatus.resolve(b, 'buyer', now, requests: states),
        OfferViewStatus.available,
      );
      expect(
        OfferViewStatus.resolve(a, 'buyer', a.expiresAt, requests: states),
        OfferViewStatus.expired,
      );
      repo.dispose();
    },
  );
  for (final ar in [true, false]) {
    testWidgets('Details, price, privacy, copy and expiry ar=$ar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = InMemoryOfferRepository(clock: () => now);
      final offer = repo.publish(owner, draft(), confirmed: true)!;
      var current = offer.expiresAt.subtract(const Duration(seconds: 2));
      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = call.arguments['text'];
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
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
            viewer: 'buyer',
            clock: () => current,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('00:00:02'), findsOneWidget);
      expect(find.text('Test Seller'), findsOneWidget);
      expect(find.text('Test Farm'), findsOneWidget);
      await tester.tap(find.text(offer.id));
      await tester.pump();
      expect(copied, offer.id);
      expect(find.byType(FilledButton), findsOneWidget);
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('6,500 JOD'),
        250,
        scrollable: list,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining(ar ? 'الرياض' : 'Riyadh'), findsOneWidget);
      for (final value in [
        '1234567890',
        '0790000000',
        'hidden@test.com',
        'Private',
      ]) {
        expect(find.textContaining(value), findsNothing);
      }
      current = offer.expiresAt;
      await tester.pump(const Duration(seconds: 2));
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      repo.dispose();
    });
  }
}
