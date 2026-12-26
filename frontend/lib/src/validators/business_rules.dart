abstract final class BusinessRules {
  static const minAge = 18, maxAge = 120, maxAdvance = 90, maxTransit = 30;
  static const minTons = 10, maxTons = 40, maxPrice = 1000000;
  static const lifetime = Duration(hours: 48);
  static DateTime addDays(DateTime d, int days) =>
      DateTime(d.year, d.month, d.day + days);
  static DateTime earliestShip(DateTime now) =>
      addDays(now.toUtc().add(lifetime).toLocal(), 1);
  static DateTime latestShip(DateTime now) =>
      addDays(now.toLocal(), maxAdvance);
  static DateTime _yearsAgo(DateTime now, int years) {
    final y = now.year - years;
    return DateTime(
      y,
      now.month,
      now.day.clamp(1, DateTime(y, now.month + 1, 0).day),
    );
  }

  static DateTime oldest(DateTime now) =>
      addDays(_yearsAgo(now, maxAge + 1), 1);
  static DateTime youngest(DateTime now) => _yearsAgo(now, minAge);
  static bool validBirth(DateTime? date, DateTime now) =>
      date != null &&
      !date.isBefore(oldest(now)) &&
      !date.isAfter(youngest(now));
  static final foreignDigit = RegExp(r'(?![0-9])\p{Nd}', unicode: true);
  static String date(DateTime d) => [
    d.day.toString().padLeft(2, '0'),
    d.month.toString().padLeft(2, '0'),
    d.year,
  ].join('/');
}
