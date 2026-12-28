import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart' hide Fake;
import 'package:fresh_guard/src/core/auth_client.dart';
import 'package:fresh_guard/src/core/session_sync.dart';
import 'package:fresh_guard/src/features/auth/server_auth.dart';
import 'package:fresh_guard/src/localization/app_strings.dart';

import 'server_auth_test.dart' show Fake, Store;

const id = '12345678-1234-1234-1234-123456789abc';
const summary = '/notifications/summary';
Matcher failure(String code) =>
    throwsA(isA<AuthFailure>().having((e) => e.code, 'code', code));

class Client extends Fake {
  Future<Json> Function(String, String, String?)? handle;
  @override
  Future<Json> request(
    String action, {
    String? method,
    Json? body,
    String? access,
  }) {
    if (action.startsWith('/')) return handle!(action, method!, access);
    return super.request(action, method: method, body: body, access: access);
  }
}

void main() {
  late ServerAuth auth;
  late Client client;
  setUp(() async {
    client = Client();
    auth = ServerAuth(
      client,
      Store(),
      clock: () => DateTime.utc(2026, 12, 26, 10),
    );
    await auth.login('a', 'b', remember: true);
  });
  tearDown(() => auth.clear());

  test('session shared across verbs and paged resources', () async {
    for (final (verb, path) in [
      ('GET', '/offers?limit=100&before=300'),
      ('GET', '/offers/$id/requests'),
      ('POST', '/offers/$id/requests'),
      ('GET', '/import-requests/mine'),
      ('POST', '/import-requests/$id/accept'),
      ('GET', '/notifications'),
      ('PATCH', '/notifications/read-all'),
      ('PATCH', '/notifications/$id/read'),
      ('DELETE', '/notifications/$id'),
      ('GET', '/shipments/imports'),
      ('GET', '/shipments/exports'),
      ('GET', '/shipments/$id/events'),
      ('POST', '/shipments/$id/deliver'),
    ]) {
      client.handle = (p, m, token) async {
        expect(p, path);
        expect(m, verb);
        expect(token, 'a0');
        return {};
      };
      await auth.trade(verb, path);
    }
    await expectLater(
      auth.trade('DELETE', '/shipments/$id'),
      failure('invalid_input'),
    );
    await expectLater(
      auth.trade('GET', '/offers?limit=101'),
      failure('invalid_input'),
    );
  });

  test('parallel unauthorized responses share one renewal', () async {
    client.handle = (p, m, token) async {
      if (token == 'a0') throw const AuthFailure('session');
      return {'ok': true};
    };
    await Future.wait([
      auth.trade('GET', summary),
      auth.trade('GET', '/shipments/summary'),
    ]);
    expect(client.rotations, 1);
  });

  test('second rejection stops retries and clears account', () async {
    client.handle = (p, m, t) async => throw const AuthFailure('session');
    await expectLater(auth.trade('GET', summary), failure('session'));
    expect(client.rotations, 1);
    expect(auth.signedIn, isFalse);
  });

  test('late reply cannot populate new account', () async {
    final started = Completer<void>(), pending = Completer<Json>();
    client.handle = (p, m, t) {
      started.complete();
      return pending.future;
    };
    final old = auth.sync;
    final result = auth.trade('GET', summary);
    await started.future;
    await auth.logout();
    await auth.login('other', 'x', remember: false);
    pending.complete({'private': 42});
    await expectLater(result, failure('session'));
    expect(old.closed, isTrue);
    expect(auth.sync.cached(summary), isNull);
  });

  test(
    'offline keeps cache, blocks writes, recovers without resending',
    () async {
      client.handle = (p, m, t) async => {'unread': 2};
      await auth.trade('GET', summary);
      var sends = 0;
      client.handle = (p, m, t) async {
        sends++;
        throw const AuthFailure('unavailable');
      };
      await expectLater(
        auth.trade('POST', '/shipments/$id/cancel'),
        failure('unavailable'),
      );
      expect(auth.sync.offline, isTrue);
      expect(auth.sync.cached(summary)?['unread'], 2);
      await expectLater(
        auth.trade('POST', '/shipments/$id/cancel'),
        failure('offline'),
      );
      expect(sends, 1);
      client.handle = (p, m, t) async => {};
      await auth.trade('GET', summary);
      expect(auth.sync.offline, isFalse);
      await auth.trade('POST', '/shipments/$id/cancel');
      final previous = auth.sync;
      await auth.logout();
      expect(previous.cached(summary), isNull);
    },
  );

  test('opposing decisions and duplicate presses cannot overlap', () async {
    final pending = Completer<Json>();
    client.handle = (p, m, t) => pending.future;
    final first = auth.trade('POST', '/import-requests/$id/accept');
    for (final action in ['reject', 'accept']) {
      await expectLater(
        auth.trade('POST', '/import-requests/$id/$action'),
        failure('busy'),
      );
    }
    pending.complete({});
    await first;
  });

  test('newer response wins and errors do not reset connectivity', () async {
    final sync = auth.sync;
    final pending = Completer<Json>();
    final old = sync.run('GET', summary, () => pending.future);
    await sync.run('GET', summary, () async => {'n': 2});
    pending.completeError(const AuthFailure('unavailable'));
    await expectLater(old, failure('superseded'));
    expect(sync.cached(summary)?['n'], 2);
    expect(sync.offline, isFalse);
  });

  testWidgets('5 and 15 second timers pause resume and stop on logout', (
    tester,
  ) async {
    var notices = 0, market = 0;
    final sync = auth.sync;
    sync.watch('notifications', SessionSync.notifications, () async {
      notices++;
    });
    sync.watch('market', SessionSync.market, () async {
      market++;
    });
    await tester.pump();
    expect((notices, market), (1, 1));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(seconds: 5));
    }
    expect((notices, market), (4, 2));
    void state(AppLifecycleState value) =>
        tester.binding.handleAppLifecycleStateChanged(value);
    state(AppLifecycleState.inactive);
    state(AppLifecycleState.hidden);
    state(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 30));
    expect((notices, market), (4, 2));
    state(AppLifecycleState.hidden);
    state(AppLifecycleState.inactive);
    state(AppLifecycleState.resumed);
    await tester.pump();
    expect((notices, market), (5, 3));
    sync.unwatch('market');
    await tester.pump(const Duration(seconds: 15));
    expect(market, 3);
    await tester.runAsync(auth.logout);
    final last = notices;
    await tester.pump(const Duration(seconds: 15));
    expect(notices, last);
  });

  testWidgets('slow polling does not overlap and retries next interval', (
    tester,
  ) async {
    final pending = Completer<void>();
    var calls = 0;
    auth.sync.watch('test', SessionSync.notifications, () async {
      calls++;
      await pending.future;
    });
    await tester.pump(const Duration(seconds: 20));
    expect(calls, 1);
    pending.complete();
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(calls, 2);
    auth.sync.unwatch('test');
  });

  test('localized trade failures', () {
    for (final key in [
      'busy',
      'offline',
      'superseded',
      'invalid_response',
      'request_duplicate',
      'request_missing',
      'request_closed',
      'own_offer',
      'wrong_destination',
      'offer_reserved',
      'notice_pending',
      'notice_missing',
      'shipment_missing',
      'shipment_state',
      'offer_expired',
    ]) {
      for (final ar in [true, false]) {
        final strings = AppStrings(ar);
        expect(strings.authError(key), isNot(strings.failure));
      }
    }
  });
}
