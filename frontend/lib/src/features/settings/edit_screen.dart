import 'package:flutter/material.dart';

import '../../core/auth_client.dart';
import '../auth/server_auth.dart';
import '../auth/auth_repository.dart';

import '../../localization/app_strings.dart';
import '../../validators/input_validators.dart';
import '../auth/in_memory_auth_repository.dart';
import '../auth/registration_data.dart';
import '../auth/steps/business_info_step.dart';
import '../auth/steps/security_info_step.dart';

enum Edit {
  business(Icons.storefront_outlined, 'تعديل معلومات الحساب', 'Edit account'),
  password(Icons.lock_outline, 'تغيير كلمة المرور', 'Change password'),
  phone(Icons.phone_outlined, 'تغيير رقم الهاتف', 'Change phone number'),
  email(
    Icons.alternate_email,
    'تغيير البريد الإلكتروني',
    'Change email address',
  );

  const Edit(this.icon, this.ar, this.en);
  final String ar, en;
  final IconData icon;
  String label(bool arabic) => arabic ? ar : en;
}

class EditScreen extends StatefulWidget {
  const EditScreen({
    super.key,
    required this.edit,
    required this.profile,
    required this.auth,
  });
  final Edit edit;
  final MerchantProfile profile;
  final AuthRepository auth;
  @override
  State<EditScreen> createState() => _EditState();
}

