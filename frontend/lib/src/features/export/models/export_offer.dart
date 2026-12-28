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
    this.requestId,
    this.requestStatus,
    this.requestCount,
    this.reserved = false,
    this.canRequest = false,
    this.canCancel = false,
    this.sample = false,
    required this.publishedAt,
    this.expires,
    required ExportDraft draft,
  }) : uuid = uuid ?? const Uuid().v4(),
       _snapshot = draft.copy();
  final String? requestId, requestStatus;
  final int? requestCount;
  final bool reserved, canRequest, canCancel;
  final String uuid;
  final String sellerName;
  final Uint8List? avatar;
  final bool sample;
  final String id, merchantId, company;
  final DateTime publishedAt;
  final ExportDraft _snapshot;
  ExportDraft get details => _snapshot.copy();
  final DateTime? expires;
  DateTime get expiresAt =>
      expires ?? publishedAt.add(ExportValidators.lifetime);
  bool active(DateTime now) => now.isBefore(expiresAt);
}
