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
  String get banana => isArabic ? 'موز كافنديش' : 'Cavendish bananas';
  String get apple => isArabic ? 'تفاح أحمر' : 'Red apples';
  String get track => isArabic ? 'متابعة الشحنات' : 'Track shipments';
  String get offers =>
      isArabic ? 'الشحنات المتاحة للاستيراد' : 'Shipments available for import';
  String get available => isArabic ? 'متاحة للاستيراد' : 'Available for import';
  String get alerts => isArabic ? 'الإشعارات' : 'Notifications';
  String get account => isArabic ? 'حسابي' : 'Account';
  String amount(int tons) => isArabic ? '$tons طن' : '$tons t';
  String price(int value) => isArabic ? '$value د.أ / طن' : 'JOD $value / t';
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
  String get idHint => isArabic
      ? 'أدخل بريدك الإلكتروني أو رقم هاتفك'
      : 'Enter your email or phone number';
  String get invalidId => isArabic
      ? 'تحقّق من البريد الإلكتروني أو رقم الهاتف'
      : 'Check your email address or phone number';

  String get welcome => isArabic ? 'أهلًا بعودتك' : 'Welcome Back';
  String get subtitle => isArabic
      ? 'سجّل الدخول لمتابعة شحناتك'
      : 'Sign in to track your shipments';
  String get idLabel =>
      isArabic ? 'البريد الإلكتروني أو رقم الهاتف' : 'Email or Phone Number';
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
      ? 'يجب أن يكون عمرك 18 عامًا على الأقل'
      : 'You must be at least 18 years old';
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
      isArabic ? 'هذا الحقل يقبل الأرقام فقط' : 'Use digits only';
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
      ? 'البريد أو الهاتف أو الهوية مستخدمة في حساب تجريبي آخر'
      : 'Email, phone or ID already used in this session';
  String get created => isArabic
      ? 'تم إنشاء الحساب التجريبي. سجّل الدخول الآن.'
      : 'Demo account created. Sign in now.';
  String get signedIn =>
      isArabic ? 'تم تسجيل الدخول بنجاح' : 'Signed in successfully';
  String get invalidLogin =>
      isArabic ? 'بيانات الدخول غير صحيحة' : 'Incorrect sign-in details';
  String get failure => isArabic
      ? 'تعذّر إكمال العملية. حاول مرة أخرى.'
      : 'Could not complete the request. Try again.';
  String get demo => isArabic
      ? 'حساب مؤقت ينتهي بإغلاق التطبيق بالكامل. استخدم بيانات تجريبية فقط.'
      : 'Session only. Use test data. Accounts disappear when the app closes.';
  String get rememberNotice => isArabic
      ? 'يبقى المعرّف في الذاكرة خلال هذه الجلسة فقط.'
      : 'Your ID is remembered only during this session.';
  String step(int index) =>
      isArabic ? 'الخطوة ${'١٢٣'[index]} من ٣' : 'Step ${index + 1} of 3';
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
