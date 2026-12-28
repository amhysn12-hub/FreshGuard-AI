import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/auth_client.dart';
import '../../core/session_sync.dart';
import '../auth/server_auth.dart';

class Notice {
  Notice(Json row)
    : id = row['id'],
      request = row['request_id'],
      offer = row['offer_id'],
      type = row['type'],
      status = row['request_status'],
      code = row['offer_code'],
      requestCode = row['request_code'],
      company = row['company'],
      product = row['product'],
      tons = row['quantity_tons'],
      time = DateTime.parse(row['created_at']).toLocal(),
      unread = row['read_at'] == null,
      actionable =
          row['type'] == 'request_received' &&
          row['request_status'] == 'pending' &&
          row['can_decide'] == true,
      deletable = row['can_delete'] == true && row['can_decide'] != true;
  final String id,
      request,
      offer,
      type,
      status,
      code,
      requestCode,
      company,
      product,
      tons;
  final DateTime time;
  final bool unread, actionable, deletable;
}

class ServerNotifications extends ChangeNotifier {
  ServerNotifications(ServerAuth auth, this.onMarketChanged)
    : sync = auth.sync,
      _send = auth.trade;
  final SessionSync sync;
  final Future<Json> Function(String, String, {Json? body}) _send;
  final Future<void> Function() onMarketChanged;
  List<Notice> items = const [];
  int unread = 0, pending = 0, total = 0;
  int _pages = 1;
  bool visible = false, loaded = false, busy = false, _disposed = false;
  String? error;
  Object? _stamp;
  bool _running = false, _again = false, _force = false;
  bool get closed => _disposed || sync.closed;
  bool get enabled => !closed && !busy && !sync.offline && error == null;
  void start() => sync.watch('inbox', SessionSync.notifications, refresh);
  void show(bool value) {
    visible = value;
    if (value) unawaited(refresh(force: true));
  }

  Future<void> refresh({bool force = false}) async {
    if (closed) return;
    _force |= force;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        final reload = _force;
        _force = false;
        final data = await _send('GET', '/notifications/summary');
        if (closed) return;
        final stamp = (
          data['latest_number'],
          data['last_change'],
          data['total'],
          data['pending'],
          data['unread'],
        );
        final changed = stamp != _stamp;
        final recovered = error != null;
        if (visible && (reload || changed || !loaded || recovered)) {
          final rows = <Notice>[];
          int? before;
          for (var page = 0; page < _pages; page++) {
            final result = await _send(
              'GET',
              '/notifications?limit=20${before == null ? "" : "&before=$before"}',
            );
            if (closed) return;
            rows.addAll((result['items'] as List).cast<Json>().map(Notice.new));
            final next = result['next_before'] as int?;
            if (next == null) break;
            if (before != null && next >= before) {
              throw const AuthFailure('invalid_response');
            }
            before = next;
          }
          items = List.unmodifiable(rows);
          loaded = true;
        }
        unread = data['unread'];
        pending = data['pending'];
        total = data['total'];
        _stamp = stamp;
        error = null;
        if (changed || reload || recovered) notifyListeners();
      } while (_again && !closed);
    } catch (e) {
      if (!closed && !(e is AuthFailure && e.code == 'superseded')) {
        error = e is AuthFailure ? e.code : 'invalid_response';
        notifyListeners();
      }
    } finally {
      _running = false;
      if (_again && !closed) unawaited(refresh());
    }
  }

  Future<void> more() async {
    if (_running || items.length >= total) return;
    _pages++;
    await refresh(force: true);
  }

  bool active(String id) => items.any((n) => n.id == id && n.actionable);

  Future<Json> details(Notice n) async {
    if (!enabled || !active(n.id)) throw const AuthFailure('request_closed');
    final r = await _send('GET', '/import-requests/${n.request}');
    if (closed ||
        r['id'] != n.request ||
        r['offer_id'] != n.offer ||
        r['can_decide'] != true ||
        r['status'] != 'pending') {
      throw const AuthFailure('request_closed');
    }
    return r;
  }

  Future<void> _write(Future<void> Function() action) async {
    if (!enabled) throw AuthFailure(sync.offline ? 'offline' : 'busy');
    busy = true;
    notifyListeners();
    try {
      await action();
    } finally {
      if (!closed) {
        await refresh(force: true);
        busy = false;
        if (!closed) notifyListeners();
      }
    }
  }

  Future<void> decide(Notice n, bool accept) => _write(() async {
    if (!active(n.id)) throw const AuthFailure('request_closed');
    final row = await _send(
      'POST',
      '/import-requests/${n.request}/${accept ? "accept" : "reject"}',
    );
    if (row['id'] != n.request ||
        row['status'] != (accept ? 'accepted' : 'rejected')) {
      throw const AuthFailure('invalid_response');
    }
    if (!closed) await onMarketChanged();
  });

  Future<void> remove(Notice n) => _write(() async {
    if (!n.deletable || active(n.id)) throw const AuthFailure('notice_pending');
    await _send('DELETE', '/notifications/${n.id}');
  });

  Future<void> mark(Set<String> displayed) async {
    if (!visible || !enabled) return;
    final ids = [
      for (final n in items)
        if (n.unread && displayed.contains(n.id)) n.id,
    ];
    if (ids.isEmpty) return;
    await _write(() async {
      for (int i = 0; i < ids.length && !closed; i += 100) {
        await _send(
          'PATCH',
          '/notifications/read-all',
          body: {'ids': ids.skip(i).take(100).toList()},
        );
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    sync.unwatch('inbox');
    items = const [];
    super.dispose();
  }
}
