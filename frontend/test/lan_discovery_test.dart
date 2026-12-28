import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/core/lan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('QR validates syntax, Wi-Fi check validates actual boundaries', () {
    expect(Lan.onWifi('192.168.1.255', ['192.168.0.1/23']), isFalse);
    expect(Lan.onWifi('192.168.0.255', ['192.168.1.15/23']), isTrue);
    expect(Lan.onWifi('192.168.1.0', ['192.168.0.1/23']), isTrue);
    expect(Lan.onWifi('10.0.0.128', ['10.0.0.129/25']), isFalse);
    expect(Lan.onWifi('10.0.0.127', ['10.0.0.129/25']), isFalse);
    expect(Lan.onWifi('10.0.0.130', ['10.0.0.129/25']), isTrue);
    expect(Lan.onWifi('8.8.8.8', ['192.168.0.1/24']), isFalse);
    expect(Lan.onWifi('172.32.1.1', []), isFalse);
    for (final ip in ['10.1.2.3', '192.168.0.1', '172.31.5.254']) {
      expect(Lan.parseQr('freshguard://lan/$ip'), ip);
    }
    for (final value in [
      'http://10.0.0.2',
      'freshguard://lan/127.0.0.1',
      'freshguard://lan/192.168.1.1:8000',
      'freshguard://lan/224.1.1.1',
      'freshguard://lan/10.1.1.1/path',
    ]) {
      expect(Lan.parseQr(value), isNull);
    }
  });
  test('live TLS rediscovery after address change and QR recovery', () async {
    final root =
        '${Platform.environment['LOCALAPPDATA']!}/FreshGuard/lan/discovery';
    final context = SecurityContext()
      ..useCertificateChain('$root/server.pem')
      ..usePrivateKey('$root/server.key');
    final original = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() {
      HttpOverrides.global = original;
    });
    String? announced = '10.1.2.3';
    const channel = MethodChannel('freshguard/lan');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (call) async => switch (call.method) {
            'emulator' => false,
            'wifiPrefixes' => [
              announced == '192.168.1.0' ? '192.168.0.12/23' : '10.1.2.1/28',
            ],
            _ => announced,
          },
        );
    final seen = <String>[];
    Future<HttpServer> start(String bind) async {
      final s = await HttpServer.bindSecure(bind, 8443, context);
      s.listen((r) async {
        seen.add(bind);
        r.response.write('{"status":"ok","database":"connected"}');
        await r.response.close();
      });
      return s;
    }

    final parent = Zone.current;
    var server = await start('127.0.0.2');
    addTearDown(() async {
      await server.close(force: true);
    });
    await IOOverrides.runZoned(
      () async {
        expect(await Lan.discover(), isTrue);
        expect(seen.last, '127.0.0.2');
        await server.close(force: true);
        server = await start('127.0.0.3');
        announced = '192.168.1.0';
        await Lan.check();
        expect(await Lan.discover(), isTrue);
        expect(seen.last, '127.0.0.3');
        await server.close(force: true);
        announced = null;
        expect(await Lan.discover(), isFalse);
        expect(Lan.state.value, LanState.offline);
        server = await start('127.0.0.2');
        expect(await Lan.discover(qr: 'freshguard://lan/10.1.2.3'), isTrue);
        expect(seen.last, '127.0.0.2');
      },
      socketStartConnect: (host, port, {sourceAddress, sourcePort = 0}) {
        final ip = (host as InternetAddress).address;
        final loop = {'10.1.2.3': '127.0.0.2', '192.168.1.0': '127.0.0.3'}[ip];
        if (loop == null) throw const SocketException('Isolated test');
        return parent.run(() => Socket.startConnect(loop, port));
      },
    );
  }, skip: !Lan.enabled || !Platform.isWindows);
}
