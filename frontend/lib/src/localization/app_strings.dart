class AppStrings {
  const AppStrings(this.isArabic);
  final bool isArabic;
  String get home => isArabic ? 'الرئيسية' : 'Home';
  String get settings => isArabic ? 'الإعدادات' : 'Settings';
  String greet(String name) => isArabic ? 'مرحبًا، $name' : 'Hello, $name';
  String get exportTitle => isArabic ? 'تصدير' : 'Export';
  String get newShipment => isArabic ? 'إنشاء شحنة جديدة' : 'Create a shipment';
  String get shipments => isArabic ? 'شحناتي' : 'My shipments';
  String get exports => isArabic ? 'التصدير' : 'Exports';
  String get imports => isArabic ? 'الاستيراد' : 'Imports';
  String get origin => isArabic ? 'من' : 'From';
  String get destination => isArabic ? 'إلى' : 'To';
  String get progress => isArabic ? 'تقدّم الرحلة' : 'Trip progress';
  String get details =>
      isArabic ? 'عرض تفاصيل الشحنة' : 'View shipment details';
  String unavailableDetails(String id) => isArabic
      ? 'تفاصيل الشحنة $id غير متاحة في هذه المعاينة'
      : 'Details for $id are unavailable in this preview';
  String remaining(int n) => isArabic ? '$n ساعة متبقية' : '$n h left';
  String get waiting => isArabic ? 'بانتظار الانطلاق' : 'Pending departure';
  String get moving => isArabic ? 'قيد النقل' : 'In transit';
  String get attention => isArabic ? 'تحتاج متابعة' : 'Needs attention';
  String get critical => isArabic ? 'حالة حرجة' : 'Critical';
  String get delivered => isArabic ? 'تم التسليم' : 'Delivered';
  String get banana => isArabic ? 'موز' : 'Bananas';
  String get apple => isArabic ? 'تفاح' : 'Apples';
  String get track => isArabic ? 'متابعة الشحنات' : 'Track shipments';
  String get offers =>
      isArabic ? 'الشحنات المتاحة للاستيراد' : 'Shipments available for import';
  String get available => isArabic ? 'متاحة للاستيراد' : 'Available for import';
  String get alerts => isArabic ? 'الإشعارات' : 'Notifications';
  String get account => isArabic ? 'حسابي' : 'Account';
  String get editPhoto =>
      isArabic ? 'تغيير الصورة من المعرض' : 'Change photo from gallery';
  String get photoError => isArabic
      ? 'تعذّر عرض الصورة. اختر صورة أخرى.'
      : 'Could not display this photo. Choose another one.';
  String get copyCode => isArabic ? 'نسخ معرّف التاجر' : 'Copy merchant ID';
  String get copied => isArabic ? 'تم نسخ معرّف التاجر' : 'Merchant ID copied';
  String get totalShipments => isArabic ? 'إجمالي الشحنات' : 'Total shipments';
  String get contact => isArabic ? 'معلومات التواصل' : 'Contact information';
  String get fullName => isArabic ? 'الاسم الكامل' : 'Full name';
  String get verification => isArabic ? 'حالة التوثيق' : 'Verification';
  String get unverified => isArabic ? 'غير موثّق' : 'Unverified';
  String amount(num tons) => isArabic ? '$tons طن' : '$tons t';
  String price(String value) => isArabic ? '$value د.أ / طن' : 'JOD $value / t';
  String previewOnly(String title) => isArabic
      ? '$title غير متاح في هذه المعاينة'
      : '$title is unavailable in this preview';
  String get testOnly => isArabic
      ? 'للتجربة فقط، استخدم بيانات وهمية.'
      : 'Demo only. Use fictional details.';
  String get international => isArabic
      ? 'لغير الأردن، اكتب الرقم مع مفتاح الدولة (+).'
      : 'Outside Jordan, include the calling code (+).';
  String get otherLanguage => isArabic ? 'English' : 'العربية';
  String get idHint =>
      isArabic ? 'أدخل بريدك الإلكتروني' : 'Enter your email address';
  String get invalidId =>
      isArabic ? 'تحقّق من البريد الإلكتروني' : 'Check your email address';

  String get welcome => isArabic ? 'أهلًا بعودتك' : 'Welcome Back';
  String get subtitle => isArabic
      ? 'سجّل الدخول لمتابعة شحناتك'
      : 'Sign in to track your shipments';
  String get idLabel => isArabic ? 'البريد الإلكتروني' : 'Email address';
  String get password => isArabic ? 'كلمة المرور' : 'Password';
  String get passwordHint =>
      isArabic ? 'أدخل كلمة المرور' : 'Enter your password';
  String get show => isArabic ? 'إظهار كلمة المرور' : 'Show password';
  String get hide => isArabic ? 'إخفاء كلمة المرور' : 'Hide password';
  String get remember => isArabic ? 'تذكّرني' : 'Remember me';
  String get resetNotice => isArabic
      ? 'استعادة كلمة المرور غير متاحة في هذه المعاينة.'
      : 'Password reset is unavailable in this preview.';
  String get forgot => isArabic ? 'نسيت كلمة المرور؟' : 'Forgot password?';
  String get signIn => isArabic ? 'تسجيل الدخول' : 'Sign In';
  String get noAccount =>
      isArabic ? 'ليس لديك حساب؟' : 'Don’t have an account?';
  String get personal =>
      isArabic ? 'المعلومات الشخصية' : 'Personal Information';

  String get birth => isArabic ? 'تاريخ الميلاد' : 'Date of Birth';
  String get dateHint =>
      isArabic ? 'اختر تاريخ ميلادك' : 'Select your birth date';
  String get age => isArabic
      ? 'العمر المسموح من 18 إلى 120 سنة'
      : 'Age must be between 18 and 120';
  String get email => isArabic ? 'البريد الإلكتروني' : 'Email Address';
  String get emailHint =>
      isArabic ? 'أدخل بريدك الإلكتروني' : 'Enter your email address';
  String get emailError => isArabic
      ? 'أدخل بريدًا إلكترونيًا صالحًا'
      : 'Enter a valid email address';
  String get phone => isArabic ? 'رقم الهاتف' : 'Phone Number';
  String get phoneHint =>
      isArabic ? 'أدخل رقم هاتفك' : 'Enter your phone number';
  String get phoneError => isArabic
      ? 'تحقّق من الرقم ومفتاح الدولة المختارة'
      : 'Check the number and selected country code';
  String get countrySearch => isArabic
      ? 'ابحث باسم الدولة أو مفتاح الاتصال'
      : 'Search by country or calling code';
  String get next => isArabic ? 'التالي' : 'Next';
  String get existing =>
      isArabic ? 'لديك حساب بالفعل؟' : 'Already have an account?';

  String get create => isArabic ? 'إنشاء حساب جديد' : 'Create Account';
  String get business =>
      isArabic ? 'المعلومات التجارية' : 'Business Information';
  String get security => isArabic ? 'معلومات الأمان' : 'Account Security';
  String get first => isArabic ? 'الاسم الأول' : 'First name';
  String get father => isArabic ? 'اسم الأب' : 'Father’s name';
  String get grand => isArabic ? 'اسم الجد' : 'Grandfather’s name';
  String get family => isArabic ? 'اسم العائلة' : 'Family name';
  String get documents => isArabic
      ? 'الاسم باللغة الإنجليزية كما هو في الوثائق الرسمية'
      : 'Name in English as shown on official documents';
  String get optional => isArabic ? 'اختياري' : 'Optional';
  String get nationality => isArabic ? 'الجنسية' : 'Nationality';
  String get nationalId =>
      isArabic ? 'رقم الهوية الوطنية' : 'National ID number';
  String get idError =>
      isArabic ? 'أدخل رقم هوية صالحًا' : 'Enter a valid national ID';
  String get countryOnly => isArabic ? 'ابحث عن دولة' : 'Search countries';
  String get previous => isArabic ? 'السابق' : 'Back';
  String get company =>
      isArabic ? 'اسم المنشأة التجارية' : 'Registered business name';
  String get registeredIn =>
      isArabic ? 'دولة تسجيل المنشأة' : 'Country of registration';
  String get companyType => isArabic ? 'نوع المنشأة' : 'Business type';
  String get registration =>
      isArabic ? 'رقم السجل التجاري' : 'Business registration number';
  String get city => isArabic ? 'المدينة' : 'City';
  String get address => isArabic ? 'العنوان التفصيلي' : 'Full address';
  String get invalid =>
      isArabic ? 'تحقّق من القيمة المدخلة' : 'Check this entry';
  String get requiredField =>
      isArabic ? 'هذا الحقل مطلوب' : 'This field is required';
  String get typeHint =>
      isArabic ? 'اختر نوع المنشأة' : 'Select a business type';
  String get confirm => isArabic ? 'تأكيد كلمة المرور' : 'Confirm password';
  String get mismatch =>
      isArabic ? 'كلمتا المرور غير متطابقتين' : 'Passwords do not match';
  String get lengthRule =>
      isArabic ? 'بين 15 و32 حرفًا' : '15 to 32 characters';
  String get matchRule =>
      isArabic ? 'كلمتا المرور متطابقتان' : 'Passwords match';
  String get idPrompt =>
      isArabic ? 'أدخل الرقم الوطني' : 'Enter your national ID';
  String get digitsOnly =>
      isArabic ? 'استخدم الأرقام الإنجليزية 0–9 فقط' : 'Use digits 0–9 only';
  String get upperRule =>
      isArabic ? 'حرف إنجليزي كبير (A–Z)' : 'An uppercase letter (A–Z)';
  String get lowerRule =>
      isArabic ? 'حرف إنجليزي صغير (a–z)' : 'A lowercase letter (a–z)';
  String get numberRule =>
      isArabic ? 'رقم واحد على الأقل من 0 إلى 9' : 'At least one digit (0–9)';
  String get specialRule =>
      isArabic ? 'رمز خاص مثل @ أو ! أو #' : 'A symbol such as @, ! or #';
  String get englishOnly => isArabic
      ? 'اكتب الاسم بالأحرف الإنجليزية فقط'
      : 'Use English letters for the name';
  String get cityRule => isArabic
      ? 'اكتب المدينة بالعربية أو الإنجليزية دون أرقام'
      : 'Use Arabic or English letters without digits';
  String get businessRule => isArabic
      ? 'استخدم العربية أو الإنجليزية والأرقام وعلامات الترقيم المناسبة'
      : 'Use Arabic or English, digits and standard punctuation';
  String get strength => isArabic ? 'قوة كلمة المرور' : 'Password strength';
  String get weak => isArabic ? 'ضعيفة' : 'Weak';
  String get fair => isArabic ? 'متوسطة' : 'Fair';
  String get strong => isArabic ? 'قوية' : 'Strong';
  String get duplicate => isArabic
      ? 'البريد أو الهاتف أو الهوية مستخدمة في حساب آخر'
      : 'Email, phone or ID already registered';
  String get created => isArabic
      ? 'تم إنشاء الحساب. سجّل الدخول الآن.'
      : 'Account created. Sign in now.';
  String get signedIn =>
      isArabic ? 'تم تسجيل الدخول بنجاح' : 'Signed in successfully';
  String get invalidLogin =>
      isArabic ? 'بيانات الدخول غير صحيحة' : 'Incorrect sign-in details';
  String get failure => isArabic
      ? 'تعذّر إكمال العملية. حاول مرة أخرى.'
      : 'Could not complete the request. Try again.';
  String get demo => isArabic
      ? 'استخدم بيانات السجلات التجريبية فقط. يُحفظ الحساب على الخادم.'
      : 'Use demo registry data only. Accounts are saved on the server.';
  String offerError(String code) => switch (code) {
    'publication_conflict' => pick(
      'تم نشر هذه المسودة سابقًا. راجع عروضي المنشورة.',
      'This draft was published already. Check My offers.',
    ),
    'offer_missing' => pick(
      'العرض لم يعد متاحًا.',
      'This offer is no longer available.',
    ),
    'invalid_offer' => pick(
      'تعذّرت قراءة بيانات العرض.',
      'Could not read offer details.',
    ),
    'invalid_input' => pick(
      'راجع الكمية والسعر ومسار الشحن والتواريخ.',
      'Check quantity, price, route and dates.',
    ),
    _ => authError(code),
  };

  String authError(String code) => switch (code) {
    'offline' => pick(
      'الاتصال مقطوع. البيانات المعروضة قديمة والعمليات متوقفة مؤقتًا.',
      'Offline. Displayed data may be outdated. Changes are paused.',
    ),
    'busy' => pick(
      'العملية قيد التنفيذ.',
      'This action is already in progress.',
    ),
    'superseded' => pick(
      'تم طلب بيانات أحدث.',
      'A newer update was requested.',
    ),
    'invalid_response' => pick(
      'تعذرت قراءة رد الخادم.',
      'Could not read the server response.',
    ),
    'request_duplicate' => pick(
      'قدّمت طلبًا لهذا العرض مسبقًا.',
      'You already requested this offer.',
    ),
    'request_missing' || 'request_closed' => pick(
      'الطلب لم يعد متاحًا للقرار.',
      'This request is no longer actionable.',
    ),
    'offer_expired' => expiredOffer,
    'own_offer' => ownOffer,
    'wrong_destination' => pick(
      'دولة الوصول لا تطابق دولة تسجيل منشأتك.',
      'Destination differs from your business registration country.',
    ),
    'offer_reserved' => pick('تم حجز العرض.', 'This offer has been booked.'),
    'notice_missing' => pick('الإشعار غير متاح.', 'Notification unavailable.'),
    'notice_pending' => pick(
      'اتخذ قرارًا قبل حذف الإشعار.',
      'Decide before deleting this notification.',
    ),
    'shipment_missing' => pick('الشحنة غير متاحة.', 'Shipment unavailable.'),
    'shipment_state' => pick(
      'حالة الشحنة لا تسمح بهذه العملية.',
      'Shipment status does not allow this action.',
    ),
    'credentials' => invalidLogin,
    'duplicate' => duplicate,
    'registry_mismatch' =>
      isArabic
          ? 'تأكد من تطابق بيانات الهوية والمنشأة مع السجلات التجريبية ومن صلاحية السجل.'
          : 'Check your identity and business details against an active demo registration.',
    'invalid_input' =>
      isArabic
          ? 'راجع البيانات المدخلة وحاول مرة أخرى.'
          : 'Check the entered details and try again.',
    'session' =>
      isArabic
          ? 'انتهت الجلسة. سجّل الدخول مجددًا.'
          : 'Session expired. Sign in again.',
    'unavailable' =>
      isArabic
          ? 'تعذّر الاتصال بالخادم. حاول مرة أخرى.'
          : 'Cannot reach the server. Try again.',
    'local_logout' =>
      isArabic
          ? 'تم الخروج من الجهاز فقط. تعذّر تأكيد إنهاء الجلسة على الخادم.'
          : 'Signed out locally. Server sign-out could not be confirmed.',
    _ => failure,
  };
  String get rememberNotice => isArabic
      ? 'تُستعاد جلستك على هذا الجهاز دون حفظ كلمة المرور.'
      : 'Restore this session on this device without saving your password.';
  String step(int index) =>
      isArabic ? 'الخطوة ${index + 1} من 3' : 'Step ${index + 1} of 3';
  String digits(int n) =>
      isArabic ? 'أدخل $n أرقام بالضبط' : 'Enter exactly $n digits';
  String get nameError => isArabic ? 'تحقّق من الاسم' : 'Check this name';
  List<String> get types => isArabic
      ? [
          'مؤسسة فردية',
          'شركة تضامن',
          'شركة ذات مسؤولية محدودة',
          'شركة مساهمة',
          'تعاونية',
          'أخرى',
        ]
      : [
          'Sole proprietorship',
          'Partnership',
          'Limited liability company',
          'Joint-stock company',
          'Cooperative',
          'Other',
        ];
}

