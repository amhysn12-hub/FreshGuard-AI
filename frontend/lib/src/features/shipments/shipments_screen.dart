import 'package:country_picker/country_picker.dart';

import '../import_requests/import_requests.dart';

import 'package:flutter/material.dart';

import 'models/shipment.dart';
import 'widgets/shipment_card.dart';
import 'widgets/shipment_tabs.dart';

class ShipmentsScreen extends StatefulWidget {
  const ShipmentsScreen({super.key, this.viewer = ''});
  final String viewer;
  @override
  State<ShipmentsScreen> createState() => _ShipmentsScreenState();
}

class _ShipmentsScreenState extends State<ShipmentsScreen> {
  bool importing = false;
  @override
  Widget build(BuildContext context) {
    final incoming = ImportRequests.instance.shipments(widget.viewer, true);
    final outgoing = ImportRequests.instance.shipments(widget.viewer, false);
    final shipments = [
      for (final r in importing ? incoming : outgoing)
        Shipment.booked(r, importing, CountryLocalizations.of(context)),
      ...importing ? Shipment.imports : Shipment.exports,
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          child: ShipmentTabs(
            importCount: incoming.length + Shipment.imports.length,
            exportCount: outgoing.length + Shipment.exports.length,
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
