// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Dawa Time';

  @override
  String get modeChoiceTitle => 'Welcome to Dawa Time';

  @override
  String get modeChoiceSubtitle =>
      'Choose how this phone will be used. You can change it later in Settings.';

  @override
  String get modeChoiceFollower => 'I\'m the follower';

  @override
  String get modeChoiceParent => 'This is the parent\'s phone';

  @override
  String get modeChoiceRegistering => 'Setting up this phone';

  @override
  String get modeChoiceConfirmTitle => 'Confirm your choice';

  @override
  String get modeChoiceConfirmFollower =>
      'We\'ll set up this phone for the follower, who keeps track of their parents\' medicine. Continue?';

  @override
  String get modeChoiceConfirmParent =>
      'We\'ll set up this phone for the parent, who takes the medicine. Continue?';

  @override
  String get modeChoiceConfirm => 'Yes, continue';

  @override
  String get registrationFailed =>
      'We couldn\'t register this phone. Check your connection and try again.';

  @override
  String registrationRateLimited(int minutes) {
    return 'Too many attempts from this connection. Try again in $minutes min.';
  }

  @override
  String get registrationRateLimitedNoWait =>
      'Too many attempts from this connection. Try again in a little while.';

  @override
  String get retry => 'Try again';

  @override
  String get parentsListTitle => 'Parents';

  @override
  String get parentsListEmpty =>
      'Scan the code on the parent\'s phone to start';

  @override
  String get parentHomeTitle => 'Dawa Time';

  @override
  String get parentHomeEmpty => 'No medicines today';

  @override
  String get pageNotFound => 'Page not found';

  @override
  String get qrPanelTitle => 'Let the follower scan this code';

  @override
  String get qrPanelHint =>
      'On the follower\'s phone: Add parent, then scan the code or type the number under it';

  @override
  String qrPanelCountdown(String time) {
    return 'The code refreshes in $time';
  }

  @override
  String get qrPanelFailed =>
      'We couldn\'t prepare the code. Check your connection and try again.';

  @override
  String get qrPanelSemantics => 'Pairing code';

  @override
  String qrPanelShortCodeSemantics(String digits) {
    return 'Pairing number $digits';
  }

  @override
  String get parentSettingsTitle => 'Settings';

  @override
  String get addFollower => 'Add follower';

  @override
  String get addParent => 'Add parent';

  @override
  String get parentsListFailed => 'We couldn\'t load the list. Try again.';

  @override
  String get loading => 'Loading';

  @override
  String get scanTitle => 'Scan the code on the parent\'s phone';

  @override
  String get scanNotOurCode => 'This code is not from Dawa Time.';

  @override
  String get scanTypeCode => 'Type the number instead';

  @override
  String get scanTypeCodeTitle => 'Type the pairing number';

  @override
  String get scanTypeCodeHint =>
      'The number under the code on the parent\'s phone';

  @override
  String get scanTypeCodeSubmit => 'Pair';

  @override
  String get cameraDeniedReason =>
      'We need the camera to scan the code on the parent\'s phone.';

  @override
  String get openSettings => 'Open settings';

  @override
  String get claimChoiceTitle => 'Whose phone is this?';

  @override
  String get claimNewParent => 'New parent';

  @override
  String claimNewDeviceFor(String name) {
    return 'New phone for $name';
  }

  @override
  String get parentNameLabel => 'Parent\'s name';

  @override
  String get parentNameRequired => 'Enter the name';

  @override
  String get parentNameTooLong => 'The name is longer than 50 characters';

  @override
  String get save => 'Save';

  @override
  String get pairingCodeInvalid =>
      'The code has expired. Ask the parent\'s phone for a new code.';

  @override
  String get pairingFailed =>
      'We couldn\'t finish linking. Check your connection and try again.';

  @override
  String pairingLinked(String name) {
    return 'You\'re linked to $name';
  }

  @override
  String get deviceReplacedNotice => 'Your data moved to another phone';

  @override
  String get unlinkParent => 'Remove from my list';

  @override
  String unlinkConfirmTitle(String name) {
    return 'Remove $name from your list?';
  }

  @override
  String get unlinkConfirmBody =>
      'Their data stays saved. You can link again by scanning the code on their phone.';

  @override
  String get cancel => 'Cancel';

  @override
  String get unlinkFailed =>
      'We couldn\'t remove them from the list. Try again.';

  @override
  String get moreActions => 'More options';

  @override
  String get medicinesTitle => 'Medicines';

  @override
  String get medicinesEmpty => 'No medicines yet';

  @override
  String get addMedicine => 'Add medicine';

  @override
  String get medicinesLoadFailed =>
      'We couldn\'t load the medicines. Please try again.';

  @override
  String get medicineFormNewTitle => 'New medicine';

  @override
  String get medicineFormEditTitle => 'Edit medicine';

  @override
  String get medicineNameLabel => 'Medicine name';

  @override
  String get medicineDoseLabel => 'Dose';

  @override
  String get medicineDoseHint => 'e.g. one tablet';

  @override
  String get medicineTimesLabel => 'Dose times';

  @override
  String get addDoseTime => 'Add time';

  @override
  String get foodRelationLabel => 'With food';

  @override
  String get foodBefore => 'Before food';

  @override
  String get foodAfter => 'After food';

  @override
  String get foodAny => 'Doesn\'t matter';

  @override
  String get startDateLabel => 'Start date';

  @override
  String get endDateLabel => 'End date (optional)';

  @override
  String get fieldRequired => 'This field is required';

  @override
  String get fieldTooLong => 'Longer than 100 characters';

  @override
  String get timesRequired => 'Add at least one time';

  @override
  String get timesTooMany => '12 times at most';

  @override
  String get timesDuplicate => 'This time is repeated';

  @override
  String get endBeforeStart => 'The end date is before the start date';

  @override
  String get medicineSaveFailed =>
      'We couldn\'t save the medicine. Check the connection and try again.';

  @override
  String get removeDoseTime => 'Remove time';

  @override
  String get medicinePhotoPlaceholder => 'No photo';

  @override
  String get listSeparator => ', ';

  @override
  String get photoFieldLabel => 'Medicine box photo';

  @override
  String get photoAdd => 'Add photo';

  @override
  String get photoChange => 'Change photo';

  @override
  String get photoFromCamera => 'Take photo';

  @override
  String get photoFromGallery => 'From gallery';

  @override
  String get photoCameraDeniedReason =>
      'We need the camera to photograph the medicine box.';

  @override
  String get photoUnreadable => 'We couldn\'t read the photo. Try another one.';

  @override
  String get photoUploadFailed =>
      'The medicine was saved, but we couldn\'t upload the photo. Try again.';

  @override
  String get medicinePhotoLabel => 'Medicine photo';

  @override
  String get medicinePause => 'Pause';

  @override
  String get medicineResume => 'Resume';

  @override
  String get medicinePausedBadge => 'Paused';

  @override
  String get deleteMedicine => 'Delete medicine';

  @override
  String deleteMedicineConfirmTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get deleteMedicineConfirmBody =>
      'The medicine leaves the parent\'s schedule, and you can\'t bring it back.';

  @override
  String get offlineBanner => 'No connection';

  @override
  String get offlineEditBlocked =>
      'No connection. Saving and editing need the internet.';

  @override
  String get medicineActionFailed =>
      'We couldn\'t finish that. Check the connection and try again.';

  @override
  String get alarmNotificationTitle => 'Medicine time';

  @override
  String get alarmConfirm => 'I took it ✓';

  @override
  String get alarmSnooze => 'Remind me later';

  @override
  String get alarmDone => 'Done ✓';

  @override
  String alarmAnnounce(String name, String dose) {
    return 'Medicine time: $name, $dose';
  }

  @override
  String get permissionStepTitle =>
      'We need your permission so the alarm can ring';

  @override
  String get permissionNotificationReason =>
      'So you get a notice when it is medicine time.';

  @override
  String get permissionAlarmReason => 'So the alarm rings exactly on time.';

  @override
  String get permissionFullScreenReason =>
      'So the alarm shows on the full screen.';

  @override
  String get permissionAllow => 'Allow';

  @override
  String nextDose(String time, String names) {
    return 'Next dose: $time — $names';
  }

  @override
  String get nextDoseTomorrow => 'Tomorrow';

  @override
  String get parentHomeRemainingTitle => 'Rest of today';

  @override
  String get parentHomeLateHint => 'Past its time, tap if you took it';

  @override
  String get batteryGuidanceTitle => 'Keep the alarm ringing';

  @override
  String get batteryExemptionStep => 'Let the app run without battery saving';

  @override
  String get batterySettingsStep => 'Open the app settings';

  @override
  String get batteryStepDoneLabel => 'Step done';

  @override
  String get batteryDone => 'Done';

  @override
  String get batterySettingsEntry => 'Battery settings';

  @override
  String get batteryMakerXiaomi =>
      'On Xiaomi: Settings, Apps, this app, then turn on Autostart.';

  @override
  String get batteryMakerHuawei =>
      'On Huawei: Settings, Battery, App launch, set this app to manual and turn everything on.';

  @override
  String get batteryMakerSamsung =>
      'On Samsung: Settings, Battery, Background usage limits, add this app to Never sleeping apps.';

  @override
  String get batteryMakerOppo =>
      'On Oppo: Settings, Battery, this app, allow auto launch and background activity.';

  @override
  String get batteryMakerVivo =>
      'On Vivo: Settings, Battery, High background power use, turn it on for this app.';

  @override
  String get doseMissedNotificationBody =>
      'A dose was not confirmed. Open the app for details.';

  @override
  String get doseMissedChannelName => 'Unconfirmed doses';

  @override
  String get notificationPermissionHint =>
      'Allow notifications so you hear when a dose is missed.';

  @override
  String get todaySegment => 'Today';

  @override
  String get doseStatusTaken => 'Taken';

  @override
  String get doseStatusPending => 'Pending';

  @override
  String get doseStatusMissed => 'Missed';

  @override
  String get doseStatusTakenLate => 'Taken late';

  @override
  String get todayEmpty => 'No doses today';

  @override
  String get todayLoadFailed => 'We couldn\'t load today\'s doses. Try again.';

  @override
  String todayProgress(String taken, String total) {
    return '$taken of $total';
  }

  @override
  String get followerSettingsTitle => 'Settings';

  @override
  String get settingsGearTooltip => 'Settings';

  @override
  String get languageEntry => 'Language';

  @override
  String get languageDevice => 'Device language';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageEnglish => 'English';

  @override
  String get deleteAllEntry => 'Delete my data and start over';

  @override
  String get deleteAllConfirm => 'Delete and start over';

  @override
  String get deleteAllParentBody =>
      'We will delete the whole parent profile: medicines, photos and history, for every follower.';

  @override
  String get deleteAllFollowerBody =>
      'We will delete your links to parents. If you are a parent\'s only follower, we delete all of their data.';

  @override
  String get deleteAllOffline =>
      'No connection. Try again when you are back online.';

  @override
  String get deleteAllFailed => 'We could not delete the data right now.';

  @override
  String get deleteAllStartOver =>
      'Then you\'ll go back to the start screen to choose this phone\'s mode again.';

  @override
  String get startOverBack => 'Back';

  @override
  String get startOverTitle => 'Go back to choosing the mode?';

  @override
  String get startOverBody =>
      'This phone isn\'t paired with anyone yet, so nothing will be lost.';

  @override
  String get startOverConfirm => 'Go back';

  @override
  String get aboutEntry => 'About';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get profileDeletedNotice => 'The data was deleted.';
}
