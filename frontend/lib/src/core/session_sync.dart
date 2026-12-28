import 'dart:async';

import 'package:flutter/widgets.dart';

import 'auth_client.dart';

typedef Refresh = Future<void> Function();

/// One per login. Screens subscribe only while visible.
class SessionSync extends ChangeNotifier {
  static const notifications = Duration(seconds: 5);
  static const market = Duration(seconds: 15);
  final _jobs = <String, _Job>{};
  final _writing = <String>{};
  int _sequence = 0;
  final _versions = <String, int>{};
  final _cache = <String, Json>{};
  AppLifecycleListener? _listener;
  bool _foreground = true, _closed = false, _offline = false;
  bool get offline => _offline;
  bool get closed => _closed;
  String? lastError;
  Json? cached(String path) => _cache[path];

  void watch(String key, Duration interval, Refresh refresh) {
    if (_closed) return;
    if (_listener == null) {
      final state = WidgetsBinding.instance.lifecycleState;
      _foreground = state == null || state == AppLifecycleState.resumed;
      _listener = AppLifecycleListener(
        onStateChange: (s) => foreground(s == AppLifecycleState.resumed),
      );
    }
    unwatch(key);
    final job = _jobs[key] = _Job(interval, refresh);
    if (_foreground) _start(key, job);
  }

  void unwatch(String key) => _jobs.remove(key)?.timer?.cancel();

  void foreground(bool value) {
    if (_closed || value == _foreground) return;
    _foreground = value;
    for (final entry in _jobs.entries.toList()) {
      entry.value.timer?.cancel();
      if (value) _start(entry.key, entry.value);
    }
  }

  void _start(String key, _Job job) {
    Future<void> poll() async {
      if (!_foreground || _closed || _jobs[key] != job) return;
      if (job.busy) {
        job.again = true;
        return;
      }
      job.busy = true;
      try {
        await job.refresh();
      } on AuthFailure catch (e) {
        if (!_closed && _jobs[key] == job) {
          lastError = e.code;
          notifyListeners();
        }
      } finally {
        job.busy = false;
        if (job.again) {
          job.again = false;
          unawaited(poll());
        }
      }
    }

    job.timer = Timer.periodic(job.interval, (_) {
      if (!job.busy) unawaited(poll());
    });
    unawaited(poll());
  }

  void _connection(bool down) {
    if (_closed) return;
    lastError = down ? 'unavailable' : null;
    if (_offline != down) {
      _offline = down;
      notifyListeners();
    }
  }

  Future<Json> run(
    String method,
    String path,
    Future<Json> Function() send,
  ) async {
    if (_closed) throw const AuthFailure('session');
    final read = method == 'GET';
    final key = path.split('?').first.split('/').take(3).join('/');
    if (!read) {
      if (offline) throw const AuthFailure('offline');
      if (!_writing.add(key)) throw const AuthFailure('busy');
    }
    final version = ++_sequence;
    _versions[path] = version;
    try {
      final data = await send();
      if (_closed) throw const AuthFailure('session');
      if (read && _versions[path] != version) {
        throw const AuthFailure('superseded');
      }
      if (read) {
        if (!path.contains('/monitoring/frames/')) {
          _cache[path] = Map.unmodifiable(data);
        }
      } else {
        // Ignore reads started before this mutation. A fresh read reconciles the UI.
        _versions.removeWhere((p, _) => p.split("/")[1] == path.split("/")[1]);
      }
      _connection(false);
      return data;
    } on AuthFailure catch (e) {
      if (_closed) throw const AuthFailure('session');
      if (read && _versions[path] != version) {
        throw const AuthFailure('superseded');
      }
      if (e.code == 'unavailable') _connection(true);
      rethrow;
    } finally {
      if (!read) _writing.remove(key);
    }
  }

  @override
  void dispose() {
    if (_closed) return;
    _closed = true;
    _listener?.dispose();
    for (final job in _jobs.values) {
      job.timer?.cancel();
    }
    _jobs.clear();
    _cache.clear();
    _versions.clear();
    _writing.clear();
    super.dispose();
  }
}

class _Job {
  _Job(this.interval, this.refresh);
  final Duration interval;
  final Refresh refresh;
  Timer? timer;
  bool busy = false, again = false;
}
