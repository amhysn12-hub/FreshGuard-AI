import '../../validators/markets.dart';
import '../../validators/business_rules.dart';

import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:country_picker/country_picker.dart';
import 'package:cryptography/cryptography.dart';

import '../../validators/input_validators.dart';
import 'registration_data.dart';
import 'auth_repository.dart';

enum UpdateResult { saved, invalid, duplicate, wrongPassword, unchanged }

class _Account {
  final MerchantProfile profile;
  final List<int> salt;
  final SecretKeyData hash;
  _Account(this.profile, this.salt, this.hash);
}

class InMemoryAuthRepository implements AuthRepository {
  final _accounts = <String, _Account>{};
  final _ids = <String>{};
  int _nextCode = 100001;
  String _id(RegistrationData d) =>
      '${d.nationality.countryCode}:${InputValidators.idKey(d.nationalId)}';
  bool duplicate(RegistrationData d) =>
      _accounts.containsKey(d.email.trim().toLowerCase()) ||
      _accounts.containsKey(
        InputValidators.normalizedPhone(d.phone, d.country.countryCode),
      ) ||
      _ids.contains(_id(d));

  static Future<SecretKeyData> _derive(String password, List<int> salt) =>
      Isolate.run(() async {
        final algorithm = Argon2id(
          memory: 19456,
          iterations: 2,
          parallelism: 1,
          hashLength: 32,
        );
        final result = await algorithm.deriveKey(
          secretKey: SecretKey(utf8.encode(password)),
          nonce: salt,
        );
        return result.extract();
      });

  @override
  Future<bool> register(RegistrationData d, String password) async {
    if (!InputValidators.validPassword(password)) {
      throw const FormatException('Invalid password format');
    }
    if (duplicate(d) ||
        !BusinessRules.validBirth(d.birthDate, DateTime.now()) ||
        !Markets.countries.contains(d.registrationCountry.countryCode) ||
        !InputValidators.validId(d.nationalId, d.nationality.countryCode) ||
        !InputValidators.phone(d.phone, d.country.countryCode) ||
        !InputValidators.email(d.email) ||
        !InputValidators.registry.hasMatch(d.registration) ||
        !InputValidators.text(d.registration, 100, min: 1) ||
        !d.names.every(InputValidators.name) ||
        !_validBusiness(d)) {
      return false;
    }
    final random = Random.secure();
    final salt = List.generate(16, (_) => random.nextInt(256));
    final hash = await _derive(password, salt);
    if (duplicate(d)) return false;
    final phone = InputValidators.normalizedPhone(
      d.phone,
      d.country.countryCode,
    )!;
    final account = _Account(
      MerchantProfile(d, 'FG-${_nextCode++}'),
      salt,
      hash,
    );
    _accounts[d.email.trim().toLowerCase()] = account;
    _accounts[phone] = account;
    _ids.add(_id(d));
    return true;
  }

  Future<MerchantProfile?> login(String identifier, String password) async {
    final key = InputValidators.loginKey(identifier);
    final account = _accounts[key];
    if (account == null || password.runes.length > 32) return null;
    if (await _derive(password, account.salt) != account.hash) return null;
    return _accounts[key] == account ? account.profile : null;
  }

  bool _validBusiness(RegistrationData draft) =>
      !(!InputValidators.business.hasMatch(draft.company) ||
          !InputValidators.text(draft.company, 200) ||
          !InputValidators.bilingualLetter.hasMatch(draft.company) ||
          !InputValidators.city.hasMatch(draft.city) ||
          !InputValidators.text(draft.city, 100) ||
          !InputValidators.bilingualLetter.hasMatch(draft.city) ||
          !InputValidators.business.hasMatch(draft.address) ||
          !InputValidators.text(draft.address, 300) ||
          draft.type == null ||
          draft.type! < 0 ||
          draft.type! >= 6);
  bool updateBusiness(MerchantProfile profile, RegistrationData draft) {
    final d = profile.data;
    if (!identical(_accounts[d.email.trim().toLowerCase()]?.profile, profile) ||
        !_validBusiness(draft)) {
      return false;
    }
    d
      ..company = draft.company.trim()
      ..city = draft.city.trim()
      ..address = draft.address.trim()
      ..type = draft.type;
    return true;
  }

  Future<UpdateResult> updateCredentials(
    MerchantProfile profile,
    String current, {
    String? email,
    String? phone,
    Country? country,
    String? password,
  }) async {
    final d = profile.data;
    final oldMail = d.email.trim().toLowerCase();
    final oldPhone = InputValidators.normalizedPhone(
      d.phone,
      d.country.countryCode,
    );
    final account = _accounts[oldMail];
    if (account == null ||
        account.profile != profile ||
        oldPhone == null ||
        current.length > 64 ||
        [email, phone, password].nonNulls.length != 1 ||
        (phone == null) != (country == null)) {
      return UpdateResult.invalid;
    }
    final mail = email?.trim().toLowerCase() ?? oldMail;
    final number = phone == null
        ? oldPhone
        : InputValidators.normalizedPhone(phone, country!.countryCode);
    if (number == null ||
        !InputValidators.email(mail) ||
        password != null && !InputValidators.validPassword(password)) {
      return UpdateResult.invalid;
    }
    if (await _derive(current, account.salt) != account.hash) {
      return UpdateResult.wrongPassword;
    }
    if (password == current ||
        password == null && mail == oldMail && number == oldPhone) {
      return UpdateResult.unchanged;
    }
    var next = account;
    if (password != null) {
      final random = Random.secure();
      final salt = List.generate(16, (_) => random.nextInt(256));
      next = _Account(profile, salt, await _derive(password, salt));
    }
    // Recheck both indexes after the asynchronous password operations.
    if (_accounts[oldMail] != account || _accounts[oldPhone] != account) {
      return UpdateResult.invalid;
    }
    if (mail != oldMail && _accounts.containsKey(mail) ||
        number != oldPhone && _accounts.containsKey(number)) {
      return UpdateResult.duplicate;
    }
    _accounts.remove(oldMail);
    _accounts.remove(oldPhone);
    d.email = mail;
    if (phone != null) {
      d.phone = phone.trim();
      d.country = country!;
    }
    _accounts[mail] = next;
    _accounts[number] = next;
    return UpdateResult.saved;
  }
}