extension ExportStrings on AppStrings {
  String pick(String a, String e) => isArabic ? a : e;
  String get createOffer => pick('إنشاء عرض تصدير', 'Create export offer');
  String get productInfo => pick('معلومات المنتج', 'Product information');
  String get selectFruit => pick('اختر نوع المنتج', 'Choose a product');
  String get originCountry => pick('بلد المنشأ', 'Country of origin');
  String get quantity => pick('الكمية', 'Quantity');
  String get weightUnit => pick('الوحدة', 'Unit');
  String get packaging => pick('نوع التعبئة', 'Packaging');
  String get saveDraft => pick('حفظ كمسودة', 'Save draft');
  String get savedDraft => pick(
    'حُفظت المسودة لهذا الحساب حتى إغلاق التطبيق بالكامل',
    'Draft saved for this account until the app closes',
  );
  String get restoredDraft => pick('تم استرجاع المسودة', 'Draft restored');
  String get incomplete => pick(
    'راجع الحقول المميزة قبل المتابعة',
    'Check the highlighted fields before continuing',
  );
  String get positive => pick(
    'أدخل من 10 إلى 40 طنًا، حتى 3 منازل عشرية',
    'Enter 10–40 tons, up to 3 decimal places',
  );
}

extension ShippingStrings on AppStrings {
  String get shippingTitle => pick('الشحن والتسعير', 'Shipping & pricing');
  String get dispatchCountry => pick('دولة الانطلاق', 'Departure country');
  String get dispatchCity =>
      pick('محافظة / منطقة الانطلاق', 'Departure region');
  String get arrivalCountry => pick('دولة الوجهة', 'Destination country');
  String get arrivalCity => pick('محافظة / منطقة الوجهة', 'Destination region');
  String get departureDate => pick('تاريخ الشحن المتوقع', 'Expected departure');
  String get arrivalDate => pick('تاريخ الوصول المتوقع', 'Expected arrival');
  String get currency => pick('العملة', 'Currency');
  String get totalPrice => pick('إجمالي سعر المنتج', 'Product total');
  String get invalidDate =>
      pick('راجع تسلسل التواريخ', 'Check the order of dates');
}

