import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/core/auth_client.dart';
import 'package:fresh_guard/src/features/shipments/models/shipment.dart';
import 'package:fresh_guard/src/features/shipments/server_shipments.dart';
import 'package:fresh_guard/src/features/auth/server_auth.dart';
import 'package:fresh_guard/src/features/export/repositories/server_offers.dart';
import 'package:fresh_guard/src/features/export/models/shipping_details.dart';

import 'export_center_test.dart' show sample;
import 'server_auth_test.dart' as f;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Json record() => {
    ...ServerOffers.payload(sample(DateTime.now())),
    'merchant': 'Demo',
    'code': 'FG-SH-100015',
    'price_per_ton': '1000000',
    'quantity_tons': '40',
    'total_price': '40000000',
    'status': 'pending',
  };
  test('total may exceed unit price limit and route is bilingual', () {
    final item = Shipment.fromServer(record(), null);
    expect(item.ar.origin, contains('الرياض'));
    expect(item.en.origin, contains('Riyadh'));
    final pricing = ShippingDetails()
      ..price = item.pricePerTon!
      ..currency = item.currency!;
    expect(pricing.total(item.tons.toString()), '40,000,000');
  });
  test('reject inconsistent totals and unknown statuses', () {
    for (final change in [
      {'total_price': '0'},
      {'status': 'unknown'},
    ]) {
      expect(
        () => Shipment.fromServer(record()..addAll(change), null),
        throwsA(isA<AuthFailure>()),
      );
    }
  });
  test(
    'only appropriate actions remain enabled and logout closes access',
    () async {
      final auth = ServerAuth(f.Fake(), f.Store());
      final repo = ServerShipments(auth, () async {});
      for (final direction in ['export', 'import']) {
        for (final state in [
          'pending',
          'in_transit',
          'delivered',
          'cancelled',
        ]) {
          repo.detail = {
            'direction': direction,
            'status': state,
            'can_dispatch': true,
            'can_cancel': true,
            'can_deliver': true,
          };
          expect(
            repo.allows('deliver'),
            direction == 'import' && state == 'in_transit',
          );
          for (final name in ['dispatch', 'cancel']) {
            expect(
              repo.allows(name),
              direction == 'export' && state == 'pending',
            );
          }
        }
      }
      repo.detail = {
        'direction': 'export',
        'status': 'pending',
        'can_dispatch': true,
      };
      repo.error = 'unavailable';
      expect(repo.allows('dispatch'), isFalse);
      repo.error = null;
      await auth.clear();
      expect(repo.allows('dispatch'), isFalse);
      repo.dispose();
    },
  );
}
