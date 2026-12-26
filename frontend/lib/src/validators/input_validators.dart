import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

class InputValidators {
  static final englishName = RegExp(r"^[A-Za-z ’'‐‑-]*$");
  static final emailInput = RegExp(r"^[A-Za-z0-9.!#$%&'*+/=?^_{|}~@-]*$");
  static final numeric = RegExp(r'^[0-9]*$');
  static final internationalId = RegExp(r'^[\p{L}0-9 ./-]*$', unicode: true);
  static final registry = RegExp(r'^[\p{L}\p{M}0-9 ./_()-]*$', unicode: true);
  static const _letters =
      r'A-Za-z\u0621-\u063A\u0641-\u064A\u066E\u066F\u0671-\u06D3';
  static const _marks = r'\u064B-\u065F\u0670';
  static final bilingualLetter = RegExp('[$_letters]');
  static final city = RegExp(
    "^[$_letters$_marks"
    r" .’'‐‑-]*$",
  );
  static final business = RegExp(
    "^[$_letters$_marks"
    r"0-9 .،,()&+’'/_:#‐‑-]*$",
  );

  static bool name(String raw) {
    final text = raw.trim();
    return text.length <= 120 &&
        RegExp(r"^[a-zA-Z]+(?:[ ’'‐‑-]+[a-zA-Z]+)*$").hasMatch(text) &&
        RegExp('[A-Za-z]').allMatches(text).length >= 2;
  }

  // Reject the full edit, including pastes, instead of silently deleting characters.
  static TextInputFormatter restrict(
    BuildContext context,
    RegExp allowed,
    String message, {
    bool digits = false,
  }) => TextInputFormatter.withFunction((oldValue, newValue) {
    final text = digits ? asciiDigits(newValue.text) : newValue.text;
    if (!allowed.hasMatch(text)) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
      return oldValue;
    }
    return text == newValue.text ? newValue : newValue.copyWith(text: text);
  });

  static DateTime latestBirthday(DateTime today) {
    final year = today.year - 18;
    final lastDay = DateTime(year, today.month + 1, 0).day;
    return DateTime(year, today.month, today.day.clamp(1, lastDay));
  }

  static bool email(String raw) {
    final address = raw.trim();
    final parts = address.split('@');
    if (!emailInput.hasMatch(address) ||
        address.length > 254 ||
        parts.length != 2) {
      return false;
    }
    final local = parts.first;
    final labels = parts.last.split('.');
    final label = RegExp(r'^[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$');
    return local.length <= 64 &&
        RegExp(r"^[a-zA-Z0-9.!#$%&'*+/=?^_{|}~-]+$").hasMatch(local) &&
        !local.startsWith('.') &&
        !local.endsWith('.') &&
        !local.contains('..') &&
        labels.length >= 2 &&
        labels.every(label.hasMatch) &&
        RegExp(r'^[a-zA-Z]{2,}$|^xn--[a-zA-Z0-9-]+$').hasMatch(labels.last);
  }

  static String? normalizedPhone(String raw, String region) {
    if (raw.length > 40) return null;
    final digits = asciiDigits(raw.trim()).replaceAll(RegExp(r'[\s()-]'), '');
    if (!RegExp(r'^\+?[0-9]+$').hasMatch(digits)) return null;
    if (region == 'JO' &&
        !RegExp(r'^(?:\+962|0)?7[0-9]{8}$').hasMatch(digits)) {
      return null;
    }
    final iso = IsoCode.values.asNameMap()[region];
    if (iso == null) return null;
    try {
      final parsed = digits.startsWith('+')
          ? PhoneNumber.parse(digits)
          : PhoneNumber.parse(digits, destinationCountry: iso);
      return parsed.isoCode == iso &&
              parsed.isValid(type: PhoneNumberType.mobile)
          ? parsed.international
          : null;
    } on Exception {
      return null;
    }
  }

  static String asciiDigits(String raw) => raw.replaceAllMapped(
    RegExp('[٠-٩۰-۹]'),
    (m) => (m[0]!.codeUnitAt(0) % 16).toString(),
  );
  static bool phone(String raw, String region) =>
      normalizedPhone(raw, region) != null;
  static String? loginKey(String raw) {
    if (email(raw)) return raw.trim().toLowerCase();
    if (!raw.trim().startsWith('+')) return normalizedPhone(raw, 'JO');
    final digits = asciiDigits(raw).replaceAll(RegExp(r'[\s()-]'), '');
    if (!RegExp(r'^\+[0-9]{5,15}$').hasMatch(digits)) return null;
    try {
      final number = PhoneNumber.parse(digits);
      return normalizedPhone(digits, number.isoCode.name);
    } on Exception {
      return null;
    }
  }

  static const idLengths = {'JO': 10, 'EG': 14, 'AE': 15, 'SA': 10};
  static String idKey(String raw) =>
      asciiDigits(raw).toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
  static bool validId(String raw, String iso) {
    final value = idKey(raw);
    if (raw.length > 64 || RegExp(r'^0+$').hasMatch(value)) return false;
    final length = idLengths[iso];
    if (length != null) {
      return numeric.hasMatch(asciiDigits(raw)) &&
          value.length == length &&
          RegExp(r'^[0-9]+$').hasMatch(value);
    }
    return RegExp(r'^[\p{L}\p{N}./]{3,40}$', unicode: true).hasMatch(value) &&
        RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(value);
  }

  static bool text(String raw, int max, {int min = 2}) {
    final v = raw.trim();
    return v.runes.length >= min &&
        v.runes.length <= max &&
        RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(v) &&
        !RegExp(r'[\x00-\x1f\x7f]').hasMatch(raw);
  }

  static bool lengthOk(String p) =>
      p.runes.length >= 15 && p.runes.length <= 32;
  static bool upper(String p) => RegExp('[A-Z]').hasMatch(p);
  static bool lower(String p) => RegExp('[a-z]').hasMatch(p);
  static bool digit(String p) => RegExp('[0-9]').hasMatch(p);
  static bool special(String p) =>
      RegExp(r'[\p{P}\p{S}]', unicode: true).hasMatch(p);
  static bool validPassword(String p) =>
      lengthOk(p) && upper(p) && lower(p) && digit(p) && special(p);
}
