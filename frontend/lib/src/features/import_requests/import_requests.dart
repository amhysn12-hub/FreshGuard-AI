import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../validators/input_validators.dart';
import '../auth/registration_data.dart';
import '../export/models/export_offer.dart';
import '../offers/models/offer_view_status.dart';

class ImportRequest {
  ImportRequest._(
    this.id,
    this.offer,
    MerchantProfile buyer,
    this.phone,
    this.createdAt,
  ) : buyerId = buyer.code,
      company = buyer.data.company,
      buyerName = buyer.data.names.join(' ').trim(),
      country = buyer.data.registrationCountry.countryCode;
  final String id, buyerId, company, buyerName, country, phone;
  final String uuid = const Uuid().v4();
  final DateTime createdAt;
  final ExportOffer offer;
  String get sellerId => offer.merchantId;
  DateTime? _closed;
  DateTime? get closedAt => _closed;
  String get shipmentId => offer.id.replaceFirst('FG-OF-', 'FG-SH-');
  OfferViewStatus _status = OfferViewStatus.pending;
  OfferViewStatus get status => _status;
  OfferViewStatus at(DateTime now) =>
      status == OfferViewStatus.pending && !offer.active(now)
      ? OfferViewStatus.expired
      : status;
  bool canDecide(String seller, DateTime now) =>
      sellerId == seller &&
      !now.isBefore(createdAt) &&
      at(now) == OfferViewStatus.pending;
  void _close(OfferViewStatus next, DateTime now) {
    _status = next;
    _closed = now.toUtc();
  }
}

enum RequestError {
  expired,
  own,
  preview,
  region,
  duplicate,
  invalid,
  reserved,
}

class ImportRequests extends ChangeNotifier {
  static final instance = ImportRequests();
  final _entries = <(String, String), ImportRequest>{};
  final _reserved = <String, ImportRequest>{};
  final _seen = <String>{};
  int _next = 100001;
  ImportRequest? find(ExportOffer offer, String buyer) =>
      _entries[(offer.uuid, buyer)];
  int requestCount(ExportOffer offer) => _entries.values
      .where(
        (r) =>
            r.offer.uuid == offer.uuid && r.status != OfferViewStatus.cancelled,
      )
      .length;
  OfferViewStatus publicationStatus(ExportOffer offer, DateTime now) =>
      _reserved.containsKey(offer.uuid)
      ? OfferViewStatus.accepted
      : offer.active(now)
      ? OfferViewStatus.available
      : OfferViewStatus.expired;
  bool listedFor(ExportOffer offer, String viewer) {
    final winner = _reserved[offer.uuid];
    return winner == null ||
        winner.buyerId == viewer ||
        winner.sellerId == viewer ||
        find(offer, viewer) != null;
  }

  List<ImportRequest> shipments(String viewer, bool importing) => _reserved
      .values
      .where((r) => (importing ? r.buyerId : r.sellerId) == viewer)
      .toList()
      .reversed
      .toList();
  List<ImportRequest> notices(String viewer) {
    final result = _entries.values
        .where(
          (r) =>
              r.sellerId == viewer ||
              r.buyerId == viewer &&
                  (r.status == OfferViewStatus.accepted ||
                      r.status == OfferViewStatus.rejected),
        )
        .toList();
    DateTime time(ImportRequest r) => r.closedAt ?? r.createdAt;
    return result..sort((a, b) => time(b).compareTo(time(a)));
  }

  int unread(String viewer, DateTime now) => notices(viewer)
      .where(
        (r) => r.sellerId == viewer
            ? r.canDecide(viewer, now)
            : !_seen.contains(r.uuid),
      )
      .length;
  void readResults(String viewer) {
    for (final r in notices(viewer)) {
      if (r.buyerId == viewer) {
        _seen.add(r.uuid);
      }
    }
  }

  RequestError? check(ExportOffer offer, MerchantProfile buyer, DateTime now) {
    if (!offer.active(now) || now.isBefore(offer.publishedAt)) {
      return RequestError.expired;
    }
    if (buyer.code == offer.merchantId) return RequestError.own;
    if (find(offer, buyer.code) != null) return RequestError.duplicate;
    if (_reserved.containsKey(offer.uuid)) return RequestError.reserved;
    if (offer.sample || !offer.details.validAt(offer.publishedAt)) {
      return RequestError.preview;
    }
    if (buyer.data.registrationCountry.countryCode !=
        offer.details.shipping.destination?.countryCode) {
      return RequestError.region;
    }
    return null;
  }

  RequestError? submit(
    ExportOffer offer,
    MerchantProfile buyer, {
    required bool confirmed,
    required DateTime now,
  }) {
    final problem = check(offer, buyer, now);
    if (problem != null) return problem;
    final d = buyer.data;
    final phone = InputValidators.normalizedPhone(
      d.phone,
      d.country.countryCode,
    );
    if (!confirmed ||
        phone == null ||
        d.names.any((s) => s.trim().isEmpty) ||
        d.company.trim().isEmpty) {
      return RequestError.invalid;
    }
    _entries[(offer.uuid, buyer.code)] = ImportRequest._(
      'FG-RQ-${_next++}',
      offer,
      buyer,
      phone,
      now.toUtc(),
    );
    notifyListeners();
    return null;
  }

  bool cancel(ImportRequest request, MerchantProfile buyer, DateTime now) {
    if (find(request.offer, buyer.code) != request ||
        request.at(now) != OfferViewStatus.pending ||
        now.isBefore(request.createdAt)) {
      return false;
    }
    request._close(OfferViewStatus.cancelled, now);
    notifyListeners();
    return true;
  }

  bool decide(
    ImportRequest request,
    MerchantProfile seller, {
    required bool accept,
    required DateTime now,
  }) {
    final offer = request.offer;
    if (find(offer, request.buyerId) != request ||
        !request.canDecide(seller.code, now) ||
        _reserved.containsKey(offer.uuid)) {
      return false;
    }
    request._close(
      accept ? OfferViewStatus.accepted : OfferViewStatus.rejected,
      now,
    );
    if (accept) {
      _reserved[offer.uuid] = request;
      for (final other in _entries.values) {
        if (other.offer.uuid == offer.uuid &&
            other.status == OfferViewStatus.pending) {
          other._close(OfferViewStatus.rejected, now);
        }
      }
    }
    notifyListeners();
    return true;
  }
}
