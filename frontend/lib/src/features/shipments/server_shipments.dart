import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/auth_client.dart';
import '../../core/session_sync.dart';
import '../auth/server_auth.dart';
import 'models/shipment.dart';

class ServerShipments extends ChangeNotifier {
  ServerShipments(ServerAuth auth, this.onChanged)
    : session = auth.sync,
      send = auth.trade;
  final SessionSync session;
  final Future<Json> Function(String, String, {Json? body}) send;
  final Future<void> Function() onChanged;
  List<Json> rows = const [], events = const [];
  Json? detail;
  int? accountTotal;
  int exports = 0, imports = 0;
  bool incoming = false, busy = false, loading = false, _disposed = false;
  String? error, _id;
  int _version = 0;
  bool _list = false, _account = false;
  bool get closed => _disposed || session.closed;
  bool get enabled =>
      !closed && !busy && !loading && !session.offline && error == null;

  void start() =>
      session.watch('shipments', SessionSync.notifications, () async {
        if ((_list || _account) && !busy) await refresh();
      });
  void show({required bool list, required bool account}) {
    _list = list;
    _account = account;
    if (list || account) {
      unawaited(refresh());
    }
  }

  void select(bool importing) {
    if (incoming == importing) return;
    incoming = importing;
    rows = const [];
    unawaited(refresh());
  }

  void focus(String? id) {
    _id = id;
    detail = null;
    events = const [];
    if (!closed) unawaited(refresh());
  }

  Future<void> refresh() async {
    if (closed) return;
    final v = ++_version;
    bool current() => !closed && v == _version;
    final id = _id;
    final direction = incoming ? 'imports' : 'exports';
    final listing = _list;
    if ((id != null && detail == null) ||
        (listing && rows.isEmpty && accountTotal == null) ||
        (_account && accountTotal == null)) {
      loading = true;
      notifyListeners();
    }
    try {
      final summary = await send('GET', '/shipments/summary');
      if (!current()) return;
      final next = <Json>[];
      if (id != null) {
        final data = await send('GET', '/shipments/$id');
        if (!current()) return;
        if (data['id'] != id) throw const AuthFailure('invalid_response');
        Shipment.fromServer(data, null);
        final log = await send('GET', '/shipments/$id/events');
        if (!current()) return;
        final history = (log['items'] as List).cast<Json>();
        if (history.isEmpty || history.last['new_status'] != data['status']) {
          throw const AuthFailure('invalid_response');
        }
        detail = data;
        events = history;
      } else if (listing) {
        int? cursor;
        do {
          final page = await send(
            'GET',
            '/shipments/$direction?limit=100${cursor == null ? "" : "&before=$cursor"}',
          );
          if (!current()) return;
          for (final item in (page['items'] as List).cast<Json>()) {
            if (item['direction'] != (incoming ? 'import' : 'export')) {
              throw const AuthFailure('invalid_response');
            }
            Shipment.fromServer(item, null);
            next.add(item);
          }
          final before = page['next_before'] as int?;
          if (before != null && cursor != null && before >= cursor) {
            throw const AuthFailure('invalid_response');
          }
          cursor = before;
        } while (cursor != null);
        rows = next;
      }
      exports = summary['exports'];
      imports = summary['imports'];
      accountTotal = summary['account_total'] as int;
      error = null;
    } catch (e) {
      if (current()) error = e is AuthFailure ? e.code : 'invalid_response';
    } finally {
      if (current()) {
        loading = false;
        notifyListeners();
      }
    }
  }

  bool allows(String action) {
    final r = detail;
    if (!enabled || r == null || r['can_$action'] != true) return false;
    if (action == 'deliver') {
      return r['direction'] == 'import' && r['status'] == 'in_transit';
    }
    return (action == 'cancel' || action == 'dispatch') &&
        r['direction'] == 'export' &&
        r['status'] == 'pending';
  }

  Future<void> change(String action, String id) async {
    if (_id != id || !allows(action)) throw const AuthFailure('shipment_state');
    busy = true;
    _version++;
    notifyListeners();
    try {
      final updated = await send('POST', '/shipments/$id/$action');
      if (closed) return;
      if (updated['id'] != id) throw const AuthFailure('invalid_response');
      if (_id == id) detail = updated;
      await onChanged();
    } finally {
      if (!closed) {
        busy = false;
        await refresh();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    session.unwatch('shipments');
    super.dispose();
  }
}
