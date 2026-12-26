import 'package:country_picker/country_picker.dart';

class RegistrationData {
  final names = List.filled(4, '');
  DateTime? birthDate;
  String email = '', phone = '', nationalId = '';
  Country country = Country.parse('JO'), nationality = Country.parse('JO');
  Country registrationCountry = Country.parse('JO');
  String company = '', registration = '', city = '', address = '';
  int? type;
}
