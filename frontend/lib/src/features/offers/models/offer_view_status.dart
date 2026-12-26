import '../../export/models/export_offer.dart';
import '../../../localization/app_strings.dart';

enum OfferViewStatus {
  available,
  own,
  pending,
  accepted,
  rejected,
  cancelled,
  expired;

  static OfferViewStatus resolve(
    ExportOffer offer,
    String viewer,
    DateTime now, {
    OfferViewStatus? personal,
    Map<(String, String), OfferViewStatus> requests = const {},
  }) {
    if (!offer.active(now)) return expired;
    if (viewer == offer.merchantId) return own;
    return personal ?? requests[(offer.uuid, viewer)] ?? available;
  }

  String label(AppStrings t) => switch (this) {
    available => t.available,
    own => t.pick('عرضي', 'My offer'),
    pending => t.pick('بانتظار الموافقة', 'Pending approval'),
    accepted => t.pick('تمت الموافقة', 'Approved'),
    rejected => t.pick('تم رفض الطلب', 'Rejected'),
    cancelled => t.pick('تم إلغاء الطلب', 'Request cancelled'),
    expired => t.expiredOffer,
  };
}
