import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../localization/app_strings.dart';
import '../auth/registration_data.dart';
import 'models/export_draft.dart';
import '../../core/auth_client.dart';
import 'models/export_offer.dart';
import 'repositories/server_offers.dart';
import 'repositories/in_memory_export_repository.dart';
import 'steps/product_info_step.dart';
import 'steps/review_publish_step.dart';
import 'repositories/in_memory_offer_repository.dart';
import 'steps/shipping_pricing_step.dart';
import 'widgets/export_progress_bar.dart';

class CreateExportScreen extends StatefulWidget {
  const CreateExportScreen({
    super.key,
    required this.owner,
    this.saved,
    this.server,
  });
  final ServerOffers? server;
  final ExportDraft? saved;
  final MerchantProfile owner;
  @override
  State<CreateExportScreen> createState() => _CreateExportState();
}

class _CreateExportState extends State<CreateExportScreen> {
  final form = GlobalKey<FormState>();
  final repo = InMemoryExportRepository.instance;
  late final saved = widget.saved;
  late final draft = saved ?? ExportDraft();
  late int step = draft.step == 2 && !draft.validAt(DateTime.now())
      ? 1
      : draft.step;
  bool agreed = false, busy = false;
  Future<void> publish(AppStrings t) async {
    if (!agreed || busy) return;
    busy = true;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.publish),
        content: Text(t.lifetime),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(MaterialLocalizations.of(c).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(t.publish),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (yes != true) {
      setState(() => busy = false);
      return;
    }
    setState(() => notice = null);
    ExportOffer? offer;
    try {
      offer = widget.server == null
          ? InMemoryOfferRepository.instance.publish(
              widget.owner,
              draft,
              confirmed: agreed,
            )
          : await widget.server!.publish(draft, confirmed: agreed);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        notice = t.offerError(e is AuthFailure ? e.code : 'invalid_offer');
      });
      return;
    }
    if (!mounted) return;
    if (offer == null) {
      busy = false;
      switchStep(draft.productValid ? 1 : 0);
      setState(() => notice = t.stale);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context, true);
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('${t.pick("تم نشر العرض", "Published")}  ${offer.id}'),
        ),
      );
  }

  Timer? timer;
  String? notice;
  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void switchStep(int next) {
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() {
      notice = null;
      timer?.cancel();
      step = next;
      agreed = false;
      partial = false;
    });
  }

  bool partial = false;
  void submit(AppStrings t, bool save) {
    FocusScope.of(context).unfocus();
    partial = save;
    final valid = form.currentState!.validate();
    if (valid && save) {
      draft.step = step;
      if (!repo.save(widget.owner, draft)) {
        switchStep(draft.productValid ? 1 : 0);
        setState(() => notice = t.stale);
        return;
      }
      Navigator.pop(context, false);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(t.savedDraft)));
      return;
    }
    if (valid && step == 1 && !draft.validAt(DateTime.now())) {
      setState(() => notice = t.stale);
      return;
    }
    if (valid) {
      switchStep(step + 1);
      return;
    }
    final message = t.incomplete;
    timer?.cancel();
    setState(() => notice = message);
    timer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => notice = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    return PopScope(
      canPop: step == 0,
      onPopInvokedWithResult: (popped, result) {
        if (!popped && step > 0 && !busy) switchStep(step - 1);
      },
      child: AbsorbPointer(
        absorbing: busy,
        child: Scaffold(
          bottomNavigationBar: notice == null
              ? null
              : Material(
                  color: navy,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        notice!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
          appBar: AppBar(
            leading: step > 0
                ? BackButton(onPressed: () => switchStep(step - 1))
                : null,
            backgroundColor: context.panel,
            foregroundColor: context.ink,
            title: Text(
              t.createOffer,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: SizedBox(
                    width: 38,
                    height: 40,
                    child: OverflowBox(
                      minWidth: 66,
                      maxWidth: 66,
                      minHeight: 66,
                      maxHeight: 66,
                      child: Transform.translate(
                        offset: const Offset(-1, 7),
                        child: Image.asset(
                          'assets/images/logo/fresh_guard_original.jpeg',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: Form(
                  key: form,
                  child: SingleChildScrollView(
                    key: ValueKey(step),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 18,
                      children: [
                        ExportProgressBar(t: t, step: step),
                        if (saved != null)
                          Row(
                            children: [
                              Icon(
                                Icons.history,
                                size: 19,
                                color: context.accent,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  t.restoredDraft,
                                  style: TextStyle(color: context.accent),
                                ),
                              ),
                            ],
                          ),
                        if (step == 2)
                          ReviewPublishStep(
                            draft: draft,
                            company: widget.owner.data.company,
                            edit: switchStep,
                            agreed: agreed,
                            change: (v) => setState(() => agreed = v),
                          )
                        else if (step == 1)
                          ShippingPricingStep(
                            draft: draft,
                            partial: () => partial,
                          )
                        else
                          ProductInfoStep(draft: draft, partial: () => partial),
                        Row(
                          spacing: 12,
                          children: [
                            if (step > 0)
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(88, 54),
                                ),
                                onPressed: () => switchStep(step - 1),
                                child: Text(t.previous),
                              ),
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(54),
                                  backgroundColor: green,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                iconAlignment: IconAlignment.end,
                                onPressed: step == 2
                                    ? (agreed ? () => publish(t) : null)
                                    : () => submit(t, false),
                                icon: busy
                                    ? const SizedBox.square(
                                        dimension: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Icon(
                                        step == 2
                                            ? Icons.publish
                                            : Icons.arrow_forward,
                                      ),
                                label: Text(
                                  step == 2 ? t.publish : t.next,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 17,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: () => submit(t, true),
                          icon: const Icon(Icons.save_outlined),
                          label: Text(t.saveDraft),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
