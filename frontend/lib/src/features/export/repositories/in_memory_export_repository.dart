import '../../auth/registration_data.dart';
import '../models/export_draft.dart';

class SavedDraft {
  SavedDraft._(ExportDraft draft, this.modified) : _snapshot = draft.copy();
  final ExportDraft _snapshot;
  final DateTime modified;
  ExportDraft get draft => _snapshot.copy();
}

class InMemoryExportRepository {
  static final instance = InMemoryExportRepository();
  final _drafts = Expando<Map<Object, SavedDraft>>();
  final _owners = Expando<MerchantProfile>();
  final _closed = Expando<bool>();

  List<SavedDraft> all(MerchantProfile owner) =>
      (_drafts[owner]?.values.toList() ?? <SavedDraft>[])
        ..sort((a, b) => b.modified.compareTo(a.modified));

  ExportDraft? read(MerchantProfile owner, [Object? key]) =>
      key == null ? all(owner).firstOrNull?.draft : _drafts[owner]?[key]?.draft;

  bool current(MerchantProfile owner, ExportDraft draft) {
    final key = draft.key;
    if (_closed[key] == true) return false;
    if (_owners[key] == null) return draft.revision == 0;
    return _owners[key] == owner &&
        _drafts[owner]?[key]?._snapshot.revision == draft.revision;
  }

  bool remove(MerchantProfile owner, ExportDraft draft) {
    if (!current(owner, draft) || _drafts[owner]?.remove(draft.key) == null) {
      return false;
    }
    _closed[draft.key] = true;
    return true;
  }

  bool save(MerchantProfile owner, ExportDraft draft) {
    final now = DateTime.now();
    if (!current(owner, draft) || !draft.canSave(now)) return false;
    _owners[draft.key] = owner;
    draft.revision++;
    (_drafts[owner] ??= {})[draft.key] = SavedDraft._(draft, now);
    return true;
  }
}
