import 'dart:convert';

import 'package:country_picker/country_picker.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

import '../../core/auth_client.dart';
import '../../validators/input_validators.dart';
import 'auth_repository.dart';
import 'registration_data.dart';

class ServerAuth implements AuthRepository {
  ServerAuth(this.client, this.store, {DateTime Function()? clock})
    : clock = clock ?? DateTime.now;
  final AuthClient client;
  final SessionStore store;
  final DateTime Function() clock;
  Json? _tokens;
  bool _remember = false;
  Future<void>? _rotation;
  bool get signedIn => _tokens != null;

  @override
  Future<bool> register(RegistrationData d, String password) async {
    final phone = InputValidators.normalizedPhone(
      d.phone,
      d.country.countryCode,
    );
    if (phone == null || d.birthDate == null || d.type == null) {
      throw const AuthFailure('invalid_input');
    }
    await client.request(
      'register',
      body: {
        'email': d.email.trim(),
        'password': password,
        'phone_country': d.country.countryCode,
        'phone': phone,
        'registry': {
          'nationality_code': d.nationality.countryCode,
          'national_id': InputValidators.idKey(d.nationalId),
          'first_name': d.names[0].trim(),
          'father_name': d.names[1].trim(),
          'grandfather_name': d.names[2].trim(),
          'family_name': d.names[3].trim(),
          'date_of_birth': d.birthDate!.toIso8601String().split('T').first,
          'registration_country': d.registrationCountry.countryCode,
          'registration_number': d.registration.trim(),
          'company_name': d.company.trim(),
          'business_type': d.type,
          'city': d.city.trim(),
          'address': d.address.trim(),
        },
      },
    );
    return true;
  }

  Future<void> _save(Json tokens) async {
    final data = <String, dynamic>{
      for (final key in [
        'access_token',
        'refresh_token',
        'access_expires_at',
        'session_expires_at',
      ])
        key: tokens[key] as String,
    };
    if (_remember) await store.save(jsonEncode(data));
    _tokens = data;
  }

  Future<MerchantProfile> login(
    String email,
    String password, {
    required bool remember,
  }) async {
    final pair = await client.request(
      'login',
      body: {'email': email.trim(), 'password': password},
    );
    _remember = remember;
    try {
      if (!remember) await store.save(null);
      await _save(pair);
      return await profile();
    } catch (_) {
      await logout();
      rethrow;
    }
  }

  Future<MerchantProfile?> restore() async {
    final raw = await store.read();
    if (raw == null) return null;
    _remember = true;
    try {
      _tokens = jsonDecode(raw) as Json;
      return await profile();
    } on FormatException {
      await clear();
      return null;
    } on TypeError {
      await clear();
      return null;
    }
  }

  Future<void> clear() async {
    _tokens = null;
    _remember = false;
    await store.save(null);
  }

  Duration _remaining(String field) =>
      DateTime.parse(_tokens![field]).difference(clock());

  Duration get untilRenewal =>
      _remaining('access_expires_at') - const Duration(seconds: 45);

  Future<void> _rotate() async {
    final current = _tokens!;
    try {
      final result = await client.request(
        'refresh',
        body: {'refresh_token': current['refresh_token']},
      );
      if (identical(current, _tokens)) await _save(result);
    } on AuthFailure catch (e) {
      if (e.code == 'session' || e.code == 'invalid_input') {
        await clear();
        throw const AuthFailure('session');
      }
      rethrow;
    }
  }

  Future<void> ensureSession({bool force = false}) async {
    if (_tokens == null || _remaining('session_expires_at') <= Duration.zero) {
      await clear();
      throw const AuthFailure('session');
    }
    if (force || untilRenewal <= Duration.zero || _rotation != null) {
      await (_rotation ??= _rotate().whenComplete(() => _rotation = null));
    }
    if (!signedIn) throw const AuthFailure('session');
  }

  Future<Json> offerRequest(String path, {Json? body}) {
    if (!RegExp(
      r'^/offers(?:/mine|/[a-f0-9-]{36})?(?:\?limit=100(?:&before=[0-9]+)?)?$',
    ).hasMatch(path)) {
      throw const AuthFailure('invalid_offer');
    }
    return _authorized(path, body: body);
  }

  Future<Json> _authorized(String action, {Json? body}) async {
    await ensureSession();
    final access = _tokens!['access_token'];
    try {
      return await client.request(action, body: body, access: access);
    } on AuthFailure catch (e) {
      if (e.code != 'session') rethrow;
      await ensureSession(force: access == _tokens?['access_token']);
      return client.request(
        action,
        body: body,
        access: _tokens!['access_token'],
      );
    }
  }

  Future<MerchantProfile> profile() async {
    final data = await _authorized('me');
    final phone = PhoneNumber.parse(data['phone']);
    final d = RegistrationData()
      ..country = Country.parse(phone.isoCode.name)
      ..nationality = Country.parse(data['nationality_code'])
      ..registrationCountry = Country.parse(data['registration_country'])
      ..birthDate = DateTime.parse(data['date_of_birth'])
      ..email = data['email']
      ..phone = data['phone']
      ..company = data['company_name']
      ..registration = data['registration_number']
      ..type = data['business_type']
      ..city = data['city']
      ..address = data['address'];
    d.names.setAll(0, [
      for (final field in [
        'first_name',
        'father_name',
        'grandfather_name',
        'family_name',
      ])
        data[field] as String,
    ]);
    return MerchantProfile(d, data['id']);
  }

  Future<bool> logout() async {
    try {
      if (signedIn) await _authorized('logout');
      return true;
    } on AuthFailure catch (e) {
      return e.code == 'session';
    } finally {
      await clear();
    }
  }
}
