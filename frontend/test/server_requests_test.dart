import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/core/auth_client.dart';
import 'package:fresh_guard/src/features/export/repositories/server_offers.dart';
import 'package:fresh_guard/src/features/import_requests/server_requests.dart';
import 'package:fresh_guard/src/features/offers/models/offer_view_status.dart';
import 'package:fresh_guard/src/features/auth/server_auth.dart';

import 'export_center_test.dart' show sample;
import 'server_auth_test.dart' as fixtures;

void main() {
  final now = DateTime.utc(2026, 12, 26, 10);
  final draft = sample(now);
  final auth = ServerAuth(fixtures.Fake(), fixtures.Store(), clock: () => now);
  final repo = ServerRequests(auth, clock: () => now);
  const id = '12345678-1234-1234-1234-123456789abc';
  offer({String? state, bool reserved = false, bool allowed = false}) =>
      ServerOffers.decode({
        ...ServerOffers.payload(draft),
        'id': id,
        'code': 'FG-OF-100001',
        'seller_id': 'seller',
        'company': 'Company',
        'seller_name': 'Trader',
        'image_key': draft.imageAsset,
        'total_price': '6500',
        'published_at': now.toIso8601String(),
        'expires_at': now.add(const Duration(hours: 48)).toIso8601String(),
        'my_request_status': state,
        'my_request_id': state == null ? null : id,
        'is_reserved': reserved,
        'request_count': 2,
        'can_request': allowed,
        'can_cancel': state == 'pending',
      });
  Matcher failed(String code) =>
      throwsA(isA<AuthFailure>().having((e) => e.code, 'code', code));
  test('offer metadata and seller reservation remain visible after expiry', () {
    final booked = offer(reserved: true);
    expect(booked.requestCount, 2);
    expect(
      OfferViewStatus.server(
        booked,
        'seller',
        booked.expiresAt,
        publication: true,
      ),
      OfferViewStatus.reserved,
    );
    expect(OfferViewStatus.server(offer(), 'seller', now), OfferViewStatus.own);
    expect(
      OfferViewStatus.server(offer(), 'buyer', booked.expiresAt),
      OfferViewStatus.expired,
    );
    for (final state in ['pending', 'cancelled', 'rejected', 'accepted']) {
      final item = offer(state: state);
      expect(item.requestId, id);
      expect(OfferViewStatus.server(item, 'buyer', now).name, state);
    }
  });
  test(
    'expired, wrong destination, pending, rejected and booked cannot submit',
    () async {
      final expired = ServerRequests(
        auth,
        clock: () => now.add(const Duration(hours: 48)),
      );
      await expectLater(
        expired.change(offer(allowed: true), cancel: false),
        failed('offer_expired'),
      );
      await expectLater(
        repo.change(offer(), cancel: false),
        failed('wrong_destination'),
      );
      for (final state in ['pending', 'rejected']) {
        await expectLater(
          repo.change(offer(state: state), cancel: false),
          failed('request_duplicate'),
        );
      }
      await expectLater(
        repo.change(offer(reserved: true), cancel: false),
        failed('offer_reserved'),
      );
      await expectLater(
        repo.change(offer(state: 'rejected'), cancel: true),
        failed('request_closed'),
      );
    },
  );
  test('old request controller cannot submit after account change', () async {
    final old = ServerRequests(auth);
    await auth.clear();
    await expectLater(
      old.change(offer(allowed: true), cancel: false),
      failed('session'),
    );
  });
}
