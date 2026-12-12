// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'وقت الدواء';

  @override
  String get modeChoiceTitle => 'أهلًا بك في وقت الدواء';

  @override
  String get modeChoiceSubtitle =>
      'اختر كيف بتستخدم هذا الجوال. تقدر تغيّره بعدين من الإعدادات.';

  @override
  String get modeChoiceFollower => 'أنا المتابع';

  @override
  String get modeChoiceParent => 'هذا جهاز الوالد';

  @override
  String get modeChoiceRegistering => 'جاري تجهيز الجهاز';

  @override
  String get modeChoiceConfirmTitle => 'تأكيد الاختيار';

  @override
  String get modeChoiceConfirmFollower =>
      'بنجهّز هذا الجوال للمتابع، اللي يتابع أدوية والديه. متأكد؟';

  @override
  String get modeChoiceConfirmParent =>
      'بنجهّز هذا الجوال للوالد، اللي ياخذ الدواء. متأكد؟';

  @override
  String get modeChoiceConfirm => 'نعم، كمّل';

  @override
  String get registrationFailed =>
      'ما قدرنا نسجّل الجهاز. تأكد من الاتصال وحاول مرة ثانية.';

  @override
  String registrationRateLimited(int minutes) {
    return 'محاولات كثيرة من هذا الاتصال. جرّب بعد $minutes دقيقة.';
  }

  @override
  String get registrationRateLimitedNoWait =>
      'محاولات كثيرة من هذا الاتصال. جرّب بعد شوي.';

  @override
  String get retry => 'حاول مرة ثانية';

  @override
  String get parentsListTitle => 'الوالدين';

  @override
  String get parentsListEmpty => 'امسح الكود من جهاز الوالد عشان تبدأ';

  @override
  String get parentHomeTitle => 'وقت الدواء';

  @override
  String get parentHomeEmpty => 'ما فيه أدوية اليوم';

  @override
  String get pageNotFound => 'الصفحة غير موجودة';

  @override
  String get qrPanelTitle => 'خل المتابع يمسح هذا الكود';

  @override
  String get qrPanelHint =>
      'من جوال المتابع: إضافة والد، ثم امسح الكود أو اكتب الرقم اللي تحته';

  @override
  String qrPanelCountdown(String time) {
    return 'الكود يتجدد بعد $time';
  }

  @override
  String get qrPanelFailed =>
      'ما قدرنا نجهز الكود. تأكد من الاتصال وحاول مرة ثانية.';

  @override
  String get qrPanelSemantics => 'كود الربط';

  @override
  String qrPanelShortCodeSemantics(String digits) {
    return 'رقم الربط $digits';
  }

  @override
  String get parentSettingsTitle => 'الإعدادات';

  @override
  String get addFollower => 'إضافة متابع';

  @override
  String get addParent => 'إضافة والد';

  @override
  String get parentsListFailed => 'ما قدرنا نجيب القائمة. حاول مرة ثانية.';

  @override
  String get loading => 'جاري التحميل';

  @override
  String get scanTitle => 'امسح الكود من جهاز الوالد';

  @override
  String get scanNotOurCode => 'هذا الكود مو من وقت الدواء.';

  @override
  String get scanTypeCode => 'اكتب الرقم بدل التصوير';

  @override
  String get scanTypeCodeTitle => 'اكتب رقم الربط';

  @override
  String get scanTypeCodeHint => 'الرقم المكتوب تحت الكود في جوال الوالد';

  @override
  String get scanTypeCodeSubmit => 'ربط';

  @override
  String get cameraDeniedReason =>
      'نحتاج الكاميرا عشان نمسح الكود من جهاز الوالد.';

  @override
  String get openSettings => 'افتح الإعدادات';

  @override
  String get claimChoiceTitle => 'لمين هذا الجهاز؟';

  @override
  String get claimNewParent => 'والد جديد';

  @override
  String claimNewDeviceFor(String name) {
    return 'جهاز جديد لـ $name';
  }

  @override
  String get parentNameLabel => 'اسم الوالد';

  @override
  String get parentNameRequired => 'اكتب الاسم';

  @override
  String get parentNameTooLong => 'الاسم أطول من ٥٠ حرف';

  @override
  String get save => 'حفظ';

  @override
  String get pairingCodeInvalid => 'الكود انتهى. اطلب من جهاز الوالد كود جديد.';

  @override
  String get pairingFailed =>
      'ما قدرنا نكمل الربط. تأكد من الاتصال وحاول مرة ثانية.';

  @override
  String pairingLinked(String name) {
    return 'تم ربطك بـ $name';
  }

  @override
  String get deviceReplacedNotice => 'تم نقل البيانات لجهاز ثاني';

  @override
  String get unlinkParent => 'إزالة من قائمتي';

  @override
  String unlinkConfirmTitle(String name) {
    return 'إزالة $name من قائمتك؟';
  }

  @override
  String get unlinkConfirmBody =>
      'بياناته تبقى محفوظة، وتقدر ترجع تربطه بمسح الكود من جهازه.';

  @override
  String get cancel => 'إلغاء';

  @override
  String get unlinkFailed => 'ما قدرنا نشيله من القائمة. حاول مرة ثانية.';

  @override
  String get moreActions => 'خيارات';

  @override
  String get medicinesTitle => 'الأدوية';

  @override
  String get medicinesEmpty => 'ما فيه أدوية للحين';

  @override
  String get addMedicine => 'إضافة دواء';

  @override
  String get medicinesLoadFailed => 'ما قدرنا نجيب الأدوية. حاول مرة ثانية.';

  @override
  String get medicineFormNewTitle => 'دواء جديد';

  @override
  String get medicineFormEditTitle => 'تعديل الدواء';

  @override
  String get medicineNameLabel => 'اسم الدواء';

  @override
  String get medicineDoseLabel => 'الجرعة';

  @override
  String get medicineDoseHint => 'مثلاً: حبة واحدة';

  @override
  String get medicineTimesLabel => 'أوقات الجرعات';

  @override
  String get addDoseTime => 'إضافة وقت';

  @override
  String get foodRelationLabel => 'مع الأكل';

  @override
  String get foodBefore => 'قبل الأكل';

  @override
  String get foodAfter => 'بعد الأكل';

  @override
  String get foodAny => 'غير مهم';

  @override
  String get startDateLabel => 'تاريخ البداية';

  @override
  String get endDateLabel => 'تاريخ النهاية (اختياري)';

  @override
  String get fieldRequired => 'هذا الحقل مطلوب';

  @override
  String get fieldTooLong => 'أطول من ١٠٠ حرف';

  @override
  String get timesRequired => 'أضف وقت واحد على الأقل';

  @override
  String get timesTooMany => 'الحد ١٢ وقت';

  @override
  String get timesDuplicate => 'هذا الوقت مكرر';

  @override
  String get endBeforeStart => 'تاريخ النهاية قبل البداية';

  @override
  String get medicineSaveFailed =>
      'ما قدرنا نحفظ الدواء. تأكد من الاتصال وحاول مرة ثانية.';

  @override
  String get removeDoseTime => 'حذف الوقت';

  @override
  String get medicinePhotoPlaceholder => 'بدون صورة';

  @override
  String get listSeparator => '، ';

  @override
  String get photoFieldLabel => 'صورة علبة الدواء';

  @override
  String get photoAdd => 'إضافة صورة';

  @override
  String get photoChange => 'تغيير الصورة';

  @override
  String get photoFromCamera => 'تصوير';

  @override
  String get photoFromGallery => 'من المعرض';

  @override
  String get photoCameraDeniedReason =>
      'نحتاج الكاميرا عشان تصوّر علبة الدواء.';

  @override
  String get photoUnreadable => 'ما قدرنا نقرأ الصورة. جرّب صورة ثانية.';

  @override
  String get photoUploadFailed =>
      'انحفظ الدواء، بس ما قدرنا نرفع الصورة. حاول مرة ثانية.';

  @override
  String get medicinePhotoLabel => 'صورة الدواء';

  @override
  String get medicinePause => 'إيقاف مؤقت';

  @override
  String get medicineResume => 'استئناف';

  @override
  String get medicinePausedBadge => 'موقوف';

  @override
  String get deleteMedicine => 'احذف الدواء';

  @override
  String deleteMedicineConfirmTitle(String name) {
    return 'تحذف $name؟';
  }

  @override
  String get deleteMedicineConfirmBody =>
      'ينشال الدواء من جدول الوالد، وما تقدر ترجعه.';

  @override
  String get offlineBanner => 'ما فيه اتصال';

  @override
  String get offlineEditBlocked =>
      'ما فيه اتصال. الحفظ والتعديل يحتاجون إنترنت.';

  @override
  String get medicineActionFailed =>
      'ما قدرنا نكمل. تأكد من الاتصال وحاول مرة ثانية.';

  @override
  String get alarmNotificationTitle => 'وقت الدواء';

  @override
  String get alarmConfirm => 'أخذته ✓';

  @override
  String get alarmSnooze => 'أذكرني بعد شوي';

  @override
  String get alarmDone => 'تم ✓';

  @override
  String alarmAnnounce(String name, String dose) {
    return 'وقت الدواء: $name، $dose';
  }

  @override
  String get permissionStepTitle => 'نحتاج إذنك عشان المنبه يرن';

  @override
  String get permissionNotificationReason => 'عشان يطلع لك تنبيه وقت الدواء.';

  @override
  String get permissionAlarmReason => 'عشان المنبه يرن في وقته بالضبط.';

  @override
  String get permissionFullScreenReason => 'عشان المنبه يطلع على الشاشة كاملة.';

  @override
  String get permissionAllow => 'اسمح';

  @override
  String nextDose(String time, String names) {
    return 'الدواء الجاي: $time — $names';
  }

  @override
  String get nextDoseTomorrow => 'بكرة';

  @override
  String get parentHomeRemainingTitle => 'باقي أدوية اليوم';

  @override
  String get parentHomeLateHint => 'فات وقته، اضغط إذا أخذته';

  @override
  String get batteryGuidanceTitle => 'خلّ المنبه يرن دايم';

  @override
  String get batteryExemptionStep => 'اسمح للتطبيق يشتغل بدون توفير البطارية';

  @override
  String get batterySettingsStep => 'افتح إعدادات التطبيق';

  @override
  String get batteryStepDoneLabel => 'تمت هالخطوة';

  @override
  String get batteryDone => 'تم';

  @override
  String get batterySettingsEntry => 'إعدادات البطارية';

  @override
  String get batteryMakerXiaomi =>
      'في شاومي: الإعدادات ثم التطبيقات ثم وقت الدواء، وفعّل التشغيل التلقائي.';

  @override
  String get batteryMakerHuawei =>
      'في هواوي: الإعدادات ثم البطارية ثم تشغيل التطبيقات، وخلّ وقت الدواء يدوي وفعّل كل الخيارات.';

  @override
  String get batteryMakerSamsung =>
      'في سامسونج: الإعدادات ثم البطارية ثم حدود الاستخدام في الخلفية، وأضف وقت الدواء للتطبيقات اللي ما تنام أبد.';

  @override
  String get batteryMakerOppo =>
      'في أوبو: الإعدادات ثم البطارية ثم وقت الدواء، وفعّل التشغيل التلقائي والنشاط في الخلفية.';

  @override
  String get batteryMakerVivo =>
      'في فيفو: الإعدادات ثم البطارية ثم استهلاك الطاقة العالي في الخلفية، وفعّله لوقت الدواء.';

  @override
  String get doseMissedNotificationBody =>
      'فيه جرعة ما تأكدت. افتح التطبيق للتفاصيل.';

  @override
  String get doseMissedChannelName => 'جرعات ما تأكدت';

  @override
  String get notificationPermissionHint =>
      'اسمح بالإشعارات عشان يوصلك تنبيه إذا فاتت جرعة.';

  @override
  String get todaySegment => 'اليوم';

  @override
  String get doseStatusTaken => 'أخذه';

  @override
  String get doseStatusPending => 'باقي';

  @override
  String get doseStatusMissed => 'فاته';

  @override
  String get doseStatusTakenLate => 'أخذه متأخر';

  @override
  String get todayEmpty => 'ما فيه أدوية اليوم';

  @override
  String get todayLoadFailed => 'ما قدرنا نجيب جرعات اليوم. حاول مرة ثانية.';

  @override
  String todayProgress(String taken, String total) {
    return '$taken من $total';
  }

  @override
  String get followerSettingsTitle => 'الإعدادات';

  @override
  String get settingsGearTooltip => 'الإعدادات';

  @override
  String get languageEntry => 'اللغة';

  @override
  String get languageDevice => 'لغة الجهاز';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageEnglish => 'English';

  @override
  String get deleteAllEntry => 'حذف بياناتي والبدء من جديد';

  @override
  String get deleteAllConfirm => 'احذف وابدأ من جديد';

  @override
  String get deleteAllParentBody =>
      'بنحذف ملف الوالد كله: الأدوية والصور والسجل، عند كل المتابعين.';

  @override
  String get deleteAllFollowerBody =>
      'بنحذف ربطك بالوالدين. إذا كنت المتابع الوحيد لوالد، نحذف بياناته كلها.';

  @override
  String get deleteAllOffline => 'ما فيه اتصال. جرّب لما يرجع النت.';

  @override
  String get deleteAllFailed => 'ما قدرنا نحذف البيانات الحين.';

  @override
  String get deleteAllStartOver =>
      'بعدها ترجع لشاشة البداية وتختار وضع الجوال من جديد.';

  @override
  String get startOverBack => 'رجوع';

  @override
  String get startOverTitle => 'ترجع لاختيار الوضع؟';

  @override
  String get startOverBody =>
      'هذا الجوال ما انربط بأحد بعد، فما راح يضيع أي شي.';

  @override
  String get startOverConfirm => 'ارجع';

  @override
  String get aboutEntry => 'عن التطبيق';

  @override
  String aboutVersion(String version) {
    return 'الإصدار $version';
  }

  @override
  String get profileDeletedNotice => 'تم حذف البيانات';
}
