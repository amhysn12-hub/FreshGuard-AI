import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import 'export_draft.dart';
import '../validators/export_validators.dart';

class ExportOffer {
  ExportOffer({
    required this.id,
    String? uuid,
    required this.merchantId,
    required this.company,
    this.sellerName = "",
    this.avatar,
    this.sample = false,
    required this.publishedAt,
    required ExportDraft draft,
  }) : uuid = uuid ?? const Uuid().v4(),
       _snapshot = draft.copy();
  final String uuid;
  final String sellerName;
  final Uint8List? avatar;
  final bool sample;
  final String id, merchantId, company;
  final DateTime publishedAt;
  final ExportDraft _snapshot;
  ExportDraft get details => _snapshot.copy();
  DateTime get expiresAt => publishedAt.add(ExportValidators.lifetime);
  bool active(DateTime now) => now.isBefore(expiresAt);
}
