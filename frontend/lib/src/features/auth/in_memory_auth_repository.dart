import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../../validators/input_validators.dart';
import 'registration_data.dart';

class _Account {
  final RegistrationData profile;
  final List<int> salt;
  final SecretKeyData hash;
  _Account(this.profile, this.salt, this.hash);
}

class InMemoryAuthRepository {
  final _accounts = <String, _Account>{};
  final _ids = <String>{};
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

  Future<bool> register(RegistrationData d, String password) async {
    if (!InputValidators.validPassword(password)) {
      throw const FormatException('Invalid password format');
    }
    if (duplicate(d)) return false;
    final random = Random.secure();
    final salt = List.generate(16, (_) => random.nextInt(256));
    final hash = await _derive(password, salt);
    if (duplicate(d)) return false;
    final phone = InputValidators.normalizedPhone(
      d.phone,
      d.country.countryCode,
    )!;
    final account = _Account(d, salt, hash);
    _accounts[d.email.trim().toLowerCase()] = account;
    _accounts[phone] = account;
    _ids.add(_id(d));
    return true;
  }

  Future<String?> login(String identifier, String password) async {
    final account = _accounts[InputValidators.loginKey(identifier)];
    if (account == null || password.runes.length > 32) return null;
    if (await _derive(password, account.salt) != account.hash) return null;
    return account.profile.names.first.trim();
  }
}
