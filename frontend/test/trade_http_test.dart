import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/core/auth_client.dart';

void main() {
  const id = '12345678-1234-1234-1234-123456789abc';
  late HttpServer server;
  late ApiClient client;
  late List<String> calls;
  var status = 200;
  var payload = '{}';
  setUp(() async {
    status = 200;
    payload = '{}';
    calls = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    client = ApiClient(() => 'ar', endpoint: 'http://127.0.0.1:${server.port}');
    server.listen((r) async {
      calls.add(
        '${r.method} ${r.uri} ${r.headers.value("authorization")} ${r.headers.value("accept-language")} ${await utf8.decoder.bind(r).join()}',
      );
      r.response.statusCode = status;
      if (status != 204) r.response.write(payload);
      await r.response.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
  });
  test('wire methods headers bodies event list and empty response', () async {
    await client.request('me', access: 'abc');
    await client.request(
      '/offers/$id/requests',
      method: 'POST',
      access: 'abc',
      body: {'confirmed': true},
    );
    await client.request(
      '/notifications/$id/read',
      method: 'PATCH',
      access: 'abc',
    );
    status = 204;
    expect(
      await client.request(
        '/notifications/$id',
        method: 'DELETE',
        access: 'abc',
      ),
      isEmpty,
    );
    status = 200;
    payload = '[{"event_type":"created"}]';
    final events = await client.request('/shipments/$id/events', access: 'abc');
    expect(events['items'].single['event_type'], 'created');
    expect(calls, [
      'GET /auth/me Bearer abc ar ',
      'POST /offers/$id/requests Bearer abc ar {"confirmed":true}',
      'PATCH /notifications/$id/read Bearer abc ar ',
      'DELETE /notifications/$id Bearer abc ar ',
      'GET /shipments/$id/events Bearer abc ar ',
    ]);
  });
  test('server failures and malformed responses', () async {
    for (final (code, raw, error) in [
      (401, '', 'session'),
      (409, '{"code":"shipment_state"}', 'shipment_state'),
      (503, 'busy', 'unavailable'),
      (200, '{', 'invalid_response'),
      (200, '[]', 'invalid_response'),
      (422, '{"code":"invalid_input"}', 'invalid_input'),
    ]) {
      status = code;
      payload = raw;
      await expectLater(
        client.request('/notifications', access: 'abc'),
        throwsA(isA<AuthFailure>().having((e) => e.code, 'code', error)),
      );
    }
  });
}
