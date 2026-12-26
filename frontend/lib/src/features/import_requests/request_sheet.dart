import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import 'import_requests.dart';

extension RequestMessage on RequestError {
  String message(AppStrings t) => switch (this) {
    RequestError.expired => t.expiredOffer,
    RequestError.own => t.ownOffer,
    RequestError.preview => t.pick(
      'هذا عرض توضيحي بدون وجهة للشحن',
      'Preview only. No shipping destination.',
    ),
    RequestError.region => t.pick(
      'يجب أن تكون منشأتك مسجلة في دولة الوجهة',
      'Your business must be registered in the destination country.',
    ),
    RequestError.duplicate => t.pick(
      'سبق أن قدمت طلبًا لهذا العرض',
      'You already requested this offer.',
    ),
    RequestError.invalid => t.pick(
      'راجع الاسم والهاتف واسم المنشأة في حسابك',
      'Check your account name, phone and company',
    ),
    RequestError.reserved => t.pick('تم حجز هذا العرض', 'Offer booked'),
  };
}

Future<bool?> confirmRequest(BuildContext context, AppStrings t) =>
    showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.local_shipping_outlined),
        title: Text(t.pick('تأكيد طلب الاستيراد', 'Confirm import request')),
        content: Text(
          t.pick(
            'هل تريد تقديم طلب استيراد لهذه الشحنة؟',
            'Submit an import request for this shipment?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t.pick('إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(t.pick('تأكيد الطلب', 'Confirm request')),
          ),
        ],
      ),
    );
