import '../../core/auth_client.dart';
import '../../core/session_sync.dart';
import '../export/repositories/server_offers.dart';
import '../auth/registration_data.dart';
import '../import_requests/import_requests.dart';
import '../import_requests/request_sheet.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import '../export/models/export_offer.dart';
import '../export/models/export_draft.dart';
import 'models/offer_view_status.dart';
import 'widgets/offer_status_badge.dart';
import 'widgets/offer_countdown.dart';
import 'widgets/seller_info_card.dart';
import 'widgets/product_details_card.dart';
import 'widgets/shipment_route_card.dart';
import 'widgets/offer_pricing_card.dart';

class OfferDetailsScreen extends StatefulWidget {
  const OfferDetailsScreen({
    super.key,
    required this.offer,
    required this.viewer,
    this.buyer,
    this.server,
    this.clock = DateTime.now,
    this.requests = const {},
  });
  final ExportOffer offer;
  final ServerOffers? server;
  final MerchantProfile? buyer;
  final String viewer;
  final DateTime Function() clock;
  final Map<(String, String), OfferViewStatus> requests;
  @override
  State<OfferDetailsScreen> createState() => _DetailsState();
}

class _DetailsState extends State<OfferDetailsScreen> {
  Timer? timer;
  late ExportOffer current = widget.offer;
  bool busy = false, missing = false;
  int revision = 0;
  String? issue;
  Future<void> updateDetails() async {
    final server = widget.server;
    if (server == null || missing || !mounted) return;
    final v = ++revision;
    try {
      final latest = await server.detail(current.uuid);
      if (mounted && v == revision) {
        setState(() {
          current = latest;
          issue = null;
        });
      }
    } catch (e) {
      if (!mounted || v != revision) return;
      final code = e is AuthFailure ? e.code : 'invalid_response';
      if (code != 'superseded') {
        setState(() {
          issue = code;
          missing = code == 'offer_missing';
        });
      }
    }
  }

  Future<void> send(AppStrings t, bool cancel) async {
    final server = widget.server!;
    final repo = server.imports!;
    final snapshot = current;
    if (busy) return;
    setState(() => busy = true);
    revision++;
    try {
      final yes = cancel
          ? await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: Text(
                  t.pick('إلغاء طلب الاستيراد؟', 'Cancel import request?'),
                ),
                content: Text(
                  t.pick(
                    'يمكنك تقديم طلب جديد إذا بقي العرض متاحًا.',
                    'You can request again while the offer is available.',
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: Text(t.pick('الاحتفاظ بالطلب', 'Keep request')),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: Text(t.pick('إلغاء الطلب', 'Cancel request')),
                  ),
                ],
              ),
            )
          : await confirmRequest(context, t);
      if (!mounted || yes != true) return;
      try {
        final code = await repo.change(snapshot, cancel: cancel);
        if (mounted) {
          notify(
            '${cancel ? t.pick("تم إلغاء الطلب", "Request cancelled") : t.pick("تم إرسال الطلب", "Request sent")}  $code',
          );
        }
      } on AuthFailure catch (e) {
        if (mounted) notify(t.offerError(e.code));
      }
      if (!repo.sync.closed) {
        await Future.wait([updateDetails(), server.refresh(silent: true)]);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  late final AppLifecycleListener lifecycle;
  late DateTime now;
  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(onResume: refresh);
    schedule();
    var first = true;
    widget.server?.imports?.sync.watch(
      'market.detail',
      SessionSync.market,
      () async {
        if (first) {
          first = false;
          return;
        }
        if (mounted && !busy && !missing) await updateDetails();
      },
    );
  }

  void schedule() {
    timer?.cancel();
    now = widget.clock();
    final left = widget.offer.expiresAt.difference(now).inMicroseconds;
    if (left > 0) {
      timer = Timer(Duration(microseconds: 1 + (left - 1) % 1000000), refresh);
    }
  }

  void refresh() {
    if (mounted) setState(schedule);
  }

  @override
  void dispose() {
    timer?.cancel();
    widget.server?.imports?.sync.unwatch('market.detail');
    lifecycle.dispose();
    super.dispose();
  }

