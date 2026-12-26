import '../../../validators/markets.dart';
import '../validators/export_validators.dart';
import 'shipping_details.dart';

import 'package:country_picker/country_picker.dart';

enum Fruit {
  banana,
  apple;

  String get asset => 'assets/images/shipments/$name.png';
}

enum Packing { crates, cartons, other }

class ExportDraft {
  ExportDraft() : key = Object();
  ExportDraft._(this.key, this.revision);
  final Object key;
  int revision = 0;

  ShippingDetails shipping = ShippingDetails();

  int step = 0;
  Fruit? fruit;
  Country? origin;
  String quantity = '';

  Packing? packing;
  String? get imageAsset => fruit?.asset;
  void choose(Fruit next) => fruit = next;
  bool get productValid =>
      fruit != null &&
      Markets.countries.contains(origin?.countryCode) &&
      packing != null &&
      ExportValidators.quantity(quantity);
  bool canSave(DateTime now) =>
      (origin == null || Markets.countries.contains(origin?.countryCode)) &&
      (quantity.isEmpty || ExportValidators.quantity(quantity)) &&
      shipping.validFields(now, partial: true) &&
      (step == 0 || step == 1 && productValid || step == 2 && validAt(now));
  bool validAt(DateTime now) =>
      productValid && shipping.complete(quantity, now);
  ExportDraft copy() => ExportDraft._(key, revision)
    ..shipping = shipping.copy()
    ..step = step
    ..fruit = fruit
    ..origin = origin
    ..quantity = quantity
    ..packing = packing;
}
