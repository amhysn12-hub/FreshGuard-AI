import 'package:uuid/uuid.dart';
import 'package:country_picker/country_picker.dart';

import '../../export/models/export_offer.dart';
import '../../export/models/export_draft.dart';
import '../../export/validators/export_validators.dart';

typedef PostText = ({String product, String seller, String place});

class ShipmentPost {
  ShipmentPost({
    required this.index,
    required this.image,
    required this.ar,
    required this.en,
    required this.tons,
    required this.pricePerTon,
  });
  final String image;
  final PostText ar, en;
  final int tons, pricePerTon;

  final int index;
  final _uuid = const Uuid().v4();
  ExportOffer offer(bool arabic, DateTime end) {
    final info = arabic ? ar : en;
    final draft = ExportDraft()
      ..fruit = index == 1 ? Fruit.banana : Fruit.apple
      ..origin = Country.parse('JO')
      ..quantity = tons.toString();
    draft.shipping
      ..sampleOrigin = info.place.split(RegExp('[،,]')).first
      ..departure = draft.origin
      ..price = pricePerTon.toString();
    return ExportOffer(
      id: 'FG-OF-00000$index',
      merchantId: 'FG-00000$index',
      company: info.seller,
      publishedAt: end.subtract(ExportValidators.lifetime),
      draft: draft,
      sample: true,
      uuid: _uuid,
    );
  }

  static final samples = [
    ShipmentPost(
      index: 1,
      image: 'assets/images/shipments/banana.png',
      ar: (
        product: 'موز',
        seller: 'شركة الوادي للتجارة الزراعية',
        place: 'الأغوار الشمالية، الأردن',
      ),
      en: (
        product: 'Bananas',
        seller: 'Al Wadi Agricultural Trading',
        place: 'Northern Jordan Valley, Jordan',
      ),
      tons: 20,
      pricePerTon: 650,
    ),
    ShipmentPost(
      index: 2,
      image: 'assets/images/shipments/apple.png',
      ar: (
        product: 'تفاح',
        seller: 'شركة البستان للتصدير',
        place: 'الشوبك، الأردن',
      ),
      en: (
        product: 'Apples',
        seller: 'Al Bustan Exports',
        place: 'Shobak, Jordan',
      ),
      tons: 15,
      pricePerTon: 800,
    ),
  ];
}