class _EditState extends State<EditScreen> {
  final form = GlobalKey<FormState>();
  final current = TextEditingController(),
      value = TextEditingController(),
      confirm = TextEditingController();
  late final d = widget.profile.data;
  late final draft = RegistrationData()
    ..company = d.company
    ..city = d.city
    ..address = d.address
    ..type = d.type
    ..country = d.country;
  bool busy = false, hidden = true;
  @override
  void dispose() {
    current.dispose();
    value.dispose();
    confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final t = AppStrings(ar);
    String tr(String a, String e) => ar ? a : e;
    final edit = widget.edit;
    final repo = widget.auth;
    final phone = edit == Edit.phone;
    Future<void> save() async {
      if (busy || !form.currentState!.validate()) return;
      FocusScope.of(context).unfocus();
      setState(() => busy = true);
      UpdateResult result;
      String? failure;
      try {
        if (repo is ServerAuth) {
          await repo.updateProfile(widget.profile, {
            'current_password': current.text,
            if (edit == Edit.business) ...{
              'city': draft.city.trim(),
              'address': draft.address.trim(),
            },
            if (edit == Edit.email) 'email': value.text.trim(),
            if (phone) ...{
              'phone': InputValidators.normalizedPhone(
                value.text,
                draft.country.countryCode,
              ),
              'phone_country': draft.country.countryCode,
            },
            if (edit == Edit.password) 'password': value.text,
          });
          result = UpdateResult.saved;
        } else if (edit == Edit.business) {
          result =
              (repo as InMemoryAuthRepository).updateBusiness(
                widget.profile,
                draft,
              )
              ? UpdateResult.saved
              : UpdateResult.invalid;
        } else {
          result = await (repo as InMemoryAuthRepository).updateCredentials(
            widget.profile,
            current.text,
            email: edit == Edit.email ? value.text : null,
            phone: phone ? value.text : null,
            country: phone ? draft.country : null,
            password: edit == Edit.password ? value.text : null,
          );
        }
      } on AuthFailure catch (e) {
        result = switch (e.code) {
          'duplicate' => UpdateResult.duplicate,
          'wrong_password' => UpdateResult.wrongPassword,
          'unchanged' => UpdateResult.unchanged,
          _ => UpdateResult.invalid,
        };
        if (e.code == 'unavailable') {
          failure = tr(
            'تعذّر تأكيد الحفظ. راجع بياناتك بعد عودة الاتصال.',
            'Save unconfirmed. Check your details after reconnecting.',
          );
        }
        if (e.code == 'session') {
          failure = tr('سجّل الدخول مجددًا', 'Sign in again');
        }
      } on Exception {
        result = UpdateResult.invalid;
      }
      if (!context.mounted) return;
      setState(() => busy = false);
      final message = switch (result) {
        UpdateResult.saved => tr('تم حفظ التغييرات', 'Changes saved'),
        UpdateResult.wrongPassword => tr(
          'كلمة المرور الحالية غير صحيحة',
          'Incorrect current password',
        ),
        UpdateResult.unchanged => tr(
          'أدخل قيمة مختلفة عن الحالية',
          'Enter a different value',
        ),
        UpdateResult.duplicate => tr(
          'بيانات الاتصال مستخدمة بحساب آخر',
          'Contact details already in use',
        ),
        UpdateResult.invalid => t.invalid,
      };
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(failure ?? message)));
      if (result == UpdateResult.saved) Navigator.pop(context);
    }

    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(edit.label(ar), style: const TextStyle(fontSize: 19)),
        ),
        body: SafeArea(
          child: AbsorbPointer(
            absorbing: busy,
            child: Form(
              key: form,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 18,
                  children: [
                    if (edit == Edit.business) ...[
                      if (repo is ServerAuth)
                        Text(
                          tr(
                            'عدّل عنوان مراسلات المنشأة فقط. بيانات الهوية والسجل ثابتة.',
                            'Edit the business mailing address. Identity and registration details remain locked.',
                          ),
                        )
                      else
                        Text(t.demo),
                      BusinessInfoStep(
                        draft: draft,
                        onNext: save,
                        editing: true,
                        contactOnly: repo is ServerAuth,
                      ),
                    ],
                    if (repo is ServerAuth && edit != Edit.business)
                      Text(
                        tr(
                          'سيتم تسجيل الخروج من الجلسات الأخرى عند الحفظ.',
                          'Saving signs you out on other devices.',
                        ),
                      ),
                    if (edit != Edit.business || repo is ServerAuth) ...[
                      if (edit == Edit.email || phone) ...[
                        Text(
                          phone
                              ? tr('رقم الهاتف الحالي', 'Current phone')
                              : tr('البريد الحالي', 'Current email'),
                        ),
                        Text(
                          phone
                              ? InputValidators.normalizedPhone(
                                      d.phone,
                                      d.country.countryCode,
                                    ) ??
                                    d.phone
                              : d.email,
                          textDirection: TextDirection.ltr,
                        ),
                        Text(
                          tr(
                            'تغيير تجريبي دون التحقق من الملكية. استخدم بيانات وهمية فقط.',
                            'Demo without ownership verification. Use test details only.',
                          ),
                        ),
                        if (phone)
                          CountryField(
                            country: draft.country,
                            onSelect: (c) {
                              if (mounted) setState(() => draft.country = c);
                            },
                          ),
                        TextFormField(
                          controller: value,
                          keyboardType: phone
                              ? TextInputType.phone
                              : TextInputType.emailAddress,
                          textDirection: TextDirection.ltr,
                          autocorrect: false,
                          decoration: InputDecoration(
                            labelText: phone
                                ? tr('الرقم الجديد', 'New number')
                                : tr('البريد الجديد', 'New email'),
                            prefixIcon: phone
                                ? Center(
                                    widthFactor: 1.3,
                                    child: Text(
                                      '+${draft.country.phoneCode}',
                                      textDirection: TextDirection.ltr,
                                    ),
                                  )
                                : const Icon(Icons.mail_outline),
                          ),
                          inputFormatters: [
                            InputValidators.restrict(
                              context,
                              phone
                                  ? InputValidators.numeric
                                  : InputValidators.emailInput,
                              phone ? t.digitsOnly : t.emailError,
                            ),
                          ],
                          validator: (s) => phone
                              ? (InputValidators.phone(
                                      s ?? '',
                                      draft.country.countryCode,
                                    )
                                    ? null
                                    : t.phoneError)
                              : (InputValidators.email(s ?? '')
                                    ? null
                                    : t.emailError),
                        ),
                        if (!phone)
                          TextFormField(
                            controller: confirm,
                            autocorrect: false,
                            textDirection: TextDirection.ltr,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(
                              labelText: tr(
                                'تأكيد البريد الجديد',
                                'Confirm new email',
                              ),
                            ),
                            validator: (v) =>
                                v?.trim().toLowerCase() ==
                                    value.text.trim().toLowerCase()
                                ? null
                                : tr(
                                    'البريد غير متطابق',
                                    'Emails do not match',
                                  ),
                          ),
                      ],
                      TextFormField(
                        controller: current,
                        obscureText: hidden,
                        enableSuggestions: false,
                        autocorrect: false,
                        keyboardType: TextInputType.visiblePassword,
                        decoration: InputDecoration(
                          labelText: tr(
                            'كلمة المرور الحالية',
                            'Current password',
                          ),
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: hidden ? t.show : t.hide,
                            onPressed: () => setState(() => hidden = !hidden),
                            icon: Icon(
                              hidden
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (v) => v == null || v.isEmpty
                            ? t.requiredField
                            : v.runes.length > 32
                            ? t.invalid
                            : null,
                      ),
                      if (edit == Edit.password) ...[
                        Text(tr('كلمة المرور الجديدة', 'New password')),
                        SecurityInfoStep(
                          password: value,
                          confirm: confirm,
                          onNext: save,
                        ),
                      ],
                    ],
                    FilledButton(
                      onPressed: busy ? null : save,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      child: busy
                          ? const CircularProgressIndicator()
                          : Text(tr('حفظ التغييرات', 'Save changes')),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        MaterialLocalizations.of(context).cancelButtonLabel,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
