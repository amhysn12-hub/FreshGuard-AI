import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/core/auth_client.dart';
import 'package:fresh_guard/src/features/auth/server_auth.dart';
import 'package:fresh_guard/src/localization/app_strings.dart';

class Store implements SessionStore {
  String? data;
  @override
  Future<String?> read() async => data;
  @override
  Future<void> save(String? value) async {
    data = value;
  }
}

class Fake implements AuthClient {
  int rotations = 0;
  String? fail;
  bool rejectOnce = false;
  @override
  Future<Json> request(
    String action, {
    Json? body,
    String? access,
    String? method,
  }) async {
    if (action == fail) {
      throw AuthFailure(action == 'refresh' ? 'session' : 'unavailable');
    }
    if (action == 'me') {
      if (rejectOnce) {
        rejectOnce = false;
        throw const AuthFailure('session');
      }
      return {
        'email': 'a@example.org',
        'id': 'id',
        'phone': '+962791234567',
        'nationality_code': 'JO',
        'registration_country': 'JO',
        'date_of_birth': '1997-02-09',
        'company_name': 'Demo',
        'registration_number': 'FGJO001',
        'city': 'Amman',
        'address': 'Street 1',
        'business_type': 2,
        'first_name': 'Dana',
        'father_name': 'Khaled',
        'grandfather_name': 'Sami',
        'family_name': 'Mansour',
      };
    }
    if (action == 'refresh') rotations++;
    return {
      'access_token': 'a$rotations',
      'refresh_token': 'r$rotations',
      'access_expires_at': '2026-12-26T10:15:00Z',
      'session_expires_at': '2027-01-02T10:00:00Z',
    };
  }
}

void main() {
  late Store store;
  late Fake client;
  late DateTime now;
  late ServerAuth api;
  setUp(() {
    store = Store();
    client = Fake();
    now = DateTime.utc(2026, 12, 26, 10);
    api = ServerAuth(client, store, clock: () => now);
  });
  Future<void> login() async {
    await api.login('a@example.org', 'not-stored', remember: true);
  }

  test('persistent storage only contains session fields', () async {
    await login();
    expect(
      (jsonDecode(store.data!) as Map).keys,
      unorderedEquals([
        'access_token',
        'refresh_token',
        'access_expires_at',
        'session_expires_at',
      ]),
    );
    expect(await api.logout(), isTrue);
    expect(store.data, isNull);
  });
  test('one renewal for concurrent checks', () async {
    await login();
    now = now.add(const Duration(minutes: 15));
    await Future.wait([api.ensureSession(), api.ensureSession()]);
    expect(client.rotations, 1);
  });
  test('401 retries the profile once', () async {
    await login();
    client.rejectOnce = true;
    expect((await api.profile()).data.names.first, 'Dana');
    expect(client.rotations, 1);
  });
  test('expired session clears storage', () async {
    await login();
    now = now.add(const Duration(days: 7));
    await expectLater(api.ensureSession(), throwsA(isA<AuthFailure>()));
    expect(store.data, isNull);
  });
  test('rejected refresh clears storage', () async {
    await login();
    client.fail = 'refresh';
    await expectLater(
      api.ensureSession(force: true),
      throwsA(isA<AuthFailure>()),
    );
    expect(store.data, isNull);
  });
  test(
    'offline logout clears local session and reports incomplete revocation',
    () async {
      await login();
      client.fail = 'logout';
      expect(await api.logout(), isFalse);
      expect(store.data, isNull);
    },
  );
  test('error messages in both languages', () {
    for (final key in [
      'session',
      'registry_mismatch',
      'invalid_input',
      'duplicate',
      'unavailable',
      'credentials',
      'local_logout',
    ]) {
      expect(
        AppStrings(true).authError(key),
        isNot(AppStrings(false).authError(key)),
      );
    }
  });
  test('broken storage does not open a profile', () async {
    store.data = '{}';
    expect(await api.restore(), isNull);
    expect(store.data, isNull);
  });
}
