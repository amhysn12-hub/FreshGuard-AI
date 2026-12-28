import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'lan.dart';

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
  Future<Json> request(
    String action, {
    Json? body,
    String? access,
    String? method,
  });
}

class ApiClient implements AuthClient {
  ApiClient(this.language, {this.endpoint = base});
  final String endpoint;

  // A project CA is scoped to this debug build and its configured LAN origin.
  static const _debugCa = String.fromEnvironment('FRESH_GUARD_CA');
  static SecurityContext? _lanContext;
  HttpClient _open(Uri url) {
    if (kDebugMode && _debugCa.isNotEmpty && endpoint == base) {
      if (url.scheme != 'https' || url.origin != Uri.parse(base).origin) {
        throw const AuthFailure('configuration');
      }
      try {
        _lanContext ??= SecurityContext(withTrustedRoots: false)
          ..setTrustedCertificatesBytes(base64Decode(_debugCa));
        return HttpClient(context: _lanContext);
      } on FormatException {
        throw const AuthFailure('configuration');
      } on TlsException {
        throw const AuthFailure('configuration');
      }
    }
    return HttpClient();
  }

  final String Function() language;
  static const base = String.fromEnvironment(
    'FRESH_GUARD_API',
    defaultValue: kDebugMode ? 'http://10.0.2.2:8000' : '',
  );

  @override
  Future<Json> request(
    String action, {
    Json? body,
    String? access,
    String? method,
  }) async {
    final resource = action.startsWith('/');
    final verb =
        method ?? (action == 'me' || resource && body == null ? 'GET' : 'POST');
    if (resource) {
      checkRoute(verb, action);
    } else if (!const {
      'me',
      'refresh',
      'register',
      'login',
      'logout',
      'update',
      'avatar',
    }.contains(action)) {
      throw const AuthFailure('invalid_input');
    }
    final url = Uri.parse(
      resource ? '$endpoint$action' : '$endpoint/auth/$action',
    );
    if (!url.isScheme('https') &&
        !(kDebugMode &&
            url.isScheme('http') &&
            ['10.0.2.2', '127.0.0.1', 'localhost'].contains(url.host))) {
      throw const AuthFailure('configuration');
    }
    final dynamicLan = Lan.enabled && endpoint == Lan.origin;
    late final HttpClient http;
    try {
      http = dynamicLan ? await Lan.open() : _open(url);
    } on IOException {
      throw const AuthFailure('unavailable');
    }
    Future<Json> send() async {
      final req = await http.openUrl(verb, url);
      req.followRedirects = false;
      req.headers.set('Accept-Language', language());
      if (access != null) req.headers.set('Authorization', 'Bearer $access');
      if (body != null) {
        req.headers.contentType = ContentType.json;
        final payload = utf8.encode(jsonEncode(body));
        req.contentLength = payload.length;
        req.add(payload);
      }
      final response = await req.close();
      if (response.statusCode == 200 &&
          action.contains('/monitoring/frames/')) {
        if (response.headers.contentType?.mimeType != 'image/jpeg') {
          throw const AuthFailure('invalid_response');
        }
        final bytes = await response.fold<List<int>>(
          [],
          (all, part) => all..addAll(part),
        );
        return {'bytes': Uint8List.fromList(bytes)};
      }
      final raw = await response.transform(utf8.decoder).join();
      if (response.statusCode == 204) return {};
      if (response.statusCode >= 500) throw const AuthFailure('unavailable');
      if (response.statusCode == 401 && access != null) {
        throw const AuthFailure('session');
      }
      final data = jsonDecode(raw);
      if (data is List &&
          action.endsWith('/events') &&
          response.statusCode == 200 &&
          data.every((e) => e is Json)) {
        return {'items': data};
      }
      if (data is! Json) throw const AuthFailure('invalid_response');
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AuthFailure(
          data['code'] is String ? data['code'] : 'invalid_response',
        );
      }
      return data;
    }

    try {
      return await send().timeout(const Duration(seconds: 15));
    } on FormatException {
      throw const AuthFailure('invalid_response');
    } on IOException {
      if (dynamicLan) Lan.disconnected();
      throw const AuthFailure('unavailable');
    } on TimeoutException {
      if (dynamicLan) Lan.disconnected();
      throw const AuthFailure('unavailable');
    } finally {
      http.close(force: true);
    }
  }
}

const _id = r'[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}';
final _routes = <String, RegExp>{
  'GET': RegExp(
    '^/(?:offers(?:/mine|/$_id(?:/requests)?)?|import-requests/(?:mine|received|$_id)|notifications(?:/summary|/$_id)?|shipments/(?:exports|imports|summary|$_id(?:/events|/monitoring(?:/readings|/alerts|/decisions|/report|/frames/(?:0|[1-9][0-9]{0,2}))?)?))\$',
  ),
  'POST': RegExp(
    '^/(?:offers(?:/$_id/requests)?|import-requests/$_id/(?:accept|reject|cancel)|shipments/$_id/(?:dispatch|deliver|cancel|monitoring/start))\$',
  ),
  'PATCH': RegExp('^/notifications/(?:read-all|$_id/read)\$'),
  'DELETE': RegExp('^/notifications/$_id\$'),
};

void checkRoute(String method, String path) {
  final pieces = path.split('?');
  if (_routes[method]?.hasMatch(pieces.first) != true ||
      pieces.length > 2 ||
      (pieces.length == 2 &&
          (method != 'GET' ||
              !RegExp(
                r'^limit=(?:100|[1-9][0-9]?)(?:&before=[1-9][0-9]{0,18})?$',
              ).hasMatch(pieces.last)))) {
    throw const AuthFailure('invalid_input');
  }
}
