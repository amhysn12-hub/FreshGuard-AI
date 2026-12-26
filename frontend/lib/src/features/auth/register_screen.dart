import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import 'registration_data.dart';
import 'steps/personal_info_step.dart';

import 'auth_repository.dart';
import '../../core/auth_client.dart';
import 'steps/business_info_step.dart';
import 'steps/security_info_step.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.draft,
    required this.auth,
    required this.onToggleLanguage,
  });
  final RegistrationData draft;
  final VoidCallback onToggleLanguage;

  final AuthRepository auth;
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  int page = 0;
  bool busy = false, submitted = false;
  final password = TextEditingController(), confirm = TextEditingController();
  final forms = List.generate(3, (_) => GlobalKey<FormState>());
  final scroll = ScrollController();
  RegistrationData get draft => widget.draft;
  AppStrings get strings =>
      AppStrings(Localizations.localeOf(context).languageCode == 'ar');
  @override
  void dispose() {
    password.dispose();
    confirm.dispose();
    scroll.dispose();
    super.dispose();
  }

  void move(int target) {
    FocusScope.of(context).unfocus();
    scroll.jumpTo(0);
    setState(() {
      page = target;
      submitted = false;
    });
  }

  void back() {
    if (busy) return;
    if (page == 0) {
      Navigator.pop(context);
    } else {
      move(page - 1);
    }
  }

  void notice(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message), backgroundColor: navy));
  }

  Future<void> next() async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() => submitted = true);
    final errors = forms[page].currentState!.validateGranularly();
    if (errors.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (errors.first.mounted) {
          Scrollable.ensureVisible(
            errors.first.context,
            alignment: .3,
            duration: const Duration(milliseconds: 250),
          );
        }
      });
      return;
    }
    if (page < 2) {
      move(page + 1);
      return;
    }
    setState(() => busy = true);
    try {
      final ok = await widget.auth.register(draft, password.text);
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop(true);
      } else {
        move(0);
        notice(strings.duplicate);
      }
    } on AuthFailure catch (e) {
      if (!mounted) return;
      if (e.code == 'duplicate' || e.code == 'registry_mismatch') move(0);
      notice(strings.authError(e.code));
    } on Exception {
      if (mounted) notice(strings.failure);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    return PopScope<bool>(
      canPop: page == 0 && !busy,
      onPopInvokedWithResult: (popped, result) {
        if (!popped) back();
      },
      child: AbsorbPointer(
        absorbing: busy,
        child: Scaffold(
          appBar: AppBar(
            leading: BackButton(onPressed: back),
            backgroundColor: context.panel,
            surfaceTintColor: context.panel,
            foregroundColor: context.ink,
            centerTitle: true,
            title: Text(
              t.create,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            actions: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: OutlinedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).clearSnackBars();
                    widget.onToggleLanguage();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.accent,
                    side: BorderSide(color: context.line),
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    textStyle: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: const Icon(Icons.language_rounded, size: 18),
                  label: Text(t.otherLanguage),
                ),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              controller: scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: context.panel,
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(32),
                      ),
                    ),
                    child: Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Image.asset(
                          'assets/images/logo/fresh_guard_original.jpeg',
                          height: page == 0 ? 94 : 118,
                          semanticLabel: 'Fresh Guard AI',
                        ),
                      ),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 490),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                [t.personal, t.business, t.security][page],
                                style: TextStyle(
                                  color: context.ink,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                t.step(page),
                                style: TextStyle(
                                  color: context.accent,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            spacing: 7,
                            children: List.generate(
                              3,
                              (i) => Expanded(
                                child: Container(
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: i <= page
                                        ? context.accent
                                        : context.line,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Form(
                            key: forms[page],
                            autovalidateMode: submitted
                                ? AutovalidateMode.always
                                : AutovalidateMode.disabled,
                            child: switch (page) {
                              0 => PersonalInfoStep(draft: draft, onNext: next),
                              1 => BusinessInfoStep(draft: draft, onNext: next),
                              _ => SecurityInfoStep(
                                password: password,
                                confirm: confirm,
                                onNext: next,
                              ),
                            },
                          ),
                          const SizedBox(height: 22),
                          Row(
                            spacing: 12,
                            children: [
                              if (page > 0)
                                OutlinedButton(
                                  onPressed: back,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 56),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  child: Text(t.previous),
                                ),
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: next,
                                  iconAlignment: IconAlignment.end,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: green,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(0, 56),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  label: Text(
                                    page == 2 ? t.create : t.next,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  icon: busy
                                      ? const SizedBox.square(
                                          dimension: 20,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Icon(
                                          page == 2
                                              ? Icons.check_rounded
                                              : Icons.arrow_forward_rounded,
                                        ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                t.existing,
                                style: TextStyle(color: context.subtle),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: Text(t.signIn),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
