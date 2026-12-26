import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import '../../validators/input_validators.dart';
import '../home/home_screen.dart';

import 'dart:async';

import '../../core/auth_client.dart';
import 'server_auth.dart';
import 'register_screen.dart';
import 'registration_data.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onToggleLanguage});
  final VoidCallback onToggleLanguage;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  var _draft = RegistrationData();
  late final _auth = ServerAuth(
    ApiClient(() => strings.isArabic ? 'ar' : 'en'),
    DeviceStore(),
  );
  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  bool _inHome = false;
  bool _expired = false;

  @override
  void initState() {
    super.initState();
    _busy = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _restore());
  }

  Future<void> _restore() async {
    if (!mounted) return;
    try {
      final profile = await _auth.restore();
      if (mounted && profile != null) await _open(profile);
    } on AuthFailure catch (e) {
      if (mounted) _notice(strings.authError(e.code));
    } on Exception {
      if (mounted) _notice(strings.failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _schedule([Duration? delay]) {
    _timer?.cancel();
    if (!_inHome || !_auth.signedIn) return;
    _timer = Timer(delay ?? _auth.untilRenewal, _renew);
  }

  Future<void> _renew() async {
    if (!_inHome || !mounted) return;
    try {
      await _auth.ensureSession();
      _schedule();
    } on Exception {
      if (!mounted || !_inHome) return;
      if (_auth.signedIn) {
        _schedule(const Duration(seconds: 30));
      } else {
        _expired = true;
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  Future<void> _open(MerchantProfile profile) async {
    _inHome = true;
    _expired = false;
    _schedule();
    _lifecycle = AppLifecycleListener(onResume: _renew);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => HomeScreen(
          profile: profile,
          auth: _auth,
          onToggleLanguage: widget.onToggleLanguage,
        ),
      ),
    );
    _inHome = false;
    _timer?.cancel();
    _lifecycle?.dispose();
    _lifecycle = null;
    final confirmed = await _auth.logout();
    if (!mounted) return;
    if (_expired) _notice(strings.authError('session'));
    if (!confirmed) _notice(strings.authError('local_logout'));
  }

  final _id = TextEditingController(), _password = TextEditingController();
  bool _busy = false;
  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle?.dispose();
    _id.dispose();
    _password.dispose();
    super.dispose();
  }

  bool _hidden = true;
  bool _remember = false;
  bool _submitted = false;

  AppStrings get strings =>
      AppStrings(Localizations.localeOf(context).languageCode == 'ar');

  String? _validateId(String? input) {
    final value = input?.trim() ?? '';
    if (value.isEmpty) return strings.idHint;
    return !InputValidators.email(value) ? strings.invalidId : null;
  }

  void _notice(String message) {
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), backgroundColor: navy));
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _submitted = true);
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    FocusScope.of(context).unfocus();
    try {
      final profile = await _auth.login(
        _id.text,
        _password.text,
        remember: _remember,
      );
      if (!mounted) return;
      setState(() {
        _submitted = false;
        _hidden = true;
      });
      _password.clear();
      if (!_remember) _id.clear();
      ScaffoldMessenger.of(context).clearSnackBars();
      await _open(profile);
    } on AuthFailure catch (e) {
      if (mounted) _notice(strings.authError(e.code));
    } on Exception {
      if (mounted) _notice(strings.failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _register() async {
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).clearSnackBars();
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RegisterScreen(
          draft: _draft,
          auth: _auth,
          onToggleLanguage: widget.onToggleLanguage,
        ),
      ),
    );
    if (!mounted || created != true) return;
    setState(() {
      _submitted = false;
      _hidden = true;
    });
    _id.text = _draft.email.trim();
    _password.clear();
    _draft = RegistrationData();
    _notice(strings.created);
  }

  @override
  Widget build(BuildContext context) {
    final t = strings;
    final size = MediaQuery.sizeOf(context);
    final logoSize = (size.height * .245).clamp(155.0, 224.0);
    return Scaffold(
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: context.panel,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(36),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Center(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(22),
                              child: Image.asset(
                                'assets/images/logo/fresh_guard_original.jpeg',
                                height: logoSize,
                                fit: BoxFit.contain,
                                semanticLabel: 'Fresh Guard AI',
                              ),
                            ),
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        end: 12,
                        top: 4,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).clearSnackBars();
                            widget.onToggleLanguage();
                          },
                          style: OutlinedButton.styleFrom(
                            backgroundColor: context.panel,
                            foregroundColor: context.accent,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            minimumSize: const Size(0, 36),
                            side: BorderSide(color: context.line),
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
                ),
              ),
              SafeArea(
                top: false,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 490),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
                    child: Form(
                      key: _form,
                      autovalidateMode: _submitted
                          ? AutovalidateMode.always
                          : AutovalidateMode.disabled,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            t.welcome,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: context.ink,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            t.subtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: context.subtle,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 24),
                          _Label(t.idLabel),
                          TextFormField(
                            controller: _id,
                            inputFormatters: [
                              InputValidators.restrict(
                                context,
                                InputValidators.emailInput,
                                t.invalidId,
                              ),
                            ],
                            onChanged: (_) => setState(() {}),
                            readOnly: _busy,
                            validator: _validateId,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.next,
                            keyboardType: TextInputType.emailAddress,
                            textDirection: TextDirection.ltr,
                            textAlign: t.isArabic
                                ? TextAlign.right
                                : TextAlign.left,
                            decoration: InputDecoration(
                              hintText: t.idHint,
                              hintTextDirection: Directionality.of(context),
                              prefixIcon: const Icon(
                                Icons.person_outline_rounded,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          _Label(t.password),
                          TextFormField(
                            controller: _password,
                            readOnly: _busy,
                            obscureText: _hidden,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            validator: (v) =>
                                v == null || v.isEmpty ? t.passwordHint : null,
                            decoration: InputDecoration(
                              hintText: t.passwordHint,
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                              ),
                              suffixIcon: IconButton(
                                tooltip: _hidden ? t.show : t.hide,
                                onPressed: () =>
                                    setState(() => _hidden = !_hidden),
                                icon: Icon(
                                  _hidden
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () =>
                                    setState(() => _remember = !_remember),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Checkbox(
                                      value: _remember,
                                      visualDensity: VisualDensity.compact,
                                      side: BorderSide(
                                        color: context.subtle,
                                        width: 1.4,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      onChanged: (v) => setState(
                                        () => _remember = v ?? false,
                                      ),
                                    ),
                                    Text(
                                      t.remember,
                                      style: TextStyle(
                                        color: context.ink,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: () => _notice(t.resetNotice),
                                child: Text(t.forgot),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: green,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(56),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: _busy ? null : _submit,
                            child: _busy
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    t.signIn,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 17,
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                t.noAccount,
                                style: TextStyle(color: context.subtle),
                              ),
                              TextButton(
                                onPressed: _busy ? null : _register,
                                child: Text(t.create),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 15,
        color: context.ink,
      ),
    ),
  );
}
