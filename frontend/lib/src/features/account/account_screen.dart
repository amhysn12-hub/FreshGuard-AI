import '../shipments/server_shipments.dart';
import '../auth/server_auth.dart';
import '../../validators/business_rules.dart';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import '../../validators/input_validators.dart';
import '../auth/registration_data.dart';
import 'widgets/account_info_card.dart';
import 'widgets/account_statistics.dart';
import 'widgets/profile_avatar.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({
    super.key,
    required this.profile,
    this.shipments,
    this.server,
  });
  final ServerAuth? server;
  final ServerShipments? shipments;
  final MerchantProfile profile;

  Future<void> _copy(BuildContext context, AppStrings t) async {
    String message = t.copied;
    try {
      await Clipboard.setData(ClipboardData(text: profile.code));
    } on PlatformException {
      message = t.failure;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
          backgroundColor: navy,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final data = profile.data;
    final id = InputValidators.idKey(data.nationalId);
    final masked = id.length > 4
        ? '•••••• ${id.substring(id.length - 4)}'
        : '••••';
    final phone =
        InputValidators.normalizedPhone(data.phone, data.country.countryCode) ??
        data.phone;
    final names = data.names.map((s) => s.trim()).where((s) => s.isNotEmpty);
    String country(Country c) =>
        CountryLocalizations.of(context)
            ?.countryName(countryCode: c.countryCode) ??
        c.name;
    return ListView(
      primary: false,
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
      children: [
        ProfileAvatar(profile: profile, server: server),
        const SizedBox(height: 12),
        Text(
          '${names.first} ${names.last}',
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          style: TextStyle(
            color: context.ink,
            fontSize: 22,
            height: 1.4,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          data.company.trim(),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: context.subtle,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        Center(
          child: Tooltip(
            message: t.copyCode,
            child: TextButton.icon(
              onPressed: () => _copy(context, t),
              style: TextButton.styleFrom(
                backgroundColor: context.tint,
                padding: const EdgeInsets.symmetric(horizontal: 15),
                minimumSize: const Size(0, 36),
              ),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: Text(
                profile.code,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  letterSpacing: .6,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        AccountStatistics(total: shipments?.accountTotal),
        if (shipments?.error != null)
          TextButton(
            onPressed: shipments!.refresh,
            child: Text(t.authError(shipments!.error!)),
          ),
        AccountInfoCard(t.personal, [
          InfoRow(
            Icons.person_outline_rounded,
            t.fullName,
            names.join(' '),
            ltr: true,
          ),
          InfoRow(Icons.public, t.nationality, country(data.nationality)),
          if (id.isNotEmpty)
            InfoRow(Icons.badge_outlined, t.nationalId, masked, ltr: true),
          InfoRow(
            Icons.calendar_month_outlined,
            t.birth,
            BusinessRules.date(data.birthDate!),
          ),
        ]),
        AccountInfoCard(t.contact, [
          InfoRow(
            Icons.mail_outline_rounded,
            t.email,
            data.email.trim(),
            ltr: true,
          ),
          InfoRow(Icons.phone_outlined, t.phone, phone, ltr: true),
        ]),
        AccountInfoCard(t.business, [
          InfoRow(Icons.storefront_outlined, t.company, data.company.trim()),
          InfoRow(Icons.business_outlined, t.companyType, t.types[data.type!]),
          InfoRow(
            Icons.description_outlined,
            t.registration,
            data.registration.trim(),
          ),
          InfoRow(
            Icons.public,
            t.registeredIn,
            country(data.registrationCountry),
          ),
          InfoRow(Icons.location_city_outlined, t.city, data.city.trim()),
          InfoRow(Icons.location_on_outlined, t.address, data.address.trim()),
          InfoRow(
            Icons.verified_user_outlined,
            t.verification,
            t.unverified,
            badge: true,
          ),
        ]),
      ],
    );
  }
}
