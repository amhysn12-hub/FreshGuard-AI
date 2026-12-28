import '../shipments/server_shipments.dart';
import '../notifications/server_notifications.dart';
import '../notifications/server_inbox.dart';
import '../../core/session_sync.dart';
import '../import_requests/server_requests.dart';
import '../notifications/notifications_screen.dart';
import '../import_requests/import_requests.dart';
import '../export/models/export_offer.dart';
import '../offers/models/offer_view_status.dart';
import '../offers/widgets/offer_status_badge.dart';
import '../offers/offer_details_screen.dart';
import '../export/export_center.dart';
import '../export/widgets/offer_preview_card.dart';
import '../export/repositories/in_memory_offer_repository.dart';

import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import '../shipments/shipments_screen.dart';
import '../settings/settings_screen.dart';
import '../auth/auth_repository.dart';
import '../auth/server_auth.dart';

import 'package:flutter/services.dart';

import '../account/account_screen.dart';
import '../auth/registration_data.dart';
import '../../core/auth_client.dart';
import 'widgets/home_action_card.dart';
import 'widgets/home_bottom_navigation.dart';
import '../export/repositories/server_offers.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.profile,
    required this.auth,
    required this.onToggleLanguage,
  });
  final MerchantProfile profile;
  final AuthRepository auth;
  final VoidCallback onToggleLanguage;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

enum _Page { home, alerts, shipments, account }

class _HomeScreenState extends State<HomeScreen> {
  final requests = ImportRequests.instance;
  final offers = InMemoryOfferRepository.instance;
  ServerOffers? server;
  ServerNotifications? inbox;
  ServerShipments? shipments;
  Future<void> reload() async {
    if (server != null) {
      await server!.refresh();
    } else {
      offers.refresh();
    }
  }