extension ReviewStrings on AppStrings {
  String get review => pick('مراجعة العرض', 'Review offer');
  String get publish => pick('نشر العرض', 'Publish offer');
  String get accuracy => pick(
    'أؤكد صحة المعلومات المدخلة',
    'I confirm the information is accurate',
  );
  String get lifetime => pick(
    'سيبقى العرض متاحًا لمدة 48 ساعة من لحظة النشر.',
    'The offer stays available for 48 hours from publication.',
  );
  String get shippingRule => pick(
    'أول يوم للشحن هو اليوم التالي لانتهاء مهلة العرض البالغة 48 ساعة. أقصى مهلة للشحن 90 يومًا ومدة الرحلة حتى 30 يومًا.',
    'Shipping starts no earlier than the day after the 48-hour offer expires. Depart within 90 days, with up to 30 days in transit.',
  );
  String get stale => pick(
    'راجع بيانات الشحن وتأكد من صلاحية التواريخ.',
    'Check shipping details and dates.',
  );
}

extension OfferStrings on AppStrings {
  String get offerTitle => pick('تفاصيل العرض', 'Offer details');
  String get ownOffer => pick(
    'لا يمكنك استيراد شحنتك الخاصة.',
    'You cannot import your own shipment.',
  );
  String get expiredOffer => pick('انتهت صلاحية العرض', 'Offer expired');
  String get requestImport => pick('تقديم طلب استيراد', 'Request import');
  String get comingImport =>
      pick('تقديم طلبات الاستيراد قريبًا', 'Import requests are coming soon');
  String get unavailable => pick('غير متوفر', 'Unavailable');
  String get copyOffer => pick('نسخ رقم العرض', 'Copy offer ID');
  String get copiedOffer => pick('تم نسخ رقم العرض', 'Offer ID copied');
  String get sellerTitle => pick('معلومات البائع', 'Seller details');
  String get routeTitle => pick('مسار الشحنة', 'Shipment route');
  String get pricingTitle => pick('التفاصيل المالية', 'Price breakdown');
}
