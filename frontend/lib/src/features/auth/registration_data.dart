import 'dart:typed_data';

import 'package:country_picker/country_picker.dart';

class MerchantProfile {
  MerchantProfile(this.data, this.code);
  final RegistrationData data;
  final String code;
  Uint8List? avatar;
}

class RegistrationData {
  final names = List.filled(4, '');
  DateTime? birthDate;
  String email = '', phone = '', nationalId = '';
  Country country = Country.parse('JO'), nationality = Country.parse('JO');
  Country registrationCountry = Country.parse('JO');
  String company = '', registration = '', city = '', address = '';
  int? type;
}
