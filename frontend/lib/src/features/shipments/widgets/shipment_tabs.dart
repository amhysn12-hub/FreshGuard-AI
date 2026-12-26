import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../../../localization/app_strings.dart';

class ShipmentTabs extends StatelessWidget {
  const ShipmentTabs({
    super.key,
    required this.importCount,
    required this.exportCount,
    required this.importing,
    required this.onChanged,
  });
  final bool importing;
  final int importCount, exportCount;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    Widget tab(bool incoming) {
      final selected = importing == incoming;
      final color = selected ? Colors.white : context.ink;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: () => onChanged(incoming),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 7,
                children: [
                  Icon(
                    incoming ? Icons.south_rounded : Icons.north_rounded,
                    color: color,
                    size: 19,
                  ),
                  Flexible(
                    child: Text(
                      incoming ? t.imports : t.exports,
                      style: TextStyle(
                        color: color,
                        fontSize: 16,
                        height: 1.55,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: selected ? Colors.white24 : context.tint,
                    child: Text(
                      (incoming ? importCount : exportCount).toString(),
                      style: TextStyle(
                        color: color,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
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

    return Material(
      color: context.panel,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: context.line),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                alignment: importing
                    ? AlignmentDirectional.centerEnd
                    : AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: .5,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: green,
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
            ),
            Row(children: [tab(false), tab(true)]),
          ],
        ),
      ),
    );
  }
}
