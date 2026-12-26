import 'registration_data.dart';

abstract interface class AuthRepository {
  Future<bool> register(RegistrationData draft, String password);
}
