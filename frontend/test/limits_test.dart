import 'package:fresh_guard/src/features/export/models/market_city.dart';
import 'package:country_picker/country_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/validators/business_rules.dart';
import 'package:fresh_guard/src/validators/input_validators.dart';
import 'package:fresh_guard/src/validators/markets.dart';
import 'package:fresh_guard/src/features/export/models/shipping_details.dart';
import 'package:fresh_guard/src/features/export/models/export_draft.dart';
import 'package:fresh_guard/src/features/export/repositories/in_memory_export_repository.dart';
import 'package:fresh_guard/src/features/auth/registration_data.dart';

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
  test('Age is checked on calendar birthdays, including leap years', () {
    final now = DateTime(2026, 5, 12);
    expect(BusinessRules.validBirth(DateTime(2008, 5, 12), now), true);
    expect(BusinessRules.validBirth(DateTime(2008, 5, 13), now), false);
    expect(BusinessRules.validBirth(DateTime(1905, 5, 13), now), true);
    expect(BusinessRules.validBirth(DateTime(1905, 5, 12), now), false);
    expect(BusinessRules.validBirth(DateTime(2027), now), false);
    expect(
      BusinessRules.validBirth(DateTime(2008, 2, 29), DateTime(2026, 2, 28)),
      false,
    );
  });
  test('Only supported regions, currencies and ASCII digits', () {
    expect(Markets.countries.toSet().length, 13);
    expect(
      Markets.currencies,
      unorderedEquals(
        'USD JOD SAR AED KWD QAR BHD OMR IQD EGP TRY SYP LBP ILS'.split(' '),
      ),
    );
    for (final c in Markets.currencies) {
      final details = ShippingDetails()
        ..currency = c
        ..price = '1';
      expect(details.total('10'), isNotNull, reason: c);
    }
    expect(InputValidators.phone('0790000000', 'JO'), true);
    expect(InputValidators.phone('+962790000000', 'AE'), false);
    expect(InputValidators.loginKey('+14155550123'), isNull);
    expect(InputValidators.validId('١٢٣٤٥٦٧٨٩٠', 'JO'), false);
    expect(InputValidators.validId('1234567890', 'US'), false);
    expect(InputValidators.text('Test ۱۲۳', 40), false);
    expect(InputValidators.validPassword('GoodTest123456!١'), false);
  });
  test('Departure window, arrival order and 30-day transit inclusive', () {
    final now = DateTime(2027, 1, 5, 10);
    DateTime at(int n) => BusinessRules.addDays(now, n);
    final d = ShippingDetails();
    for (final i in [-1, 0, 1, 2, 91]) {
      expect(d.validDate(at(i), now), false);
    }
    for (final i in [3, 90]) {
      expect(d.validDate(at(i), now), true);
    }
    expect(d.validDate(at(5), now, isArrival: true), false);
    d.ship = at(5);
    for (final i in [3, 4, 36]) {
      expect(d.validDate(at(i), now, isArrival: true), false);
    }
    for (final i in [5, 35]) {
      expect(d.validDate(at(i), now, isArrival: true), true);
    }
    d.arrival = at(35);
    d.setDepartureDate(at(36), now);
    expect(d.arrival, isNull);
    d.arrival = at(36);
    d.setDepartureDate(at(3), now);
    expect(d.arrival, isNull);
  });
  test('Invalid data cannot overwrite a saved draft', () {
    final repo = InMemoryExportRepository(),
        p = MerchantProfile(RegistrationData(), 'test');
    final draft = ExportDraft()..quantity = '12.5';
    expect(repo.save(p, draft), true);
    draft.quantity = '-12';
    expect(repo.save(p, draft), false);
    draft.quantity = '15';
    draft.origin = Country.parse('GB');
    expect(repo.save(p, draft), false);
    draft.origin = Country.parse('JO');
    final d = draft.shipping
      ..departure = Country.parse('JO')
      ..destination = Country.parse('JO')
      ..fromCity = amman
      ..toCity = irbid;
    expect(repo.save(p, draft), false);
    d.destination = Country.parse('SA');
    expect(repo.save(p, draft), false);
    d.toCity = riyadh;
    expect(d.validFields(DateTime.now(), partial: true), true);
    d.selectCountry(true, Country.parse('SA'));
    expect(d.fromCity, isNull);
    expect(d.destination, isNull);
    expect(d.toCity, isNull);
    d.selectCountry(false, Country.parse('AE'));
    d.toCity = dubai;
    d.ship = DateTime.now();
    expect(repo.save(p, draft), false);
    d.ship = null;
    d.price = '1000001';
    expect(repo.save(p, draft), false);
    d.price = '45';
    d.currency = 'EUR';
    expect(repo.save(p, draft), false);
    expect(repo.read(p)!.quantity, '12.5');
  });
}
