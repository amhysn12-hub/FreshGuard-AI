import 'server_shipments.dart';
import 'shipment_details.dart';
import '../../localization/app_strings.dart';

import 'package:country_picker/country_picker.dart';

import '../import_requests/import_requests.dart';

import 'package:flutter/material.dart';

import 'models/shipment.dart';
import 'widgets/shipment_card.dart';
import 'widgets/shipment_tabs.dart';

class ShipmentsScreen extends StatefulWidget {
  const ShipmentsScreen({super.key, this.viewer = '', this.server});
  final ServerShipments? server;
  final String viewer;
  @override
  State<ShipmentsScreen> createState() => _ShipmentsScreenState();
}

class _ShipmentsScreenState extends State<ShipmentsScreen> {
  bool importing = false;
  @override
  Widget build(BuildContext context) {
    final server = widget.server;
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final incoming = server != null
        ? const <ImportRequest>[]
        : ImportRequests.instance.shipments(widget.viewer, true);
    final outgoing = server != null
        ? const <ImportRequest>[]
        : ImportRequests.instance.shipments(widget.viewer, false);
    final shipments = [
      for (final r in importing ? incoming : outgoing)
        Shipment.booked(r, importing, CountryLocalizations.of(context)),
      if (server != null)
        for (final r in server.rows)
          Shipment.fromServer(r, CountryLocalizations.of(context)),
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          child: ShipmentTabs(
            importCount: server?.imports ?? incoming.length,
            exportCount: server?.exports ?? outgoing.length,
            importing: importing,
            onChanged: (value) {
              ScaffoldMessenger.of(context).clearSnackBars();
              server?.select(value);
              setState(() => importing = value);
            },
          ),
        ),
        if (server?.loading == true) const LinearProgressIndicator(),
        if (server?.error != null)
          TextButton.icon(
            onPressed: server!.refresh,
            icon: const Icon(Icons.refresh),
            label: Text(t.authError(server.error!)),
          ),
        if (shipments.isEmpty &&
            server?.loading != true &&
            server?.error == null)
          Padding(
            padding: const EdgeInsets.all(22),
            child: Text(
              t.pick(
                'لا توجد شحنات في هذا القسم',
                'No shipments in this section',
              ),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              await server?.refresh();
            },
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              key: PageStorageKey<bool>(importing),
              primary: false,
              padding: const EdgeInsets.fromLTRB(16, 1, 16, 18),
              itemCount: shipments.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (_, i) => ShipmentCard(
                shipment: shipments[i],
                importing: importing,
                key: ValueKey(shipments[i].id),
                open: server == null
                    ? null
                    : () async {
                        server.focus(shipments[i].record!['id']);
                        await Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ShipmentDetails(server),
                          ),
                        );
                        if (mounted) server.focus(null);
                      },
              ),
            ),
          ),
        ),
      ],
    );
  }
}
