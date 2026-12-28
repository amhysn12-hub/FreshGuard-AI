import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum LanState { searching, online, offline }

class Lan {
  static const origin = 'https://freshguard.local:8443';
  static const enabled = String.fromEnvironment('FRESH_GUARD_API') == origin;
  static const _channel = MethodChannel('freshguard/lan');
  static final state = ValueNotifier(LanState.searching);
  static final _context = SecurityContext(withTrustedRoots: false)
    ..setTrustedCertificatesBytes(
      base64Decode(const String.fromEnvironment('FRESH_GUARD_CA')),
    );
  static String? _ip;
  static String? _hint;
  static Future<bool>? _pending;

  static bool unicast(String? value) {
    if (value == null) return false;
    final address = InternetAddress.tryParse(value);
    if (address == null ||
        address.type != InternetAddressType.IPv4 ||
        address.address != value) {
      return false;
    }
    final b = address.rawAddress;
    return b.first > 0 && b.first < 224 && b.first != 127;
  }

  static bool onWifi(String ip, Iterable<String> prefixes) {
    if (!unicast(ip)) return false;
    int bits(String address) =>
        InternetAddress(address).rawAddress
            .fold(0, (v, octet) => (v << 8) | octet);
    final target = bits(ip);
    for (final cidr in prefixes) {
      final parts = cidr.split('/');
      if (parts.length != 2 || !unicast(parts.first)) continue;
      final length = int.tryParse(parts.last);
      if (length == null || length < 1 || length > 31) continue;
      final local = bits(parts.first);
      final hostMask = (1 << (32 - length)) - 1;
      if (local == target || (local ^ target) > hostMask) continue;
      final suffix = target & hostMask;
      if (length == 31 || (suffix != 0 && suffix != hostMask)) return true;
    }
    return false;
  }

  static Future<bool> _reachable(String ip) async {
    try {
      if (ip == '10.0.2.2' &&
          await _channel.invokeMethod<bool>('emulator') == true) {
        return true;
      }
      return onWifi(
        ip,
        await _channel.invokeListMethod<String>('wifiPrefixes') ?? [],
      );
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static String? parseQr(String? value) {
    const prefix = 'freshguard://lan/';
    if (value == null || !value.startsWith(prefix)) return null;
    final ip = value.substring(prefix.length);
    return unicast(ip) ? ip : null;
  }

  static HttpClient _client(String ip) {
    final client = HttpClient(context: _context)
      ..connectionTimeout = const Duration(seconds: 4)
      ..findProxy = (_) => 'DIRECT';
    client.connectionFactory = (uri, proxy, port) async {
      if (uri.origin != origin || proxy != null || !await _reachable(ip)) {
        throw const SocketException('Invalid project origin');
      }
      final tcp = await Socket.startConnect(InternetAddress(ip), 8443);
      Socket? active;
      final socket = tcp.socket.then((raw) async {
        active = raw;
        try {
          return await SecureSocket.secure(
            raw,
            host: uri.host,
            context: _context,
          ).timeout(const Duration(seconds: 4));
        } catch (_) {
          raw.destroy();
          rethrow;
        }
      });
      return ConnectionTask.fromSocket<Socket>(socket, () {
        tcp.cancel();
        active?.destroy();
      });
    };
    return client;
  }

  static Future<HttpClient> open() async {
    if (_ip == null) await discover();
    final ip = _ip;
    if (ip == null) throw const SocketException('Fresh Guard offline');
    return _client(ip);
  }

  static Future<bool> _probe(String ip) async {
    HttpClient? client;
    try {
      client = _client(ip);
      final req = await client.getUrl(Uri.parse('$origin/health'));
      req.followRedirects = false;
      final res = await req.close();
      final data = jsonDecode(await utf8.decoder.bind(res).join());
      return res.statusCode == 200 &&
          data is Map &&
          data['status'] == 'ok' &&
          data['database'] == 'connected';
    } catch (_) {
      return false;
    } finally {
      client?.close(force: true);
    }
  }

  static Future<bool> discover({String? qr}) async {
    if (qr != null) {
      final ip = parseQr(qr);
      if (ip == null) return false;
      await _pending;
      _hint = ip;
    }
    return _pending ??= _search().whenComplete(() {
      _pending = null;
    });
  }

  static Future<bool> _search() async {
    final winner = Completer<String?>();
    final seen = <String>{};
    RawDatagramSocket? receiver;
    void candidate(String? ip, String source) async {
      if (ip == null ||
          winner.isCompleted ||
          !unicast(ip) ||
          seen.length >= 12 ||
          !seen.add(ip)) {
        return;
      }
      if (await _probe(ip)
              .timeout(const Duration(seconds: 4), onTimeout: () => false) &&
          !winner.isCompleted) {
        if (kDebugMode) debugPrint('FreshGuard LAN verified via $source: $ip');
        winner.complete(ip);
      }
    }

    candidate(_hint, 'last verified or QR');
    Future<void> native() async {
      try {
        if (await _channel.invokeMethod<bool>('emulator') == true) {
          candidate('10.0.2.2', 'emulator');
        }
        candidate(await _channel.invokeMethod<String>('search'), 'mDNS');
      } on PlatformException {
        return;
      } on MissingPluginException {
        return;
      }
    }

    unawaited(native());
    try {
      receiver = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 38443);
      receiver.listen((event) {
        if (event != RawSocketEvent.read) return;
        final pkt = receiver?.receive();
        if (pkt != null &&
            pkt.data.length == 13 &&
            String.fromCharCodes(pkt.data) == 'FreshGuard/v1') {
          candidate(pkt.address.address, 'local beacon');
        }
      }, onError: (Object _) {});
    } on SocketException {
      /* NSD and QR remain available. */
    }
    final timeout = Timer(const Duration(seconds: 6), () {
      if (!winner.isCompleted) winner.complete(null);
    });
    final ip = await winner.future;
    timeout.cancel();
    receiver?.close();
    _ip = ip;
    if (ip != null) _hint = ip;
    state.value = ip == null ? LanState.offline : LanState.online;
    return ip != null;
  }

  static void disconnected() {
    if (_ip == null) return;
    _ip = null;
    unawaited(discover());
  }

  static Future<void> check() async {
    final ip = _ip;
    if (ip == null) {
      await discover();
      return;
    }
    if (!await _probe(ip)
            .timeout(const Duration(seconds: 5), onTimeout: () => false) &&
        ip == _ip) {
      disconnected();
    }
  }
}
