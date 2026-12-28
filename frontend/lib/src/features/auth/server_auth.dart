import 'dart:convert';
import 'dart:typed_data';

import 'package:country_picker/country_picker.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

import '../../core/auth_client.dart';
import '../../core/session_sync.dart';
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
  SessionSync _sync = SessionSync();
  SessionSync get sync => _sync;
  void _reset() {
    _sync.dispose();
    _sync = SessionSync();
    _rotation = null;
    _tokens = null;
    _remember = false;
  }

  Future<void> _storage = Future.value();
  Future<void> _persist(String? value) {
    final write = _storage.then((_) => store.save(value));
    _storage = write.catchError((Object _) {});
    return write;
  }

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
    final session = _sync;
    if (_remember) await _persist(jsonEncode(data));
    if (session.closed) throw const AuthFailure('session');
    _tokens = data;
  }

  Future<MerchantProfile> login(
    String email,
    String password, {
    required bool remember,
  }) async {
    _reset();
    final session = _sync;
    await _persist(null);
    final pair = await client.request(
      'login',
      body: {'email': email.trim(), 'password': password},
    );
    if (session.closed) throw const AuthFailure('session');
    _remember = remember;
    try {
      await _save(pair);
      return await profile();
    } catch (_) {
      if (!session.closed) await logout();
      rethrow;
    }
  }

  Future<MerchantProfile?> restore() async {
    final session = _sync;
    await _storage;
    final raw = await store.read();
    if (session.closed) return null;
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
    _reset();
    await _persist(null);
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
      if (!identical(current, _tokens)) throw const AuthFailure('session');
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
    final session = _sync;
    if (force || untilRenewal <= Duration.zero || _rotation != null) {
      await (_rotation ??= _rotate().whenComplete(() {
        if (!session.closed) _rotation = null;
      }));
    }
    if (session.closed || !signedIn) throw const AuthFailure('session');
  }

  Future<Json> offerRequest(String path, {Json? body}) {
    if (!RegExp(
      r'^/offers(?:/mine|/[a-f0-9-]{36})?(?:\?limit=100(?:&before=[0-9]+)?)?$',
    ).hasMatch(path)) {
      throw const AuthFailure('invalid_offer');
    }
    return trade(body == null ? 'GET' : 'POST', path, body: body);
  }

  Future<Json> trade(String method, String path, {Json? body}) async {
    checkRoute(method, path);
    if (!signedIn) throw const AuthFailure('session');
    return _sync.run(
      method,
      path,
      () => _authorized(path, method: method, body: body),
    );
  }

  Future<Json> _authorized(String action, {Json? body, String? method}) async {
    final session = _sync;
    await ensureSession();
    for (var attempt = 0; ; attempt++) {
      if (session.closed) throw const AuthFailure('session');
      final access = _tokens!['access_token'];
      try {
        final data = await client.request(
          action,
          method: method,
          body: body,
          access: access,
        );
        if (session.closed) throw const AuthFailure('session');
        return data;
      } on AuthFailure catch (e) {
        if (session.closed) throw const AuthFailure('session');
        if (e.code != 'session') rethrow;
        if (attempt > 0) {
          await clear();
          rethrow;
        }
        await ensureSession(force: access == _tokens?['access_token']);
      }
    }
  }

  Future<MerchantProfile> profile() async {
    return _decode(await _authorized('me'));
  }

  Future<void> updateProfile(MerchantProfile profile, Json changes) async {
    final saved = _decode(await _authorized('update', body: changes));
    if (saved.code != profile.code) throw const AuthFailure('session');
    profile.data
      ..country = saved.data.country
      ..email = saved.data.email
      ..phone = saved.data.phone
      ..city = saved.data.city
      ..address = saved.data.address;
  }

  Future<void> saveAvatar(MerchantProfile profile, Uint8List bytes) async {
    if (bytes.length > 1048576) throw const AuthFailure('invalid_input');
    final saved = _decode(
      await _authorized('avatar', body: {'image': base64Encode(bytes)}),
    );
    if (saved.code != profile.code || saved.avatar == null) {
      throw const AuthFailure('invalid_response');
    }
    profile.avatar = saved.avatar;
  }

  MerchantProfile _decode(Json data) {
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
    return MerchantProfile(d, data['id'])
      ..avatar = data['avatar'] == null ? null : base64Decode(data['avatar']);
  }

  Future<bool> logout() async {
    final session = _sync;
    try {
      if (signedIn) await _authorized('logout');
      return true;
    } on AuthFailure catch (e) {
      return e.code == 'session';
    } finally {
      if (!session.closed) await clear();
    }
  }
}
