import '../../core/auth_client.dart';
import '../../core/session_sync.dart';
import '../auth/server_auth.dart';
import '../export/models/export_offer.dart';

class ServerRequests {
  ServerRequests(this._auth, {this.clock = DateTime.now}) : sync = _auth.sync;
  final ServerAuth _auth;
  final SessionSync sync;
  final DateTime Function() clock;
  final _busy = <String>{};

  Future<String> change(ExportOffer offer, {required bool cancel}) async {
    if (sync.closed) throw const AuthFailure('session');
    if (!offer.active(clock())) throw const AuthFailure('offer_expired');
    if (offer.reserved) throw const AuthFailure('offer_reserved');
    if (cancel &&
        (!offer.canCancel ||
            offer.requestId == null ||
            offer.requestStatus != 'pending')) {
      throw const AuthFailure('request_closed');
    }
    if (!cancel && !offer.canRequest) {
      throw AuthFailure(
        offer.requestStatus == null ? 'wrong_destination' : 'request_duplicate',
      );
    }
    if (!_busy.add(offer.uuid)) throw const AuthFailure('busy');
    try {
      final result = await _auth.trade(
        'POST',
        cancel
            ? '/import-requests/${offer.requestId}/cancel'
            : '/offers/${offer.uuid}/requests',
        body: cancel ? null : {'confirmed': true},
      );
      if (result['offer_id'] != offer.uuid ||
          result['status'] != (cancel ? 'cancelled' : 'pending') ||
          result['id'] is! String ||
          result['code'] is! String ||
          (cancel && result['id'] != offer.requestId)) {
        throw const AuthFailure('invalid_response');
      }
      return result['code'] as String;
    } finally {
      _busy.remove(offer.uuid);
    }
  }
}
