import '../../../validators/business_rules.dart';
import '../../../validators/input_validators.dart';

class ExportValidators {
  static const lifetime = BusinessRules.lifetime;
  static DateTime earliestShip(DateTime now) => BusinessRules.earliestShip(now);
  static bool _decimal(String s, int digits, int min, int max) {
    if (s.isEmpty ||
        s.length > 16 ||
        !RegExp(r'^[0-9]+(?:\.[0-9]+)?$').hasMatch(s)) {
      return false;
    }
    final parts = s.split('.');
    final fraction = parts.length == 1 ? '' : parts.last;
    if (fraction.length > digits) return false;
    final n = int.tryParse(parts.first);
    if (n == null || n < min || n > max) return false;
    final extra = RegExp('[1-9]').hasMatch(fraction);
    return (n > 0 || extra) && (n < max || !extra);
  }

  static bool quantity(String raw) =>
      _decimal(raw, 3, BusinessRules.minTons, BusinessRules.maxTons);
  static bool price(String raw) => _decimal(raw, 2, 0, BusinessRules.maxPrice);
  static bool city(String s) =>
      InputValidators.city.hasMatch(s) &&
      InputValidators.text(s, 100) &&
      InputValidators.bilingualLetter.allMatches(s).length >= 2;
  static String cityKey(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r"[\s.’'‐‑ـ\u064B-\u065F\u0670-]"), '')
      .replaceAll(RegExp('[إأآ]'), 'ا');
}
