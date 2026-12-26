import '../../auth/registration_data.dart';
import '../models/export_draft.dart';

class InMemoryExportRepository {
  static final instance = InMemoryExportRepository();
  // Account objects survive sign-out but are never shared between merchants.
  final _drafts = Expando<ExportDraft>();
  ExportDraft? read(MerchantProfile owner) => _drafts[owner]?.copy();
  void clear(MerchantProfile owner) {
    _drafts[owner] = null;
  }

  bool save(MerchantProfile owner, ExportDraft draft) {
    if (!draft.canSave(DateTime.now())) return false;
    _drafts[owner] = draft.copy();
    return true;
  }
}