  late final AppLifecycleListener lifecycle;
  @override
  void initState() {
    super.initState();
    requests.addListener(_refreshOffers);
    offers.addListener(_refreshOffers);
    final auth = widget.auth;
    if (auth is ServerAuth) {
      server = ServerOffers(
        auth.offerRequest,
        widget.profile,
        imports: ServerRequests(auth),
      );
      inbox = ServerNotifications(auth, () async {
        await server!.refresh();
        if (mounted) await server!.refresh(mine: true);
      })..addListener(_refreshOffers);
      shipments = ServerShipments(auth, () async {
        await inbox?.refresh(force: true);
      })..addListener(_refreshOffers);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        inbox?.start();
        shipments?.start();
        auth.sync.watch('home.market', SessionSync.market, () async {
          if (mounted &&
              _page == _Page.home &&
              ModalRoute.of(context)?.isCurrent == true) {
            await server!.refresh(silent: server!.visible.isNotEmpty);
          }
        });
      });
      server!.addListener(_refreshOffers);
    } else {
      offers.refresh();
    }
    lifecycle = AppLifecycleListener(onResume: server == null ? reload : null);
  }

  void _refreshOffers() {
    if (mounted) setState(() {});
  }

  final _scroll = ScrollController();
  _Page _page = _Page.home;

  Future<void> _settings() async {
    final target = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) =>
            SettingsScreen(profile: widget.profile, auth: widget.auth),
      ),
    );
    if (!mounted) return;
    if (target == -1) {
      ScaffoldMessenger.of(context).clearSnackBars();
      Navigator.pop(context);
      return;
    }
    _show(switch (target) {
      0 => _Page.home,
      2 => _Page.shipments,
      3 => _Page.account,
      _ => _page,
    });
  }

  Widget _card(ExportOffer offer, AppStrings t) {
    final viewer = widget.profile.code;
    OfferViewStatus status() => server != null
        ? OfferViewStatus.server(offer, viewer, offers.clock())
        : OfferViewStatus.resolve(
            offer,
            viewer,
            offers.clock(),
            personal: ImportRequests.instance.find(offer, viewer)?.status,
          );
    final badge = OfferStatusBadge(status());
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Semantics(
        button: true,
        child: InkWell(
          key: ValueKey(offer.uuid),
          borderRadius: BorderRadius.circular(18),
          onTap: () async {
            final current = status();
            final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
            if (current == OfferViewStatus.own ||
                current == OfferViewStatus.expired) {
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    current == OfferViewStatus.own
                        ? t.ownOffer
                        : t.expiredOffer,
                  ),
                ),
              );
              return;
            }
            ExportOffer selected;
            try {
              selected = server == null
                  ? offer
                  : await server!.detail(offer.uuid);
            } catch (e) {
              if (!mounted) return;
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    t.offerError(e is AuthFailure ? e.code : 'invalid_offer'),
                  ),
                ),
              );
              return;
            }
            if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
              return;
            }
            await Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => OfferDetailsScreen(
                  offer: selected,
                  server: server,
                  viewer: viewer,
                  buyer: widget.profile,
                  clock: offers.clock,
                ),
              ),
            );
            if (mounted) setState(() {});
          },
          child: OfferPreviewCard(
            draft: offer.details,
            company: offer.company,
            id: offer.id,
            badge: badge,
          ),
        ),
      ),
    );
  }

  void _show(_Page page) {
    ScaffoldMessenger.of(context).clearSnackBars();
    shipments?.show(
      list: page == _Page.shipments,
      account: page == _Page.account,
    );
    inbox?.show(page == _Page.alerts);
    if (page == _Page.home) reload();
    setState(() => _page = page);
  }

  @override
  void dispose() {
    shipments?.dispose();
    inbox?.dispose();
    lifecycle.dispose();
    server?.imports?.sync.unwatch('home.market');
    server?.dispose();
    requests.removeListener(_refreshOffers);
    offers.removeListener(_refreshOffers);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final visible = (server?.visible ?? offers.visible)
        .where(
          (o) => server != null || requests.listedFor(o, widget.profile.code),
        )
        .toList();
    void preview(String title) {
      if (title == t.home) {
        reload();
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOut,
        );
        return;
      }
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: navy,
            duration: const Duration(seconds: 2),
            content: Text(t.previewOnly(title)),
          ),
        );
    }

    return PopScope(
      canPop: _page == _Page.home && widget.auth is! ServerAuth,
      onPopInvokedWithResult: (popped, result) {
        if (!popped && _page == _Page.home && widget.auth is ServerAuth) {
          SystemNavigator.pop();
        }
        if (!popped && _page != _Page.home) _show(_Page.home);
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          toolbarHeight: 66,
          backgroundColor: context.panel,
          surfaceTintColor: context.panel,
          foregroundColor: context.ink,
          titleSpacing: 18,
          centerTitle: false,
          title: Row(
            spacing: 10,
            children: [
              // Show just the symbol from the original square logo.
              SizedBox(
                width: 34,
                height: 37,
                child: ClipRect(
                  child: OverflowBox(
                    minWidth: 64,
                    maxWidth: 64,
                    minHeight: 64,
                    maxHeight: 64,
                    child: Transform.translate(
                      offset: const Offset(-1, 7),
                      child: Image.asset(
                        'assets/images/logo/fresh_guard_original.jpeg',
                        semanticLabel: 'Fresh Guard',
                      ),
                    ),
                  ),
                ),
              ),
              Flexible(
                child: Text(
                  [t.home, t.alerts, t.shipments, t.account][_page.index],
                  style: TextStyle(
                    color: context.ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            OutlinedButton.icon(
              onPressed: () {
                ScaffoldMessenger.of(context).clearSnackBars();
                widget.onToggleLanguage();
              },
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: context.line),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 36),
                textStyle: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              icon: const Icon(Icons.language_rounded, size: 18),
              label: Text(t.otherLanguage),
            ),
            IconButton(
              tooltip: t.settings,
              icon: const Icon(Icons.settings_outlined, size: 26),
              onPressed: _settings,
            ),
            const SizedBox(width: 6),
          ],
        ),
        bottomNavigationBar: HomeBottomNavigation(
          alerts:
              inbox?.unread ??
              requests.unread(widget.profile.code, offers.clock()),
          selectedIndex: _page.index,
          onSelect: (i) {
            switch (i) {
              case 0:
                if (_page != _Page.home) {
                  _show(_Page.home);
                } else {
                  preview(t.home);
                }
              case 1:
                if (inbox == null) requests.readResults(widget.profile.code);
                _show(_Page.alerts);
              case 2:
                _show(_Page.shipments);
              case 3:
                _show(_Page.account);
            }
          },
        ),
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: IndexedStack(
                index: _page.index,
                children: [
                  RefreshIndicator(
                    onRefresh: reload,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      primary: false,
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
                      children: [
                        Text(
                          t.greet(widget.profile.data.names.first.trim()),
                          style: TextStyle(
                            color: context.ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 26,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 16),
                        IntrinsicHeight(
                          child: Row(
                            spacing: 12,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: HomeActionCard(
                                  title: t.exportTitle,
                                  subtitle: t.pick(
                                    'العروض والمسودات',
                                    'Offers and drafts',
                                  ),
                                  icon: Icons.file_upload_rounded,
                                  color: const Color(0xFF12876D),
                                  onTap: () => Navigator.push<void>(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ExportCenter(
                                        owner: widget.profile,
                                        server: server,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: HomeActionCard(
                                  title: t.shipments,
                                  subtitle: t.track,
                                  icon: Icons.local_shipping_rounded,
                                  color: navy,
                                  onTap: () => _show(_Page.shipments),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          t.offers,
                          style: TextStyle(
                            fontSize: t.isArabic ? 19 : 18,
                            fontWeight: FontWeight.w700,
                            color: context.ink,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 13),
                        if (server?.loading == true)
                          const LinearProgressIndicator(),
                        if (server?.error != null)
                          TextButton.icon(
                            onPressed: reload,
                            icon: const Icon(Icons.refresh),
                            label: Text(
                              t.offerError(
                                server!.imports?.sync.offline == true
                                    ? 'offline'
                                    : server!.error!,
                              ),
                            ),
                          ),
                        for (final offer in visible) _card(offer, t),
                        if (visible.isEmpty &&
                            server?.loading != true &&
                            server?.error == null)
                          Text(
                            t.pick(
                              'لا توجد عروض متاحة حاليًا',
                              'No active offers',
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (inbox != null)
                    ServerInbox(inbox!)
                  else
                    NotificationsScreen(profile: widget.profile),
                  ShipmentsScreen(
                    viewer: widget.profile.code,
                    server: shipments,
                  ),
                  AccountScreen(
                    profile: widget.profile,
                    shipments: shipments,
                    server: widget.auth is ServerAuth
                        ? widget.auth as ServerAuth
                        : null,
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
