import 'export_draft.dart';
import '../validators/export_validators.dart';

class ExportOffer {
  ExportOffer({
    required this.id,
    required this.merchantId,
    required this.company,
    required this.publishedAt,
    required ExportDraft draft,
  }) : _snapshot = draft.copy();
  final String id, merchantId, company;
  final DateTime publishedAt;
  final ExportDraft _snapshot;
  ExportDraft get details => _snapshot.copy();
  DateTime get expiresAt => publishedAt.add(ExportValidators.lifetime);
  bool active(DateTime now) => now.isBefore(expiresAt);
}
