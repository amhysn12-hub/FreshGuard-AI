import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import '../shipments/shipments_screen.dart';
import 'models/shipment_post.dart';
import 'widgets/home_action_card.dart';
import 'widgets/home_bottom_navigation.dart';
import 'widgets/shipment_post_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.firstName,
    required this.onToggleLanguage,
  });
  final String firstName;
  final VoidCallback onToggleLanguage;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scroll = ScrollController();
  bool _shipments = false;

  void _showShipments(bool show) {
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() => _shipments = show);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    void preview(String title) {
      if (title == t.home) {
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
      canPop: !_shipments,
      onPopInvokedWithResult: (popped, result) {
        if (!popped && _shipments) _showShipments(false);
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          toolbarHeight: 66,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          foregroundColor: navy,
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
                  _shipments ? t.shipments : t.home,
                  style: const TextStyle(
                    color: navy,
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
                side: const BorderSide(color: Color(0xFFB6DAD1)),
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
              onPressed: () => preview(t.settings),
            ),
            const SizedBox(width: 6),
          ],
        ),
        bottomNavigationBar: HomeBottomNavigation(
          selectedIndex: _shipments ? 2 : 0,
          onSelect: (i) {
            switch (i) {
              case 0:
                if (_shipments) {
                  _showShipments(false);
                } else {
                  preview(t.home);
                }
              case 1:
                preview(t.alerts);
              case 2:
                _showShipments(true);
              case 3:
                preview(t.account);
            }
          },
        ),
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: IndexedStack(
                index: _shipments ? 1 : 0,
                children: [
                  ListView(
                    primary: false,
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
                    children: [
                      Text(
                        t.greet(widget.firstName),
                        style: const TextStyle(
                          color: navy,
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
                                subtitle: t.newShipment,
                                icon: Icons.file_upload_rounded,
                                color: const Color(0xFF12876D),
                                onTap: () => preview(t.exportTitle),
                              ),
                            ),
                            Expanded(
                              child: HomeActionCard(
                                title: t.shipments,
                                subtitle: t.track,
                                icon: Icons.local_shipping_rounded,
                                color: navy,
                                onTap: () => _showShipments(true),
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
                          color: navy,
                          height: 1.55,
                        ),
                      ),
                      const SizedBox(height: 13),
                      for (final post in ShipmentPost.samples)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: ShipmentPostCard(post: post),
                        ),
                    ],
                  ),
                  const ShipmentsScreen(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
