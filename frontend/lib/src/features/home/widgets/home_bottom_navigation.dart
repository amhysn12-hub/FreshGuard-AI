import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';

class HomeBottomNavigation extends StatelessWidget {
  const HomeBottomNavigation({
    super.key,
    this.alerts = 0,
    required this.selectedIndex,
    required this.onSelect,
  });
  final int selectedIndex, alerts;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final labels = [t.home, t.alerts, t.shipments, t.account];
    const icons = [
      Icons.home_rounded,
      Icons.notifications_none_rounded,
      Icons.local_shipping_outlined,
      Icons.person_outline_rounded,
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.panel,
        boxShadow: [
          BoxShadow(
            color: Color(0x0E103B4F),
            offset: Offset(0, -3),
            blurRadius: 16,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Material(
          color: Colors.transparent,
          child: Row(
            children: List.generate(
              labels.length,
              (i) => Expanded(
                child: Semantics(
                  selected: i == selectedIndex,
                  button: true,
                  child: InkWell(
                    onTap: () => onSelect(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 65,
                            height: 35,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: i == selectedIndex ? context.tint : null,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Badge.count(
                              count: alerts,
                              isLabelVisible: i == 1 && alerts > 0,
                              child: Icon(
                                icons[i],
                                size: 25,
                                color: i == selectedIndex
                                    ? context.accent
                                    : context.subtle,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            labels[i],
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: i == selectedIndex
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: i == selectedIndex
                                  ? context.accent
                                  : context.ink,
                              fontSize: t.isArabic ? 12.5 : 11.5,
                              height: 1.55,
                            ),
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
      ),
    );
  }
}
