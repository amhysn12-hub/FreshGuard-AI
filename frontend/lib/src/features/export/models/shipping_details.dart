import '../../../validators/markets.dart';
import '../../../validators/business_rules.dart';

import 'package:country_picker/country_picker.dart';

import '../validators/export_validators.dart';

class ShippingDetails {
  Country? departure, destination;
  String from = '', to = '', currency = 'JOD', price = '';
  DateTime? ship, arrival;
  ShippingDetails copy() => ShippingDetails()
    ..departure = departure
    ..destination = destination
    ..from = from
    ..to = to
    ..currency = currency
    ..price = price
    ..ship = ship
    ..arrival = arrival;
  static DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  int? get days => arrival == null || ship == null
      ? null
      : _day(arrival!).difference(_day(ship!)).inDays;

  bool validDate(DateTime value, DateTime now, {bool isArrival = false}) {
    final day = _day(value);
    if (isArrival) {
      final start = ship;
      if (start == null || !validDate(start, now)) return false;
      final count = day.difference(_day(start)).inDays;
      return count >= 0 && count <= BusinessRules.maxTransit;
    }
    return !day.isBefore(_day(BusinessRules.earliestShip(now))) &&
        !day.isAfter(_day(BusinessRules.latestShip(now)));
  }

  void setDepartureDate(DateTime next, DateTime now) {
    ship = next;
    if (arrival != null && !validDate(arrival!, now, isArrival: true)) {
      arrival = null;
    }
  }

  bool get sameCity =>
      departure != null &&
      departure?.countryCode == destination?.countryCode &&
      from.trim().isNotEmpty &&
      ExportValidators.cityKey(from) == ExportValidators.cityKey(to);
  bool validFields(DateTime now, {bool partial = false}) {
    return (partial && departure == null ||
            Markets.countries.contains(departure?.countryCode)) &&
        (partial && destination == null ||
            Markets.countries.contains(destination?.countryCode)) &&
        (partial && from.isEmpty || ExportValidators.city(from)) &&
        (partial && to.isEmpty || ExportValidators.city(to)) &&
        !sameCity &&
        (ship == null ? partial : validDate(ship!, now)) &&
        (arrival == null
            ? partial
            : validDate(arrival!, now, isArrival: true)) &&
        Markets.currencies.contains(currency) &&
        (partial && price.isEmpty || ExportValidators.price(price));
  }

  bool complete(String quantity, DateTime now) =>
      validFields(now) && total(quantity) != null;

  // All supported currencies use hundredths for offer prices.
  static BigInt _hundredths(String price) {
    final parts = price.split('.');
    return BigInt.parse(
      parts.first + (parts.length == 2 ? parts.last : '').padRight(2, '0'),
    );
  }

  static String _format(BigInt amount) {
    final text = amount.toString().padLeft(3, '0');
    final whole = text
        .substring(0, text.length - 2)
        .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
    final fraction = text
        .substring(text.length - 2)
        .replaceFirst(RegExp(r'0+$'), '');
    return fraction.isEmpty ? whole : '$whole.$fraction';
  }

  static String formatPrice(String raw) =>
      ExportValidators.price(raw) ? _format(_hundredths(raw)) : '—';
  String get displayedPrice => formatPrice(price);
  String? total(String quantity) {
    if (!Markets.currencies.contains(currency) ||
        !ExportValidators.price(price) ||
        !ExportValidators.quantity(quantity)) {
      return null;
    }
    final parts = quantity.split('.');
    final denominator = BigInt.from(10)
        .pow(parts.length == 1 ? 0 : parts.last.length);
    final numerator = BigInt.parse(parts.join()) * _hundredths(price);
    return _format((numerator + denominator ~/ BigInt.two) ~/ denominator);
  }
}
