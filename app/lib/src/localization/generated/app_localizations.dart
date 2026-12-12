import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In ar, this message translates to:
  /// **'وقت الدواء'**
  String get appTitle;

  /// No description provided for @modeChoiceTitle.
  ///
  /// In ar, this message translates to:
  /// **'أهلًا بك في وقت الدواء'**
  String get modeChoiceTitle;

  /// No description provided for @modeChoiceSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اختر كيف بتستخدم هذا الجوال. تقدر تغيّره بعدين من الإعدادات.'**
  String get modeChoiceSubtitle;

  /// No description provided for @modeChoiceFollower.
  ///
  /// In ar, this message translates to:
  /// **'أنا المتابع'**
  String get modeChoiceFollower;

  /// No description provided for @modeChoiceParent.
  ///
  /// In ar, this message translates to:
  /// **'هذا جهاز الوالد'**
  String get modeChoiceParent;

  /// No description provided for @modeChoiceRegistering.
  ///
  /// In ar, this message translates to:
  /// **'جاري تجهيز الجهاز'**
  String get modeChoiceRegistering;

  /// No description provided for @modeChoiceConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الاختيار'**
  String get modeChoiceConfirmTitle;

  /// No description provided for @modeChoiceConfirmFollower.
  ///
  /// In ar, this message translates to:
  /// **'بنجهّز هذا الجوال للمتابع، اللي يتابع أدوية والديه. متأكد؟'**
  String get modeChoiceConfirmFollower;

  /// No description provided for @modeChoiceConfirmParent.
  ///
  /// In ar, this message translates to:
  /// **'بنجهّز هذا الجوال للوالد، اللي ياخذ الدواء. متأكد؟'**
  String get modeChoiceConfirmParent;

  /// No description provided for @modeChoiceConfirm.
  ///
  /// In ar, this message translates to:
  /// **'نعم، كمّل'**
  String get modeChoiceConfirm;

  /// No description provided for @registrationFailed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نسجّل الجهاز. تأكد من الاتصال وحاول مرة ثانية.'**
  String get registrationFailed;

  /// No description provided for @registrationRateLimited.
  ///
  /// In ar, this message translates to:
  /// **'محاولات كثيرة من هذا الاتصال. جرّب بعد {minutes} دقيقة.'**
  String registrationRateLimited(int minutes);

  /// No description provided for @registrationRateLimitedNoWait.
  ///
  /// In ar, this message translates to:
  /// **'محاولات كثيرة من هذا الاتصال. جرّب بعد شوي.'**
  String get registrationRateLimitedNoWait;

  /// No description provided for @retry.
  ///
  /// In ar, this message translates to:
  /// **'حاول مرة ثانية'**
  String get retry;

  /// No description provided for @parentsListTitle.
  ///
  /// In ar, this message translates to:
  /// **'الوالدين'**
  String get parentsListTitle;

  /// No description provided for @parentsListEmpty.
  ///
  /// In ar, this message translates to:
  /// **'امسح الكود من جهاز الوالد عشان تبدأ'**
  String get parentsListEmpty;

  /// No description provided for @parentHomeTitle.
  ///
  /// In ar, this message translates to:
  /// **'وقت الدواء'**
  String get parentHomeTitle;

  /// No description provided for @parentHomeEmpty.
  ///
  /// In ar, this message translates to:
  /// **'ما فيه أدوية اليوم'**
  String get parentHomeEmpty;

  /// No description provided for @pageNotFound.
  ///
  /// In ar, this message translates to:
  /// **'الصفحة غير موجودة'**
  String get pageNotFound;

  /// No description provided for @qrPanelTitle.
  ///
  /// In ar, this message translates to:
  /// **'خل المتابع يمسح هذا الكود'**
  String get qrPanelTitle;

  /// No description provided for @qrPanelHint.
  ///
  /// In ar, this message translates to:
  /// **'من جوال المتابع: إضافة والد، ثم امسح الكود أو اكتب الرقم اللي تحته'**
  String get qrPanelHint;

  /// No description provided for @qrPanelCountdown.
  ///
  /// In ar, this message translates to:
  /// **'الكود يتجدد بعد {time}'**
  String qrPanelCountdown(String time);

  /// No description provided for @qrPanelFailed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نجهز الكود. تأكد من الاتصال وحاول مرة ثانية.'**
  String get qrPanelFailed;

  /// No description provided for @qrPanelSemantics.
  ///
  /// In ar, this message translates to:
  /// **'كود الربط'**
  String get qrPanelSemantics;

  /// No description provided for @qrPanelShortCodeSemantics.
  ///
  /// In ar, this message translates to:
  /// **'رقم الربط {digits}'**
  String qrPanelShortCodeSemantics(String digits);

  /// No description provided for @parentSettingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get parentSettingsTitle;

  /// No description provided for @addFollower.
  ///
  /// In ar, this message translates to:
  /// **'إضافة متابع'**
  String get addFollower;

  /// No description provided for @addParent.
  ///
  /// In ar, this message translates to:
  /// **'إضافة والد'**
  String get addParent;

  /// No description provided for @parentsListFailed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نجيب القائمة. حاول مرة ثانية.'**
  String get parentsListFailed;

  /// No description provided for @loading.
  ///
  /// In ar, this message translates to:
  /// **'جاري التحميل'**
  String get loading;

  /// No description provided for @scanTitle.
  ///
  /// In ar, this message translates to:
  /// **'امسح الكود من جهاز الوالد'**
  String get scanTitle;

  /// No description provided for @scanNotOurCode.
  ///
  /// In ar, this message translates to:
  /// **'هذا الكود مو من وقت الدواء.'**
  String get scanNotOurCode;

  /// No description provided for @scanTypeCode.
  ///
  /// In ar, this message translates to:
  /// **'اكتب الرقم بدل التصوير'**
  String get scanTypeCode;

  /// No description provided for @scanTypeCodeTitle.
  ///
  /// In ar, this message translates to:
  /// **'اكتب رقم الربط'**
  String get scanTypeCodeTitle;

  /// No description provided for @scanTypeCodeHint.
  ///
  /// In ar, this message translates to:
  /// **'الرقم المكتوب تحت الكود في جوال الوالد'**
  String get scanTypeCodeHint;

  /// No description provided for @scanTypeCodeSubmit.
  ///
  /// In ar, this message translates to:
  /// **'ربط'**
  String get scanTypeCodeSubmit;

  /// No description provided for @cameraDeniedReason.
  ///
  /// In ar, this message translates to:
  /// **'نحتاج الكاميرا عشان نمسح الكود من جهاز الوالد.'**
  String get cameraDeniedReason;

  /// No description provided for @openSettings.
  ///
  /// In ar, this message translates to:
  /// **'افتح الإعدادات'**
  String get openSettings;

  /// No description provided for @claimChoiceTitle.
  ///
  /// In ar, this message translates to:
  /// **'لمين هذا الجهاز؟'**
  String get claimChoiceTitle;

  /// No description provided for @claimNewParent.
  ///
  /// In ar, this message translates to:
  /// **'والد جديد'**
  String get claimNewParent;

  /// No description provided for @claimNewDeviceFor.
  ///
  /// In ar, this message translates to:
  /// **'جهاز جديد لـ {name}'**
  String claimNewDeviceFor(String name);

  /// No description provided for @parentNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم الوالد'**
  String get parentNameLabel;

  /// No description provided for @parentNameRequired.
  ///
  /// In ar, this message translates to:
  /// **'اكتب الاسم'**
  String get parentNameRequired;

  /// No description provided for @parentNameTooLong.
  ///
  /// In ar, this message translates to:
  /// **'الاسم أطول من ٥٠ حرف'**
  String get parentNameTooLong;

  /// No description provided for @save.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get save;

  /// No description provided for @pairingCodeInvalid.
  ///
  /// In ar, this message translates to:
  /// **'الكود انتهى. اطلب من جهاز الوالد كود جديد.'**
  String get pairingCodeInvalid;

  /// No description provided for @pairingFailed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نكمل الربط. تأكد من الاتصال وحاول مرة ثانية.'**
  String get pairingFailed;

  /// No description provided for @pairingLinked.
  ///
  /// In ar, this message translates to:
  /// **'تم ربطك بـ {name}'**
  String pairingLinked(String name);

  /// No description provided for @deviceReplacedNotice.
  ///
  /// In ar, this message translates to:
  /// **'تم نقل البيانات لجهاز ثاني'**
  String get deviceReplacedNotice;

  /// No description provided for @unlinkParent.
  ///
  /// In ar, this message translates to:
  /// **'إزالة من قائمتي'**
  String get unlinkParent;

  /// No description provided for @unlinkConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'إزالة {name} من قائمتك؟'**
  String unlinkConfirmTitle(String name);

  /// No description provided for @unlinkConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'بياناته تبقى محفوظة، وتقدر ترجع تربطه بمسح الكود من جهازه.'**
  String get unlinkConfirmBody;

  /// No description provided for @cancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancel;

  /// No description provided for @unlinkFailed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نشيله من القائمة. حاول مرة ثانية.'**
  String get unlinkFailed;

  /// No description provided for @moreActions.
  ///
  /// In ar, this message translates to:
  /// **'خيارات'**
  String get moreActions;

  /// No description provided for @medicinesTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأدوية'**
  String get medicinesTitle;

  /// No description provided for @medicinesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'ما فيه أدوية للحين'**
  String get medicinesEmpty;

  /// No description provided for @addMedicine.
  ///
  /// In ar, this message translates to:
  /// **'إضافة دواء'**
  String get addMedicine;

  /// No description provided for @medicinesLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نجيب الأدوية. حاول مرة ثانية.'**
  String get medicinesLoadFailed;

  /// No description provided for @medicineFormNewTitle.
  ///
  /// In ar, this message translates to:
  /// **'دواء جديد'**
  String get medicineFormNewTitle;

  /// No description provided for @medicineFormEditTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الدواء'**
  String get medicineFormEditTitle;

  /// No description provided for @medicineNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم الدواء'**
  String get medicineNameLabel;

  /// No description provided for @medicineDoseLabel.
  ///
  /// In ar, this message translates to:
  /// **'الجرعة'**
  String get medicineDoseLabel;

  /// No description provided for @medicineDoseHint.
  ///
  /// In ar, this message translates to:
  /// **'مثلاً: حبة واحدة'**
  String get medicineDoseHint;

  /// No description provided for @medicineTimesLabel.
  ///
  /// In ar, this message translates to:
  /// **'أوقات الجرعات'**
  String get medicineTimesLabel;

  /// No description provided for @addDoseTime.
  ///
  /// In ar, this message translates to:
  /// **'إضافة وقت'**
  String get addDoseTime;

  /// No description provided for @foodRelationLabel.
  ///
  /// In ar, this message translates to:
  /// **'مع الأكل'**
  String get foodRelationLabel;

  /// No description provided for @foodBefore.
  ///
  /// In ar, this message translates to:
  /// **'قبل الأكل'**
  String get foodBefore;

  /// No description provided for @foodAfter.
  ///
  /// In ar, this message translates to:
  /// **'بعد الأكل'**
  String get foodAfter;

  /// No description provided for @foodAny.
  ///
  /// In ar, this message translates to:
  /// **'غير مهم'**
  String get foodAny;

  /// No description provided for @startDateLabel.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ البداية'**
  String get startDateLabel;

  /// No description provided for @endDateLabel.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ النهاية (اختياري)'**
  String get endDateLabel;

  /// No description provided for @fieldRequired.
  ///
  /// In ar, this message translates to:
  /// **'هذا الحقل مطلوب'**
  String get fieldRequired;

  /// No description provided for @fieldTooLong.
  ///
  /// In ar, this message translates to:
  /// **'أطول من ١٠٠ حرف'**
  String get fieldTooLong;

  /// No description provided for @timesRequired.
  ///
  /// In ar, this message translates to:
  /// **'أضف وقت واحد على الأقل'**
  String get timesRequired;

  /// No description provided for @timesTooMany.
  ///
  /// In ar, this message translates to:
  /// **'الحد ١٢ وقت'**
  String get timesTooMany;

  /// No description provided for @timesDuplicate.
  ///
  /// In ar, this message translates to:
  /// **'هذا الوقت مكرر'**
  String get timesDuplicate;

  /// No description provided for @endBeforeStart.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ النهاية قبل البداية'**
  String get endBeforeStart;

  /// No description provided for @medicineSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نحفظ الدواء. تأكد من الاتصال وحاول مرة ثانية.'**
  String get medicineSaveFailed;

  /// No description provided for @removeDoseTime.
  ///
  /// In ar, this message translates to:
  /// **'حذف الوقت'**
  String get removeDoseTime;

  /// No description provided for @medicinePhotoPlaceholder.
  ///
  /// In ar, this message translates to:
  /// **'بدون صورة'**
  String get medicinePhotoPlaceholder;

  /// No description provided for @listSeparator.
  ///
  /// In ar, this message translates to:
  /// **'، '**
  String get listSeparator;

  /// No description provided for @photoFieldLabel.
  ///
  /// In ar, this message translates to:
  /// **'صورة علبة الدواء'**
  String get photoFieldLabel;

  /// No description provided for @photoAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة صورة'**
  String get photoAdd;

  /// No description provided for @photoChange.
  ///
  /// In ar, this message translates to:
  /// **'تغيير الصورة'**
  String get photoChange;

  /// No description provided for @photoFromCamera.
  ///
  /// In ar, this message translates to:
  /// **'تصوير'**
  String get photoFromCamera;

  /// No description provided for @photoFromGallery.
  ///
  /// In ar, this message translates to:
  /// **'من المعرض'**
  String get photoFromGallery;

  /// No description provided for @photoCameraDeniedReason.
  ///
  /// In ar, this message translates to:
  /// **'نحتاج الكاميرا عشان تصوّر علبة الدواء.'**
  String get photoCameraDeniedReason;

  /// No description provided for @photoUnreadable.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نقرأ الصورة. جرّب صورة ثانية.'**
  String get photoUnreadable;

  /// No description provided for @photoUploadFailed.
  ///
  /// In ar, this message translates to:
  /// **'انحفظ الدواء، بس ما قدرنا نرفع الصورة. حاول مرة ثانية.'**
  String get photoUploadFailed;

  /// No description provided for @medicinePhotoLabel.
  ///
  /// In ar, this message translates to:
  /// **'صورة الدواء'**
  String get medicinePhotoLabel;

  /// No description provided for @medicinePause.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف مؤقت'**
  String get medicinePause;

  /// No description provided for @medicineResume.
  ///
  /// In ar, this message translates to:
  /// **'استئناف'**
  String get medicineResume;

  /// No description provided for @medicinePausedBadge.
  ///
  /// In ar, this message translates to:
  /// **'موقوف'**
  String get medicinePausedBadge;

  /// No description provided for @deleteMedicine.
  ///
  /// In ar, this message translates to:
  /// **'احذف الدواء'**
  String get deleteMedicine;

  /// No description provided for @deleteMedicineConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحذف {name}؟'**
  String deleteMedicineConfirmTitle(String name);

  /// No description provided for @deleteMedicineConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'ينشال الدواء من جدول الوالد، وما تقدر ترجعه.'**
  String get deleteMedicineConfirmBody;

  /// No description provided for @offlineBanner.
  ///
  /// In ar, this message translates to:
  /// **'ما فيه اتصال'**
  String get offlineBanner;

  /// No description provided for @offlineEditBlocked.
  ///
  /// In ar, this message translates to:
  /// **'ما فيه اتصال. الحفظ والتعديل يحتاجون إنترنت.'**
  String get offlineEditBlocked;

  /// No description provided for @medicineActionFailed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نكمل. تأكد من الاتصال وحاول مرة ثانية.'**
  String get medicineActionFailed;

  /// No description provided for @alarmNotificationTitle.
  ///
  /// In ar, this message translates to:
  /// **'وقت الدواء'**
  String get alarmNotificationTitle;

  /// No description provided for @alarmConfirm.
  ///
  /// In ar, this message translates to:
  /// **'أخذته ✓'**
  String get alarmConfirm;

  /// No description provided for @alarmSnooze.
  ///
  /// In ar, this message translates to:
  /// **'أذكرني بعد شوي'**
  String get alarmSnooze;

  /// No description provided for @alarmDone.
  ///
  /// In ar, this message translates to:
  /// **'تم ✓'**
  String get alarmDone;

  /// No description provided for @alarmAnnounce.
  ///
  /// In ar, this message translates to:
  /// **'وقت الدواء: {name}، {dose}'**
  String alarmAnnounce(String name, String dose);

  /// No description provided for @permissionStepTitle.
  ///
  /// In ar, this message translates to:
  /// **'نحتاج إذنك عشان المنبه يرن'**
  String get permissionStepTitle;

  /// No description provided for @permissionNotificationReason.
  ///
  /// In ar, this message translates to:
  /// **'عشان يطلع لك تنبيه وقت الدواء.'**
  String get permissionNotificationReason;

  /// No description provided for @permissionAlarmReason.
  ///
  /// In ar, this message translates to:
  /// **'عشان المنبه يرن في وقته بالضبط.'**
  String get permissionAlarmReason;

  /// No description provided for @permissionFullScreenReason.
  ///
  /// In ar, this message translates to:
  /// **'عشان المنبه يطلع على الشاشة كاملة.'**
  String get permissionFullScreenReason;

  /// No description provided for @permissionAllow.
  ///
  /// In ar, this message translates to:
  /// **'اسمح'**
  String get permissionAllow;

  /// No description provided for @nextDose.
  ///
  /// In ar, this message translates to:
  /// **'الدواء الجاي: {time} — {names}'**
  String nextDose(String time, String names);

  /// No description provided for @nextDoseTomorrow.
  ///
  /// In ar, this message translates to:
  /// **'بكرة'**
  String get nextDoseTomorrow;

  /// No description provided for @parentHomeRemainingTitle.
  ///
  /// In ar, this message translates to:
  /// **'باقي أدوية اليوم'**
  String get parentHomeRemainingTitle;

  /// No description provided for @parentHomeLateHint.
  ///
  /// In ar, this message translates to:
  /// **'فات وقته، اضغط إذا أخذته'**
  String get parentHomeLateHint;

  /// No description provided for @batteryGuidanceTitle.
  ///
  /// In ar, this message translates to:
  /// **'خلّ المنبه يرن دايم'**
  String get batteryGuidanceTitle;

  /// No description provided for @batteryExemptionStep.
  ///
  /// In ar, this message translates to:
  /// **'اسمح للتطبيق يشتغل بدون توفير البطارية'**
  String get batteryExemptionStep;

  /// No description provided for @batterySettingsStep.
  ///
  /// In ar, this message translates to:
  /// **'افتح إعدادات التطبيق'**
  String get batterySettingsStep;

  /// No description provided for @batteryStepDoneLabel.
  ///
  /// In ar, this message translates to:
  /// **'تمت هالخطوة'**
  String get batteryStepDoneLabel;

  /// No description provided for @batteryDone.
  ///
  /// In ar, this message translates to:
  /// **'تم'**
  String get batteryDone;

  /// No description provided for @batterySettingsEntry.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات البطارية'**
  String get batterySettingsEntry;

  /// No description provided for @batteryMakerXiaomi.
  ///
  /// In ar, this message translates to:
  /// **'في شاومي: الإعدادات ثم التطبيقات ثم وقت الدواء، وفعّل التشغيل التلقائي.'**
  String get batteryMakerXiaomi;

  /// No description provided for @batteryMakerHuawei.
  ///
  /// In ar, this message translates to:
  /// **'في هواوي: الإعدادات ثم البطارية ثم تشغيل التطبيقات، وخلّ وقت الدواء يدوي وفعّل كل الخيارات.'**
  String get batteryMakerHuawei;

  /// No description provided for @batteryMakerSamsung.
  ///
  /// In ar, this message translates to:
  /// **'في سامسونج: الإعدادات ثم البطارية ثم حدود الاستخدام في الخلفية، وأضف وقت الدواء للتطبيقات اللي ما تنام أبد.'**
  String get batteryMakerSamsung;

  /// No description provided for @batteryMakerOppo.
  ///
  /// In ar, this message translates to:
  /// **'في أوبو: الإعدادات ثم البطارية ثم وقت الدواء، وفعّل التشغيل التلقائي والنشاط في الخلفية.'**
  String get batteryMakerOppo;

  /// No description provided for @batteryMakerVivo.
  ///
  /// In ar, this message translates to:
  /// **'في فيفو: الإعدادات ثم البطارية ثم استهلاك الطاقة العالي في الخلفية، وفعّله لوقت الدواء.'**
  String get batteryMakerVivo;

  /// No description provided for @doseMissedNotificationBody.
  ///
  /// In ar, this message translates to:
  /// **'فيه جرعة ما تأكدت. افتح التطبيق للتفاصيل.'**
  String get doseMissedNotificationBody;

  /// No description provided for @doseMissedChannelName.
  ///
  /// In ar, this message translates to:
  /// **'جرعات ما تأكدت'**
  String get doseMissedChannelName;

  /// No description provided for @notificationPermissionHint.
  ///
  /// In ar, this message translates to:
  /// **'اسمح بالإشعارات عشان يوصلك تنبيه إذا فاتت جرعة.'**
  String get notificationPermissionHint;

  /// No description provided for @todaySegment.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get todaySegment;

  /// No description provided for @doseStatusTaken.
  ///
  /// In ar, this message translates to:
  /// **'أخذه'**
  String get doseStatusTaken;

  /// No description provided for @doseStatusPending.
  ///
  /// In ar, this message translates to:
  /// **'باقي'**
  String get doseStatusPending;

  /// No description provided for @doseStatusMissed.
  ///
  /// In ar, this message translates to:
  /// **'فاته'**
  String get doseStatusMissed;

  /// No description provided for @doseStatusTakenLate.
  ///
  /// In ar, this message translates to:
  /// **'أخذه متأخر'**
  String get doseStatusTakenLate;

  /// No description provided for @todayEmpty.
  ///
  /// In ar, this message translates to:
  /// **'ما فيه أدوية اليوم'**
  String get todayEmpty;

  /// No description provided for @todayLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نجيب جرعات اليوم. حاول مرة ثانية.'**
  String get todayLoadFailed;

  /// No description provided for @todayProgress.
  ///
  /// In ar, this message translates to:
  /// **'{taken} من {total}'**
  String todayProgress(String taken, String total);

  /// No description provided for @followerSettingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get followerSettingsTitle;

  /// No description provided for @settingsGearTooltip.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get settingsGearTooltip;

  /// No description provided for @languageEntry.
  ///
  /// In ar, this message translates to:
  /// **'اللغة'**
  String get languageEntry;

  /// No description provided for @languageDevice.
  ///
  /// In ar, this message translates to:
  /// **'لغة الجهاز'**
  String get languageDevice;

  /// No description provided for @languageArabic.
  ///
  /// In ar, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// No description provided for @languageEnglish.
  ///
  /// In ar, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @deleteAllEntry.
  ///
  /// In ar, this message translates to:
  /// **'حذف بياناتي والبدء من جديد'**
  String get deleteAllEntry;

  /// No description provided for @deleteAllConfirm.
  ///
  /// In ar, this message translates to:
  /// **'احذف وابدأ من جديد'**
  String get deleteAllConfirm;

  /// No description provided for @deleteAllParentBody.
  ///
  /// In ar, this message translates to:
  /// **'بنحذف ملف الوالد كله: الأدوية والصور والسجل، عند كل المتابعين.'**
  String get deleteAllParentBody;

  /// No description provided for @deleteAllFollowerBody.
  ///
  /// In ar, this message translates to:
  /// **'بنحذف ربطك بالوالدين. إذا كنت المتابع الوحيد لوالد، نحذف بياناته كلها.'**
  String get deleteAllFollowerBody;

  /// No description provided for @deleteAllOffline.
  ///
  /// In ar, this message translates to:
  /// **'ما فيه اتصال. جرّب لما يرجع النت.'**
  String get deleteAllOffline;

  /// No description provided for @deleteAllFailed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نحذف البيانات الحين.'**
  String get deleteAllFailed;

  /// No description provided for @deleteAllStartOver.
  ///
  /// In ar, this message translates to:
  /// **'بعدها ترجع لشاشة البداية وتختار وضع الجوال من جديد.'**
  String get deleteAllStartOver;

  /// No description provided for @startOverBack.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get startOverBack;

  /// No description provided for @startOverTitle.
  ///
  /// In ar, this message translates to:
  /// **'ترجع لاختيار الوضع؟'**
  String get startOverTitle;

  /// No description provided for @startOverBody.
  ///
  /// In ar, this message translates to:
  /// **'هذا الجوال ما انربط بأحد بعد، فما راح يضيع أي شي.'**
  String get startOverBody;

  /// No description provided for @startOverConfirm.
  ///
  /// In ar, this message translates to:
  /// **'ارجع'**
  String get startOverConfirm;

  /// No description provided for @aboutEntry.
  ///
  /// In ar, this message translates to:
  /// **'عن التطبيق'**
  String get aboutEntry;

  /// No description provided for @aboutVersion.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار {version}'**
  String aboutVersion(String version);

  /// No description provided for @profileDeletedNotice.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف البيانات'**
  String get profileDeletedNotice;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
