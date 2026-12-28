import '../../export/models/shipping_details.dart';
import '../../../core/auth_client.dart';
import '../../export/models/market_city.dart';

import 'package:country_picker/country_picker.dart';

import '../../import_requests/import_requests.dart';
import '../../export/models/export_draft.dart' as product;

enum ShipmentStatus { pending, inTransit, cancelled, delivered }

enum Fruit { banana, apple }

typedef ShipmentLabels = ({String merchant, String origin, String destination});

class Shipment {
  const Shipment({
    required this.id,
    this.pricePerTon,
    this.currency,
    required this.fruit,
    required this.tons,
    required this.status,
    this.record,
    required this.ar,
    required this.en,
  });
  final String id;
  final String? pricePerTon, currency;
  final Fruit fruit;
  final num tons;
  final Json? record;
  factory Shipment.fromServer(Json r, CountryLocalizations? loc) {
    final pricing = ShippingDetails()
      ..price = r['price_per_ton']
      ..currency = r['currency'];
    if (pricing.total(r['quantity_tons'])?.replaceAll(',', '') !=
        r['total_price']) {
      throw const AuthFailure('invalid_response');
    }
    String location(String country, String region, bool arabic) {
      final city = MarketCity.load(country).firstWhere((m) => m.en == region);
      final name =
          loc?.countryName(countryCode: country) ?? Country.parse(country).name;
      return '${arabic ? city.ar : city.en} · $name';
    }

    ShipmentLabels labels(bool ar) => (
      merchant: r['merchant'] as String,
      origin: location(r['departure'], r['from_region'], ar),
      destination: location(r['destination'], r['to_region'], ar),
    );
    return Shipment(
      id: r['code'],
      record: r,
      pricePerTon: r['price_per_ton'],
      currency: r['currency'],
      fruit: Fruit.values.byName(r['product']),
      tons: num.parse(r['quantity_tons']),
      status: switch (r['status']) {
        'pending' => ShipmentStatus.pending,
        'in_transit' => ShipmentStatus.inTransit,
        'delivered' => ShipmentStatus.delivered,
        'cancelled' => ShipmentStatus.cancelled,
        _ => throw const AuthFailure('invalid_response'),
      },
      ar: labels(true),
      en: labels(false),
    );
  }

  factory Shipment.booked(
    ImportRequest r,
    bool importing,
    CountryLocalizations? loc,
  ) {
    final draft = r.offer.details;
    final d = draft.shipping;
    String country(Country c) =>
        loc?.countryName(countryCode: c.countryCode) ?? c.name;
    ShipmentLabels labels(bool ar) => (
      merchant: importing ? r.offer.sellerName : r.buyerName,
      origin: '${d.fromLabel(ar)} · ${country(d.departure!)}',
      destination: '${d.toLabel(ar)} · ${country(d.destination!)}',
    );
    return Shipment(
      id: r.shipmentId,
      pricePerTon: d.price,
      currency: d.currency,
      fruit: draft.fruit == product.Fruit.banana ? Fruit.banana : Fruit.apple,
      tons: num.parse(draft.quantity),
      status: ShipmentStatus.pending,

      ar: labels(true),
      en: labels(false),
    );
  }

  final ShipmentStatus status;
  final ShipmentLabels ar, en;
}
