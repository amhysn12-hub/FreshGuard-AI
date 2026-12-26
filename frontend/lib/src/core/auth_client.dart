import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

typedef Json = Map<String, dynamic>;

class AuthFailure implements Exception {
  const AuthFailure(this.code);
  final String code;
}

abstract interface class SessionStore {
  Future<String?> read();
  Future<void> save(String? value);
}

class DeviceStore implements SessionStore {
  static const _storage = FlutterSecureStorage();
  static const _key = 'freshguard.auth.v1';
  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> save(String? value) => value == null
      ? _storage.delete(key: _key)
      : _storage.write(key: _key, value: value);
}

abstract interface class AuthClient {
  Future<Json> request(String action, {Json? body, String? access});
}

class ApiClient implements AuthClient {
  ApiClient(this.language);
  final String Function() language;
  static const base = String.fromEnvironment(
    'FRESH_GUARD_API',
    defaultValue: kDebugMode ? 'http://10.0.2.2:8000' : '',
  );

  @override
  Future<Json> request(String action, {Json? body, String? access}) async {
    final offers = action.startsWith('/offers');
    final url = Uri.parse(offers ? '$base$action' : '$base/auth/$action');
    if (!url.isScheme('https') &&
        !(kDebugMode &&
            url.isScheme('http') &&
            ['10.0.2.2', '127.0.0.1', 'localhost'].contains(url.host))) {
      throw const AuthFailure('configuration');
    }
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    Future<Json> send() async {
      final req = await http.openUrl(
        action == 'me' || offers && body == null ? 'GET' : 'POST',
        url,
      );
      req.followRedirects = false;
      req.headers.set('Accept-Language', language());
      if (access != null) req.headers.set('Authorization', 'Bearer $access');
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(jsonEncode(body)));
      }
      final response = await req.close();
      final raw = await response.transform(utf8.decoder).join();
      if (response.statusCode == 204) return {};
      final data = jsonDecode(raw) as Json;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AuthFailure(data['code'] as String? ?? 'unavailable');
      }
      return data;
    }

    try {
      return await send().timeout(const Duration(seconds: 15));
    } on IOException {
      throw const AuthFailure('unavailable');
    } on TimeoutException {
      throw const AuthFailure('unavailable');
    } finally {
      http.close(force: true);
    }
  }
}
