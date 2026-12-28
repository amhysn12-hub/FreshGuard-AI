import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/src/core/auth_client.dart';
import 'package:fresh_guard/src/features/auth/server_auth.dart';
import 'package:fresh_guard/src/features/notifications/server_notifications.dart';
import 'package:fresh_guard/src/features/notifications/server_inbox.dart';
import 'package:fresh_guard/src/localization/app_strings.dart';

import 'server_auth_test.dart' as fixtures;

Json row(
  int index, {
  String type = 'request_received',
  String status = 'pending',
}) => {
  'id': '00000000-0000-0000-0000-${index.toString().padLeft(12, '0')}',
  'type': type,
  'request_id': '11111111-2222-3333-4444-555555555555',
  'offer_id': 'offer',
  'request_status': status,
  'request_code': 'RQ-$index',
  'offer_code': 'OF-1',
  'company': 'Demo',
  'product': 'banana',
  'quantity_tons': '10',
  'created_at': '2026-12-26T00:00:00Z',
  'can_decide': status == 'pending' && type == 'request_received',
  'can_delete': status != 'pending',
  'read_at': null,
};

class InboxClient extends fixtures.Fake {
  final rows = [row(1), row(2)];
  int lists = 0;
  bool offline = false;
  final marked = <String>[];
  @override
  Future<Json> request(
    String action, {
    String? method,
    String? access,
    Json? body,
  }) async {
    if (!action.startsWith('/')) {
      return super.request(action, method: method, body: body, access: access);
    }
    if (offline) throw const AuthFailure('unavailable');
    if (action.endsWith('/summary')) {
      return {
        'latest_number': rows.length,
        'total': rows.length,
        'pending': rows.where((r) => r['can_decide'] == true).length,
        'unread': rows.where((r) => r['read_at'] == null).length,
        'last_change': null,
      };
    }
    if (action.contains('?limit=')) {
      lists++;
      final start = action.contains('before=') ? 20 : 0;
      return {
        'items': rows.skip(start).take(20).toList(),
        'next_before': rows.length > start + 20 ? 10 : null,
      };
    }
    if (action.endsWith('read-all')) {
      expect(method, 'PATCH');
      marked.addAll((body!['ids'] as List).cast<String>());
      for (final r in rows) {
        if (marked.contains(r['id'])) r['read_at'] = 'seen';
      }
      return {'updated': marked.length};
    }
    throw StateError('Unexpected request $action');
  }
}

void main() {
  late InboxClient client;
  late ServerAuth auth;
  late ServerNotifications inbox;
  setUp(() async {
    client = InboxClient();
    auth = ServerAuth(
      client,
      fixtures.Store(),
      clock: () => DateTime.utc(2026, 12, 26, 10),
    );
    await auth.login('demo', 'test', remember: false);
    inbox = ServerNotifications(auth, () async {});
  });
  tearDown(() async {
    inbox.dispose();
    await auth.clear();
  });
  test(
    'hidden inbox fetches counts only, visible list skips unchanged polls',
    () async {
      await inbox.refresh();
      expect(client.lists, 0);
      expect(inbox.pending, 2);
      inbox.visible = true;
      await inbox.refresh();
      await inbox.refresh();
      expect(client.lists, 1);
      client.rows[0] = row(1, status: 'expired');
      await inbox.refresh();
      expect(inbox.pending, 1);
      expect(inbox.items.first.actionable, isFalse);
      expect(inbox.items.first.deletable, isTrue);
    },
  );
  test(
    'only visible unread IDs, excluding new arrivals and hidden tabs',
    () async {
      inbox.visible = true;
      await inbox.refresh();
      final first = inbox.items.first.id;
      client.rows.add(row(3));
      await inbox.mark({first});
      expect(client.marked, [first]);
      expect((inbox.unread, inbox.pending), (2, 3));
      inbox.show(false);
      await inbox.mark({inbox.items.last.id});
      expect(client.marked, [first]);
    },
  );
  test(
    'offline keeps cached entries, retry loads changes, logout stops reads',
    () async {
      inbox.visible = true;
      await inbox.refresh();
      client.offline = true;
      await inbox.refresh();
      expect(inbox.enabled, isFalse);
      expect(inbox.items.length, 2);
      client.rows.add(row(3));
      client.offline = false;
      await inbox.refresh();
      expect(inbox.enabled, isTrue);
      expect(inbox.items.length, 3);
      await auth.logout();
      expect(inbox.closed, isTrue);
      await inbox.refresh(force: true);
      expect(client.lists, 2);
    },
  );
  test(
    'pending entry cannot be deleted and cancelled entry cannot be opened',
    () async {
      inbox.visible = true;
      client.rows[1] = row(2, status: 'cancelled');
      await inbox.refresh();
      await expectLater(
        inbox.remove(inbox.items.first),
        throwsA(
          isA<AuthFailure>().having((e) => e.code, 'code', 'notice_pending'),
        ),
      );
      await expectLater(
        inbox.details(inbox.items.last),
        throwsA(
          isA<AuthFailure>().having((e) => e.code, 'code', 'request_closed'),
        ),
      );
    },
  );
  test('paging retains earlier notices', () async {
    inbox.visible = true;
    client.rows.addAll(List.generate(21, (i) => row(i + 3)));
    await inbox.refresh();
    expect(inbox.items.length, 20);
    await inbox.more();
    expect(inbox.items.map((n) => n.id).toSet().length, 23);
  });
  test(
    'all eight event labels are localized and only pending requests open',
    () {
      for (final kind in [
        'request_received',
        'request_cancelled',
        'request_accepted',
        'request_rejected',
        'request_auto_rejected',
        'shipment_cancelled',
        'shipment_dispatched',
        'shipment_delivered',
      ]) {
        final n = Notice(row(1, type: kind));
        expect(n.actionable, kind == 'request_received');
        for (final ar in [true, false]) {
          final t = AppStrings(ar);
          expect(noticeTitle(n, t), isNot(t.alerts));
        }
      }
    },
  );
}
