import 'package:country_picker/country_picker.dart';

import '../../import_requests/import_requests.dart';
import '../../export/models/export_draft.dart' as product;

enum ShipmentStatus { pending, inTransit, attention, critical, delivered }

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
    required this.percent,
    required this.temperature,
    required this.hours,
    required this.ar,
    required this.en,
  });
  final String id;
  final String? pricePerTon, currency;
  final Fruit fruit;
  final num tons;
  final int percent;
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
      percent: 0,
      temperature: null,
      hours: null,
      ar: labels(true),
      en: labels(false),
    );
  }
  final int? temperature, hours;
  final ShipmentStatus status;
  final ShipmentLabels ar, en;

  // Local fixtures from the signed-in merchant's perspective.
  static const exports = [
    Shipment(
      id: 'FG-0001',
      fruit: Fruit.banana,
      tons: 20,
      status: ShipmentStatus.inTransit,
      percent: 65,
      temperature: 13,
      hours: 25,
      ar: (
        merchant: 'خالد العتيبي',
        origin: 'إربد، الأردن',
        destination: 'الرياض، السعودية',
      ),
      en: (
        merchant: 'Khalid Al-Otaibi',
        origin: 'Irbid, Jordan',
        destination: 'Riyadh, Saudi Arabia',
      ),
    ),
    Shipment(
      id: 'FG-0003',
      fruit: Fruit.banana,
      tons: 12,
      status: ShipmentStatus.pending,
      percent: 0,
      temperature: null,
      hours: null,
      ar: (
        merchant: 'سالم الكعبي',
        origin: 'الأغوار، الأردن',
        destination: 'دبي، الإمارات',
      ),
      en: (
        merchant: 'Salem Al-Kaabi',
        origin: 'Jordan Valley, Jordan',
        destination: 'Dubai, UAE',
      ),
    ),
    Shipment(
      id: 'FG-0005',
      fruit: Fruit.apple,
      tons: 18,
      status: ShipmentStatus.delivered,
      percent: 100,
      temperature: 4,
      hours: null,
      ar: (
        merchant: 'يوسف العبادي',
        origin: 'الشوبك، الأردن',
        destination: 'بغداد، العراق',
      ),
      en: (
        merchant: 'Yousef Al-Abbadi',
        origin: 'Shobak, Jordan',
        destination: 'Baghdad, Iraq',
      ),
    ),
  ];
  static const imports = [
    Shipment(
      id: 'FG-0002',
      fruit: Fruit.apple,
      tons: 15,
      status: ShipmentStatus.attention,
      percent: 40,
      temperature: 3,
      hours: 43,
      ar: (
        merchant: 'أحمد يلماز',
        origin: 'أنطاليا، تركيا',
        destination: 'عمّان، الأردن',
      ),
      en: (
        merchant: 'Ahmet Yilmaz',
        origin: 'Antalya, Türkiye',
        destination: 'Amman, Jordan',
      ),
    ),
    Shipment(
      id: 'FG-0004',
      fruit: Fruit.banana,
      tons: 22,
      status: ShipmentStatus.critical,
      percent: 75,
      temperature: 19,
      hours: 18,
      ar: (
        merchant: 'عمر المصري',
        origin: 'الإسكندرية، مصر',
        destination: 'العقبة، الأردن',
      ),
      en: (
        merchant: 'Omar El-Masry',
        origin: 'Alexandria, Egypt',
        destination: 'Aqaba, Jordan',
      ),
    ),
  ];
}
