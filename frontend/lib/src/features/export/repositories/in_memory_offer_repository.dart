import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../auth/registration_data.dart';
import '../models/export_draft.dart';
import '../models/export_offer.dart';
import '../validators/export_validators.dart';
import 'in_memory_export_repository.dart';

class InMemoryOfferRepository extends ChangeNotifier {
  static final instance = InMemoryOfferRepository();
  InMemoryOfferRepository({this.clock = DateTime.now})
    : samplesEnd = clock().toUtc().add(ExportValidators.lifetime);
  final DateTime Function() clock;
  final DateTime samplesEnd;
  final _offers = <ExportOffer>[];
  final _published = Expando<ExportOffer>();
  int _next = 100001;
  Timer? _expiry;
  bool get showSamples => clock().isBefore(samplesEnd);
  List<ExportOffer> get visible {
    final now = clock();
    return _offers.where((o) => o.active(now)).toList(growable: false);
  }

  ExportOffer? publish(
    MerchantProfile owner,
    ExportDraft draft, {
    required bool confirmed,
  }) {
    final now = clock().toUtc();
    if (!confirmed || _published[draft] != null || !draft.validAt(now)) {
      return null;
    }
    final offer = ExportOffer(
      id: 'FG-OF-${_next++}',
      merchantId: owner.code,
      company: owner.data.company,
      publishedAt: now,
      draft: draft,
    );
    _published[draft] = offer;
    _offers.insert(0, offer);
    InMemoryExportRepository.instance.clear(owner);
    refresh();
    return offer;
  }

  void refresh() {
    _expiry?.cancel();
    final now = clock().toUtc();
    _offers.removeWhere((o) => !o.active(now));
    final ends = [
      if (now.isBefore(samplesEnd)) samplesEnd,
      for (final offer in _offers) offer.expiresAt,
    ];
    if (ends.isNotEmpty && hasListeners) {
      final first = ends.reduce((a, b) => a.isBefore(b) ? a : b);
      _expiry = Timer(first.difference(now), refresh);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _expiry?.cancel();
    super.dispose();
  }
}
