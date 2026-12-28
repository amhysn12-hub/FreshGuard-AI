import '../../core/session_sync.dart';

import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import '../../validators/business_rules.dart';
import '../auth/registration_data.dart';
import '../import_requests/import_requests.dart';
import '../offers/models/offer_view_status.dart';
import '../offers/offer_details_screen.dart';
import '../offers/widgets/offer_status_badge.dart';
import 'create_export_screen.dart';
import 'models/export_draft.dart';
import 'models/export_offer.dart';
import 'repositories/server_offers.dart';
import '../../core/auth_client.dart';
import 'repositories/in_memory_export_repository.dart';
import 'repositories/in_memory_offer_repository.dart';
import 'widgets/offer_preview_card.dart';

class ExportCenter extends StatefulWidget {
  const ExportCenter({super.key, required this.owner, this.server});
  final ServerOffers? server;
  final MerchantProfile owner;
  @override
  State<ExportCenter> createState() => _ExportCenterState();
}

class _ExportCenterState extends State<ExportCenter> {
  final drafts = InMemoryExportRepository.instance;
  final offers = InMemoryOfferRepository.instance;
  final requests = ImportRequests.instance;
  bool editing = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final sync = widget.server?.imports?.sync;
      if (sync == null) {
        widget.server?.refresh(mine: true);
        return;
      }
      sync.watch('market.mine', SessionSync.market, () async {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          await widget.server?.refresh(
            mine: true,
            silent: widget.server!.mine.isNotEmpty,
          );
        }
      });
    });
    widget.server?.addListener(changed);
  }

  void changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.server?.imports?.sync.unwatch('market.mine');
    widget.server?.removeListener(changed);
    super.dispose();
  }

  Future<void> showOffer(ExportOffer offer, AppStrings t) async {
    try {
      final selected = widget.server == null
          ? offer
          : await widget.server!.detail(offer.uuid);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => OfferDetailsScreen(
            offer: selected,
            server: widget.server,
            viewer: widget.owner.code,
            clock: offers.clock,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t.offerError(e is AuthFailure ? e.code : 'invalid_offer'),
          ),
        ),
      );
    }
  }

  Future<void> open([ExportDraft? draft]) async {
    final posted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CreateExportScreen(
          owner: widget.owner,
          saved: draft,
          server: widget.server,
        ),
      ),
    );
    if (!mounted || posted == null) return;
    setState(() => editing = !posted);
  }

  Future<void> remove(ExportDraft draft, AppStrings t) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.pick('حذف المسودة؟', 'Delete draft?')),
        content: Text(
          t.pick(
            'لن تتمكن من استعادتها بعد الحذف.',
            'This draft cannot be recovered.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t.pick('إلغاء', 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(c).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(c, true),
            child: Text(t.pick('حذف', 'Delete')),
          ),
        ],
      ),
    );
    if (!mounted || yes != true) return;
    final deleted = drafts.remove(widget.owner, draft);
    setState(() {});
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            deleted ? t.pick('تم حذف المسودة', 'Draft deleted') : t.stale,
          ),
        ),
      );
  }

  Widget draftTile(SavedDraft item, AppStrings t) {
    final draft = item.draft;
    final date = item.modified.toLocal();
    String pad(int n) => n.toString().padLeft(2, '0');
    final label = switch (draft.fruit) {
      Fruit.banana => t.banana,
      Fruit.apple => t.apple,
      null => t.pick('مسودة بدون عنوان', 'Untitled draft'),
    };
    final route = draft.shipping;
    final stamp =
        '${BusinessRules.date(date)}  ${pad(date.hour)}:${pad(date.minute)}';
    return Material(
      key: ObjectKey(draft.key),
      clipBehavior: Clip.antiAlias,
      color: context.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: context.line),
      ),
      child: InkWell(
        onTap: () => open(draft),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: draft.imageAsset == null
                        ? Container(
                            width: 70,
                            height: 70,
                            color: context.tint,
                            child: Icon(Icons.edit_note, color: context.accent),
                          )
                        : Image.asset(
                            draft.imageAsset!,
                            width: 70,
                            height: 70,
                            fit: BoxFit.cover,
                            cacheWidth: 240,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          [
                            label,
                            if (draft.quantity.isNotEmpty)
                              t.pick(
                                '${draft.quantity} طن',
                                '${draft.quantity} t',
                              ),
                          ].join('  ·  '),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: context.ink,
                          ),
                        ),
                        if (route.fromCity != null && route.toCity != null)
                          Text(
                            [
                              route.fromLabel(t.isArabic),
                              route.toLabel(t.isArabic),
                            ].join(t.isArabic ? ' ← ' : ' → '),
                          ),
                        Text(
                          t.pick('آخر تعديل', 'Last edited'),
                          style: TextStyle(fontSize: 12, color: context.subtle),
                        ),
                        Text(
                          stamp,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(fontSize: 13, color: context.subtle),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: t.pick('حذف المسودة', 'Delete draft'),
                    onPressed: () => remove(draft, t),
                    icon: Icon(
                      Icons.delete_outline,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: (draft.step + 1) / 3,
                color: green,
                backgroundColor: context.tint,
                borderRadius: BorderRadius.circular(5),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t.step(draft.step),
                      style: TextStyle(color: context.subtle, fontSize: 13),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => open(draft),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(t.pick('استكمال', 'Resume')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget published(ExportOffer offer, AppStrings t, DateTime now) {
    final status = widget.server == null
        ? requests.publicationStatus(offer, now)
        : OfferViewStatus.server(
            offer,
            widget.owner.code,
            now,
            publication: true,
          );
    final count = widget.server == null
        ? requests.requestCount(offer)
        : offer.requestCount ?? 0;
    final remaining = offer.expiresAt.difference(now);
    String pad(int n) => n.toString().padLeft(2, '0');
    final seconds = (remaining.inMicroseconds + 999999) ~/ 1000000;
    final time =
        '${pad(seconds ~/ 3600)}:${pad(seconds ~/ 60 % 60)}:${pad(seconds % 60)}';
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showOffer(offer, t),
        child: OfferPreviewCard(
          draft: offer.details,
          company: offer.company,
          id: offer.id,
          badge: OfferStatusBadge(status),
          footer: Column(
            children: [
              Divider(color: context.line),
              Row(
                children: [
                  Icon(Icons.inbox_outlined, color: context.accent, size: 19),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      t.pick(
                        'طلبات الاستيراد  ·  $count',
                        'Import requests  ·  $count',
                      ),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.ink,
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 20),
                ],
              ),
              if (status == OfferViewStatus.available)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Icon(
                        Icons.timer_outlined,
                        size: 18,
                        color: context.accent,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(t.pick('الوقت المتبقي', 'Time left')),
                      ),
                      Text(
                        time,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: context.accent,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final items = drafts.all(widget.owner);
    final posts = widget.server?.mine ?? offers.publishedBy(widget.owner);
    Widget tab(bool saved, String label, int count) {
      final selected = saved == editing;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              setState(() => editing = saved);
              if (!saved) widget.server?.refresh(mine: true);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: selected ? green : context.panel,
              ),
              child: Text(
                '$label  ($count)',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: selected ? Colors.white : context.ink,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final empty = editing ? items.isEmpty : posts.isEmpty;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.panel,
        foregroundColor: context.ink,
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
        title: Text(
          t.exportTitle,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    spacing: 14,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: green,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(54),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: () => open(),
                        icon: const Icon(Icons.add_rounded),
                        label: Text(
                          t.pick('نشر عرض جديد', 'New export offer'),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 17,
                          ),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: context.panel,
                          borderRadius: BorderRadius.circular(17),
                          border: Border.all(color: context.line),
                        ),
                        padding: const EdgeInsets.all(4),
                        child: Row(
                          children: [
                            tab(
                              false,
                              t.pick('عروضي المنشورة', 'My offers'),
                              posts.length,
                            ),
                            tab(
                              true,
                              t.pick('المسودات', 'Drafts'),
                              items.length,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (!editing && widget.server?.loadingMine == true)
                  const LinearProgressIndicator(),
                if (!editing && widget.server?.mineError != null)
                  TextButton.icon(
                    onPressed: () => widget.server?.refresh(mine: true),
                    icon: const Icon(Icons.refresh),
                    label: Text(t.offerError(widget.server!.mineError!)),
                  ),
                Expanded(
                  child:
                      empty &&
                          !editing &&
                          (widget.server?.loadingMine == true ||
                              widget.server?.mineError != null)
                      ? const SizedBox.shrink()
                      : empty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 12,
                            children: [
                              CircleAvatar(
                                radius: 34,
                                backgroundColor: context.tint,
                                child: Icon(
                                  editing
                                      ? Icons.edit_note
                                      : Icons.inventory_2_outlined,
                                  size: 32,
                                  color: context.accent,
                                ),
                              ),
                              Text(
                                editing
                                    ? t.pick(
                                        'لا توجد مسودات محفوظة',
                                        'No saved drafts',
                                      )
                                    : t.pick(
                                        'لم تنشر أي عرض بعد',
                                        'No published offers yet',
                                      ),
                                style: TextStyle(
                                  color: context.ink,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (editing)
                                Text(
                                  t.pick(
                                    'اختر «حفظ كمسودة» أثناء إنشاء عرض.',
                                    'Choose “Save draft” while creating an offer.',
                                  ),
                                  style: TextStyle(color: context.subtle),
                                ),
                            ],
                          ),
                        )
                      : editing
                      ? list(items.length, (i) => draftTile(items[i], t))
                      : StreamBuilder<int>(
                          stream: Stream<int>.periodic(
                            const Duration(seconds: 1),
                            (i) => i,
                          ),
                          builder: (c, s) => list(
                            posts.length,
                            (i) => published(posts[i], t, offers.clock()),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget list(int count, Widget Function(int) item) => ListView.separated(
    key: PageStorageKey(editing),
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
    itemCount: count,
    separatorBuilder: (_, _) => const SizedBox(height: 14),
    itemBuilder: (_, i) => item(i),
  );
}