  void notify(String msg) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
      );
  }

  Future<void> copy(AppStrings t) async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.offer.id));
      if (mounted) notify(t.copiedOffer);
    } on PlatformException {
      if (mounted) notify(t.failure);
    }
  }

  Future<void> request(AppStrings t, ImportRequest? previous) async {
    final buyer = widget.buyer;
    if (buyer == null || buyer.code != widget.viewer) return;
    final repo = ImportRequests.instance;
    if (previous != null) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(t.pick('إلغاء طلب الاستيراد؟', 'Cancel import request?')),
          content: Text(
            '${previous.id}\n${t.pick("لن تتمكن من تقديم طلب آخر لهذا العرض.", "You cannot request this offer again.")}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(t.pick('الاحتفاظ بالطلب', 'Keep request')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(t.pick('إلغاء الطلب', 'Cancel request')),
            ),
          ],
        ),
      );
      if (!mounted || yes != true) return;
      final ok = repo.cancel(previous, buyer, widget.clock());
      refresh();
      notify(
        ok ? t.pick('تم إلغاء الطلب', 'Request cancelled') : t.expiredOffer,
      );
      return;
    }
    final issue = repo.check(widget.offer, buyer, widget.clock());
    if (issue != null) {
      notify(issue.message(t));
      return;
    }
    final sent = await confirmRequest(context, t);
    if (!mounted || sent != true) return;
    final result = repo.submit(
      widget.offer,
      buyer,
      confirmed: true,
      now: widget.clock(),
    );
    refresh();
    if (result != null) {
      notify(result.message(t));
      return;
    }
    {
      notify(
        '${t.pick("تم إرسال الطلب", "Request sent")}  ${repo.find(widget.offer, buyer.code)!.id}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final offer = current;
    final d = offer.details;
    final previous = widget.server != null
        ? null
        : ImportRequests.instance.find(offer, widget.viewer);
    final own = widget.viewer == offer.merchantId;
    final remote = widget.server != null;
    final status = remote
        ? OfferViewStatus.server(offer, widget.viewer, now, publication: true)
        : own
        ? ImportRequests.instance.publicationStatus(offer, now)
        : OfferViewStatus.resolve(
            offer,
            widget.viewer,
            now,
            requests: widget.requests,
            personal: previous?.status,
          );
    final pending =
        (remote ? offer.canCancel : previous != null) &&
        status == OfferViewStatus.pending;
    final available =
        status == OfferViewStatus.available ||
        remote && status == OfferViewStatus.cancelled;
    final wrong =
        remote &&
        available &&
        !own &&
        widget.buyer?.data.registrationCountry.countryCode !=
            d.shipping.destination?.countryCode;
    final offline = widget.server?.imports?.sync.offline == true;
    final enabled =
        !busy &&
        !offline &&
        issue == null &&
        !wrong &&
        (pending || available && (!remote || offer.canRequest)) &&
        widget.buyer != null &&
        (!remote || widget.server?.imports != null);
    Widget section(String title, Widget child, {bool panel = true}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 9,
      children: [
        Text(
          title,
          style: TextStyle(
            color: context.ink,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        if (panel)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.panel,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.line),
            ),
            child: child,
          )
        else
          child,
      ],
    );
    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.panel,
        foregroundColor: context.ink,
        title: Text(
          t.offerTitle,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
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
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
              children: [
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: context.panel,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: context.line),
                  ),
                  child: Column(
                    children: [
                      Stack(
                        children: [
                          Image.asset(
                            d.imageAsset!,
                            width: double.infinity,
                            height: 178,
                            fit: BoxFit.cover,
                            cacheWidth: 1050,
                          ),
                          PositionedDirectional(
                            top: 12,
                            start: 12,
                            child: OfferStatusBadge(status),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    d.fruit == Fruit.banana
                                        ? t.banana
                                        : t.apple,
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: context.ink,
                                    ),
                                  ),
                                ),
                                Tooltip(
                                  message: t.copyOffer,
                                  child: TextButton.icon(
                                    onPressed: () => copy(t),
                                    icon: const Icon(
                                      Icons.copy_rounded,
                                      size: 17,
                                    ),
                                    label: Text(
                                      offer.id,
                                      textDirection: TextDirection.ltr,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (status != OfferViewStatus.accepted)
                              OfferCountdown(
                                offer,
                                offer.expiresAt.difference(now),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (issue != null || offline || wrong)
                  TextButton(
                    onPressed: missing || wrong ? null : updateDetails,
                    child: Text(
                      t.offerError(
                        wrong
                            ? 'wrong_destination'
                            : offline
                            ? 'offline'
                            : issue!,
                      ),
                    ),
                  ),
                section(t.sellerTitle, SellerInfoCard(offer)),
                const SizedBox(height: 18),
                section(t.productInfo, ProductDetailsCard(offer)),
                const SizedBox(height: 18),
                section(t.routeTitle, ShipmentRouteCard(offer)),
                const SizedBox(height: 18),
                section(t.pricingTitle, OfferPricingCard(offer), panel: false),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: own
          ? null
          : Material(
              color: context.panel,
              elevation: 6,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      backgroundColor: pending
                          ? const Color(0xff9b5300)
                          : green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    onPressed: enabled
                        ? () => remote ? send(t, pending) : request(t, previous)
                        : null,
                    icon: Icon(
                      available
                          ? Icons.file_download_outlined
                          : Icons.info_outline,
                    ),
                    label: Text(
                      busy
                          ? '…'
                          : missing
                          ? t.pick('غير متاح', 'Unavailable')
                          : pending
                          ? t.pick('إلغاء الطلب', 'Cancel request')
                          : available
                          ? t.requestImport
                          : status.label(t),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
