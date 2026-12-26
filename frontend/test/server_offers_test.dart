import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/core/auth_client.dart';
import 'package:fresh_guard/src/features/auth/registration_data.dart';
import 'package:fresh_guard/src/features/export/repositories/server_offers.dart';
import 'package:fresh_guard/src/features/export/repositories/in_memory_export_repository.dart';

import 'export_center_test.dart' show sample;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final drafts = InMemoryExportRepository.instance;
  final owner = MerchantProfile(RegistrationData(), 'seller');
  final now = DateTime.now();
  final draft = sample(now);
  Json row(String id) => {
    ...ServerOffers.payload(draft),
    'id': id,
    'code': 'FG-OF-100001',
    'seller_id': owner.code,
    'company': 'Demo',
    'seller_name': 'Seller',
    'image_key': draft.imageAsset,
    'total_price': '6500',
    'published_at': now.toUtc().toIso8601String(),
    'expires_at': now.toUtc().add(const Duration(hours: 48)).toIso8601String(),
  };
  Json page(String id, {int? cursor}) => {
    'items': [row(id)],
    'next_before': cursor,
  };

  test('retry keeps publication key, never sends calculated totals or merchant fields', () {
    final first = ServerOffers.payload(draft);
    expect(ServerOffers.payload(draft.copy()), first);
    expect(
      ServerOffers.payload(sample(now))['publication_key'],
      isNot(first['publication_key']),
    );
    expect(first.keys, isNot(contains('seller_id')));
    expect(first.keys, isNot(contains('total_price')));
    expect(first['quantity_tons'], '12.5');
    expect(first['from_region'], 'Riyadh');
  });
  test(
    'connection loss retains the draft, successful retry releases it',
    () async {
      final input = sample(now);
      expect(drafts.save(owner, input), isTrue);
      final keys = <String>[];
      final api = ServerOffers((path, {body}) async {
        if (body == null) return page('a');
        keys.add(body['publication_key']);
        if (keys.length == 1) throw const AuthFailure('unavailable');
        return row('a');
      }, owner);
      addTearDown(api.dispose);
      await expectLater(
        api.publish(input, confirmed: true),
        throwsA(isA<AuthFailure>()),
      );
      final saved = drafts.read(owner, input.key)!;
      expect((await api.publish(saved, confirmed: true))!.uuid, 'a');
      expect(keys.first, keys.last);
      expect(drafts.read(owner, input.key), isNull);
      expect(await api.publish(saved, confirmed: true), isNull);
    },
  );
  test(
    'invalid or unconfirmed drafts never post, concurrent presses submit once',
    () async {
      int calls = 0;
      final result = Completer<Json>();
      final api = ServerOffers((path, {body}) async {
        if (body == null) return page('single');
        calls++;
        return result.future;
      }, owner);
      addTearDown(api.dispose);
      expect(await api.publish(draft, confirmed: false), isNull);
      expect(
        await api.publish(sample(now)..quantity = '9', confirmed: true),
        isNull,
      );
      final pending = api.publish(draft, confirmed: true);
      expect(await api.publish(draft, confirmed: true), isNull);
      result.complete(row('single'));
      await pending;
      expect(calls, 1);
    },
  );
  test(
    'expiry hides the market card at exactly 48 hours, keeps seller history',
    () async {
      var time = now;
      final api = ServerOffers(
        (path, {body}) async => page('one'),
        owner,
        clock: () => time,
      );
      addTearDown(api.dispose);
      await api.refresh();
      await api.refresh(mine: true);
      time = now.toUtc().add(const Duration(hours: 48, microseconds: -1));
      expect(api.visible, hasLength(1));
      time = time.add(const Duration(microseconds: 1));
      expect(api.visible, isEmpty);
      expect(api.mine.single.active(time), isFalse);
    },
  );
  test(
    'cursor loads all pages, failed refresh keeps the last valid result',
    () async {
      bool offline = false;
      final api = ServerOffers((path, {body}) async {
        if (offline) throw const AuthFailure('unavailable');
        return path.endsWith('&before=88') ? page('b') : page('a', cursor: 88);
      }, owner);
      addTearDown(api.dispose);
      await api.refresh();
      expect(api.visible.map((o) => o.uuid), ['a', 'b']);
      offline = true;
      await api.refresh();
      expect(api.error, 'unavailable');
      expect(api.visible, hasLength(2));
    },
  );
  test('an earlier response cannot overwrite a newer market refresh', () async {
    final old = Completer<Json>();
    int calls = 0;
    final api = ServerOffers(
      (path, {body}) async => ++calls == 1 ? old.future : page('new'),
      owner,
    );
    addTearDown(api.dispose);
    final pending = api.refresh();
    await api.refresh();
    old.complete(page('old'));
    await pending;
    expect(api.visible.single.uuid, 'new');
  });
  test('seller isolation and financial consistency', () async {
    final other = MerchantProfile(RegistrationData(), 'buyer');
    final api = ServerOffers((path, {body}) async => page('one'), other);
    addTearDown(api.dispose);
    await api.refresh(mine: true);
    expect(api.mineError, 'invalid_offer');
    expect(api.mine, isEmpty);
    expect(
      () => ServerOffers.decode(row('bad')..['total_price'] = '1'),
      throwsA(isA<AuthFailure>()),
    );
  });
}
