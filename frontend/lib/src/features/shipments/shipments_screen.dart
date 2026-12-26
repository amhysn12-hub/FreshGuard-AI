import 'package:flutter/material.dart';

import 'models/shipment.dart';
import 'widgets/shipment_card.dart';
import 'widgets/shipment_tabs.dart';

class ShipmentsScreen extends StatefulWidget {
  const ShipmentsScreen({super.key});
  @override
  State<ShipmentsScreen> createState() => _ShipmentsScreenState();
}

class _ShipmentsScreenState extends State<ShipmentsScreen> {
  bool importing = false;
  @override
  Widget build(BuildContext context) {
    final shipments = importing ? Shipment.imports : Shipment.exports;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          child: ShipmentTabs(
            importing: importing,
            onChanged: (value) {
              ScaffoldMessenger.of(context).clearSnackBars();
              setState(() => importing = value);
            },
          ),
        ),
        Expanded(
          child: ListView.separated(
            key: PageStorageKey<bool>(importing),
            primary: false,
            padding: const EdgeInsets.fromLTRB(16, 1, 16, 18),
            itemCount: shipments.length,
            separatorBuilder: (_, _) => const SizedBox(height: 14),
            itemBuilder: (_, i) =>
                ShipmentCard(shipment: shipments[i], importing: importing),
          ),
        ),
      ],
    );
  }
}
