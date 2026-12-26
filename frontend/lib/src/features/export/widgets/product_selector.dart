import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';
import '../models/export_draft.dart';

class ProductSelector extends StatelessWidget {
  const ProductSelector({
    super.key,
    required this.t,
    required this.selected,
    required this.choose,
  });
  final AppStrings t;
  final Fruit? selected;
  final ValueChanged<Fruit> choose;
  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: Fruit.values.map((fruit) {
      final active = fruit == selected;
      return Expanded(
        child: Semantics(
          selected: active,
          button: true,
          child: Material(
            color: active ? context.tint : context.panel,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: active ? context.accent : context.line,
                width: active ? 2 : 1,
              ),
            ),
            child: InkWell(
              onTap: () => choose(fruit),
              child: Column(
                children: [
                  Stack(
                    children: [
                      Image.asset(
                        fruit.asset,
                        height: 86,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        cacheWidth: 480,
                      ),
                      PositionedDirectional(
                        top: 8,
                        end: 8,
                        child: CircleAvatar(
                          backgroundColor: active ? green : Colors.white,
                          radius: 11,
                          child: Icon(
                            active ? Icons.check : Icons.circle_outlined,
                            size: 18,
                            color: active ? Colors.white : muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      fruit == Fruit.banana
                          ? t.pick('موز', 'Bananas')
                          : t.pick('تفاح', 'Apples'),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: active ? context.accent : context.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }).toList(),
  );
}
