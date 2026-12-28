import '../../import_requests/server_requests.dart';

import 'dart:async';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/auth_client.dart';
import '../../auth/registration_data.dart';
import '../models/export_draft.dart';
import '../models/export_offer.dart';
import '../models/market_city.dart';
import 'in_memory_export_repository.dart';

typedef OfferRequest = Future<Json> Function(String path, {Json? body});

class ServerOffers extends ChangeNotifier {
  ServerOffers(
    this.request,
    this.owner, {
    this.clock = DateTime.now,
    this.imports,
  });
  final ServerRequests? imports;
  final OfferRequest request;
  final MerchantProfile owner;
  final DateTime Function() clock;
  static final _keys = Expando<String>();
  final _sending = <Object>{};
  List<ExportOffer> _market = [], _mine = [];
  List<ExportOffer> get visible =>
      _market.where((o) => !o.reserved && o.active(clock())).toList();
  List<ExportOffer> get mine => List.unmodifiable(_mine);
  Timer? _expiry;
  bool _closed = false;
  bool loading = false, loadingMine = false;
  String? error, mineError;
  int _homeVersion = 0, _mineVersion = 0;

  static ExportOffer decode(Json row) {
    final d = ExportDraft()
      ..fruit = Fruit.values.byName(row['product'])
      ..origin = Country.parse(row['origin'])
      ..quantity = row['quantity_tons']
      ..packing = Packing.values.byName(row['packing']);
    MarketCity region(String code, String name) =>
        MarketCity.load(code).firstWhere((r) => r.en == name);
    final s = d.shipping
      ..departure = Country.parse(row['departure'])
      ..destination = Country.parse(row['destination'])
      ..fromCity = region(row['departure'], row['from_region'])
      ..toCity = region(row['destination'], row['to_region'])
      ..ship = DateTime.parse(row['ship_date'])
      ..arrival = DateTime.parse(row['arrival_date'])
      ..currency = row['currency']
      ..price = row['price_per_ton'];
    if (s.total(d.quantity)?.replaceAll(',', '') != row['total_price'] ||
        d.imageAsset != row['image_key']) {
      throw const AuthFailure('invalid_offer');
    }
    return ExportOffer(
      requestId: row['my_request_id'],
      requestStatus: row['my_request_status'],
      requestCount: row['request_count'],
      reserved: row['is_reserved'] == true,
      canRequest: row['can_request'] == true,
      canCancel: row['can_cancel'] == true,
      id: row['code'],
      uuid: row['id'],
      merchantId: row['seller_id'],
      company: row['company'],
      sellerName: row['seller_name'],
      draft: d,
      publishedAt: DateTime.parse(row['published_at']),
      expires: DateTime.parse(row['expires_at']),
    );
  }

  static String _day(DateTime date) => date.toIso8601String().split('T').first;

  static Json payload(ExportDraft d) {
    final s = d.shipping;
    return {
      'publication_key': _keys[d.key] ??= const Uuid().v4(),
      'confirmed': true,
      'product': d.fruit!.name,
      'packing': d.packing!.name,
      'origin': d.origin!.countryCode,
      'quantity_tons': d.quantity,
      'departure': s.departure!.countryCode,
      'destination': s.destination!.countryCode,
      'from_region': s.fromCity!.en,
      'to_region': s.toCity!.en,
      'ship_date': _day(s.ship!),
      'arrival_date': _day(s.arrival!),
      'price_per_ton': s.price,
      'currency': s.currency,
    };
  }

  Future<ExportOffer?> publish(
    ExportDraft draft, {
    required bool confirmed,
  }) async {
    final drafts = InMemoryExportRepository.instance;
    if (!confirmed ||
        !drafts.current(owner, draft) ||
        !draft.validAt(clock()) ||
        !_sending.add(draft.key)) {
      return null;
    }
    try {
      final offer = decode(await request('/offers', body: payload(draft)));
      if (offer.merchantId != owner.code) {
        throw const AuthFailure('invalid_offer');
      }
      drafts.remove(owner, draft);
      if (!_closed) {
        _homeVersion++;
        _mineVersion++;
        _market = [offer, ..._market.where((o) => o.uuid != offer.uuid)];
        _mine = [offer, ..._mine.where((o) => o.uuid != offer.uuid)];
        _schedule();
        unawaited(refresh());
        unawaited(refresh(mine: true));
      }
      return offer;
    } finally {
      _sending.remove(draft.key);
    }
  }

  Future<ExportOffer> detail(String id) async {
    try {
      final result = decode(await request('/offers/$id'));
      if (result.uuid != id) throw const AuthFailure('invalid_offer');
      return result;
    } on AuthFailure catch (e) {
      if (e.code == 'offer_missing') {
        unawaited(refresh());
      }
      rethrow;
    }
  }

  Future<void> refresh({bool mine = false, bool silent = false}) async {
    if (_closed) return;
    if (silent && (mine ? loadingMine : loading)) return;
    final version = mine ? ++_mineVersion : ++_homeVersion;
    bool current() =>
        !_closed && version == (mine ? _mineVersion : _homeVersion);

    if (mine) {
      loadingMine = !silent;
      mineError = null;
    } else {
      loading = !silent;
      error = null;
    }
    if (!silent) notifyListeners();
    try {
      final rows = <ExportOffer>[];
      int? before;
      while (current()) {
        final path = mine ? '/offers/mine' : '/offers';
        final page = await request(
          '$path?limit=100${before == null ? '' : '&before=$before'}',
        );
        if (!current()) return;
        for (final row in page['items'] as List) {
          final item = decode(row);
          if (mine && item.merchantId != owner.code) {
            throw const AuthFailure('invalid_offer');
          }
          rows.add(item);
        }
        final next = page['next_before'] as int?;
        if (next == null) break;
        if (before != null && next >= before) {
          throw const AuthFailure('invalid_offer');
        }
        before = next;
      }
      if (mine) {
        _mine = rows;
      } else {
        _market = rows;
        _schedule();
      }
    } catch (e) {
      if (!current()) return;
      if (e is AuthFailure && e.code == 'superseded') return;
      final code = e is AuthFailure ? e.code : 'invalid_offer';
      if (mine) {
        mineError = code;
      } else {
        error = code;
      }
    } finally {
      if (current()) {
        if (mine) {
          loadingMine = false;
        } else {
          loading = false;
        }
        notifyListeners();
      }
    }
  }

  void _schedule() {
    _expiry?.cancel();
    final ends = visible.map((o) => o.expiresAt).toList()..sort();
    if (ends.isEmpty) return;
    _expiry = Timer(ends.first.difference(clock()), () {
      _schedule();
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _closed = true;
    _expiry?.cancel();
    super.dispose();
  }
}
