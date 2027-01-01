// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Tamil (`ta`).
class AppLocalizationsTa extends AppLocalizations {
  AppLocalizationsTa([String locale = 'ta']) : super(locale);

  @override
  String get commonCancel => 'ரத்து செய்';

  @override
  String get commonRetry => 'மீண்டும் முயல்';

  @override
  String get commonTryAgain => 'மீண்டும் முயலவும்';

  @override
  String get commonContinue => 'தொடரவும்';

  @override
  String get commonBack => 'பின் செல்';

  @override
  String get commonClose => 'மூடு';

  @override
  String get commonCopy => 'நகலெடு';

  @override
  String get commonAdd => 'சேர்';

  @override
  String get commonClear => 'அழி';

  @override
  String get commonView => 'பார்';

  @override
  String get commonSearch => 'தேடு';

  @override
  String get commonSearchHint => 'தேடு…';

  @override
  String get commonAll => 'அனைத்தும்';

  @override
  String get commonActive => 'செயலில்';

  @override
  String get commonInactive => 'செயலற்றது';

  @override
  String get commonExpired => 'காலாவதியானது';

  @override
  String get commonSuspended => 'இடைநிறுத்தப்பட்டது';

  @override
  String get commonTotal => 'மொத்தம்';

  @override
  String get commonToday => 'இன்று';

  @override
  String get commonThisWeek => 'இந்த வாரம்';

  @override
  String get commonThisMonth => 'இந்த மாதம்';

  @override
  String get commonDayStreak => 'தொடர் நாட்கள்';

  @override
  String get commonMember => 'உறுப்பினர்';

  @override
  String get commonMembers => 'உறுப்பினர்கள்';

  @override
  String get commonTrainer => 'பயிற்சியாளர்';

  @override
  String get commonTrainers => 'பயிற்சியாளர்கள்';

  @override
  String get commonOwner => 'உரிமையாளர்';

  @override
  String get commonStaff => 'ஊழியர்';

  @override
  String get commonUser => 'பயனர்';

  @override
  String get commonAttendance => 'வருகைப் பதிவு';

  @override
  String get commonPayments => 'கட்டணங்கள்';

  @override
  String get commonPayment => 'கட்டணம்';

  @override
  String get commonMembership => 'மெம்பர்ஷிப்';

  @override
  String get commonNotifications => 'அறிவிப்புகள்';

  @override
  String get commonSettings => 'அமைப்புகள்';

  @override
  String get commonProfile => 'சுயவிவரம்';

  @override
  String get commonMore => 'மேலும்';

  @override
  String get commonHome => 'முகப்பு';

  @override
  String get commonFinance => 'நிதி';

  @override
  String get commonFrontDesk => 'வரவேற்பு மேசை';

  @override
  String get commonSignOut => 'வெளியேறு';

  @override
  String get commonEmail => 'மின்னஞ்சல்';

  @override
  String get commonPassword => 'கடவுச்சொல்';

  @override
  String get commonMobileNumber => 'மொபைல் எண்';

  @override
  String get commonEmailHint => 'name@example.com';

  @override
  String get commonAtLeast8Chars => 'குறைந்தது 8 எழுத்துகள்';

  @override
  String get commonUseAtLeast8Chars =>
      'குறைந்தது 8 எழுத்துகளைப் பயன்படுத்தவும்';

  @override
  String get commonEnterValidEmail => 'சரியான மின்னஞ்சல் முகவரியை உள்ளிடவும்';

  @override
  String get commonEnterValidMobile => 'சரியான மொபைல் எண்ணை உள்ளிடவும்';

  @override
  String get commonCheckConnection =>
      'இணைய இணைப்பைச் சரிபார்த்து மீண்டும் முயலவும்.';

  @override
  String get commonSomethingWentWrong => 'ஏதோ தவறு நடந்தது. மீண்டும் முயலவும்.';

  @override
  String get commonInTheGymNow => 'இப்போது உள்ளே';

  @override
  String get commonNoOneCheckedIn => 'இப்போது யாரும் செக்-இன் செய்யவில்லை.';

  @override
  String get commonCheckIn => 'செக்-இன்';

  @override
  String get commonCheckOut => 'செக்-அவுட்';

  @override
  String get commonCash => 'ரொக்கம்';

  @override
  String get commonCard => 'கார்டு';

  @override
  String get commonNetBanking => 'நெட் பேங்கிங்';

  @override
  String get commonCheque => 'காசோலை';

  @override
  String get commonOther => 'மற்றவை';

  @override
  String commonMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count மாதங்கள்',
      one: '1 மாதம்',
    );
    return '$_temp0';
  }

  @override
  String commonDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count நாட்கள் மீதம்',
      one: '1 நாள் மீதம்',
    );
    return '$_temp0';
  }

  @override
  String commonErrorWithDetail(String detail) {
    return 'பிழை: $detail';
  }

  @override
  String get commonLinkCopied => 'இணைப்பு நகலெடுக்கப்பட்டது: https://repsi.app';

  @override
  String get commonLanguage => 'மொழி';

  @override
  String get appTagline => 'உடற்பயிற்சி, சிறப்பாக.';

  @override
  String get errorTimeout =>
      'இணைப்பு நேரம் கடந்தது. உங்கள் இணைய இணைப்பைச் சரிபார்க்கவும்.';

  @override
  String get errorNoConnection =>
      'Repsi-உடன் இணைக்க முடியவில்லை. இணைய இணைப்பு அல்லது சர்வர் நிலையைச் சரிபார்க்கவும்.';

  @override
  String get errorValidation => 'சரிபார்ப்புப் பிழை ஏற்பட்டது.';

  @override
  String get errorGeneric => 'ஒரு பிழை ஏற்பட்டது';

  @override
  String get errorBadRequest => 'கோரிக்கை விவரங்கள் தவறானவை.';

  @override
  String get errorInvalidCredentials => 'மின்னஞ்சல் அல்லது கடவுச்சொல் தவறானது.';

  @override
  String get errorSessionExpired =>
      'உங்கள் அமர்வு காலாவதியானது. மீண்டும் உள்நுழையவும்.';

  @override
  String get errorForbidden => 'இந்த ஜிம்மை அணுக உங்களுக்கு அனுமதி இல்லை.';

  @override
  String get errorNotFound => 'கணக்கு அல்லது ஜிம் கிடைக்கவில்லை.';

  @override
  String get errorRequestTimeout =>
      'கோரிக்கை நேரம் கடந்தது. மீண்டும் முயலவும்.';

  @override
  String get errorConflict => 'இந்த விவரங்களுடன் ஏற்கனவே ஒரு கணக்கு உள்ளது.';

  @override
  String get errorCheckInputs =>
      'நீங்கள் உள்ளிட்டவற்றைச் சரிபார்த்து மீண்டும் முயலவும்.';

  @override
  String get errorTooManyAttempts =>
      'பல முறை முயற்சித்துவிட்டீர்கள். சிறிது நேரம் கழித்து முயலவும்.';

  @override
  String get errorServerUnavailable => 'Repsi தற்காலிகமாகக் கிடைக்கவில்லை.';

  @override
  String get errorUnknown =>
      'கோரிக்கையைச் செயல்படுத்த முடியவில்லை. மீண்டும் முயலவும்.';

  @override
  String get errorLoadAttendance => 'வருகைப் பதிவை ஏற்ற முடியவில்லை';

  @override
  String get authNoSession =>
      'உள்நுழைவு அமர்வை உருவாக்கவில்லை. மீண்டும் முயலவும்.';

  @override
  String get authSignInFailed =>
      'உள்நுழைய முடியவில்லை. உங்கள் விவரங்களைச் சரிபார்க்கவும்.';

  @override
  String get authGoogleNoToken =>
      'Google உள்நுழைவு டோக்கனை வழங்கவில்லை. மீண்டும் முயலவும்.';

  @override
  String get authGoogleFailed =>
      'Google மூலம் உள்நுழைவு தோல்வியடைந்தது. மீண்டும் முயலவும் அல்லது மின்னஞ்சல், கடவுச்சொல்லைப் பயன்படுத்தவும்.';

  @override
  String get authCreateAccountFailed =>
      'உங்கள் கணக்கை உருவாக்க முடியவில்லை. மீண்டும் முயலவும்.';

  @override
  String get authRegistrationFailed =>
      'பதிவு தோல்வியடைந்தது. மீண்டும் முயலவும்.';

  @override
  String get authDeleteFailed =>
      'உங்கள் கணக்கை நீக்க முடியவில்லை. மீண்டும் முயலவும்.';

  @override
  String get authVerificationIncomplete =>
      'சரிபார்ப்பு முடியவில்லை. புதிய குறியீட்டைக் கோரவும்.';

  @override
  String get errorLoadDashboard => 'டாஷ்போர்டு விவரங்களை ஏற்ற முடியவில்லை';

  @override
  String get healthPermissionDenied =>
      'அனுமதி வழங்கப்படவில்லை. போனின் ஹெல்த் அமைப்புகளில் அனுமதிக்கலாம்.';

  @override
  String get healthConnectFailed =>
      'போனின் ஹெல்த் தரவுடன் இணைக்க முடியவில்லை. மீண்டும் முயலவும்.';

  @override
  String get healthReadFailed =>
      'போனிலிருந்து உங்கள் செயல்பாட்டைப் படிக்க முடியவில்லை.';

  @override
  String get errorLoadMembers => 'உறுப்பினர்களை ஏற்ற முடியவில்லை';

  @override
  String get errorLoadNotifications =>
      'அறிவிப்புகளை ஏற்ற முடியவில்லை. மீண்டும் முயல கீழே இழுக்கவும்.';

  @override
  String get notificationFallbackTitle => 'அறிவிப்பு';

  @override
  String get timeJustNow => 'இப்போது';

  @override
  String get errorLoadWorkspaces => 'உங்கள் ஜிம்களை ஏற்ற முடியவில்லை.';

  @override
  String get errorOnboarding => 'அமைப்பை முடிக்க முடியவில்லை';

  @override
  String get qrGymCheckIn => 'ஜிம் செக்-இன்';

  @override
  String get navClients => 'வாடிக்கையாளர்கள்';

  @override
  String get navSchedule => 'அட்டவணை';

  @override
  String get navPlans => 'திட்டங்கள்';

  @override
  String get navGyms => 'ஜிம்கள்';

  @override
  String get navUsers => 'பயனர்கள்';

  @override
  String get navAnalytics => 'பகுப்பாய்வு';

  @override
  String get navWorkout => 'உடற்பயிற்சி';

  @override
  String get navProgress => 'முன்னேற்றம்';

  @override
  String get navClasses => 'வகுப்புகள்';

  @override
  String get languageSheetTitle => 'ஆப் மொழி';

  @override
  String get languageSheetSubtitle =>
      'இந்தச் சாதனத்தில் Repsi பயன்படுத்தும் மொழியைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get signOutConfirmGeneric =>
      'இந்தச் சாதனத்தில் Repsi-இலிருந்து வெளியேறவா?';

  @override
  String get switchWorkspace => 'வணிகத்தை மாற்று';

  @override
  String get avatarTitle => 'சுயவிவரப் படம்';

  @override
  String get avatarTakePhoto => 'படம் எடு';

  @override
  String get avatarChooseGallery => 'கேலரியிலிருந்து தேர்ந்தெடு';

  @override
  String get avatarRemove => 'படத்தை அகற்று';

  @override
  String get avatarCameraError =>
      'கேமராவைத் திறக்க முடியவில்லை. அமைப்புகளில் Repsi-க்கான கேமரா அனுமதியைச் சரிபார்க்கவும்.';

  @override
  String get avatarGalleryError =>
      'உங்கள் படங்களைத் திறக்க முடியவில்லை. அமைப்புகளில் Repsi-க்கான புகைப்பட அனுமதியைச் சரிபார்க்கவும்.';

  @override
  String get avatarChange => 'சுயவிவரப் படத்தை மாற்று';

  @override
  String get avatarAdd => 'சுயவிவரப் படத்தைச் சேர்';

  @override
  String codeFieldLabel(int count) {
    return 'சரிபார்ப்புக் குறியீடு, $count இலக்கங்கள்';
  }

  @override
  String get errorStateTitle => 'ஏதோ தவறு நடந்தது';

  @override
  String get ownerProfileTitle => 'உரிமையாளர் சுயவிவரம்';

  @override
  String get gymOwner => 'உரிமையாளர்';

  @override
  String get gymSettings => 'வணிக அமைப்புகள்';

  @override
  String get accountSettings => 'கணக்கு அமைப்புகள்';

  @override
  String get statusExpiring => 'விரைவில் முடியும்';

  @override
  String get statusFrozen => 'முடக்கப்பட்டது';

  @override
  String get statusCancelled => 'ரத்துசெய்யப்பட்டது';

  @override
  String get deleteAccountWarning =>
      'இது உங்கள் உள்நுழைவு, சுயவிவர விவரங்கள் மற்றும் ஒத்திசைக்கப்பட்ட செயல்பாட்டுத் தரவை நிரந்தரமாக நீக்கும். உங்கள் ஜிம் தன் கணக்குகளுக்குத் தேவையான உறுப்பினர் பதிவுகளை (வருகை, கட்டணங்கள்) வைத்திருக்கும். இதைத் திரும்பப் பெற முடியாது.';

  @override
  String get ownerSignupExplainer =>
      'ஜிம் வணிகங்கள் Repsi இணையதளத்தில் உருவாக்கப்படுகின்றன; அங்கே திட்டத்தைத் தேர்ந்தெடுத்து கிளைகளை அமைக்கலாம். தயாரானதும், அதே மொபைல் எண்ணுடன் இங்கே உள்நுழையவும்.';

  @override
  String resetLinkSent(String email) {
    return '$email என்ற முகவரிக்கு Repsi கணக்கு இருந்தால், மீட்டமைப்பு இணைப்பு அனுப்பப்படுகிறது. புதிய கடவுச்சொல்லைத் தேர்ந்தெடுக்க அதை இந்தத் தொலைபேசியிலோ கணினியிலோ திறக்கவும்.';
  }

  @override
  String otpSentTo(String number) {
    return '$number எண்ணுக்கு WhatsApp-இல் அனுப்பிய 6 இலக்கக் குறியீட்டை உள்ளிடவும்.';
  }

  @override
  String verifyEmailSentTo(String email) {
    return '$email முகவரிக்கு சரிபார்ப்பு இணைப்பை அனுப்பியுள்ளோம். உங்கள் இன்பாக்ஸைப் பார்க்கவும்.';
  }

  @override
  String get verifyEmailYourAddress => 'உங்கள் மின்னஞ்சல் முகவரி';

  @override
  String signupJoining(String slug) {
    return 'சேரும் ஜிம்: $slug';
  }

  @override
  String get changePassword => 'கடவுச்சொல்லை மாற்று';

  @override
  String get currentPassword => 'தற்போதைய கடவுச்சொல்';

  @override
  String get enterCurrentPassword => 'உங்கள் தற்போதைய கடவுச்சொல்லை உள்ளிடவும்';

  @override
  String get newPassword => 'புதிய கடவுச்சொல்';

  @override
  String get passwordMax72 => 'அதிகபட்சம் 72 எழுத்துகளைப் பயன்படுத்தவும்';

  @override
  String get passwordChooseDifferent => 'வேறு கடவுச்சொல்லைத் தேர்ந்தெடுக்கவும்';

  @override
  String get commonSaving => 'சேமிக்கிறது…';

  @override
  String get commonUpdate => 'புதுப்பி';

  @override
  String get passwordUpdated =>
      'கடவுச்சொல் மாற்றப்பட்டது. மற்ற சாதனங்களிலிருந்து வெளியேற்றப்பட்டது.';

  @override
  String get deleteAccountTitle => 'உங்கள் கணக்கை நீக்கவா?';

  @override
  String get deleteAccountPasswordLabel =>
      'கடவுச்சொல் (Google கணக்கு மட்டும் என்றால் காலியாக விடவும்)';

  @override
  String get deleteAccountTypeConfirm =>
      'உறுதிப்படுத்த DELETE என தட்டச்சு செய்யவும்';

  @override
  String get commonDeleting => 'நீக்குகிறது…';

  @override
  String get deleteAccount => 'கணக்கை நீக்கு';

  @override
  String get profilePhotoUploadFailed =>
      'கணக்கு உருவாக்கப்பட்டது, ஆனால் படம் பதிவேறவில்லை. சுயவிவரத்திலிருந்து சேர்க்கலாம்.';

  @override
  String get completeProfileTitle => 'கிட்டத்தட்ட முடிந்தது!';

  @override
  String get completeProfileSubtitle =>
      'உங்கள் எண் சரிபார்க்கப்பட்டது. கணக்கை அமைத்து முடிக்க சில விவரங்களைச் சேர்க்கவும்.';

  @override
  String get addProfilePhotoOptional =>
      'சுயவிவரப் படத்தைச் சேர்க்கவும் (விருப்பத்தேர்வு)';

  @override
  String get tapToChange => 'மாற்ற தட்டவும்';

  @override
  String get fullName => 'முழுப் பெயர்';

  @override
  String get fullNameHint => 'உங்கள் முழுப் பெயர்';

  @override
  String get enterFullName => 'உங்கள் முழுப் பெயரை உள்ளிடவும்';

  @override
  String get uploadingPhoto => 'படம் பதிவேறுகிறது…';

  @override
  String get emailSendFailed =>
      'மின்னஞ்சலை அனுப்ப முடியவில்லை. மீண்டும் முயலவும்.';

  @override
  String get checkYourEmail => 'உங்கள் மின்னஞ்சலைப் பார்க்கவும்';

  @override
  String get backToSignIn => 'உள்நுழைவுக்குத் திரும்பு';

  @override
  String get useDifferentEmail => 'வேறு மின்னஞ்சலைப் பயன்படுத்து';

  @override
  String get resetPasswordTitle => 'உங்கள் கடவுச்சொல்லை மீட்டமைக்கவும்';

  @override
  String get resetPasswordSubtitle =>
      'உங்கள் கணக்கின் மின்னஞ்சலை உள்ளிடவும்; புதிய கடவுச்சொல்லை அமைக்க இணைப்பை அனுப்புவோம்.';

  @override
  String get sendResetLink => 'மீட்டமைப்பு இணைப்பை அனுப்பு';

  @override
  String get codeSendFailed =>
      'குறியீட்டை அனுப்ப முடியவில்லை. மீண்டும் முயலவும்.';

  @override
  String get accountNotFoundPassword =>
      'இந்த விவரங்களுடன் Repsi கணக்கு எதுவும் கிடைக்கவில்லை. மின்னஞ்சல் அல்லது மொபைல் எண்ணைச் சரிபார்க்கவும், அல்லது WhatsApp குறியீட்டுடன் உள்நுழையவும்.';

  @override
  String get accountNotFoundGoogle =>
      'இந்த Google கணக்குடன் இணைக்கப்பட்ட Repsi கணக்கு கிடைக்கவில்லை. பதிலாக உங்கள் மொபைல் எண்ணுடன் உள்நுழையவும்.';

  @override
  String get accountNotFound => 'கணக்கு கிடைக்கவில்லை';

  @override
  String get useMobileNumber => 'மொபைல் எண்ணைப் பயன்படுத்து';

  @override
  String get setUpNewGym => 'உங்கள் ஜிம் அல்லது ஸ்டுடியோவை அமைக்கவும்';

  @override
  String get copyRepsiLink => 'repsi.app இணைப்பை நகலெடு';

  @override
  String get setUpNewGymQuestion => 'ஜிம் அல்லது ஸ்டுடியோ அமைக்கிறீர்களா?';

  @override
  String get startOnRepsi => 'repsi.app-இல் தொடங்கவும்';

  @override
  String get welcomeBack => 'மீண்டும் வருக';

  @override
  String get letsGetStarted => 'தொடங்கலாம்';

  @override
  String get loginPasswordSubtitle =>
      'உங்கள் கணக்கின் மின்னஞ்சல் அல்லது மொபைல் எண் மற்றும் கடவுச்சொல்லுடன் உள்நுழையவும்.';

  @override
  String get loginOtpSubtitle =>
      'உங்கள் மொபைல் எண்ணை உள்ளிடவும்; WhatsApp-இல் சரிபார்ப்புக் குறியீட்டை அனுப்புவோம்.';

  @override
  String get continueWithGoogle => 'Google மூலம் தொடரவும்';

  @override
  String get useMobileInstead => 'பதிலாக மொபைல் எண்ணைப் பயன்படுத்து';

  @override
  String get signInWithEmailPassword => 'மின்னஞ்சல், கடவுச்சொல்லுடன் உள்நுழை';

  @override
  String get enterMobileNumber => 'உங்கள் மொபைல் எண்ணை உள்ளிடவும்';

  @override
  String get enterValid10Digit => 'சரியான 10 இலக்க மொபைல் எண்ணை உள்ளிடவும்';

  @override
  String get sendCodeWhatsApp => 'WhatsApp-இல் குறியீட்டை அனுப்பு';

  @override
  String get emailOrMobile => 'மொபைல் எண் அல்லது மின்னஞ்சல்';

  @override
  String get emailOrMobileRequired => 'மின்னஞ்சல் அல்லது மொபைல் எண் தேவை';

  @override
  String get passwordRequired => 'கடவுச்சொல் தேவை';

  @override
  String get forgotPassword => 'கடவுச்சொல் மறந்துவிட்டதா?';

  @override
  String get signIn => 'உள்நுழை';

  @override
  String get chooseWorkspace => 'உங்கள் பணியிடத்தைத் தேர்ந்தெடுக்கவும்';

  @override
  String get chooseWorkspaceSubtitle =>
      'நீங்கள் அணுக விரும்பும் நிறுவனம் மற்றும் பணியிடத்தைத் தேர்ந்தெடுக்கவும்';

  @override
  String get roleOwnerTitle => 'Repsi Fitness — உரிமையாளர்';

  @override
  String get roleOwnerDesc =>
      'வணிகக் கட்டுப்பாட்டு மையம்: வருவாய், உறுப்பினர்கள், வருகை மற்றும் செயல்பாடுகள்';

  @override
  String get roleTrainerTitle => 'Repsi Fitness — பயிற்சியாளர்';

  @override
  String get roleTrainerDesc =>
      'பயிற்சிப் பணியிடம்: வாடிக்கையாளர் பயிற்சி, உடற்பயிற்சி & உணவுத் திட்டம், அரட்டை';

  @override
  String get roleTrainerBadge => 'செயலில் உள்ள பயிற்சியாளர்';

  @override
  String get roleMemberTitle => 'Repsi Fitness — உறுப்பினர்';

  @override
  String get roleMemberDesc =>
      'தனிப்பட்ட உடற்பயிற்சித் துணை: தொடர் நாட்கள், உடற்பயிற்சிகள், QR செக்-இன் & முன்னேற்றம்';

  @override
  String get roleMemberBadge => 'தங்க உறுப்பினர்';

  @override
  String get roleAdminTitle => 'Repsi Platform — நிர்வாகி';

  @override
  String get roleAdminDesc =>
      'உள் நிர்வாகம்: ஜிம்கள், கணக்குகள் & கணினி அளவீடுகள்';

  @override
  String get roleAdminBadge => 'சூப்பர் நிர்வாகி';

  @override
  String get signOutFailed => 'வெளியேற முடியவில்லை. மீண்டும் முயலவும்.';

  @override
  String get signOutTitle => 'வெளியேறவா?';

  @override
  String get signOutConfirmOwner =>
      'உங்கள் Repsi உரிமையாளர் கணக்கிலிருந்து வெளியேற விரும்புகிறீர்களா?';

  @override
  String get signingOut => 'வெளியேறுகிறது…';

  @override
  String get createAccountTitle => 'உங்கள் கணக்கை உருவாக்கவும்';

  @override
  String get joinGymTitle => 'உங்கள் ஜிம் அல்லது ஸ்டுடியோவில் சேரவும்';

  @override
  String get signupStep1 => 'படி 1 / 2: உறுப்பினர் சுயவிவரம்';

  @override
  String get signupStep2 =>
      'படி 2 / 2: உங்கள் ஜிம் அல்லது ஸ்டுடியோவில் சேரவும்';

  @override
  String get nameHintExample => 'Priya Sharma';

  @override
  String get fullNameRequired => 'முழுப் பெயர் தேவை';

  @override
  String get emailRequired => 'மின்னஞ்சல் தேவை';

  @override
  String get continueToGym => 'ஜிம்முக்குத் தொடரவும்';

  @override
  String get gymCode => 'ஜிம் இணைப்புப் பெயர்';

  @override
  String get gymCodeRequired => 'ஜிம் இணைப்புப் பெயர் தேவை';

  @override
  String get phoneOptional => 'தொலைபேசி எண் (விருப்பத்தேர்வு)';

  @override
  String get cityOptional => 'நகரம் (விருப்பத்தேர்வு)';

  @override
  String get cityHint => 'சென்னை, கொச்சி, டெல்லி…';

  @override
  String get createMemberAccount => 'உறுப்பினர் கணக்கை உருவாக்கு';

  @override
  String get verifyEmailTitle => 'உங்கள் மின்னஞ்சலைச் சரிபார்க்கவும்';

  @override
  String get continueToSetup => 'அமைப்பைத் தொடரவும்';

  @override
  String get resendEmail => 'மின்னஞ்சலை மீண்டும் அனுப்பு';

  @override
  String get verificationEmailResent =>
      'சரிபார்ப்பு மின்னஞ்சல் மீண்டும் அனுப்பப்பட்டது!';

  @override
  String get codeVerifyFailed =>
      'குறியீட்டைச் சரிபார்க்க முடியவில்லை. மீண்டும் முயலவும்.';

  @override
  String get newCodeSent => 'புதிய குறியீடு WhatsApp-க்கு அனுப்பப்படுகிறது.';

  @override
  String get verifyNumberTitle => 'உங்கள் எண்ணைச் சரிபார்க்கவும்';

  @override
  String get changeNumber => 'எண்ணை மாற்று';

  @override
  String get didntGetCode => 'கிடைக்கவில்லையா?';

  @override
  String resendIn(String time) {
    return '$time-இல் மீண்டும் அனுப்பலாம்';
  }

  @override
  String get commonSending => 'அனுப்புகிறது…';

  @override
  String get resendCode => 'குறியீட்டை மீண்டும் அனுப்பு';

  @override
  String get otpTestServerNotice =>
      'சோதனை சர்வர்: WhatsApp இணைக்கப்படவில்லை, எனவே சர்வரின் சோதனைக் குறியீட்டைப் பயன்படுத்தவும்.';

  @override
  String get verify => 'சரிபார்';

  @override
  String get photoUpdateFailed =>
      'படத்தைப் புதுப்பிக்க முடியவில்லை. மீண்டும் முயலவும்.';

  @override
  String get photoUpdated => 'சுயவிவரப் படம் புதுப்பிக்கப்பட்டது';

  @override
  String get photoRemoved => 'சுயவிவரப் படம் அகற்றப்பட்டது';

  @override
  String get splashSlow => 'வழக்கத்தைவிட நேரமாகிறது · தொடர தட்டவும்';

  @override
  String dashExpiringSoon(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'அடுத்த 7 நாட்களில் $count மெம்பர்ஷிப்கள் முடிகின்றன',
      one: 'அடுத்த 7 நாட்களில் 1 மெம்பர்ஷிப் முடிகிறது',
    );
    return '$_temp0';
  }

  @override
  String dashPeakHour(String hour) {
    return 'அதிக நேரம் $hour';
  }

  @override
  String dashGreetingLine(String greeting, String date) {
    return '$greeting · $date';
  }

  @override
  String dashGreetingNameLine(String greeting, String name, String date) {
    return '$greeting, $name · $date';
  }

  @override
  String dashNotificationsUnread(int count) {
    return 'அறிவிப்புகள், $count படிக்காதவை';
  }

  @override
  String dashTrialDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'உங்கள் இலவச சோதனைக் காலத்தில் $count நாட்கள் மீதம் உள்ளன.',
      one: 'உங்கள் இலவச சோதனைக் காலத்தில் 1 நாள் மீதம் உள்ளது.',
    );
    return '$_temp0';
  }

  @override
  String dashRevenueSemantics(String amount, String percent) {
    return 'இந்த மாத வருவாய் $amount, கடந்த மாதத்தைவிட $percent சதவீதம் அதிகம்';
  }

  @override
  String dashRevenueSemanticsDown(String amount, String percent) {
    return 'இந்த மாத வருவாய் $amount, கடந்த மாதத்தைவிட $percent சதவீதம் குறைவு';
  }

  @override
  String dashVsLastMonth(String percent) {
    return 'கடந்த மாதத்துடன் ஒப்பிட $percent%';
  }

  @override
  String dashCheckinsChartSemantics(int days, String values) {
    return 'கடந்த $days நாட்களின் செக்-இன்கள்: $values';
  }

  @override
  String dashCheckinsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count செக்-இன்கள்',
      one: '1 செக்-இன்',
    );
    return '$_temp0';
  }

  @override
  String dashCheckedInCount(int count) {
    return '$count பேர் உள்ளே';
  }

  @override
  String dashInSince(String time) {
    return '$time முதல் உள்ளே';
  }

  @override
  String dashSeeAll(int count) {
    return 'அனைத்து $count-ஐயும் பார்';
  }

  @override
  String searchNoResults(String query) {
    return '\"$query\"-க்கு முடிவுகள் இல்லை';
  }

  @override
  String searchMembersHeader(int count) {
    return 'உறுப்பினர்கள் ($count)';
  }

  @override
  String searchTrainersHeader(int count) {
    return 'பயிற்சியாளர்கள் ($count)';
  }

  @override
  String searchFeaturesHeader(int count) {
    return 'வசதிகள் & குறுக்குவழிகள் ($count)';
  }

  @override
  String financeMembersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count உறுப்பினர்கள்',
      one: '1 உறுப்பினர்',
    );
    return '$_temp0';
  }

  @override
  String financeDaysOverdue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count நாட்கள் தாமதம்',
      one: '1 நாள் தாமதம்',
    );
    return '$_temp0';
  }

  @override
  String financeMoreOnWeb(int count) {
    return '+ மேலும் $count. முழு அறிக்கை repsi.app-இல்';
  }

  @override
  String memberCopied(String value) {
    return '$value நகலெடுக்கப்பட்டது';
  }

  @override
  String memberLastVisit(String when) {
    return 'கடைசி வருகை $when';
  }

  @override
  String memberPaidAcross(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count கட்டணங்களில் $amount செலுத்தப்பட்டது',
      one: '1 கட்டணத்தில் $amount செலுத்தப்பட்டது',
    );
    return '$_temp0';
  }

  @override
  String memberInSince(String time) {
    return '$time முதல் உள்ளே';
  }

  @override
  String memberHistoryUntil(String label, String date) {
    return '$label · $date வரை';
  }

  @override
  String memberRenewedOn(String name, String plan) {
    return '$name $plan திட்டத்தில் புதுப்பிக்கப்பட்டார். கட்டணம் வசூலானதும் பதிவு செய்யவும்.';
  }

  @override
  String memberRenewFor(String amount) {
    return '$amount-க்குப் புதுப்பி';
  }

  @override
  String memberPaymentRecorded(String amount, String name) {
    return '$name-க்கு $amount பதிவு செய்யப்பட்டது';
  }

  @override
  String memberEnded(String when) {
    return '$when அன்று முடிந்தது';
  }

  @override
  String memberEnds(String when) {
    return '$when அன்று முடிகிறது';
  }

  @override
  String timeMinutesAgo(int count) {
    return '$count நி. முன்';
  }

  @override
  String timeHoursAgo(int count) {
    return '$count மணி முன்';
  }

  @override
  String timeDaysAgo(int count) {
    return '$count நா. முன்';
  }

  @override
  String opsCheckedOut(String name) {
    return '$name செக்-அவுட் செய்தார்';
  }

  @override
  String opsCheckedIn(String name) {
    return '$name செக்-இன் செய்தார்';
  }

  @override
  String opsInAt(String time, String duration) {
    return '$time-க்கு உள்ளே · $duration';
  }

  @override
  String opsFollowUp(String date) {
    return '$date அன்று பின்தொடர்க';
  }

  @override
  String opsLeadAdded(String name) {
    return '$name லீட்களில் சேர்க்கப்பட்டார்';
  }

  @override
  String opsQrRotates(String when) {
    return '$when அன்று மாறும்';
  }

  @override
  String opsTeamHeader(int count) {
    return 'ஊழியர்கள் & பயிற்சியாளர்கள் ($count)';
  }

  @override
  String opsYou(String name) {
    return '$name (நீங்கள்)';
  }

  @override
  String workspaceGreeting(String name) {
    return 'காலை வணக்கம், $name';
  }

  @override
  String workspaceSlug(String slug) {
    return 'இணைப்பு: $slug';
  }

  @override
  String get yourGym => 'உங்கள் வணிகம்';

  @override
  String get errorLoadDashboardTitle => 'உங்கள் டாஷ்போர்டை ஏற்ற முடியவில்லை';

  @override
  String get needsAttention => 'கவனம் தேவை';

  @override
  String get remindToRenew => 'அனுமதி முடியும் முன் புதுப்பிக்க நினைவூட்டவும்';

  @override
  String get checkIns => 'செக்-இன்கள்';

  @override
  String get greetingMorning => 'காலை வணக்கம்';

  @override
  String get greetingAfternoon => 'மதிய வணக்கம்';

  @override
  String get greetingEvening => 'மாலை வணக்கம்';

  @override
  String get accountAndSettings => 'கணக்கு மற்றும் அமைப்புகள்';

  @override
  String get trialEnded => 'உங்கள் இலவச சோதனைக் காலம் முடிந்தது.';

  @override
  String get revenueThisMonth => 'இந்த மாத வருவாய்';

  @override
  String get checkInsToday => 'இன்றைய செக்-இன்கள்';

  @override
  String get activeMembers => 'செயலில் உள்ள உறுப்பினர்கள்';

  @override
  String get renewalsDue => 'புதுப்பிக்க வேண்டியவை';

  @override
  String get addMember => 'உறுப்பினரைச் சேர்';

  @override
  String get noCheckinsThisWeek =>
      'இந்த வாரம் இன்னும் செக்-இன் எதுவும் பதிவாகவில்லை.';

  @override
  String get errorLoadCheckedIn =>
      'யார் உள்ளே உள்ளனர் என்பதை ஏற்ற முடியவில்லை.';

  @override
  String get memberships => 'மெம்பர்ஷிப்கள்';

  @override
  String get reports => 'அறிக்கைகள்';

  @override
  String get searchAttendanceDesc =>
      'உறுப்பினர்களை உள்ளே/வெளியே பதிவு செய்து, யார் உள்ளே உள்ளனர் எனப் பாருங்கள்';

  @override
  String get searchMembersDesc =>
      'சுயவிவரங்கள், மெம்பர்ஷிப்கள் மற்றும் புதுப்பித்தல்கள்';

  @override
  String get leads => 'லீட்கள்';

  @override
  String get searchLeadsDesc =>
      'விசாரணைகள், சோதனை வருகைகள் மற்றும் பின்தொடர்தல்கள்';

  @override
  String get searchFinanceDesc => 'வசூல், நிலுவைகள் மற்றும் செலவுகள்';

  @override
  String get businessInsights => 'வணிக நுண்ணறிவு';

  @override
  String get searchInsightsDesc => 'என்ன மாறியது, அடுத்து என்ன செய்வது';

  @override
  String get insights => 'நுண்ணறிவு';

  @override
  String get searchNotificationsDesc => 'எச்சரிக்கைகள் மற்றும் அறிவிப்புகள்';

  @override
  String get account => 'கணக்கு';

  @override
  String get searchSettingsDesc =>
      'சுயவிவரம், கிளைகள், திட்டங்கள் மற்றும் தோற்றம்';

  @override
  String get searchFailed =>
      'உறுப்பினர்கள், பயிற்சியாளர்களைத் தேட முடியவில்லை. இணைய இணைப்பைச் சரிபார்க்கவும்.';

  @override
  String get searchHint => 'உறுப்பினர்கள், பயிற்சியாளர்கள், வசதிகளைத் தேடு…';

  @override
  String get recent => 'சமீபத்தியவை';

  @override
  String get quickAccess => 'விரைவு அணுகல்';

  @override
  String get searchUnavailable => 'தேடல் இப்போது இல்லை';

  @override
  String get searchEmptyHint =>
      'உறுப்பினர் பெயர், தொலைபேசி எண் அல்லது உறுப்பினர் குறியீடு, அல்லது வருகைப் பதிவு போன்ற திரையைத் தேடவும்.';

  @override
  String get memberIdLabel => 'உறுப்பினர் எண்:';

  @override
  String get coach => 'பயிற்சியாளர்';

  @override
  String get specStrength => 'வலிமை & கண்டிஷனிங்';

  @override
  String get errorLoadFinance => 'நிதி விவரங்களை ஏற்ற முடியவில்லை';

  @override
  String get collectedThisMonth => 'இந்த மாதம் வசூலானது';

  @override
  String get expenses => 'செலவுகள்';

  @override
  String get net => 'நிகரம்';

  @override
  String get duesToCollect => 'வசூலிக்க வேண்டிய நிலுவை';

  @override
  String get collections => 'வசூல்';

  @override
  String get last6Months => 'கடந்த 6 மாதங்கள்';

  @override
  String get noCollections =>
      'கடந்த ஆறு மாதங்களில் வசூல் எதுவும் பதிவாகவில்லை.';

  @override
  String get nothingOutstanding =>
      'நிலுவை எதுவும் இல்லை. அனைத்து விலைப்பட்டியல்களும் செலுத்தப்பட்டன.';

  @override
  String get dueNow => 'இப்போது செலுத்த வேண்டியது';

  @override
  String get recentExpenses => 'சமீபத்திய செலவுகள்';

  @override
  String get noExpenses => 'இன்னும் செலவுகள் எதுவும் பதிவாகவில்லை.';

  @override
  String get historyJoined => 'சேர்ந்தார்';

  @override
  String get historyStarted => 'மெம்பர்ஷிப் தொடங்கியது';

  @override
  String get historyRenewed => 'மெம்பர்ஷிப் புதுப்பிக்கப்பட்டது';

  @override
  String get historyExpired => 'மெம்பர்ஷிப் காலாவதியானது';

  @override
  String get historyFrozen => 'மெம்பர்ஷிப் முடக்கப்பட்டது';

  @override
  String get historyResumed => 'மெம்பர்ஷிப் மீண்டும் தொடங்கியது';

  @override
  String get historyFreezeCancelled => 'முடக்கம் ரத்துசெய்யப்பட்டது';

  @override
  String get historyExtended => 'மெம்பர்ஷிப் நீட்டிக்கப்பட்டது';

  @override
  String get historyCancelled => 'மெம்பர்ஷிப் ரத்துசெய்யப்பட்டது';

  @override
  String get historyStatusChanged => 'கணக்கு நிலை மாற்றப்பட்டது';

  @override
  String get historyNoteAdded => 'குறிப்பு சேர்க்கப்பட்டது';

  @override
  String get historyNoteEdited => 'குறிப்பு திருத்தப்பட்டது';

  @override
  String get historyNoteDeleted => 'குறிப்பு நீக்கப்பட்டது';

  @override
  String get historyProfileUpdated => 'சுயவிவரம் புதுப்பிக்கப்பட்டது';

  @override
  String get plan => 'திட்டம்';

  @override
  String get memberAdded => 'உறுப்பினர் சேர்க்கப்பட்டார்';

  @override
  String get memberAddFailed =>
      'உறுப்பினரைச் சேர்க்க முடியவில்லை. மீண்டும் முயலவும்.';

  @override
  String get addNewMember => 'புதிய உறுப்பினரைச் சேர்';

  @override
  String get fullNameRequiredLabel => 'முழுப் பெயர் *';

  @override
  String get nameRequired => 'பெயர் தேவை';

  @override
  String get emailRequiredLabel => 'மின்னஞ்சல் முகவரி *';

  @override
  String get phoneNumber => 'தொலைபேசி எண்';

  @override
  String get emergencyContactPhone => 'அவசரத் தொடர்பு எண்';

  @override
  String get membershipPlan => 'மெம்பர்ஷிப் திட்டம்';

  @override
  String get saveMember => 'உறுப்பினரைச் சேமி';

  @override
  String get errorLoadMember => 'இந்த உறுப்பினரை ஏற்ற முடியவில்லை';

  @override
  String get renew => 'புதுப்பி';

  @override
  String get overview => 'கண்ணோட்டம்';

  @override
  String get visits => 'வருகைகள்';

  @override
  String get history => 'வரலாறு';

  @override
  String get errorLoadThis => 'இந்தப் பகுதியை ஏற்ற முடியவில்லை';

  @override
  String get noPlan => 'திட்டம் இல்லை';

  @override
  String get ended => 'முடிந்தது';

  @override
  String get ends => 'முடிவு';

  @override
  String get memberSince => 'உறுப்பினரான நாள்';

  @override
  String get gender => 'பாலினம்';

  @override
  String get emergencyContact => 'அவசரத் தொடர்பு';

  @override
  String get errorLoadVisits => 'வருகைகளை ஏற்ற முடியவில்லை.';

  @override
  String get noVisitsYet => 'இன்னும் வருகைகள் இல்லை';

  @override
  String get notes => 'குறிப்புகள்';

  @override
  String get errorLoadNotes => 'குறிப்புகளை ஏற்ற முடியவில்லை.';

  @override
  String get noNotes =>
      'இன்னும் குறிப்புகள் இல்லை. வரவேற்பு மேசைக்குத் தெரிய வேண்டியதைச் சேர்க்கவும்.';

  @override
  String get noPaymentsForMember =>
      'இந்த உறுப்பினருக்கு இன்னும் கட்டணம் எதுவும் பதிவாகவில்லை.';

  @override
  String get noVisitsRecorded => 'இன்னும் வருகைகள் எதுவும் பதிவாகவில்லை.';

  @override
  String get noHistory => 'இன்னும் வரலாறு இல்லை.';

  @override
  String get system => 'கணினி';

  @override
  String get renewMembership => 'மெம்பர்ஷிப்பைப் புதுப்பி';

  @override
  String get recordPayment => 'கட்டணத்தைப் பதிவு செய்';

  @override
  String get amountRupees => 'தொகை';

  @override
  String get enterAmountReceived => 'பெற்ற தொகையை உள்ளிடவும்';

  @override
  String get noteOptional => 'குறிப்பு (விருப்பத்தேர்வு)';

  @override
  String get paymentNoteHint =>
      'எ.கா. காலாண்டு புதுப்பித்தல், UPI குறிப்பு எண்';

  @override
  String get savePayment => 'கட்டணத்தைச் சேமி';

  @override
  String get addNote => 'குறிப்பைச் சேர்';

  @override
  String get noteHint => 'ஊழியர்கள் என்ன தெரிந்துகொள்ள வேண்டும்?';

  @override
  String get saveNote => 'குறிப்பைச் சேமி';

  @override
  String get endingSoon => 'விரைவில் முடிவது';

  @override
  String get searchMembersHint => 'பெயர், தொலைபேசி அல்லது மின்னஞ்சலைத் தேடு';

  @override
  String get noMembersMatch => 'பொருந்தும் உறுப்பினர்கள் இல்லை';

  @override
  String get noMembersYet => 'இன்னும் உறுப்பினர்கள் இல்லை';

  @override
  String get tryAnotherSearch =>
      'வேறு பெயர், தொலைபேசி எண் அல்லது வடிகட்டியை முயலவும்.';

  @override
  String get addFirstMember =>
      'மெம்பர்ஷிப்கள், வருகைகளைக் கண்காணிக்க உங்கள் முதல் உறுப்பினரைச் சேர்க்கவும்.';

  @override
  String get branches => 'கிளைகள்';

  @override
  String get membershipPlans => 'மெம்பர்ஷிப் திட்டங்கள்';

  @override
  String get addTrainer => 'பயிற்சியாளரைச் சேர்';

  @override
  String get addTrainerDesc =>
      'ஜிம் பயிற்சியாளர் அல்லது தனிப் பயிற்சியாளரைச் சேர்க்கவும்';

  @override
  String get app => 'ஆப்';

  @override
  String get darkMode => 'இருண்ட பயன்முறை';

  @override
  String get onTheWeb => 'இணையத்தில்';

  @override
  String get onTheWebTitle =>
      'பில்லிங், ஊழியர் பொறுப்புகள், அறிக்கைகள் மற்றும் இணையதளம்';

  @override
  String get manageOnWeb => 'இவற்றை repsi.app-இல் நிர்வகிக்கவும்';

  @override
  String get errorLoadBranches => 'கிளைகளை ஏற்ற முடியவில்லை.';

  @override
  String get branch => 'கிளை';

  @override
  String get mainBranch => 'முதன்மை';

  @override
  String get editBranchesOnWeb =>
      'கிளைகளை repsi.app-இல் சேர்க்கவும் அல்லது திருத்தவும்.';

  @override
  String get errorLoadPlans => 'திட்டங்களை ஏற்ற முடியவில்லை.';

  @override
  String get noPlansYet =>
      'இன்னும் திட்டங்கள் இல்லை. repsi.app-இல் திட்டங்களை உருவாக்கவும்.';

  @override
  String get markAllRead => 'அனைத்தையும் படித்ததாகக் குறி';

  @override
  String get unread => 'படிக்காதவை';

  @override
  String get billing => 'பில்லிங்';

  @override
  String get announcements => 'அறிவிப்புகள்';

  @override
  String get notificationsUnavailable => 'அறிவிப்புகள் இப்போது கிடைக்கவில்லை';

  @override
  String get noNotifications => 'அறிவிப்புகள் இல்லை';

  @override
  String get noNotificationsDesc =>
      'அனைத்தையும் பார்த்துவிட்டீர்கள்! உங்கள் ஜிம் மெம்பர்ஷிப், வகுப்புகள், கட்டணங்கள் பற்றிய தகவல்கள் இங்கே தோன்றும்.';

  @override
  String get leadNew => 'புதியது';

  @override
  String get leadContacted => 'தொடர்பு கொள்ளப்பட்டது';

  @override
  String get leadVisitBooked => 'வருகை பதிவானது';

  @override
  String get leadTrial => 'சோதனை';

  @override
  String get leadNegotiating => 'பேச்சுவார்த்தை';

  @override
  String get leadLost => 'இழந்தது';

  @override
  String get checkInQr => 'செக்-இன் QR';

  @override
  String get team => 'குழு';

  @override
  String get errorLoadToday => 'இன்றைய எண்ணிக்கைகளை ஏற்ற முடியவில்லை.';

  @override
  String get insideNow => 'இப்போது உள்ளே';

  @override
  String get avgStay => 'சராசரி நேரம்';

  @override
  String get checkInMember => 'உறுப்பினரை செக்-இன் செய்';

  @override
  String get searchNameOrPhone => 'பெயர் அல்லது தொலைபேசியைத் தேடு';

  @override
  String get typeTwoLetters =>
      'பெயர் அல்லது தொலைபேசி எண்ணின் குறைந்தது இரண்டு எழுத்துகளை உள்ளிடவும்.';

  @override
  String get errorLoadLeads => 'லீட்களை ஏற்ற முடியவில்லை';

  @override
  String get noLeadsYet => 'இன்னும் லீட்கள் இல்லை';

  @override
  String get noLeadsInStage => 'இந்த நிலையில் லீட்கள் இல்லை';

  @override
  String get leadsEmptyDesc =>
      'யாரும் தவறிவிடாமல் இருக்க நேரில் வருபவர்களையும் விசாரணைகளையும் பதிவு செய்யவும்.';

  @override
  String get addLead => 'லீடைச் சேர்';

  @override
  String get newLead => 'புதிய லீட்';

  @override
  String get sourceWalkIn => 'நேரில் வந்தவர்';

  @override
  String get sourceInstagram => 'Instagram';

  @override
  String get sourceWebsite => 'இணையதளம்';

  @override
  String get sourceReferral => 'பரிந்துரை';

  @override
  String get sourceGoogle => 'Google';

  @override
  String get sourcePhoneCall => 'தொலைபேசி அழைப்பு';

  @override
  String get name => 'பெயர்';

  @override
  String get enterTheirName => 'அவர்களின் பெயரை உள்ளிடவும்';

  @override
  String get interestedIn => 'ஆர்வம் உள்ளது (விருப்பத்தேர்வு)';

  @override
  String get interestedInHint => 'எ.கா. காலாண்டுத் திட்டம், PT';

  @override
  String get saveLead => 'லீடைச் சேமி';

  @override
  String get errorLoadQr => 'செக்-இன் QR-ஐ ஏற்ற முடியவில்லை';

  @override
  String get qrDesc =>
      'உறுப்பினர்கள் Repsi ஆப் மூலம் இதை ஸ்கேன் செய்து தாங்களே செக்-இன் செய்யலாம். வரவேற்பு மேசையில் காட்டவும் அல்லது அச்சிடவும்.';

  @override
  String get qrSemantics => 'ஜிம் செக்-இன் QR குறியீடு';

  @override
  String get refresh => 'புதுப்பி';

  @override
  String get errorLoadTeam => 'உங்கள் குழுவை ஏற்ற முடியவில்லை';

  @override
  String get teamDesc =>
      'உங்கள் தொலைபேசியிலிருந்தே பயிற்சியாளர்களைச் சேர்த்து ஊழியர் பொறுப்புகளை நிர்வகிக்கவும்.';

  @override
  String get chooseGym => 'எங்கு செல்ல வேண்டும்?';

  @override
  String get chooseGymSubtitle =>
      'இப்போது திறக்க வேண்டிய ஜிம் அல்லது ஸ்டுடியோவைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get noGymsFound => 'ஜிம்கள் எதுவும் கிடைக்கவில்லை';

  @override
  String get registerGymOnWeb =>
      'உங்கள் பணியிடத்தைச் செயல்படுத்த repsi.app-இல் உங்கள் ஜிம்மைப் பதிவு செய்யவும்.';

  @override
  String get gymWorkspace => 'ஜிம்';

  @override
  String get openWorkspace => 'திற';

  @override
  String get registerAnotherGym =>
      'இன்னொரு ஜிம் கிளையைப் பதிவு செய்ய வேண்டுமா?';

  @override
  String get createGymOnDesktop =>
      'ஜிம்கள் கணினியிலிருந்து repsi.app இணையதளத்தில் உருவாக்கப்படுகின்றன.';

  @override
  String memberExpiredOn(String date) {
    return '$date அன்று காலாவதியானது';
  }

  @override
  String memberValidUntil(String date) {
    return '$date வரை செல்லுபடியாகும்';
  }

  @override
  String memberCheckedInSince(String time) {
    return '$time முதல் உள்ளே';
  }

  @override
  String healthAverageSteps(String steps) {
    return '7 நாள் சராசரி: $steps அடிகள்';
  }

  @override
  String healthSyncedAt(String time) {
    return '$time-க்கு ஒத்திசைக்கப்பட்டது';
  }

  @override
  String healthStepsSummary(String total, String average) {
    return 'மொத்தம் $total · நாளுக்கு $average';
  }

  @override
  String paymentRefLine(String ref, String method) {
    return 'குறிப்பு: $ref · $method';
  }

  @override
  String receiptNumberLine(String number) {
    return 'ரசீது எண்: $number';
  }

  @override
  String receiptDescriptionLine(String text) {
    return 'விவரம்: $text';
  }

  @override
  String receiptAmountLine(String amount) {
    return 'செலுத்திய தொகை: $amount';
  }

  @override
  String receiptModeLine(String mode) {
    return 'கட்டண முறை: $mode';
  }

  @override
  String receiptStatusLine(String status) {
    return 'நிலை: $status';
  }

  @override
  String qrSince(String time) {
    return '$time முதல்';
  }

  @override
  String qrInAt(String time) {
    return '$time-க்கு உள்ளே';
  }

  @override
  String chatUnread(int count) {
    return '$count படிக்காதவை';
  }

  @override
  String chatNotSent(String error) {
    return 'அனுப்பப்படவில்லை: $error';
  }

  @override
  String get chatRead => 'படிக்கப்பட்டது';

  @override
  String workoutLogExercise(String name) {
    return '$name-ஐப் பதிவு செய்';
  }

  @override
  String weightKg(String value) {
    return '$value கி.கி.';
  }

  @override
  String exPrimary(String muscle, String category) {
    return 'முதன்மை: $muscle ($category)';
  }

  @override
  String exSecondary(String muscle) {
    return 'இரண்டாம் நிலை: $muscle';
  }

  @override
  String exSetsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count செட்கள்',
      one: '1 செட்',
    );
    return '$_temp0';
  }

  @override
  String exRepsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count முறைகள்',
      one: '1 முறை',
    );
    return '$_temp0';
  }

  @override
  String exSetsReps(int sets, int reps) {
    return '$sets செட்கள் · $reps முறைகள்';
  }

  @override
  String exAllCount(int count) {
    return 'அனைத்தும் ($count)';
  }

  @override
  String exFavsCount(int count) {
    return 'பிடித்தவை ($count)';
  }

  @override
  String exSelectedCount(int count) {
    return 'தேர்ந்தெடுத்த பயிற்சிகள் ($count)';
  }

  @override
  String exBasketCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count பயிற்சிகள் தேர்ந்தெடுக்கப்பட்டன',
      one: '1 பயிற்சி தேர்ந்தெடுக்கப்பட்டது',
    );
    return '$_temp0';
  }

  @override
  String exWorkoutSaved(String name) {
    return '\"$name\" உடற்பயிற்சி என் உடற்பயிற்சிகளில் சேமிக்கப்பட்டது!';
  }

  @override
  String exCoachNote(String note) {
    return 'பயிற்சியாளர் குறிப்பு: \"$note\"';
  }

  @override
  String exRestSeconds(int count) {
    return '$count வி.';
  }

  @override
  String get myPass => 'என் பாஸ்';

  @override
  String get aiCoach => 'AI பயிற்சியாளர்';

  @override
  String get errorLoadMembership => 'உங்கள் மெம்பர்ஷிப்பை ஏற்ற முடியவில்லை.';

  @override
  String get noMembershipYet =>
      'இன்னும் மெம்பர்ஷிப் இல்லை. உங்களுக்கு ஒன்றை அமைக்கும்படி உங்கள் ஜிம்மிடம் கேளுங்கள்.';

  @override
  String get errorLoadYourAttendance =>
      'உங்கள் வருகைப் பதிவை ஏற்ற முடியவில்லை.';

  @override
  String get checkInWithQr => 'QR மூலம் செக்-இன்';

  @override
  String get healthAndroidOnly =>
      'Health Connect உள்ள Android தொலைபேசிகளில் செயல்பாட்டுக் கண்காணிப்பு கிடைக்கும்.';

  @override
  String get healthLogManually => 'படிகள் அல்லது நடையைப் பதிவுசெய்க';

  @override
  String get healthConnectPitch =>
      'Google Fit மற்றும் பிற ஆப்களிலிருந்து உங்கள் அடிகள், தூரம், செயலில் எரித்த கலோரிகளைக் காண Health Connect-ஐ இணைக்கவும். இந்த மூன்று மொத்தங்கள் மட்டுமே படிக்கப்படும்; எப்போது வேண்டுமானாலும் துண்டித்து நீக்கலாம்.';

  @override
  String get healthConnectNeeded =>
      'Google Fit மற்றும் பிற உடற்பயிற்சி ஆப்களிலிருந்து உங்கள் அடிகளைப் படிக்க Health Connect தேவை.';

  @override
  String get healthConnect => 'Health Connect-ஐ இணை';

  @override
  String get healthUpdate => 'Health Connect-ஐப் புதுப்பி';

  @override
  String get healthInstall => 'Health Connect-ஐ நிறுவு';

  @override
  String get steps => 'அடிகள்';

  @override
  String get activeKcal => 'செயலில் kcal';

  @override
  String get syncNow => 'இப்போது ஒத்திசை';

  @override
  String get disconnect => 'துண்டி';

  @override
  String get todaysActivity => 'இன்றைய செயல்பாடு';

  @override
  String get healthDisconnectTitle => 'Health Connect-ஐத் துண்டிக்கவா?';

  @override
  String get healthDisconnectBody =>
      'Repsi ஒத்திசைப்பதை நிறுத்தி, உங்களுக்காகச் சேமித்த செயல்பாட்டு மொத்தங்களை நீக்கும்.';

  @override
  String get aiWorkoutCoach => 'AI உடற்பயிற்சி பயிற்சியாளர்';

  @override
  String get paymentsAndInvoices => 'கட்டணங்கள் & விலைப்பட்டியல்கள்';

  @override
  String get notificationsAndAlerts => 'அறிவிப்புகள் & எச்சரிக்கைகள்';

  @override
  String get membershipAndPayments => 'மெம்பர்ஷிப் & கட்டணங்கள்';

  @override
  String get membershipDetails => 'மெம்பர்ஷிப் விவரங்கள்';

  @override
  String get membershipDetailsUnavailable =>
      'உங்கள் தற்போதைய திட்டமும் புதுப்பிப்பு விருப்பங்களும் இன்னும் இங்கே கிடைக்கவில்லை. உங்கள் மெம்பர்ஷிப்பை உறுதிப்படுத்த ஜிம்மைத் தொடர்பு கொள்ளவும்.';

  @override
  String get paymentHistoryHeader => 'கட்டண வரலாறு & ரசீதுகள்';

  @override
  String get digitalReceipt => 'கட்டண ரசீது';

  @override
  String get scanMemberPass => 'உறுப்பினர் பாஸை ஸ்கேன் செய்';

  @override
  String get scanGymQr => 'செக்-இன் QR-ஐ ஸ்கேன் செய்';

  @override
  String get toggleFlashlight => 'டார்ச்சை ஆன்/ஆஃப் செய்';

  @override
  String get cameraAccessOff => 'கேமரா அனுமதி முடக்கப்பட்டுள்ளது';

  @override
  String get cameraUnavailable => 'கேமரா கிடைக்கவில்லை';

  @override
  String get cameraAccessOffDesc =>
      'ஜிம் QR-ஐ ஸ்கேன் செய்ய தொலைபேசி அமைப்புகளில் Repsi-க்குக் கேமரா அனுமதி வழங்கவும், அல்லது வரவேற்பு மேசையில் செக்-இன் செய்யச் சொல்லவும்.';

  @override
  String get cameraStartFailed =>
      'கேமராவைத் தொடங்க முடியவில்லை. வரவேற்பு மேசையில் செக்-இன் செய்யச் சொல்லவும்.';

  @override
  String get notRepsiQr =>
      'இது Repsi ஜிம் QR குறியீடு அல்ல. உங்கள் ஜிம் நுழைவாயிலில் உள்ள குறியீட்டை ஸ்கேன் செய்யவும்.';

  @override
  String get checkedInGreat => 'செக்-இன் ஆனது. நல்ல உடற்பயிற்சி அமையட்டும்!';

  @override
  String get checkOutTitle => 'செக்-அவுட் செய்யவா?';

  @override
  String get checkOutBody => 'இது உங்கள் தற்போதைய ஜிம் வருகையை முடிக்கும்.';

  @override
  String get checkedOutBye => 'செக்-அவுட் ஆனது. மீண்டும் சந்திப்போம்!';

  @override
  String get pointCamera =>
      'உங்கள் ஜிம் நுழைவாயிலில் உள்ள QR குறியீட்டை நோக்கிக் கேமராவைக் காட்டவும்.';

  @override
  String get youAreCheckedIn => 'நீங்கள் உள்ளே உள்ளீர்கள்';

  @override
  String get youAreNotCheckedIn => 'நீங்கள் செக்-இன் செய்யவில்லை';

  @override
  String get noVisitsYetDesc =>
      'இன்னும் வருகைகள் இல்லை. உங்கள் செக்-இன்கள் இங்கே தோன்றும்.';

  @override
  String get recentVisits => 'சமீபத்திய வருகைகள்';

  @override
  String get memberPassSemantics => 'உங்கள் Repsi உறுப்பினர் பாஸ் QR குறியீடு';

  @override
  String get showFrontDesk => 'இதை வரவேற்பு மேசையில் காட்டவும்';

  @override
  String get passRefreshNote =>
      'இது தானாகவே புதுப்பிக்கப்படும், உங்கள் ஜிம்மில் மட்டுமே செயல்படும். ஸ்கிரீன்ஷாட்டைப் பகிர வேண்டாம்.';

  @override
  String get scanMemberPassDesc =>
      'செக்-இன் அல்லது செக்-அவுட் செய்ய உறுப்பினரின் பாஸை ஸ்கேன் செய்யவும்.';

  @override
  String get activity => 'செயல்பாடு';

  @override
  String get errorLoadGymVisits => 'உங்கள் ஜிம் வருகைகளை ஏற்ற முடியவில்லை.';

  @override
  String get gymVisits => 'வருகைகள்';

  @override
  String get avgVisit => 'சராசரி வருகை';

  @override
  String get noVisitsStartStreak =>
      'இன்னும் வருகைகள் இல்லை. தொடர் நாட்களைத் தொடங்க உங்கள் ஜிம்மில் செக்-இன் செய்யவும்.';

  @override
  String get inProgress => 'நடைபெறுகிறது';

  @override
  String get healthStepsAndroidOnly =>
      'அடி கண்காணிப்புக்கு Health Connect உள்ள Android தொலைபேசி தேவை.';

  @override
  String get healthConnectFromHome =>
      'உங்கள் அடிகள், தூரம், செயலில் எரித்த கலோரிகளை இங்கே காண முகப்புத் தாவலில் Health Connect-ஐ இணைக்கவும்.';

  @override
  String get stepsThisWeek => 'இந்த வார அடிகள்';

  @override
  String get stepsChartSemantics =>
      'கடந்த ஏழு நாட்களின் அடிகளுக்கான பட்டை வரைபடம்';

  @override
  String get messages => 'செய்திகள்';

  @override
  String get noConversationsTrainer =>
      'இன்னும் உரையாடல்கள் இல்லை. ஒரு வாடிக்கையாளரைத் திறந்து செய்தி என்பதைத் தட்டவும்.';

  @override
  String get noConversationsMember =>
      'உங்களுக்கு ஒரு பயிற்சியாளர் ஒதுக்கப்பட்டதும், இங்கே அவருக்குச் செய்தி அனுப்பலாம்.';

  @override
  String get noMessagesYet => 'இன்னும் செய்திகள் இல்லை';

  @override
  String get sayHello => 'உரையாடலைத் தொடங்க வணக்கம் சொல்லுங்கள்.';

  @override
  String get writeMessage => 'செய்தியை எழுதவும்…';

  @override
  String get sendMessage => 'செய்தியை அனுப்பு';

  @override
  String get chatReadOnly =>
      'இந்தப் பயிற்சியாளர் இனி ஒதுக்கப்படவில்லை, எனவே உரையாடலைப் படிக்க மட்டுமே முடியும்.';

  @override
  String get targetWeight => 'இலக்கு எடை';

  @override
  String get repsPerSet => 'ஒரு செட்டுக்கு முறைகள்';

  @override
  String get saveSets => 'செட்களைச் சேமி';

  @override
  String get todaysWorkout => 'இன்றைய உடற்பயிற்சி';

  @override
  String get workoutProgress => 'உடற்பயிற்சி முன்னேற்றம்';

  @override
  String get targetSixExercises => 'இலக்கு: 6 பயிற்சிகள்';

  @override
  String get estDuration => 'சுமார் 45–50 நிமிடம்';

  @override
  String get logged => 'பதிவானது';

  @override
  String get log => 'பதிவு செய்';

  @override
  String get completeWorkout => 'உடற்பயிற்சியை முடி';

  @override
  String get workoutSummary => 'உடற்பயிற்சி சுருக்கம்';

  @override
  String get workoutComplete => 'உடற்பயிற்சி முடிந்தது!';

  @override
  String get workoutRecorded =>
      'அருமை! Upper Body A உங்கள் உடற்பயிற்சி சுயவிவரத்தில் சேமிக்கப்பட்டது.';

  @override
  String get streakPlusOne => '+1 தொடர் உடற்பயிற்சி நாள்';

  @override
  String get streakFive => 'அசத்துகிறீர்கள்! தொடர்ந்து 5 நாட்கள்.';

  @override
  String get activeBurn => 'செயலில் எரித்தது';

  @override
  String get duration => 'கால அளவு';

  @override
  String get exercises => 'பயிற்சிகள்';

  @override
  String get totalVolume => 'மொத்த அளவு';

  @override
  String get newPersonalRecord => 'புதிய தனிப்பட்ட சாதனை!';

  @override
  String get howDidItFeel => 'இந்த உடற்பயிற்சி எப்படி இருந்தது?';

  @override
  String get saveAndReturn => 'சேமித்துத் திரும்பு';

  @override
  String get workoutSavedSynced => 'உடற்பயிற்சி சேமிக்கப்பட்டது.';

  @override
  String get targetMuscles => 'இலக்குத் தசைகள்';

  @override
  String get sets => 'செட்கள்';

  @override
  String get reps => 'முறைகள்';

  @override
  String get rest => 'ஓய்வு';

  @override
  String get whyThisExercise => 'ஏன் இந்தப் பயிற்சி? (பயிற்சியாளர் குறிப்பு)';

  @override
  String get howToPerform => 'செய்யும் முறை';

  @override
  String get favourited => 'பிடித்தவையில் சேர்க்கப்பட்டது';

  @override
  String get favourite => 'பிடித்தவையில் சேர்';

  @override
  String get inWorkoutPlan => 'உடற்பயிற்சித் திட்டத்தில் உள்ளது';

  @override
  String get addToWorkout => 'உடற்பயிற்சியில் சேர்';

  @override
  String get workoutBuilder => 'உடற்பயிற்சி உருவாக்கி';

  @override
  String get routineName => 'பயிற்சித் திட்டப் பெயர்';

  @override
  String get noExercisesSelected =>
      'பயிற்சிகள் எதுவும் தேர்ந்தெடுக்கப்படவில்லை.\nஏதேனும் பயிற்சி அட்டையில் \"உடற்பயிற்சியில் சேர்\" என்பதைத் தட்டவும்.';

  @override
  String get saveWorkout => 'உடற்பயிற்சியைச் சேமி';

  @override
  String get exerciseLibrary => 'பயிற்சி நூலகம்';

  @override
  String get searchExercises => 'பயிற்சிகளைத் தேடு (எ.கா. chest dumbbell)';

  @override
  String get trainerCues => 'பயிற்சியாளர் குறிப்புகள்';

  @override
  String get noExercisesMatch =>
      'உங்கள் வடிகட்டிகளுக்குப் பொருந்தும் பயிற்சிகள் இல்லை';

  @override
  String get resetFilters => 'வடிகட்டிகளை மீட்டமை';

  @override
  String get demo => 'டெமோ';

  @override
  String get added => 'சேர்க்கப்பட்டது';

  @override
  String get readyToBuild => 'உங்கள் பயிற்சித் திட்டத்தை உருவாக்கத் தயார்';

  @override
  String get buildWorkout => 'உடற்பயிற்சியை உருவாக்கு';

  @override
  String trainerDietTitle(String name) {
    return '$name · உணவுத் திட்டம்';
  }

  @override
  String dietEatenToday(String calories, String protein) {
    return 'இன்று உண்டது: $calories kcal · $protein கி புரதம்';
  }

  @override
  String dietOfTarget(String target) {
    return '$target kcal-இல்';
  }

  @override
  String dietWater(String amount) {
    return 'தண்ணீர்: $amount மி.லி.';
  }

  @override
  String dietWaterOfTarget(String amount, String target) {
    return 'தண்ணீர்: $amount / $target மி.லி.';
  }

  @override
  String dietAdherence(
      String followed, String modified, String skipped, String notLogged) {
    return 'பின்பற்றியது $followed · மாற்றியது $modified · தவிர்த்தது $skipped · பதிவு இல்லை $notLogged';
  }

  @override
  String get mealBreakfast => 'காலை உணவு';

  @override
  String get mealMorningSnack => 'காலைச் சிற்றுண்டி';

  @override
  String get mealLunch => 'மதிய உணவு';

  @override
  String get mealEveningSnack => 'மாலைச் சிற்றுண்டி';

  @override
  String get mealDinner => 'இரவு உணவு';

  @override
  String get mealPreWorkout => 'உடற்பயிற்சிக்கு முன்';

  @override
  String get mealPostWorkout => 'உடற்பயிற்சிக்குப் பின்';

  @override
  String trainerSessionStarted(String name) {
    return '$name உடன் அமர்வு தொடங்கியது';
  }

  @override
  String trainerSessionStarting(String name) {
    return '$name உடன் அமர்வு தொடங்குகிறது';
  }

  @override
  String trainerWeightAttendance(String weight, String attendance) {
    return 'எடை: $weight · வருகை: $attendance';
  }

  @override
  String trainerAddedExercise(String name) {
    return '$name உடற்பயிற்சியில் சேர்க்கப்பட்டது';
  }

  @override
  String trainerAssignTo(String name) {
    return '\"$name\"-ஐ இவருக்கு ஒதுக்கு:';
  }

  @override
  String trainerAssigned(String workout, String name) {
    return '$workout $name-க்கு ஒதுக்கப்பட்டது';
  }

  @override
  String trainerExercisesCount(int count) {
    return 'பயிற்சிகள் ($count)';
  }

  @override
  String trainerSetsRepsWeight(String sets, String reps, String weight) {
    return '$sets செட் × $reps முறை · $weight';
  }

  @override
  String trainerRest(String value) {
    return 'ஓய்வு: $value';
  }

  @override
  String trainerTempo(String value) {
    return 'வேகம்: $value';
  }

  @override
  String adminOwnerPlan(String owner, String plan) {
    return 'உரிமையாளர்: $owner · $plan';
  }

  @override
  String comingSoon(String feature) {
    return '$feature விரைவில் வரும்';
  }

  @override
  String onboardingStep(int current, int total) {
    return 'படி $current / $total';
  }

  @override
  String get onboarding1Lead => 'நிர்வகி. பயிற்சி செய்.';

  @override
  String get onboarding1Accent => 'வளர்.';

  @override
  String get onboarding1Body =>
      'ஜிம், ஃபிட்னஸ் ஸ்டுடியோ என அனைத்து ஃபிட்னஸ் வணிகங்களுக்கும் ஒரே ஆப்: செக்-இன், மெம்பர்ஷிப், கட்டணங்கள், பயிற்சி. உரிமையாளர்கள், பயிற்சியாளர்கள், உறுப்பினர்கள் அனைவருக்கும்.';

  @override
  String get onboarding2Lead => 'நிர்வகியுங்கள்';

  @override
  String get onboarding2Accent => 'உறுப்பினர்களை';

  @override
  String get onboarding2Tail => 'எளிதாக';

  @override
  String get onboarding2Body =>
      'ஒவ்வொரு உறுப்பினருக்கும் மெம்பர்ஷிப், வருகை, நிலுவைகள் — காலாவதியாகும் முன்பே எச்சரிக்கை.';

  @override
  String get onboarding3Lead => 'முக்கியமான';

  @override
  String get onboarding3Accent => 'நுண்ணறிவுகள்';

  @override
  String get onboarding3Body =>
      'செக்-இன், புதுப்பித்தல், வருவாய் ஒரே பார்வையில் — உறுப்பினர்கள் விலகும் முன்பே செயல்படலாம்.';

  @override
  String get trainerAdded => 'பயிற்சியாளர் சேர்க்கப்பட்டார்';

  @override
  String get trainerAddFailed =>
      'பயிற்சியாளரைச் சேர்க்க முடியவில்லை. விவரங்களைச் சரிபார்க்கவும்.';

  @override
  String get addNewTrainer => 'புதிய பயிற்சியாளரைச் சேர்';

  @override
  String get trainerNameHint => 'எ.கா. Arun Kumar';

  @override
  String get trainerNameRequired => 'பயிற்சியாளர் பெயர் தேவை';

  @override
  String get mobileRequiredLabel => 'மொபைல் எண் *';

  @override
  String get mobileRequired => 'மொபைல் எண் தேவை';

  @override
  String get emailOptional => 'மின்னஞ்சல் முகவரி (விருப்பத்தேர்வு)';

  @override
  String get specialization => 'சிறப்புத் துறை';

  @override
  String get hourlyRateOptional => 'மணிநேரக் கட்டணம் (விருப்பத்தேர்வு)';

  @override
  String get bioOptional => 'சுயவிவரம் / அனுபவம் (விருப்பத்தேர்வு)';

  @override
  String get bioHint =>
      'எ.கா. 5+ ஆண்டு அனுபவமுள்ள சான்றிதழ் பெற்ற பயிற்சியாளர்…';

  @override
  String get saveTrainer => 'பயிற்சியாளரைச் சேமி';

  @override
  String get openFromMyClients =>
      'செய்தி அனுப்ப அல்லது உணவுத் திட்டத்தைப் பார்க்க, என் வாடிக்கையாளர்கள் பகுதியிலிருந்து இவரைத் திறக்கவும்.';

  @override
  String get message => 'செய்தி';

  @override
  String get dietPlan => 'உணவுத் திட்டம்';

  @override
  String get errorLoadAdherence =>
      'உணவுத் திட்டப் பின்பற்றலை ஏற்ற முடியவில்லை.';

  @override
  String get noDietPlan => 'உணவுத் திட்டம் எதுவும் ஒதுக்கப்படவில்லை.';

  @override
  String get dietAdherenceTitle =>
      'உணவுத் திட்டப் பின்பற்றல் · கடந்த 7 நாட்கள்';

  @override
  String get myClients => 'என் வாடிக்கையாளர்கள்';

  @override
  String get searchClients => 'வாடிக்கையாளர்களைத் தேடு';

  @override
  String get activeMembershipsOnly => 'செயலில் உள்ள மெம்பர்ஷிப்கள் மட்டும்';

  @override
  String get noClientsAssigned =>
      'இன்னும் உங்களுக்கு உறுப்பினர்கள் யாரும் ஒதுக்கப்படவில்லை.';

  @override
  String get noClientsMatch =>
      'உங்கள் தேடலுக்குப் பொருந்தும் வாடிக்கையாளர்கள் இல்லை.';

  @override
  String get noDietPlanMember =>
      'உங்கள் பயிற்சியாளர் இன்னும் உணவுத் திட்டத்தை ஒதுக்கவில்லை.';

  @override
  String get noDietPlanTrainer =>
      'உணவுத் திட்டம் இன்னும் இல்லை. வாடிக்கையாளரின் பக்கத்திலிருந்து ஒதுக்கவும்.';

  @override
  String get addWater => '+250 மி.லி.';

  @override
  String get coachingWorkspace => 'பயிற்சிப் பணியிடம்';

  @override
  String get todaysClients => 'இன்றைய வாடிக்கையாளர்கள்';

  @override
  String get pendingPlans => 'நிலுவையில் உள்ள திட்டங்கள்';

  @override
  String get clientChat => 'வாடிக்கையாளர் அரட்டை';

  @override
  String get todaysSessions => 'இன்றைய அமர்வுகள்';

  @override
  String get fullSchedule => 'முழு அட்டவணை →';

  @override
  String get nextUp => 'அடுத்தது';

  @override
  String get startSession => 'அமர்வைத் தொடங்கு';

  @override
  String get myProfile => 'என் சுயவிவரம்';

  @override
  String get mySchedule => 'என் அட்டவணை';

  @override
  String get workoutTemplates => 'உடற்பயிற்சி மாதிரிகள்';

  @override
  String get dietTemplates => 'உணவுத் திட்ட மாதிரிகள்';

  @override
  String get start => 'தொடங்கு';

  @override
  String get upcoming => 'வரவிருக்கிறது';

  @override
  String get assignToClient => 'வாடிக்கையாளருக்கு ஒதுக்கு';

  @override
  String get assignNow => 'ஒதுக்கு';

  @override
  String get programTitle => 'திட்டத்தின் தலைப்பு';

  @override
  String get addExercise => 'பயிற்சியைச் சேர்';

  @override
  String get saveAsTemplate => 'ஜிம் மாதிரியாகச் சேமி';

  @override
  String get notOnPlan => 'உங்கள் திட்டத்தில் இல்லை';

  @override
  String get errorLoadInsights => 'நுண்ணறிவுகளை ஏற்ற முடியவில்லை';

  @override
  String get insightsUpgrade =>
      'வணிக நுண்ணறிவுகள் உங்கள் ஜிம்மின் திட்டத்தில் இல்லை.';

  @override
  String get summaryByAi => 'AI உருவாக்கிய சுருக்கம்';

  @override
  String get summary => 'சுருக்கம்';

  @override
  String get whatStandsOut => 'கவனிக்க வேண்டியவை';

  @override
  String get suggestedNextSteps => 'பரிந்துரைக்கப்படும் அடுத்த படிகள்';

  @override
  String get goalMuscleGain => 'தசை வளர்ச்சி';

  @override
  String get goalFatLoss => 'கொழுப்புக் குறைப்பு';

  @override
  String get goalStrength => 'வலிமை';

  @override
  String get goalEndurance => 'சகிப்புத்தன்மை & ஸ்டாமினா';

  @override
  String get goalWellness => 'பொது உடல்நலம்';

  @override
  String get expBeginner => 'தொடக்கநிலை (< 1 ஆண்டு)';

  @override
  String get expIntermediate => 'இடைநிலை (1–3 ஆண்டுகள்)';

  @override
  String get expAdvanced => 'மேம்பட்டநிலை (3+ ஆண்டுகள்)';

  @override
  String get equipFullGym => 'முழு ஜிம்';

  @override
  String get equipDumbbells => 'டம்பெல்ஸ் & பெஞ்ச்';

  @override
  String get equipBodyweight => 'வீட்டில் உடல் எடைப் பயிற்சி';

  @override
  String get safetyGuidelines => 'பாதுகாப்பு வழிகாட்டுதல்கள்';

  @override
  String get aiPowered => 'AI இயக்கம்';

  @override
  String get tailoredRoutine => 'உங்கள் தனிப்பட்ட பயிற்சித் திட்டம்';

  @override
  String get aiCoachIntro =>
      'உங்கள் உபகரணங்கள் மற்றும் இலக்குகளுக்கு ஏற்ற படிப்படியான திட்டத்தை உருவாக்க சில கேள்விகளுக்குப் பதிலளிக்கவும்.';

  @override
  String get aiQ1 => '1. உங்கள் முக்கிய உடற்பயிற்சி இலக்கு என்ன?';

  @override
  String get aiQ2 => '2. பயிற்சி அனுபவம்';

  @override
  String get aiQ3 => '3. வாரத்திற்குப் பயிற்சி நாட்கள்';

  @override
  String get aiQ4 => '4. கிடைக்கும் உபகரணங்கள்';

  @override
  String get generateRoutine => 'என் திட்டத்தை உருவாக்கு';

  @override
  String get personalizeAi => 'தனிப்பயனாக்கு';

  @override
  String get noPlanForCriteria => 'இந்தத் தேர்வுகளுக்குத் திட்டம் இல்லை.';

  @override
  String get aiTailored => 'AI உருவாக்கியது';

  @override
  String get verifiedSplit => 'பயிற்சியாளர் சரிபார்த்த திட்டம்';

  @override
  String get startThisWorkout => 'இந்த உடற்பயிற்சியைத் தொடங்கு';

  @override
  String get coachTips => 'பயிற்சியாளர் குறிப்புகள்';

  @override
  String get safetyDisclaimerTitle => 'பாதுகாப்பு & மருத்துவ மறுப்புரை';

  @override
  String get safetyDisclaimerBody =>
      'Repsi AI உடற்பயிற்சி பயிற்சியாளர் விளையாட்டு அறிவியல் மற்றும் தானியங்கி உருவாக்கத்தின் அடிப்படையில் பொதுவான பயிற்சிப் பரிந்துரைகளை வழங்குகிறது. இது தனிப்பட்ட மருத்துவ ஆலோசனை அல்லது உடற்பயிற்சி ஆலோசனைக்கு மாற்றல்ல. தலைச்சுற்றல், கூர்மையான வலி அல்லது மூச்சுத் திணறல் ஏற்பட்டால் உடனே பயிற்சியை நிறுத்தவும்.';

  @override
  String get understood => 'புரிந்தது';

  @override
  String get aiPlanUpperLowerTitle =>
      '4 நாள் மேல் / கீழ் உடல் பயிற்சித் திட்டம்';

  @override
  String get aiPlanUpperLowerBody =>
      'படிப்படியாகச் சுமையை அதிகரிக்கும், மூட்டுகள் மீள நேரம் தரும் சமநிலையான தசை வளர்ச்சித் திட்டம்.';

  @override
  String get aiPlanFatLossTitle => 'வளர்சிதை மாற்றப் பயிற்சித் திட்டம்';

  @override
  String get aiPlanFatLossBody =>
      'தசையைத் தக்கவைத்து அதிகக் கலோரிகளை எரிக்க, குறுகிய ஓய்வுடன் கூடிய கூட்டுப் பயிற்சிகள்.';

  @override
  String get aiPlanStrengthTitle => 'அடிப்படை வலிமைத் திட்டம்';

  @override
  String get aiPlanStrengthBody =>
      'அதிகபட்ச வலிமைக்காக RPE 8–9 அளவில் பல மூட்டுகளை இயக்கும் பார்பெல் பயிற்சிகள்.';

  @override
  String get aiDay1 => 'நாள் 1: மேல் உடல் சக்தி';

  @override
  String get aiCueBench =>
      'குதிகால் வழியாக அழுத்தி, முதுகில் லேசான வளைவைப் பராமரிக்கவும்';

  @override
  String get aiCueRow =>
      'முதுகுத்தண்டை நேராக வைத்து, மார்பெலும்பு நோக்கி இழுக்கவும்';

  @override
  String get aiDay2 => 'நாள் 2: கீழ் உடல் தசை வளர்ச்சி';

  @override
  String get aiCueSquat =>
      'முழங்கால்களையும் இடுப்பையும் ஒரே நேரத்தில் மடக்கவும்';

  @override
  String get aiCueRdl =>
      'முழங்கால்களை லேசாக மடக்கி இடுப்பைப் பின்னால் தள்ளி, தொடைப் பின்தசைகளில் உணரவும்';

  @override
  String get aiDay3 => 'நாள் 3: மேல் உடல் & கைகள்';

  @override
  String get aiDay4 => 'நாள் 4: கீழ் உடல் & மையத் தசைகள்';

  @override
  String get aiTipHydrate =>
      'பயிற்சிக்கு முன் குறைந்தது 500 மி.லி. தண்ணீர் குடிக்கவும்.';

  @override
  String get aiTipWarmup =>
      '5–10 நிமிட அசைவுப் பயிற்சி மற்றும் ஒவ்வொரு கூட்டுப் பயிற்சிக்கும் 2 லேசான செட்களுடன் வார்ம்-அப் செய்யவும்.';

  @override
  String get aiTipProgress =>
      'ஒவ்வொரு 1–2 வாரத்திற்கும் முக்கியப் பயிற்சிகளில் எடை அல்லது முறைகளை அதிகரிக்க முயலவும்.';

  @override
  String get aiPersonalisedNotice => 'Repsi AI மூலம் தனிப்பயனாக்கப்பட்டது';

  @override
  String get aiDisclaimer =>
      'புதிய பயிற்சித் திட்டத்தைத் தொடங்கும் முன் எப்போதும் மருத்துவரை அணுகவும். உடலின் சமிக்ஞைகளைக் கவனித்து, அசாதாரண அசௌகரியம் இருந்தால் நிறுத்தவும்.';

  @override
  String get aiWorkoutDay => 'உடற்பயிற்சி நாள்';

  @override
  String get aiPersonalPlan => 'தனிப்பட்ட உடற்பயிற்சித் திட்டம்';

  @override
  String get aiDisclaimerShort =>
      'உடற்பயிற்சித் திட்டத்தைத் தொடங்கும் முன் எப்போதும் மருத்துவரை அணுகவும்.';

  @override
  String get platformAnalytics => 'தள பகுப்பாய்வு';

  @override
  String get platformMrrGrowth => 'தள MRR வளர்ச்சி';

  @override
  String get platformHealth => 'தளத்தின் நிலை';

  @override
  String get apiResponseTime => 'API பதில் நேரம் (P95)';

  @override
  String get activeGymLicences => 'செயலில் உள்ள ஜிம் உரிமங்கள்';

  @override
  String get totalCheckinsToday => 'மொத்த செக்-இன்கள் (இன்று)';

  @override
  String get systemAdmin => 'கணினி நிர்வாகி';

  @override
  String get platformMetrics => 'தளம் முழுவதுமான அளவீடுகள்';

  @override
  String get totalGyms => 'மொத்த ஜிம்கள்';

  @override
  String get plusThreeThisMonth => 'இந்த மாதம் +3';

  @override
  String get activeUsers => 'செயலில் உள்ள பயனர்கள்';

  @override
  String get payingMembers => 'கட்டணம் செலுத்தும் உறுப்பினர்கள்';

  @override
  String get acrossAllGyms => 'அனைத்து ஜிம்களிலும்';

  @override
  String get platformRevenue => 'தள வருவாய்';

  @override
  String get mrrThisMonth => 'இந்த மாத MRR';

  @override
  String get subscriptions => 'சந்தாக்கள்';

  @override
  String get allServicesOk => 'அனைத்துச் சேவைகளும் இயங்குகின்றன';

  @override
  String get searchGymsHint => 'பெயர் அல்லது உரிமையாளர் மூலம் ஜிம்களைத் தேடு…';

  @override
  String get systemSettings => 'கணினி அமைப்புகள்';

  @override
  String get securityCompliance => 'பாதுகாப்பு & இணக்கம்';

  @override
  String get apiWebhooks => 'API & வெப்ஹூக்குகள்';

  @override
  String get systemAlerts => 'கணினி எச்சரிக்கைகள்';

  @override
  String get platformSupport => 'தள ஆதரவு';

  @override
  String get systemAdminSettings => 'நிர்வாக அமைப்புகள்';

  @override
  String get superAdministrator => 'சூப்பர் நிர்வாகி';

  @override
  String get searchUsersHint => 'அனைத்து ஜிம்களிலும் பயனர்களைத் தேடு…';

  @override
  String get skip => 'தவிர்';

  @override
  String get getStarted => 'தொடங்குங்கள்';

  @override
  String get next => 'அடுத்து';

  @override
  String get gymPass => 'செக்-இன் பாஸ்';

  @override
  String get checkedIn => 'செக்-இன் ஆனது';

  @override
  String get dashboard => 'டாஷ்போர்டு';

  @override
  String get revenue => 'வருவாய்';

  @override
  String get dailyCheckins => 'தினசரி செக்-இன்கள்';

  @override
  String get mealSnack => 'சிற்றுண்டி';

  @override
  String get mealStatusEaten => 'உண்டது';

  @override
  String get mealStatusModified => 'மாற்றப்பட்டது';

  @override
  String get mealStatusSkipped => 'தவிர்க்கப்பட்டது';

  @override
  String dashTrendPercent(String value) {
    return '$value%';
  }

  @override
  String get myCustomRoutine => 'என் பயிற்சித் திட்டம்';

  @override
  String get yourGymLinkPlaceholder => 'your-gym';

  @override
  String memberNoteMeta(String author, String date) {
    return '$author · $date';
  }

  @override
  String get membershipPayment => 'மெம்பர்ஷிப் கட்டணம்';

  @override
  String get languageMenuSubtitle => 'ஆப் மொழியைத் தேர்ந்தெடுக்கவும்';

  @override
  String get specPersonalTraining => 'தனிப்பட்ட பயிற்சி';

  @override
  String get specHiit => 'HIIT & ஃபங்க்ஷனல்';

  @override
  String get specCrossfit => 'CrossFit';

  @override
  String get specYoga => 'யோகா & நெகிழ்வுத்தன்மை';

  @override
  String get specRehab => 'மறுவாழ்வுப் பயிற்சி';

  @override
  String get specGeneral => 'பொது உடற்தகுதி';

  @override
  String get exCatChest => 'மார்பு';

  @override
  String get exCatBack => 'முதுகு';

  @override
  String get exCatLegs => 'கால்கள்';

  @override
  String get exCatShoulders => 'தோள்கள்';

  @override
  String get exCatArms => 'கைகள்';

  @override
  String get exCatCore => 'மையத் தசைகள்';

  @override
  String get exCatCardio => 'கார்டியோ';

  @override
  String get exCatFullBody => 'முழு உடல்';

  @override
  String get exEqAll => 'அனைத்து உபகரணங்கள்';

  @override
  String get exEqNone => 'உபகரணம் இல்லை';

  @override
  String get exEqDumbbells => 'டம்பெல்ஸ்';

  @override
  String get exEqBarbell => 'பார்பெல்';

  @override
  String get exEqCable => 'கேபிள்';

  @override
  String get exEqMachine => 'இயந்திரம்';

  @override
  String get exEqKettlebell => 'கெட்டில்பெல்';

  @override
  String get exEqBand => 'ரெசிஸ்டன்ஸ் பேண்ட்';

  @override
  String get exEqSmith => 'ஸ்மித் இயந்திரம்';

  @override
  String get exLvlAll => 'அனைத்து நிலைகள்';

  @override
  String get exLvlBeginner => 'தொடக்கநிலை';

  @override
  String get exLvlIntermediate => 'இடைநிலை';

  @override
  String get exLvlAdvanced => 'மேம்பட்டநிலை';

  @override
  String get exTypeStrength => 'வலிமை';

  @override
  String get exTypeHypertrophy => 'தசை வளர்ச்சி';

  @override
  String get exTypeEndurance => 'சகிப்புத்தன்மை';

  @override
  String get exMuscleMidChest => 'நடு மார்பு';

  @override
  String get exMuscleUpperChest => 'மேல் மார்பு';

  @override
  String get exMuscleFrontDelts => 'முன் தோள்';

  @override
  String get exMuscleTriceps => 'ட்ரைசெப்ஸ்';

  @override
  String get exMuscleBiceps => 'பைசெப்ஸ்';

  @override
  String get exMuscleQuads => 'முன் தொடைத் தசை';

  @override
  String get exMuscleHamstrings => 'பின் தொடைத் தசை';

  @override
  String get exMuscleGlutes => 'பிட்டத் தசைகள்';

  @override
  String get exMuscleLowerBack => 'கீழ் முதுகு';

  @override
  String get exMuscleLats => 'லாட்ஸ்';

  @override
  String get exMuscleRearDelts => 'பின் தோள்';

  @override
  String get exMuscleForearms => 'முன்கைகள்';

  @override
  String get exMuscleLowerAbs => 'கீழ் வயிற்றுத் தசை';

  @override
  String get exMuscleGrip => 'பிடி வலிமை';

  @override
  String get exMuscleUpperBack => 'மேல் முதுகு & ரோம்பாய்ட்ஸ்';

  @override
  String get exMuscleTraps => 'ட்ரேப்ஸ்';

  @override
  String get exMuscleObliques => 'பக்க வயிற்றுத் தசை';

  @override
  String get exMuscleHipFlexors => 'இடுப்பு மடக்கும் தசைகள்';

  @override
  String get exStepBench1 =>
      'கண்கள் பாருக்கு நேர் கீழே இருக்கும்படி பெஞ்சில் படுக்கவும்.';

  @override
  String get exStepBench2 =>
      'தோள் அகலத்தைவிடச் சற்று அகலமாகப் பார்பெல்லைப் பிடிக்கவும்.';

  @override
  String get exStepBench3 =>
      'எடையை ரேக்கிலிருந்து எடுத்து, மையத் தசைகளை இறுக்கி, தோள்பட்டை எலும்புகளை ஒன்றாக அழுத்தவும்.';

  @override
  String get exStepBench4 =>
      'கட்டுப்பாட்டுடன் பாரை மார்பெலும்பின் கீழ்ப்பகுதி நோக்கி இறக்கவும்.';

  @override
  String get exStepBench5 => 'வேகமாக மேலே அழுத்தி கைகளை முழுமையாக நீட்டவும்.';

  @override
  String get exNoteBench =>
      'பாதங்களைத் தரையில் உறுதியாக அழுத்தி, முதுகை இயல்பான நிலையில் வைக்கவும்.';

  @override
  String get exStepIncline1 =>
      'சரிசெய்யக்கூடிய பெஞ்சை 30 முதல் 45 டிகிரி சாய்வில் அமைக்கவும்.';

  @override
  String get exStepIncline2 =>
      'பின்னால் சாயும்போது டம்பெல்களைத் தோள் உயரத்துக்குக் கொண்டு வரவும்.';

  @override
  String get exStepIncline3 =>
      'இரண்டு டம்பெல்களையும் நேராக மேலே அழுத்தி, உச்சியில் மேல் மார்பை இறுக்கவும்.';

  @override
  String get exStepIncline4 =>
      'மேல் கைகள் தரைக்கு இணையாகும் வரை கட்டுப்பாட்டுடன் இறக்கவும்.';

  @override
  String get exNoteIncline =>
      'தோள்களைப் பாதுகாக்க முழங்கைகளைச் சுமார் 45 டிகிரியில் உடலுக்கு அருகே வைக்கவும்.';

  @override
  String get exStepSquat1 => 'பார்பெல்லை மேல் முதுகின் மீது வைக்கவும்.';

  @override
  String get exStepSquat2 =>
      'பாதங்களைத் தோள் அகலத்துக்கு விரித்து, கால்விரல்கள் சற்று வெளிநோக்கி இருக்கும்படி நிற்கவும்.';

  @override
  String get exStepSquat3 =>
      'இடுப்பையும் முழங்கால்களையும் ஒன்றாக மடக்கி ஸ்குவாட் நிலைக்கு இறங்கவும்.';

  @override
  String get exStepSquat4 =>
      'தொடைகள் தரைக்கு இணையாகும் வரை அல்லது அதற்குக் கீழே இறங்கவும்.';

  @override
  String get exStepSquat5 =>
      'நடுப்பாதம் வழியாக அழுத்தி மீண்டும் எழுந்து நிற்கவும்.';

  @override
  String get exNoteSquat =>
      'ஆழம் வசதியாக இருந்தால், இந்த வாரம் உங்கள் அதிக எடை செட்டில் 5 கி.கி. சேர்க்கவும்.';

  @override
  String get exStepLat1 =>
      'தோள் அகலத்தைவிட அகலமாக, உள்ளங்கை கீழ்நோக்கிய பிடியில் அகலமான பாரைப் பிடிக்கவும்.';

  @override
  String get exStepLat2 =>
      'தொடைப் பட்டைகள் முழங்கால்களை உறுதியாக அழுத்தும்படி நேராக அமரவும்.';

  @override
  String get exStepLat3 =>
      'சற்று (சுமார் 10–15 டிகிரி) பின்னால் சாய்ந்து, பாரை மேல் மார்பு நோக்கி இழுக்கவும்.';

  @override
  String get exStepLat4 =>
      'கீழ் நிலையில் லாட் தசைகளை இறுக்கி, பின் கட்டுப்பாட்டுடன் திரும்பவும்.';

  @override
  String get exStepOhp1 => 'முதுகுத் தாங்கியுள்ள பெஞ்சில் நேராக அமரவும்.';

  @override
  String get exStepOhp2 =>
      'உள்ளங்கைகள் முன்னோக்கி இருக்கும்படி டம்பெல்களைத் தோள் உயரத்தில் பிடிக்கவும்.';

  @override
  String get exStepOhp3 =>
      'கைகள் நீளும் வரை டம்பெல்களை நேராகத் தலைக்கு மேலே அழுத்தவும்.';

  @override
  String get exStepOhp4 =>
      'கட்டுப்பாட்டுடன் மீண்டும் தோள் உயரத்துக்கு இறக்கவும்.';

  @override
  String get exNoteOhp =>
      'கீழ் முதுகைப் பெஞ்சிலிருந்து விலக்கி வளைக்க வேண்டாம்.';

  @override
  String get exStepCurl1 => '45 டிகிரி சாய்வுப் பெஞ்சில் சாய்ந்து அமரவும்.';

  @override
  String get exStepCurl2 =>
      'உள்ளங்கைகள் முன்னோக்கி இருக்கும்படி டம்பெல்கள் பக்கவாட்டில் நேராகத் தொங்கட்டும்.';

  @override
  String get exStepCurl3 => 'மேல் கைகளை அசைக்காமல் எடைகளை மேலே மடக்கவும்.';

  @override
  String get exStepCurl4 =>
      'உச்சியில் சற்று நிறுத்தி, பின் 3 விநாடிகளில் இறக்கவும்.';

  @override
  String get exStepLegRaise1 =>
      'உள்ளங்கை கீழ்நோக்கிய பிடியில் புல்-அப் பாரில் தொங்கவும்.';

  @override
  String get exStepLegRaise2 =>
      'கால்களை நேராகவோ முழங்காலில் சற்று மடக்கியோ வைக்கவும்.';

  @override
  String get exStepLegRaise3 =>
      'ஆடாமல், வயிற்றுத் தசைகளைப் பயன்படுத்திக் கால்களை இடுப்பு உயரத்துக்கு உயர்த்தவும்.';

  @override
  String get exStepLegRaise4 => 'மெதுவாக மீண்டும் இறக்கவும்.';

  @override
  String get exStepRow1 =>
      'முதுகை நேராக வைத்து, முழங்கால்களைச் சற்று மடக்கி இடுப்பிலிருந்து முன்னோக்கிக் குனியவும்.';

  @override
  String get exStepRow2 => 'டம்பெல்கள் தோள்களுக்கு நேர் கீழே தொங்கட்டும்.';

  @override
  String get exStepRow3 =>
      'முழங்கைகளை மேலே உயர்த்தி, டம்பெல்களை இடுப்பு நோக்கி இழுக்கவும்.';

  @override
  String get exStepRow4 => 'உச்சியில் தோள்பட்டை எலும்புகளை ஒன்றாக அழுத்தவும்.';

  @override
  String get exNoteRow =>
      'லாட் தசைகளுக்கு வேலை கொடுக்க, பைசெப்ஸால் அல்ல, முழங்கைகளால் இழுக்கவும்.';

  @override
  String get gymMachinesTitle => 'உடற்பயிற்சி இயந்திரங்கள் & உபகரணங்கள்';

  @override
  String get machineStatusAvailable => 'கிடைக்கக்கூடியது';

  @override
  String get machineStatusInUse => 'பயன்பாட்டில் உள்ளது';

  @override
  String get machineStatusMaintenance => 'பராமரிப்பில் உள்ளது';

  @override
  String get machineStatusUnavailable => 'கிடைக்கவில்லை';

  @override
  String machineCategoryPrefix(String category, String targets) {
    return 'வகை: $category · இலக்குகள்: $targets';
  }

  @override
  String get premiumPlan => 'பிரீமியம் திட்டம்';

  @override
  String get membershipStartDate => 'தொடக்க தேதி';

  @override
  String get membershipExpires => 'காலாவதியாகிறது';

  @override
  String get paymentHistory => 'கட்டண வரலாறு';

  @override
  String get myProgress => 'என் முன்னேற்றம்';

  @override
  String get tabWeight => 'எடை';

  @override
  String get tabMeasurements => 'அளவீடுகள்';

  @override
  String get tabAttendance => 'வருகை';

  @override
  String get tabPRs => 'சாதனைகள்';

  @override
  String get bmiTitle => 'பிஎம்ஐ (BMI)';

  @override
  String calculatedHeight(String height) {
    return 'கணக்கிடப்பட்டது ($height செ.மீ)';
  }

  @override
  String get bmiHealthNote =>
      'BMI என்பது உயரம் & எடையை அடிப்படையாகக் கொண்ட ஒரு மதிப்பீடு. வலிமை மற்றும் உடற்கட்டமைப்பு ஆகியவை உங்கள் முதன்மை ஆரோக்கிய குறிகாட்டிகள்.';

  @override
  String get logMetricsButton => 'எடை & உடல் அளவுகளைப் பதிவு செய்';

  @override
  String startedWeightSubtitle(String weight, String date) {
    return '$weight கிலோவிலிருந்து (தொடங்கியது $date)';
  }

  @override
  String get weightProgressTitle => 'எடை முன்னேற்றம்';

  @override
  String get measureChest => 'மார்பு';

  @override
  String get measureWaist => 'இடுப்பு';

  @override
  String get measureArms => 'கைகள்';

  @override
  String get measureThighs => 'தொடைகள்';

  @override
  String get benchPressExercise => 'பெஞ்ச் பிரஸ்';

  @override
  String get squatExercise => 'ஸ்குவாட்';

  @override
  String get deadliftExercise => 'டெட்லிஃப்ட்';

  @override
  String get outdoorRunningGps => 'வெளிப்புற ஓட்ட ஜிபிஎஸ்';

  @override
  String get runDistance => 'தூரம்';

  @override
  String get runKilometers => 'கிலோமீட்டர்கள்';

  @override
  String get runTime => 'நேரம்';

  @override
  String get runPace => 'வேகம்';

  @override
  String get runCalories => 'கலோரிகள்';

  @override
  String get liveGpsMap => 'நேரலை ஜிபிஎஸ் வரைபடக் காட்சி';

  @override
  String get recentRunHistory => 'சமீபத்திய ஓட்ட வரலாறு';

  @override
  String get morningRun => 'காலை ஓட்டம்';

  @override
  String runPacePerKm(String pace) {
    return '$pace /கி.மீ';
  }

  @override
  String runHistorySummary(String time, String pace) {
    return 'நேரம்: $time · சராசரி வேகம்: $pace /கி.மீ';
  }

  @override
  String get timeYesterday => 'நேற்று';

  @override
  String get pauseRun => 'ஓட்டத்தை இடைநிறுத்து';

  @override
  String get startRun => 'ஓடத் தொடங்கு';

  @override
  String get workoutPlanTitle => 'உடற்பயிற்சி திட்டம்';

  @override
  String exercisesCount(int count) {
    return 'பயிற்சிகள் ($count)';
  }

  @override
  String exercisesDuration(int count, int duration) {
    return '$count பயிற்சிகள் · $duration நிமிடம்';
  }

  @override
  String adminUptime(String percent) {
    return '$percent% இயங்கு நேரம்';
  }

  @override
  String adminMom(String percent) {
    return '$percent% மாத வளர்ச்சி (MoM)';
  }

  @override
  String adminTrialingCount(int count) {
    return '$count சோதனைக் கணக்குகள்';
  }

  @override
  String adminFullAccess(String email) {
    return '$email · முழு அனுமதி';
  }

  @override
  String get compoundHypertrophy => 'கூட்டுப் பயிற்சி · தசை வளர்ச்சி';

  @override
  String get commonSave => 'சேமி';

  @override
  String get commonSaved => 'சேமிக்கப்பட்டது';

  @override
  String get startWorkout => 'பயிற்சியைத் தொடங்கு';

  @override
  String get languageBeta => 'பீட்டா';

  @override
  String get languageBetaNote =>
      'பீட்டா எனக் குறிக்கப்பட்ட மொழிகள் புதிய மொழிபெயர்ப்புகள்; சில பிழைகள் இருக்கலாம். ஆங்கிலம் எப்போதும் முழுமையானது.';

  @override
  String get appearance => 'தோற்றம்';

  @override
  String get themeSystem => 'போன் அமைப்பு';

  @override
  String get themeLight => 'வெளிர்';

  @override
  String get themeDark => 'இருள்';

  @override
  String get commonDone => 'முடிந்தது';

  @override
  String get letsTrain => 'பயிற்சி செய்வோம்';

  @override
  String get viewAll => 'அனைத்தும்';

  @override
  String get tomorrow => 'நாளை';

  @override
  String get yesterday => 'நேற்று';

  @override
  String get thisWeek => 'இந்த வாரம்';

  @override
  String get decline => 'நிராகரி';

  @override
  String get pause => 'இடைநிறுத்து';

  @override
  String get resume => 'தொடர்';

  @override
  String get past => 'முந்தையவை';

  @override
  String get errorLoadPlan => 'உங்கள் பயிற்சித் திட்டத்தை ஏற்ற முடியவில்லை.';

  @override
  String get errorLoadTrainer => 'பயிற்சியாளர் விவரங்களை ஏற்ற முடியவில்லை.';

  @override
  String get errorOpenChat => 'உரையாடலைத் திறக்க முடியவில்லை.';

  @override
  String get errorLoadSchedule => 'அட்டவணையை ஏற்ற முடியவில்லை.';

  @override
  String get errorLoadMessages => 'செய்திகளை ஏற்ற முடியவில்லை.';

  @override
  String unitMinutes(int count) {
    return '$count நிமி';
  }

  @override
  String unitSeconds(int count) {
    return '$count வி';
  }

  @override
  String restSeconds(int seconds) {
    return 'ஓய்வு $seconds வி';
  }

  @override
  String plusSeconds(int seconds) {
    return '+$seconds வி';
  }

  @override
  String get goalGeneralFitness => 'உடற்தகுதியுடன் இருக்க';

  @override
  String get goalMobility => 'இயக்கம் & நெகிழ்வு';

  @override
  String get goalFatLossDesc =>
      'வலிமை மற்றும் கண்டிஷனிங் மூலம் கொழுப்பைக் குறைக்க.';

  @override
  String get goalMuscleGainDesc => 'கவனமான பயிற்சியுடன் தசையை வளர்க்க.';

  @override
  String get goalStrengthDesc =>
      'குறைந்த ரெப்ஸ் கூட்டு பயிற்சிகளால் அதிக எடை தூக்க.';

  @override
  String get goalEnduranceDesc =>
      'கார்டியோ மற்றும் சர்க்யூட்களால் ஸ்டாமினாவை உயர்த்த.';

  @override
  String get goalGeneralFitnessDesc => 'தினமும் வலுவாக உணர சமநிலையான கலவை.';

  @override
  String get goalMobilityDesc =>
      'சிறப்பாக இயங்கவும், இறுக்கத்தைக் குறைக்கவும்.';

  @override
  String get levelBeginner => 'தொடக்க நிலை';

  @override
  String get levelIntermediate => 'இடைநிலை';

  @override
  String get levelAdvanced => 'மேம்பட்ட நிலை';

  @override
  String get levelBeginnerDesc =>
      'பயிற்சிக்கு புதியவர் அல்லது இடைவெளிக்குப் பின் திரும்புபவர்.';

  @override
  String get levelIntermediateDesc =>
      '6 மாதங்களுக்கு மேல் தொடர்ந்து பயிற்சி செய்பவர்.';

  @override
  String get levelAdvancedDesc => 'பல ஆண்டுகளாக ஒழுங்கான பயிற்சி.';

  @override
  String get focusFullBody => 'முழு உடல்';

  @override
  String get focusUpperBody => 'மேல் உடல்';

  @override
  String get focusLowerBody => 'கீழ் உடல்';

  @override
  String get focusCore => 'கோர் & வயிறு';

  @override
  String get focusArms => 'கைகள்';

  @override
  String get focusBack => 'முதுகு';

  @override
  String get focusChest => 'மார்பு';

  @override
  String get focusGlutes => 'பிட்டம்';

  @override
  String get focusCardio => 'கார்டியோ';

  @override
  String get focusFlexibility => 'நெகிழ்வு';

  @override
  String get dayFullBody => 'முழு உடல்';

  @override
  String get dayUpper => 'மேல் உடல்';

  @override
  String get dayLower => 'கீழ் உடல்';

  @override
  String get dayPush => 'புஷ்';

  @override
  String get dayPull => 'புல்';

  @override
  String get dayLegs => 'கால்கள்';

  @override
  String get dayConditioning => 'கண்டிஷனிங்';

  @override
  String get dayCardio => 'கார்டியோ';

  @override
  String get dayMobility => 'இயக்கம்';

  @override
  String dayNumber(int number) {
    return 'நாள் $number';
  }

  @override
  String goalStepCounter(int current, int total) {
    return 'படி $current / $total';
  }

  @override
  String get goalQuestionTitle => 'உங்கள் முக்கிய இலக்கு என்ன?';

  @override
  String get goalQuestionSubtitle =>
      'அதைச் சுற்றி வாராந்திர திட்டம் அமைப்போம். எப்போது வேண்டுமானாலும் மாற்றலாம்.';

  @override
  String get levelQuestionTitle => 'உங்கள் அனுபவம் எவ்வளவு?';

  @override
  String get levelQuestionSubtitle =>
      'இதன்படி பயிற்சிகள், செட்கள், ஓய்வு அமைக்கப்படும்.';

  @override
  String get scheduleQuestionTitle => 'எவ்வளவு அடிக்கடி பயிற்சி செய்யலாம்?';

  @override
  String get scheduleQuestionSubtitle =>
      'உங்கள் வாரத்துக்கு ஏற்றதைத் தேர்ந்தெடுங்கள் — தொடர்ச்சியே முக்கியம்.';

  @override
  String get daysPerWeekLabel => 'வாரத்துக்கு நாட்கள்';

  @override
  String daysPerWeekValue(int count) {
    return 'வாரம் $count நாட்கள்';
  }

  @override
  String get sessionLengthLabel => 'ஒரு அமர்வுக்கான நேரம்';

  @override
  String get focusQuestionTitle => 'எதில் கவனம் செலுத்த வேண்டும்?';

  @override
  String get focusQuestionSubtitle =>
      'விருப்பத்தேர்வு. உங்கள் பயிற்சியாளரும் இதைப் பார்ப்பார்.';

  @override
  String get buildMyPlan => 'என் திட்டத்தை உருவாக்கு';

  @override
  String get goalSaveFailed =>
      'இலக்கைச் சேமிக்க முடியவில்லை. மீண்டும் முயலவும்.';

  @override
  String get goalSavedTitle => 'உங்கள் திட்டம் தயார்';

  @override
  String get goalSavedSubtitle =>
      'உங்கள் இலக்கும் வாரமும் அடிப்படையில் உருவாக்கப்பட்டது.';

  @override
  String get myWorkoutPlan => 'என் பயிற்சித் திட்டம்';

  @override
  String get editGoal => 'இலக்கைத் திருத்து';

  @override
  String get yourGoal => 'உங்கள் இலக்கு';

  @override
  String get noGoalTitle => 'முதலில் உங்கள் இலக்கை அமையுங்கள்';

  @override
  String get noGoalMessage =>
      'எதற்காகப் பயிற்சி செய்கிறீர்கள் எனச் சொல்லுங்கள்; வாராந்திர திட்டத்தைப் பரிந்துரைப்போம்.';

  @override
  String get setMyGoal => 'என் இலக்கை அமை';

  @override
  String get setGoalCardTitle => 'எதற்காகப் பயிற்சி செய்கிறீர்கள்?';

  @override
  String get setGoalCardBody =>
      '4 விரைவான கேள்விகளுக்குப் பதிலளித்து உங்களுக்கான வாராந்திர திட்டத்தைப் பெறுங்கள்.';

  @override
  String exerciseCount(int count) {
    return '$count பயிற்சிகள்';
  }

  @override
  String get howToDoIt => 'செய்யும் முறை';

  @override
  String get myGoalAndPlan => 'என் இலக்கு & திட்டம்';

  @override
  String exerciseOfTotal(int current, int total) {
    return 'பயிற்சி $current / $total';
  }

  @override
  String setOfTotal(int current, int total) {
    return 'செட் $current / $total';
  }

  @override
  String nextUpName(String name) {
    return 'அடுத்து: $name';
  }

  @override
  String get restTime => 'ஓய்வு';

  @override
  String get repsLabel => 'ரெப்ஸ்';

  @override
  String get holdOrMove => 'தொடருங்கள்';

  @override
  String get startSet => 'தொடங்கு';

  @override
  String get setDone => 'செட் முடிந்தது';

  @override
  String get skipRest => 'ஓய்வைத் தவிர்';

  @override
  String get endWorkoutTitle => 'இந்தப் பயிற்சியை முடிக்கவா?';

  @override
  String get endWorkoutBody => 'நீங்கள் முடித்த செட்கள் சேமிக்கப்படும்.';

  @override
  String get keepGoing => 'தொடருங்கள்';

  @override
  String get endWorkout => 'பயிற்சியை முடி';

  @override
  String get workoutCompleteTitle => 'பயிற்சி முடிந்தது!';

  @override
  String workoutCompleteSubtitle(String focus) {
    return 'சிறந்த $focus அமர்வு. நன்றாக ஓய்வெடுத்து வலுவாகத் திரும்புங்கள்.';
  }

  @override
  String get statDuration => 'நேரம்';

  @override
  String get statExercises => 'பயிற்சிகள்';

  @override
  String get statSets => 'செட்கள்';

  @override
  String get myTrainer => 'என் பயிற்சியாளர்';

  @override
  String get yourTrainer => 'உங்கள் பயிற்சியாளர்';

  @override
  String get messageTrainer => 'பயிற்சியாளருக்குச் செய்தி';

  @override
  String get getATrainer => 'தனிப்பட்ட பயிற்சியாளர் பெறுங்கள்';

  @override
  String get getATrainerHint =>
      'உங்களுக்கு பயிற்சியாளரை நியமிக்க ஜிம்மிடம் கேளுங்கள்.';

  @override
  String get noTrainerTitle => 'பயிற்சியாளருடன் பயிற்சி';

  @override
  String get noTrainerMessage =>
      'பயிற்சியாளர் அல்லது தனிப்பட்ட பயிற்சியைக் கோருங்கள். ஜிம் உரிமையாளர் பரிசீலித்து நியமிப்பார்.';

  @override
  String get trainerPerkPlan => 'உங்கள் இலக்குக்கேற்ற திட்டம்';

  @override
  String get trainerPerkChat => 'ஆப்பிலேயே நேரடியாக உரையாடல்';

  @override
  String get trainerPerkProgress => 'சரியான முறை சோதனை & முன்னேற்ற ஆய்வு';

  @override
  String get requestATrainer => 'பயிற்சியாளரைக் கோரு';

  @override
  String get requestPersonalTraining => 'தனிப்பட்ட பயிற்சியைக் கோரு';

  @override
  String get requestPersonalTrainingHint =>
      'ஜிம் ஏற்பாடு செய்யும் தனி அமர்வுகள்.';

  @override
  String get requestKindTrainer => 'பயிற்சியாளர்';

  @override
  String get requestKindPt => 'தனிப்பட்ட பயிற்சி';

  @override
  String get requestSheetTitle => 'பயிற்சியாளரைக் கேளுங்கள்';

  @override
  String get requestSheetSubtitle =>
      'இந்தக் கோரிக்கை ஜிம் உரிமையாளருக்குச் சென்று, அவர் பயிற்சியாளரை நியமிப்பார்.';

  @override
  String get preferredTrainerOptional => 'விரும்பும் பயிற்சியாளர் (விருப்பம்)';

  @override
  String get anyTrainer => 'எந்தப் பயிற்சியாளரும்';

  @override
  String get anyTrainerHint => 'சிறந்தவரை ஜிம் தேர்ந்தெடுக்கட்டும்';

  @override
  String get trainerFull => 'இடமில்லை';

  @override
  String get requestMessageHint =>
      'ஜிம் தெரிந்துகொள்ள வேண்டியவை? நேரம், காயங்கள்…';

  @override
  String get sendRequest => 'கோரிக்கையை அனுப்பு';

  @override
  String get requestSent => 'கோரிக்கை ஜிம்முக்கு அனுப்பப்பட்டது';

  @override
  String get requestPendingTitle => 'கோரிக்கை நிலுவையில்';

  @override
  String get requestPendingShort =>
      'ஜிம் பயிற்சியாளரை நியமிக்கக் காத்திருக்கிறது.';

  @override
  String get requestPendingBody =>
      'ஜிம் விரைவில் பரிசீலிக்கும். பயிற்சியாளர் நியமிக்கப்பட்டதும் அறிவிப்பு வரும்.';

  @override
  String get cancelRequest => 'கோரிக்கையை ரத்து செய்';

  @override
  String get cancelRequestTitle => 'இந்தக் கோரிக்கையை ரத்து செய்யவா?';

  @override
  String get cancelRequestBody =>
      'எப்போது வேண்டுமானாலும் புதிய கோரிக்கை அனுப்பலாம்.';

  @override
  String get requestHistory => 'முந்தைய கோரிக்கைகள்';

  @override
  String get requestApproved => 'ஏற்கப்பட்டது';

  @override
  String get requestDeclined => 'நிராகரிக்கப்பட்டது';

  @override
  String get requestCancelled => 'ரத்து செய்யப்பட்டது';

  @override
  String get requestStatusPending => 'நிலுவையில்';

  @override
  String preferredTrainerValue(String name) {
    return 'விருப்பம்: $name';
  }

  @override
  String assignedTrainerValue(String name) {
    return '$name நியமிக்கப்பட்டார்';
  }

  @override
  String get chatIntro =>
      'உங்கள் திட்டம், முறை அல்லது உணவு பற்றிக் கேளுங்கள். பயிற்சியாளர் இங்கே பதிலளிப்பார்.';

  @override
  String get trainerRequests => 'பயிற்சியாளர் கோரிக்கைகள்';

  @override
  String get trainerRequestsDesc => 'பயிற்சியாளர்/PT கேட்கும் உறுப்பினர்கள்';

  @override
  String get requestTabPending => 'நிலுவை';

  @override
  String get requestTabAll => 'அனைத்தும்';

  @override
  String get noPendingRequests => 'நிலுவைக் கோரிக்கைகள் இல்லை';

  @override
  String get noRequests => 'இன்னும் கோரிக்கைகள் இல்லை';

  @override
  String get noRequestsMessage =>
      'உறுப்பினர்கள் ஆப்பில் பயிற்சியாளரைக் கேட்கும்போது இங்கே தோன்றும்.';

  @override
  String get assignTrainer => 'பயிற்சியாளரை நியமி';

  @override
  String get chooseTrainer => 'பயிற்சியாளரைத் தேர்ந்தெடு';

  @override
  String get memberPreferred => 'உறுப்பினரின் தேர்வு';

  @override
  String get noActiveTrainers =>
      'செயலில் பயிற்சியாளர்கள் இல்லை. முதலில் ஒருவரைச் சேர்க்கவும்.';

  @override
  String get declineRequestTitle => 'கோரிக்கையை நிராகரி';

  @override
  String get declineReasonHint => 'உறுப்பினருக்கான காரணம் (விருப்பம்)';

  @override
  String get requestApprovedToast =>
      'பயிற்சியாளர் நியமிக்கப்பட்டார். உறுப்பினருக்குத் தெரிவிக்கப்பட்டது.';

  @override
  String get requestDeclinedToast => 'கோரிக்கை நிராகரிக்கப்பட்டது.';

  @override
  String get clientNoGoal =>
      'இந்த உறுப்பினர் இன்னும் ஆப்பில் இலக்கை அமைக்கவில்லை.';

  @override
  String get sessionsToday => 'இன்றைய அமர்வுகள்';

  @override
  String get activeClients => 'செயலில் உள்ள கிளையன்ட்கள்';

  @override
  String get unreadMessages => 'படிக்காத செய்திகள்';

  @override
  String get noSessionsToday => 'இன்று அமர்வுகள் பதிவு செய்யப்படவில்லை.';

  @override
  String get noUpcomingSessions => 'வரவிருக்கும் அமர்வுகள் இல்லை';

  @override
  String get noPastSessions => 'முந்தைய அமர்வுகள் இல்லை';

  @override
  String get sessionsBookedHint =>
      'ஜிம் அல்லது உறுப்பினர்கள் பதிவு செய்த அமர்வுகள் இங்கே தோன்றும்.';

  @override
  String get myClasses => 'என் வகுப்புகள்';

  @override
  String get sessionScheduled => 'திட்டமிடப்பட்டது';

  @override
  String get sessionCompleted => 'முடிந்தது';

  @override
  String get sessionCancelled => 'ரத்து';

  @override
  String get sessionNoShow => 'வரவில்லை';

  @override
  String get navChat => 'அரட்டை';

  @override
  String get approve => 'ஏற்கவும்';

  @override
  String get saveChanges => 'மாற்றங்களைச் சேமி';

  @override
  String get myShiftAttendance => 'என் பணி வருகை';

  @override
  String get markMemberAttendance => 'உறுப்பினர் வருகையைப் பதிவு செய்';

  @override
  String get checkInShift => 'பணியைத் தொடங்கு';

  @override
  String get checkOutShift => 'பணியை முடி';

  @override
  String get offShift => 'நீங்கள் பணியில் இல்லை';

  @override
  String onShiftSince(String time) {
    return '$time முதல் பணியில்';
  }

  @override
  String get onShiftNow => 'பணியில்';

  @override
  String get daysWorked => 'பணி நாட்கள்';

  @override
  String get shiftHistory => 'பணி வரலாறு';

  @override
  String get noShiftsYet => 'இன்னும் பணிப் பதிவுகள் இல்லை.';

  @override
  String get corrected => 'திருத்தப்பட்டது';

  @override
  String get requestCorrection => 'திருத்தம் கோரு';

  @override
  String get correctionReasonHint => 'என்ன நடந்தது? (எ.கா. வெளியேற மறந்தேன்)';

  @override
  String get checkInTime => 'உள்நுழைவு';

  @override
  String get checkOutTime => 'வெளியேற்றம்';

  @override
  String correctionsPending(int count) {
    return '$count திருத்தக் கோரிக்கைகள் பரிசீலனையில்';
  }

  @override
  String get correctionRequests => 'திருத்தக் கோரிக்கைகள்';

  @override
  String get staffAttendance => 'பணியாளர் வருகை';

  @override
  String get staffAttendanceDesc => 'பயிற்சியாளர் பணி, மணிநேரம், திருத்தங்கள்';

  @override
  String get staffAttendanceHint =>
      'பயிற்சியாளர் பணி வருகைகள் இங்கே தோன்றும். உறுப்பினர் வருகைகள் தனியாகக் கணக்கிடப்படும்.';

  @override
  String get last30Days => 'கடந்த 30 நாட்கள்';

  @override
  String shiftCount(int count) {
    return '$count பணிகள்';
  }

  @override
  String daysCount(int count) {
    return '$count நாட்கள்';
  }

  @override
  String get staffAndPermissions => 'பணியாளர் & அனுமதிகள்';

  @override
  String get staffAndPermissionsDesc =>
      'ஒவ்வொரு பயிற்சியாளரும் செய்யக்கூடியதைத் தேர்ந்தெடு';

  @override
  String get permissionsIntro =>
      'தனி அனுமதிகளை இயக்கு/நிறுத்து. \'உறுப்பினர் சுயவிவரங்களைப் பார்\' இயக்கப்படாவிட்டால் பயிற்சியாளர்கள் தங்களுக்கு நியமிக்கப்பட்டவர்களை மட்டும் பார்ப்பார்கள்.';

  @override
  String get permissionPresets => 'விரைவு முன்னமைவுகள்';

  @override
  String get permissionsSaved => 'அனுமதிகள் புதுப்பிக்கப்பட்டன';

  @override
  String get permissionsAuditNote =>
      'ஒவ்வொரு மாற்றமும் யார், எப்போது என்று தணிக்கைப் பதிவில் சேமிக்கப்படும்.';

  @override
  String get roleDefault => 'இந்தப் பொறுப்புடன் சேர்ந்தது';

  @override
  String get permGroupMembers => 'உறுப்பினர்கள்';

  @override
  String get permGroupAttendance => 'வருகை';

  @override
  String get permGroupTraining => 'பயிற்சி & உணவு';

  @override
  String get permGroupCommunication => 'தொடர்பு';

  @override
  String get permGroupSchedule => 'அமர்வுகள் & வகுப்புகள்';

  @override
  String get permGroupAdmin => 'நிர்வாகம்';

  @override
  String get assignPlans => 'திட்டத்தை நியமி';

  @override
  String assignTo(String name) {
    return '$name க்கு நியமி';
  }

  @override
  String get assignBtn => 'நியமி';

  @override
  String get assignWorkoutBtn => 'பயிற்சியை நியமி';

  @override
  String get workoutAssigned => 'பயிற்சித் திட்டம் நியமிக்கப்பட்டது';

  @override
  String get dietAssigned => 'உணவுத் திட்டம் நியமிக்கப்பட்டது';

  @override
  String get chooseProgram => 'பயிற்சித் திட்டத்தைத் தேர்ந்தெடு';

  @override
  String get noProgramsYet => 'வெளியிடப்பட்ட திட்டங்கள் இல்லை';

  @override
  String get noProgramsHint =>
      '“Workouts” பகுதியில் ஒரு பயிற்சித் திட்டத்தை உருவாக்கி வெளியிட்டு, இங்கே நியமியுங்கள்.';

  @override
  String programDays(int count) {
    return '$count நாட்கள்';
  }

  @override
  String programWeeks(int count) {
    return '$count வாரங்கள்';
  }

  @override
  String get startDate => 'தொடக்க தேதி';

  @override
  String get aiDietSuggestion => 'AI உணவு பரிந்துரை';

  @override
  String get aiDietSuggestionHint => 'இலக்கு & எடையிலிருந்து உணவுத் திட்டம்';

  @override
  String get existingPlans => 'ஏற்கனவே உள்ள திட்டங்கள்';

  @override
  String get noDietPlansYet =>
      'இன்னும் உணவுத் திட்டங்கள் இல்லை. மேலே உள்ள AI பரிந்துரையைப் பயன்படுத்துங்கள்.';

  @override
  String get enterWeight => 'சரியான உடல் எடையை உள்ளிடவும்.';

  @override
  String get foodPreference => 'உணவு விருப்பம்';

  @override
  String get bodyWeightKg => 'எடை (கி.கி.)';

  @override
  String get mealsPerDay => 'நாளொன்றுக்கு உணவு';

  @override
  String get personaliseWithAi => 'AI உடன் தனிப்பயனாக்கு';

  @override
  String get personaliseWithAiHint =>
      'உங்கள் ஜிம்மின் AI ஒதுக்கீட்டைப் பயன்படுத்தும். ஆஃப் = உடனடி திட்டம்.';

  @override
  String get generatePlan => 'திட்டத்தை உருவாக்கு';

  @override
  String get saveAndAssign => 'சேமித்து நியமி';

  @override
  String get kcal => 'கலோ';

  @override
  String get protein => 'புரதம்';

  @override
  String get carbs => 'கார்போ';

  @override
  String get fat => 'கொழுப்பு';

  @override
  String get dietVegetarian => 'சைவம்';

  @override
  String get dietVegan => 'வீகன்';

  @override
  String get dietEggetarian => 'முட்டை சைவம்';

  @override
  String get dietNonVegetarian => 'அசைவம்';

  @override
  String get chatReport => 'புகார்';

  @override
  String get chatReportMessage => 'செய்தியைப் புகாரளி';

  @override
  String get chatReportTitle => 'உரையாடலைப் புகாரளி';

  @override
  String get chatReportDesc =>
      'உங்கள் ஜிம் உரிமையாளர் இதை மதிப்பாய்வு செய்வார். புகாரளித்தவர் யார் என்று மற்றவருக்குத் தெரிவிக்கப்படாது.';

  @override
  String get chatReportReason => 'என்ன பிரச்சனை?';

  @override
  String get chatReasonHarassment => 'துன்புறுத்தல் அல்லது மிரட்டல்';

  @override
  String get chatReasonInappropriate => 'பொருத்தமற்ற உள்ளடக்கம்';

  @override
  String get chatReasonOffTopic => 'தேவையற்ற தனிப்பட்ட செய்திகள்';

  @override
  String get chatReasonSpam => 'ஸ்பேம் அல்லது விற்பனை';

  @override
  String get chatReasonSafety => 'பாதுகாப்பற்ற பயிற்சி அல்லது உடல்நல ஆலோசனை';

  @override
  String get chatReasonOther => 'வேறு ஏதாவது';

  @override
  String get chatReportDetails => 'விவரங்கள் (விருப்பம்)';

  @override
  String get chatReportSend => 'புகாரை அனுப்பு';

  @override
  String get chatReportSent => 'புகார் ஜிம் உரிமையாளருக்கு அனுப்பப்பட்டது.';

  @override
  String get dietBuildTitle => 'என் உணவுத் திட்டம் உருவாக்கு';

  @override
  String get dietFoodPreference => 'உணவு விருப்பம்';

  @override
  String get dietTypeVegetarian => 'சைவம்';

  @override
  String get dietTypeEggetarian => 'முட்டை + சைவம்';

  @override
  String get dietTypeNonVeg => 'அசைவம்';

  @override
  String get dietTypeVegan => 'வீகன்';

  @override
  String get dietFoodsYouHave => 'வீட்டில் உள்ள உணவுகள்';

  @override
  String get dietGoal => 'இலக்கு';

  @override
  String get dietWeightKg => 'உடல் எடை (கிலோ)';

  @override
  String get dietMealsPerDay => 'ஒரு நாளுக்கு உணவுகள்';

  @override
  String get dietAvoid => 'ஒவ்வாமை அல்லது தவிர்க்க வேண்டிய உணவுகள் (விருப்பம்)';

  @override
  String get dietSuggest => 'திட்டம் பரிந்துரை';

  @override
  String get dietAskTrainer => 'பயிற்சியாளரிடம் திட்டம் கேள்';

  @override
  String get dietUseThisPlan => 'இதை என் திட்டமாகப் பயன்படுத்து';

  @override
  String get dietPersonaliseAi => 'AI மூலம் தனிப்பயனாக்கு';

  @override
  String get dietNowFollowing => 'இது இப்போது உங்கள் உணவுத் திட்டம்.';

  @override
  String get dietSaveDayPlan => 'என் நாள் திட்டங்களில் சேமி';

  @override
  String get dietSavedDayPlan =>
      'உங்கள் நாள் திட்டங்களில் சேமிக்கப்பட்டது. Nutrition-இல் Meals & Recipes பகுதியில் பார்க்கலாம்.';

  @override
  String get dietTrainerAsked =>
      'உங்கள் பயிற்சியாளருக்கு அனுப்பப்பட்டது. உங்கள் உணவுகளுக்கு ஏற்ற திட்டத்தை அவர் வழங்குவார்.';

  @override
  String get dietNoTrainer =>
      'சேமிக்கப்பட்டது. உங்களுக்கு இன்னும் பயிற்சியாளர் இல்லை — ஜிம் ஒருவரை நியமிக்கலாம்.';

  @override
  String get dietEnterWeight => 'பரிந்துரை பெற உங்கள் எடையை உள்ளிடவும்.';

  @override
  String get continueWithMobile => 'மொபைல் எண், OTP';

  @override
  String get authGymAddedHint =>
      'உங்கள் ஜிம் அல்லது ஸ்டுடியோ உங்களைச் சேர்த்ததா? அவர்களிடம் கொடுத்த மொபைல் எண்ணைப் பயன்படுத்தவும்.';

  @override
  String get mobileAndPassword => 'மொபைல் எண், கடவுச்சொல்';

  @override
  String get useEmailPassword => 'மின்னஞ்சல், கடவுச்சொல்';

  @override
  String get otherWaysToSignIn => 'உள்நுழைய வேறு வழிகள்';

  @override
  String get repsiIdQuestion => 'அவர்களிடம் Repsi ID உள்ளதா?';

  @override
  String get repsiIdNo => 'இல்லை, அவர்கள் புதியவர்';

  @override
  String get repsiIdNoHint =>
      'அவர்களின் பெயரையும் மொபைல் எண்ணையும் சேர்க்கவும்';

  @override
  String get repsiIdYes => 'ஆம், உள்ளது';

  @override
  String get repsiIdYesHint => 'அவர்களின் சுயவிவரத்தில் உள்ள ID-ஐ உள்ளிடவும்';

  @override
  String get signInWithNumberHint =>
      'இந்த எண்ணைக் கொண்டு அவர்கள் Repsi-இல் உள்நுழைவார்கள். கடவுச்சொல் தேவையில்லை.';

  @override
  String get subscriptionNeedsAttention => 'உங்கள் Repsi சந்தாவில் கவனம் தேவை.';

  @override
  String get planNotActive =>
      'உங்கள் Repsi திட்டம் செயலில் இல்லை. வருகைப் பதிவும் உறுப்பினர் கட்டணங்களும் மட்டும் தொடர்ந்து இயங்கும்.';

  @override
  String get choosePlan => 'திட்டத்தைத் தேர்வுசெய்க';

  @override
  String get privacyPolicy => 'தனியுரிமைக் கொள்கை';

  @override
  String get authPhotoTitle => 'பயிற்சி உங்கள் வேலை. கணக்கு Repsi-யின் வேலை.';

  @override
  String get authPhotoText =>
      'உரிமையாளர், பயிற்சியாளர், உறுப்பினர் அனைவருக்கும் செக்-இன், கட்டணம், பயிற்சி ஒரே இடத்தில்.';

  @override
  String get authMobileShort => 'மொபைல் OTP';

  @override
  String get authEmailShort => 'மின்னஞ்சல் / கடவுச்சொல்';

  @override
  String get authOr => 'அல்லது';

  @override
  String get authForOwner => 'என் வணிகம்';

  @override
  String get authForMe => 'எனக்கு மட்டும்';

  @override
  String get authOwnerTitle => 'உங்கள் முழு வணிகமும் ஒரே திரையில்.';

  @override
  String get authOwnerText =>
      'உறுப்பினர்கள், கட்டணங்கள், வருகை, பணியாளர்கள். ஜிம், ஃபிட்னஸ் ஸ்டுடியோ என அனைத்து ஃபிட்னஸ் வணிகங்களுக்கும்.';

  @override
  String get authMeTitle => 'உங்கள் பயிற்சி, உங்கள் முன்னேற்றம்.';

  @override
  String get authMeText =>
      'பயிற்சி, ஓட்டம், உணவு, அடிகள். எங்கு பயிற்சி செய்தாலும் இலவசம்.';

  @override
  String stepsOfGoal(String goal) {
    return '$goal அடிகளில்';
  }

  @override
  String get stepsNoneYet => 'இன்று அடிகள் இல்லை';

  @override
  String get stepsNoneHint => 'உங்கள் போனின் அடிகளை இணைக்க தட்டவும்';

  @override
  String get stepsNoneShort => 'தரவு இல்லை';

  @override
  String stepsGoalOf(String goal) {
    return 'இலக்கு $goal';
  }

  @override
  String get stepsTitle => 'அடிகள்';

  @override
  String get stepsShare => 'என் அடிகளைப் பகிர்';

  @override
  String get stepsToday => 'இன்றைய அடிகள்';

  @override
  String get stepsNoData =>
      'இன்றைக்கான அடிகளை உங்கள் போன் இன்னும் அனுப்பவில்லை';

  @override
  String get stepsNoDataHelp =>
      'உங்கள் போன் அல்லது வாட்ச் எண்ணிய அடிகளை மட்டுமே Repsi காட்டும். ஊகிக்காது.';

  @override
  String get stepsEditGoal => 'இலக்கை மாற்று';

  @override
  String get stepsDailyGoal => 'தினசரி அடி இலக்கு';

  @override
  String stepsPerDay(String steps) {
    return 'ஒரு நாளுக்கு $steps அடிகள்';
  }

  @override
  String get stepsYesterday => 'நேற்று';

  @override
  String get stepsAverage => '7 நாள் சராசரி';

  @override
  String get stepsWeekDistance => '7 நாள் தூரம்';

  @override
  String get stepsLastWeek => 'கடந்த 7 நாட்கள்';

  @override
  String get stepsNoHistory =>
      'உங்கள் போன் அனுப்பியதும் தினசரி அடிகள் இங்கே தெரியும்.';

  @override
  String get healthAppleName => 'Apple Health';

  @override
  String get healthGoogleName => 'Health Connect';

  @override
  String get healthConnected => 'இணைக்கப்பட்டது';

  @override
  String healthSyncedFrom(String source) {
    return 'அடிகள், தூரம், கலோரிகள் $source-இலிருந்து வருகின்றன.';
  }

  @override
  String get healthAppleEmpty =>
      'இணைக்கப்பட்டது, ஆனால் அடிகள் வரவில்லை. Health செயலியில் Sharing, Apps, Repsi சென்று Steps-ஐ இயக்கவும்.';

  @override
  String get healthAndroidEmpty =>
      'இணைக்கப்பட்டது, ஆனால் அடிகள் வரவில்லை. மற்ற செயலி எழுதும் அடிகளையே Health Connect சேமிக்கும். Google Fit, Samsung Health அல்லது வாட்ச் செயலியில் பகிர்வை இயக்கவும்.';

  @override
  String get healthSetupTitle => '3 தட்டல்களில் அடிகளைப் பெறுங்கள்';

  @override
  String get healthSetup1 => 'கீழே உள்ள பொத்தானைத் தட்டவும்';

  @override
  String get healthSetup2 => 'அடிகள், தூரம், கலோரிகளை அனுமதிக்கவும்';

  @override
  String get healthSetup3 =>
      'Google Fit, Samsung Health அல்லது வாட்ச் செயலியில் Health Connect பகிர்வை இயக்கவும்';

  @override
  String get healthSetup3Apple => 'இங்கே திரும்பவும். அடிகள் தானாகத் தெரியும்';

  @override
  String get healthConnectApple => 'Apple Health-ஐ இணை';

  @override
  String get healthWebOnly =>
      'அடிகளை உங்கள் போன் எண்ணுகிறது. அதில் Repsi செயலியை நிறுவவும், அல்லது நீங்களே உள்ளிடவும்.';

  @override
  String get healthSyncNow => 'இப்போது ஒத்திசை';

  @override
  String get healthSyncing => 'ஒத்திசைக்கிறது…';

  @override
  String get healthDisconnect => 'துண்டி';

  @override
  String get stepsTypeIn => 'அடிகளை உள்ளிடு';

  @override
  String get stepsTypeInHelp =>
      'உங்கள் போன் தவறவிட்ட நாளுக்கு. போனிலும் எண்ணிக்கை இருந்தால் அதிகமானதையே Repsi எடுக்கும்; இரண்டையும் கூட்டாது.';

  @override
  String get stepsSave => 'அடிகளைச் சேமி';

  @override
  String get remindersTitle => 'நினைவூட்டல்கள்';

  @override
  String get remindWalk => 'நடக்க நேரம்';

  @override
  String get remindSteps => 'தினசரி அடி இலக்கு';

  @override
  String get remindWorkout => 'உடற்பயிற்சி';

  @override
  String get remindWater => 'தண்ணீர் குடி';

  @override
  String get foodRecent => 'சமீபத்தியவை';

  @override
  String foodAddedTo(String food, String meal) {
    return '$food $meal-இல் சேர்க்கப்பட்டது';
  }

  @override
  String get actionUndo => 'செயல்தவிர்';

  @override
  String get foodToday => 'இன்றைய உணவு';

  @override
  String foodTodayOf(String eaten, String goal) {
    return '$goal kcal-இல் $eaten';
  }

  @override
  String get foodTodayNone => 'இன்னும் பதிவு இல்லை';

  @override
  String get feesOwed => 'உங்களுக்கு வர வேண்டிய கட்டணம்';

  @override
  String get feesPaid => 'செலுத்தப்பட்டது';

  @override
  String get membersYours => 'உங்கள் உறுப்பினர்கள்';

  @override
  String get gymManage => 'உங்கள் வணிகத்தை நிர்வகி';

  @override
  String get joinQrShort => 'சேர QR';

  @override
  String get newThisMonth => 'இந்த மாதம் புதியவர்கள்';

  @override
  String get payDueNow => 'இப்போது செலுத்த வேண்டியது';

  @override
  String get payNothingDue => 'எல்லாம் செலுத்தியாயிற்று';

  @override
  String get payNothingDueBody => 'இப்போது கட்டணம் எதுவும் பாக்கி இல்லை.';

  @override
  String get payUnderReview => 'சரிபார்க்கப்படுகிறது';

  @override
  String payUnderReviewBody(String gym) {
    return 'உங்கள் கட்டணச் சான்று $gym-இடம் உள்ளது. உறுதியானதும் அறிவிப்பு வரும்.';
  }

  @override
  String payDueBody(String gym) {
    return 'கீழே உள்ள எந்த வழியிலும் செலுத்தி, $gym உறுதி செய்ய ஸ்கிரீன்ஷாட் அனுப்பவும்.';
  }

  @override
  String get payOpenUpi => 'UPI செயலியில் செலுத்து';

  @override
  String get payNoUpiApp =>
      'UPI செயலி திறக்கவில்லை. குறியீட்டை ஸ்கேன் செய்யவும் அல்லது UPI ID-ஐ நகலெடுக்கவும்.';

  @override
  String get paySendProof => 'கட்டணச் சான்றை அனுப்பு';

  @override
  String get payProofSent =>
      'கட்டணச் சான்று அனுப்பப்பட்டது. உறுதியானதும் அறிவிப்பு வரும்.';

  @override
  String get payWaysTitle => 'செலுத்தும் வழிகள்';

  @override
  String payNoMethods(String gym) {
    return '$gym இன்னும் ஆன்லைன் கட்டண விவரங்களைச் சேர்க்கவில்லை. இப்போதைக்கு நேரில் செலுத்தவும்.';
  }

  @override
  String get payLoadFailed =>
      'கட்டண விவரங்களை ஏற்ற முடியவில்லை. இணைப்பைச் சரிபார்த்து மீண்டும் முயலவும்.';

  @override
  String payScanTitle(String name) {
    return '$name-க்கு செலுத்த ஸ்கேன் செய்யவும்';
  }

  @override
  String get payScanBody => 'Google Pay, PhonePe, Paytm, BHIM-இல் இயங்கும்.';

  @override
  String get payUpiId => 'UPI ID';

  @override
  String get payUpiNumber => 'UPI எண்';

  @override
  String get payBankAccount => 'வங்கிக் கணக்கு';

  @override
  String get payIfsc => 'IFSC குறியீடு';

  @override
  String payCopy(String what) {
    return '$what நகலெடு';
  }

  @override
  String payCopied(String what) {
    return '$what நகலெடுக்கப்பட்டது';
  }

  @override
  String get payProofsTitle => 'நீங்கள் அனுப்பிய சான்றுகள்';

  @override
  String get payProofApproved => 'உறுதியானது';

  @override
  String get payProofRejected => 'ஏற்கப்படவில்லை';

  @override
  String payRefNumber(String ref) {
    return 'குறிப்பு $ref';
  }

  @override
  String get payScreenshotSent => 'ஸ்கிரீன்ஷாட் அனுப்பப்பட்டது';

  @override
  String get payHistoryEmpty =>
      'நீங்கள் செலுத்தும் கட்டணங்கள் ரசீதுடன் இங்கே தெரியும்.';

  @override
  String get payDownloadReceipt => 'ரசீதைப் பதிவிறக்கு';

  @override
  String get payReceiptFailed => 'ரசீதைப் பதிவிறக்க முடியவில்லை.';

  @override
  String get payRefunded => 'திருப்பி அளிக்கப்பட்டது';

  @override
  String get payPaidLabel => 'செலுத்தியது';

  @override
  String get payAmountPaid => 'நீங்கள் செலுத்திய தொகை';

  @override
  String get payHowPaid => 'எப்படிச் செலுத்தினீர்கள்';

  @override
  String get payModeUpi => 'UPI';

  @override
  String get payModeBank => 'வங்கிப் பரிமாற்றம்';

  @override
  String get payModeQr => 'QR குறியீடு';

  @override
  String get payModeCash => 'ரொக்கம்';

  @override
  String get payUtr => 'குறிப்பு எண் (UTR), இருந்தால்';

  @override
  String get payUtrHint => 'உங்கள் UPI செயலியில் உள்ள 12 இலக்க எண்';

  @override
  String get payAttach => 'கட்டண ஸ்கிரீன்ஷாட்டைச் சேர்க்கவும்';

  @override
  String get payAttachBody => 'தேவை. JPG அல்லது PNG, 10 MB வரை.';

  @override
  String get payAttached => 'ஸ்கிரீன்ஷாட் சேர்க்கப்பட்டது';

  @override
  String get payReading => 'ஸ்கிரீன்ஷாட்டைப் படிக்கிறது…';

  @override
  String payReadResult(String details) {
    return 'படித்தது: $details';
  }

  @override
  String get payWarnFailed =>
      'இந்த ஸ்கிரீன்ஷாட்டில் கட்டணம் முடியவில்லை. வெற்றிகரமான கட்டணத்தின் படத்தை அனுப்பவும்.';

  @override
  String payWarnAmount(String shown, String due) {
    return 'ஸ்கிரீன்ஷாட்டில் $shown, ஆனால் பாக்கி $due. உறுதி செய்யும் முன் சரிபார்க்கப்படும்.';
  }

  @override
  String get payErrAmount => 'நீங்கள் செலுத்திய தொகையை உள்ளிடவும்.';

  @override
  String get payErrReceipt =>
      'கட்டணத்தின் ஸ்கிரீன்ஷாட் அல்லது படத்தைச் சேர்க்கவும்.';

  @override
  String get payErrSend =>
      'சான்றை அனுப்ப முடியவில்லை. இணைப்பைச் சரிபார்த்து மீண்டும் முயலவும்.';

  @override
  String get payChoose => 'தேர்ந்தெடு';

  @override
  String get payChange => 'மாற்று';

  @override
  String get coachNavPlans => 'திட்டங்கள்';

  @override
  String get coachNavCalendar => 'நாட்காட்டி';

  @override
  String get coachNavMoney => 'பணம்';

  @override
  String coachHello(String name) {
    return 'வணக்கம், $name';
  }

  @override
  String coachDayLine(String clients, String sessions) {
    return 'வாடிக்கையாளர்கள்: $clients. இன்றைய அமர்வுகள்: $sessions.';
  }

  @override
  String get coachAddClient => 'வாடிக்கையாளரைச் சேர்';

  @override
  String get coachBook => 'அமர்வைப் பதிவு செய்';

  @override
  String get coachMove => 'நேரத்தை மாற்று';

  @override
  String get coachBooked =>
      'அமர்வு பதிவானது. வாடிக்கையாளருக்குத் தெரிவிக்கப்பட்டது.';

  @override
  String get coachMoved =>
      'நேரம் மாற்றப்பட்டது. வாடிக்கையாளருக்குத் தெரிவிக்கப்பட்டது.';

  @override
  String get coachFirstClient => 'உங்கள் முதல் வாடிக்கையாளரைச் சேர்க்கவும்';

  @override
  String get coachFirstClientHint =>
      'REP ID அல்லது தொலைபேசி எண்ணால் அழைக்கவும். அவர்கள் ஏற்றதும் சேருவார்கள்.';

  @override
  String get coachNoMoreToday => 'இன்று வேறு அமர்வுகள் இல்லை';

  @override
  String get coachNeedsYou => 'இன்று உங்கள் கவனம் தேவை';

  @override
  String get coachAllDone => 'உங்களுக்காக எதுவும் காத்திருக்கவில்லை';

  @override
  String get coachAllDoneHint =>
      'நிலுவைக் கட்டணங்கள், முடியும் திட்டங்கள், பயிற்சி வீடியோக்கள் இங்கே தெரியும்.';

  @override
  String coachJoinRequests(String count) {
    return 'சேரக் கேட்பவர்கள்: $count';
  }

  @override
  String get coachJoinRequestsHint =>
      'உங்கள் குறியீடு அல்லது இணைப்பைப் பயன்படுத்தினர்';

  @override
  String coachFormChecksWaiting(String count) {
    return 'காத்திருக்கும் பயிற்சி வீடியோக்கள்: $count';
  }

  @override
  String get coachFormChecksHint => 'பார்த்து கருத்து அனுப்பவும்';

  @override
  String get coachReview => 'பார்க்க';

  @override
  String get coachRemind => 'நினைவூட்டு';

  @override
  String coachFeeDue(String amount) {
    return '$amount செலுத்த வேண்டும்';
  }

  @override
  String coachPlanEnds(String plan, String date) {
    return '$plan $date அன்று முடிகிறது';
  }

  @override
  String coachFeeMessage(String name, String amount) {
    return 'வணக்கம் $name, உங்கள் பயிற்சிக்கு $amount செலுத்த வேண்டியுள்ளது. Repsi செயலியில் செலுத்தலாம். நன்றி!';
  }

  @override
  String coachPlanMessage(String name, String plan, String date) {
    return 'வணக்கம் $name, உங்கள் $plan $date அன்று முடிகிறது. தொடரலாமா?';
  }

  @override
  String coachHi(String name) {
    return 'வணக்கம் $name, ';
  }

  @override
  String get coachLaterToday => 'இன்று பின்னர்';

  @override
  String coachEarned(String month) {
    return '$month வருமானம்';
  }

  @override
  String get coachToCollect => 'இன்னும் வசூலிக்க வேண்டியது';

  @override
  String get coachOnNow => 'இப்போது நடக்கிறது';

  @override
  String coachStartsIn(String minutes) {
    return '$minutes நிமிடத்தில் தொடங்கும்';
  }

  @override
  String coachStartsAt(String time) {
    return 'அடுத்தது $time';
  }

  @override
  String get coachOnline => 'ஆன்லைன்';

  @override
  String get coachInPerson => 'நேரில்';

  @override
  String get coachJoinCall => 'வீடியோ அழைப்பில் சேர்';

  @override
  String get coachJoinOpens =>
      'தொடங்குவதற்கு 15 நிமிடங்களுக்கு முன் வீடியோ அழைப்பு திறக்கும்.';

  @override
  String get coachSessionOptions => 'அமர்வு விருப்பங்கள்';

  @override
  String get coachNoPhone => 'இந்த வாடிக்கையாளருக்கு எண் சேமிக்கப்படவில்லை.';

  @override
  String get coachCantOpenLink => 'இந்த இணைப்பைத் திறக்க முடியவில்லை.';

  @override
  String get coachWaitingAccept =>
      'அழைக்கப்பட்டது. ஏற்பதற்காகக் காத்திருக்கிறது.';

  @override
  String get coachWithdraw => 'திரும்பப் பெறு';

  @override
  String get coachPlanActive => 'திட்டம் செயலில்';

  @override
  String get coachPlanExpired => 'திட்டம் முடிந்தது';

  @override
  String get coachNoPlanYet => 'கட்டணத் திட்டம் இல்லை';

  @override
  String coachLastWorkout(String title) {
    return 'கடைசிப் பயிற்சி: $title';
  }

  @override
  String get coachInviteSent =>
      'அழைப்பு அனுப்பப்பட்டது. அவர்களின் Repsi செயலியில் தெரியும்.';

  @override
  String get coachInviteNeedsId => 'அவர்களின் REP ID அல்லது எண்ணை உள்ளிடவும்.';

  @override
  String get coachInviteHint =>
      'வாடிக்கையாளர் தங்கள் சுயவிவரப் பக்கத்தில் REP ID-ஐக் காணலாம். அவர்கள் ஏற்றால் மட்டுமே உங்கள் வாடிக்கையாளர் ஆவார்கள்.';

  @override
  String get coachRepIdOrPhone => 'REP ID அல்லது தொலைபேசி எண்';

  @override
  String get coachSendInvite => 'அழைப்பை அனுப்பு';

  @override
  String get coachShareLink => 'இணைப்பு அல்லது QR குறியீட்டைப் பகிர்';

  @override
  String get coachPickClient => 'வாடிக்கையாளரைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get coachPickFuture => 'எதிர்கால நேரத்தைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get coachDefaultTitle => 'தனிப் பயிற்சி';

  @override
  String get coachClient => 'வாடிக்கையாளர்';

  @override
  String get coachMeetingLink => 'சந்திப்பு இணைப்பு';

  @override
  String get coachPlace => 'இடம்';

  @override
  String get coachLinkHint =>
      'Google Meet, Zoom அல்லது வேறு எதிலிருந்தும். அடுத்த முறைக்குச் சேமிப்போம்.';

  @override
  String get coachLinkSaved => 'சேமித்த இணைப்பைப் பயன்படுத்த காலியாக விடவும்.';

  @override
  String get coachSessionTitle => 'எதற்கானது?';

  @override
  String get coachNotes => 'குறிப்புகள்';

  @override
  String get coachWhatsApp => 'WhatsApp திற';

  @override
  String get coachNoGoal => 'இலக்கு இன்னும் அமைக்கவில்லை';

  @override
  String get coachInjuries => 'காயங்கள், உடல்நலக் குறிப்புகள்';

  @override
  String get coachNoInjuries => 'எதுவும் குறிப்பிடவில்லை';

  @override
  String get coachInjuriesHint =>
      'பயிற்சியாளரும் இந்த வாடிக்கையாளரும் மட்டுமே பார்க்க முடியும்.';

  @override
  String get coachNextSession => 'அடுத்த அமர்வு';

  @override
  String get coachAssignHint => 'பயிற்சி அல்லது உணவுத் திட்டம் கொடுக்கவும்';

  @override
  String get coachProgress => 'முன்னேற்றம்';

  @override
  String get coachMeasurements => 'எடை, அளவுகள்';

  @override
  String get coachFormChecks => 'பயிற்சி முறை வீடியோக்கள்';

  @override
  String get coachPrivateNotes => 'தனிப்பட்ட குறிப்புகள்';

  @override
  String get coachPrivateNotesHint => 'உங்களுக்கு மட்டுமே தெரியும்';

  @override
  String get coachFees => 'கட்டணங்கள்';

  @override
  String get coachFeesAndPayments => 'திட்டம், கட்டணங்கள், வரலாறு';

  @override
  String get coachFeesHint =>
      'தொகுப்பு கொடுக்கவும் அல்லது கட்டணத்தைப் பதிவு செய்யவும்';

  @override
  String get coachPlansHint =>
      'ஒருமுறை எழுதி, எந்த வாடிக்கையாளருக்கும் கொடுங்கள்.';

  @override
  String get coachWorkouts => 'பயிற்சித் திட்டங்கள்';

  @override
  String get coachWorkoutsHint => 'பயிற்சிகள், செட்கள், வாரங்கள்';

  @override
  String get coachDiets => 'உணவுத் திட்டங்கள்';

  @override
  String get coachDietsHint => 'நாளின் உணவுகள், கலோரிகளுடன்';

  @override
  String get coachPackages => 'தொகுப்புகள், விலைகள்';

  @override
  String get coachPackagesHint => 'வாடிக்கையாளர்கள் வாங்கக்கூடியவை';

  @override
  String get coachMarkDone => 'முடிந்தது எனக் குறி';

  @override
  String get coachMarkNoShow => 'வாடிக்கையாளர் வரவில்லை';

  @override
  String get coachCancelSession => 'அமர்வை ரத்து செய்';

  @override
  String get coachCancelAsk =>
      'இந்த அமர்வு ரத்தானது என வாடிக்கையாளருக்குத் தெரிவிக்கப்படும்.';

  @override
  String get coachCancelReason => 'பயிற்சியாளர் ரத்து செய்தார்.';

  @override
  String get coachWeekBefore => 'முந்தைய வாரம்';

  @override
  String get coachWeekAfter => 'அடுத்த வாரம்';

  @override
  String get coachNothingBooked => 'எதுவும் பதிவாகவில்லை';

  @override
  String get coachNothingBookedHint => 'இந்த நாள் காலியாக உள்ளது.';

  @override
  String get coachNothingDue => 'அனைவரும் செலுத்திவிட்டனர்';

  @override
  String get coachNothingDueHint =>
      'கட்டணம் நிலுவையுள்ளவர்கள் இங்கே தெரிவார்கள்.';

  @override
  String coachDueOn(String date) {
    return 'கடைசி நாள் $date';
  }

  @override
  String get coachApprovals => 'உறுதிப்படுத்த வேண்டிய கட்டணங்கள்';

  @override
  String get coachApprovalsHint => 'கட்டண ஆதாரம் அனுப்பியவர்கள்';

  @override
  String get coachHowPaid => 'வாடிக்கையாளர்கள் எப்படிச் செலுத்துகிறார்கள்';

  @override
  String get coachHowPaidHint =>
      'உங்கள் UPI ID, QR குறியீடு அல்லது வங்கிக் கணக்கு';

  @override
  String get coachReceipts => 'ரசீதுகள், பணத்திரும்பல்கள்';

  @override
  String get coachOffers => 'தள்ளுபடிக் குறியீடுகள்';

  @override
  String get coachSendVideo => 'வீடியோ அனுப்பு';

  @override
  String get coachSendVideoHint =>
      'உங்கள் வீடியோவை Google Drive, Google Photos அல்லது YouTube-இல் பதிவேற்றி, பகிர்வு இணைப்பை இங்கே ஒட்டவும். Repsi-இல் உங்கள் பயிற்சியாளர் மட்டுமே பார்ப்பார்.';

  @override
  String get coachExercise => 'பயிற்சி';

  @override
  String get coachVideoLink => 'வீடியோ இணைப்பு';

  @override
  String get coachVideoNote => 'பயிற்சியாளர் எதைக் கவனிக்க வேண்டும்?';

  @override
  String get coachVideoSent => 'பயிற்சியாளருக்கு அனுப்பப்பட்டது.';

  @override
  String get coachNoVideos => 'இன்னும் வீடியோக்கள் இல்லை';

  @override
  String get coachNoVideosTrainer =>
      'வாடிக்கையாளர் பயிற்சி வீடியோ அனுப்பினால் இங்கே தெரியும்.';

  @override
  String get coachNoVideosClient =>
      'பயிற்சி வீடியோ அனுப்பினால், எப்படி மேம்படுத்துவது என பயிற்சியாளர் சொல்வார்.';

  @override
  String get coachWatch => 'பார்';

  @override
  String get coachGiveFeedback => 'கருத்து சொல்';

  @override
  String get coachEditFeedback => 'கருத்தை மாற்று';

  @override
  String get coachSendFeedback => 'கருத்தை அனுப்பு';

  @override
  String get coachFeedback => 'பயிற்சியாளரின் கருத்து';

  @override
  String get coachWaitingFeedback => 'பயிற்சியாளருக்காகக் காத்திருக்கிறது';

  @override
  String get coachMySessions => 'என் அமர்வுகள்';

  @override
  String get coachMySessionsHint =>
      'பயிற்சியாளர் பதிவு செய்யும் அமர்வுகள் இங்கே தெரியும்.';

  @override
  String get coachMyDetails => 'என் விவரங்கள், சந்திப்பு இணைப்பு';

  @override
  String get coachMyDetailsHint => 'வாடிக்கையாளர்கள் உங்களைப் பற்றிப் படிப்பது';

  @override
  String get coachSpecialization => 'நீங்கள் கற்பிப்பது';

  @override
  String get coachExperience => 'அனுபவம்';

  @override
  String get coachBio => 'உங்களைப் பற்றி';

  @override
  String get coachWebsite => 'என் இணையதளம்';

  @override
  String get coachEnquiries => 'விசாரணைகள்';

  @override
  String get coachBroadcast => 'அனைவருக்கும் செய்தி';

  @override
  String get coachReports => 'அறிக்கைகள்';

  @override
  String get coachSubscription => 'என் Repsi திட்டம்';

  @override
  String get toolTurnedOff => 'Repsi ஆல் முடக்கப்பட்டது';

  @override
  String get toolNotReleased => 'உங்களுக்கு இன்னும் கிடைக்கவில்லை';

  @override
  String toolContact(String email) {
    return 'கேள்விகளா? $email-க்கு எழுதவும்.';
  }

  @override
  String get startTitle => 'Repsi-ஐ எப்படிப் பயன்படுத்துவீர்கள்?';

  @override
  String startWelcome(String name) {
    return 'வரவேற்கிறோம், $name';
  }

  @override
  String get startHint =>
      'ஒன்றைத் தேர்ந்தெடுத்துத் தொடங்கவும். மற்றவற்றைப் பின்னர் சேர்க்கலாம்.';

  @override
  String get startGym => 'நான் ஜிம் அல்லது ஸ்டுடியோ நடத்துகிறேன்';

  @override
  String get startGymText => 'உறுப்பினர்கள், கட்டணங்கள், ஊழியர்கள், வருகை';

  @override
  String get startTrainer => 'நான் ஒரு பயிற்சியாளர்';

  @override
  String get startTrainerText =>
      'என் வாடிக்கையாளர்கள், திட்டங்கள், வீடியோ அழைப்புகள், கட்டணங்கள்';

  @override
  String get startMember => 'நான் ஒரு இடத்தில் உறுப்பினர்';

  @override
  String get startMemberText => 'வருகைப் பதிவு, என் திட்டம், என் கட்டணம்';

  @override
  String get startSolo => 'நான் தனியாகப் பயிற்சி செய்கிறேன்';

  @override
  String get startSoloText => 'ஓட்டம், பயிற்சி, அடிகள், உணவு';

  @override
  String get startHaveAccount => 'ஏற்கனவே கணக்கு உள்ளதா?';

  @override
  String get startLogIn => 'உள்நுழைக';

  @override
  String get startNotYou => 'நீங்கள் இல்லையா? வெளியேறு';

  @override
  String get coachSignupTitle => 'பயிற்சியாளர் கணக்கை உருவாக்கவும்';

  @override
  String get coachSignupText =>
      '14 நாட்கள் இலவசம். அடுத்து உங்கள் பயிற்சி பற்றிய சில விவரங்கள்.';

  @override
  String get memberSignupTitle => 'உங்கள் கணக்கை உருவாக்கவும்';

  @override
  String get memberSignupText =>
      'உங்கள் ஜிம் அல்லது ஸ்டுடியோவிடம் உள்ள எண்ணைப் பயன்படுத்தவும். அடுத்து அவர்களைக் கண்டறியவும்.';

  @override
  String get coachSetupTitle => 'உங்கள் பயிற்சியை அமைக்கவும்';

  @override
  String get coachSetupText =>
      'இதை வாடிக்கையாளர்கள் பார்ப்பார்கள். எப்போது வேண்டுமானாலும் மாற்றலாம்.';

  @override
  String get coachName => 'உங்கள் பயிற்சியின் பெயர்';

  @override
  String get coachPhoneHint =>
      'வாடிக்கையாளர்கள் இந்த எண்ணில் தொடர்புகொள்வார்கள்.';

  @override
  String get coachCity => 'நகரம்';

  @override
  String get coachSpecializationHint => 'வலிமை, யோகா, எடை குறைப்பு';

  @override
  String get coachMeetingOptional =>
      'ஆன்லைன் அமர்வுகளுக்கான இணைப்பு (விருப்பம்)';

  @override
  String get coachFinish => 'என் பக்கத்தைத் திற';

  @override
  String get coachPriceNote =>
      '14 நாட்கள் இலவசம், பின்னர் 100 வாடிக்கையாளர்கள் வரை மாதம் ₹299 அல்லது \$19. அமைப்புக் கட்டணம் ₹499, ஒருமுறை மட்டும் (பெரிய திட்டங்களில் இலவசம்).';

  @override
  String get coachStartOwn =>
      'சொந்த வாடிக்கையாளர்களுக்குப் பயிற்சி கொடுக்கவும்';

  @override
  String get coachStartOwnHint => 'சுயமாக வேலை செய்யும் பயிற்சியாளர்களுக்கு';

  @override
  String get spacePersonal => 'தனிப்பட்ட';

  @override
  String get spaceSwitchFailed => 'மாற்ற முடியவில்லை. மீண்டும் முயலவும்.';

  @override
  String get trainerClasses => 'வகுப்புகள்';

  @override
  String get dutyOn => 'பணியில்';

  @override
  String get dutyOff => 'பணியில் இல்லை';

  @override
  String dutySince(String time) {
    return '$time முதல்';
  }

  @override
  String get dutyHint => 'ஜிம்முக்கு வந்ததும் தொடங்கவும்';

  @override
  String get dutyStart => 'பணியைத் தொடங்கு';

  @override
  String get dutyEnd => 'பணியை முடி';

  @override
  String get dutyStarted => 'பணி தொடங்கியது.';

  @override
  String get dutyEnded => 'பணி முடிந்தது.';

  @override
  String get uiFees => 'கட்டணங்கள்';

  @override
  String get uiTrainerPlan => 'பயிற்சியாளர் திட்டம்';

  @override
  String get uiEvents => 'நிகழ்வுகள்';

  @override
  String get uiStartWalk => 'நடையைத் தொடங்கு';

  @override
  String get uiStartRun => 'ஓட்டத்தைத் தொடங்கு';

  @override
  String get uiHomeWorkout => 'வீட்டு உடற்பயிற்சி';

  @override
  String get uiGymWorkout => 'ஜிம் பயிற்சி';

  @override
  String get uiLogFood => 'உணவைப் பதிவு செய்';

  @override
  String get uiHealthData => 'உடல்நலத் தரவு';

  @override
  String get uiProgress => 'முன்னேற்றம்';

  @override
  String get uiShop => 'கடை';

  @override
  String get uiJoinGym => 'ஜிம் அல்லது ஸ்டுடியோவில் சேர்';

  @override
  String get uiSwitchGym => 'ஜிம்மை மாற்று அல்லது சேர்';

  @override
  String get uiAssignedPlan => 'உங்கள் பயிற்சியாளரிடமிருந்து';

  @override
  String get uiStartWorkout => 'பயிற்சியைத் தொடங்கு';

  @override
  String uiStartNamed(String name) {
    return '$name தொடங்கு';
  }

  @override
  String get uiPayNow => 'இப்போது செலுத்து';

  @override
  String get uiSyncNow => 'இப்போது ஒத்திசை';

  @override
  String get uiSteps => 'அடிகள்';

  @override
  String get uiWater => 'தண்ணீர்';

  @override
  String get uiActiveTime => 'செயல் நேரம்';

  @override
  String get uiCalories => 'கலோரிகள்';

  @override
  String uiStreak(String days) {
    return '$days நாள் தொடர்';
  }

  @override
  String get uiNoStreak => 'இன்னும் தொடர் இல்லை';

  @override
  String get uiStartStreak => 'தொடரைத் தொடங்கு';

  @override
  String get uiWorkoutsWeek => 'இந்த வாரப் பயிற்சிகள்';

  @override
  String get uiMilestones => 'எட்டிய மைல்கற்கள்';

  @override
  String get uiDistanceWeek => 'இந்த வாரத் தூரம்';

  @override
  String get uiTodayProgress => 'இன்றைய முன்னேற்றம்';

  @override
  String get uiTapToEdit => 'மாற்றத் தட்டவும்';

  @override
  String get uiRecentActivity => 'சமீபத்திய செயல்பாடு';

  @override
  String get uiSeeHistory => 'வரலாற்றைப் பார்';

  @override
  String get uiNoActivities => 'இன்னும் செயல்பாடுகள் இல்லை';

  @override
  String get uiNoActivitiesHint =>
      'ஓட்டம் அல்லது நடையைப் பதிவு செய்தால் இங்கே தெரியும்.';

  @override
  String get uiYesterday => 'நேற்று';

  @override
  String get uiAskAi => 'AI பயிற்சியாளரிடம் கேள்';

  @override
  String get uiAiCoach => 'AI பயிற்சியாளர்';

  @override
  String get uiProfile => 'சுயவிவரம்';

  @override
  String get uiFitnessProfile => 'உடற்பயிற்சி விவரம், இலக்குகள்';

  @override
  String get uiProgressBody => 'முன்னேற்றம், உடல் அளவுகள்';

  @override
  String get uiStepsHealth => 'அடிகள், உடல்நலத் தரவு';

  @override
  String get uiAchievements => 'இலக்குகள், சாதனைகள்';

  @override
  String get uiDocuments => 'ஆவணங்கள்';

  @override
  String get uiOwnAi => 'உங்கள் சொந்த AI-ஐ இணை';

  @override
  String get uiSettingsMore => 'தோற்றம், மொழி, அமைப்புகள்';

  @override
  String get uiMyFitness => 'என் உடற்பயிற்சி';

  @override
  String get uiAppSettings => 'செயலி அமைப்புகள்';

  @override
  String get uiEditProfile => 'சுயவிவரத்தை மாற்று';

  @override
  String uiRepId(String id) {
    return 'REP ID: $id';
  }

  @override
  String get uiMyRepId => 'என் REP ID';

  @override
  String get uiRepIdCopied => 'REP ID நகலெடுக்கப்பட்டது';

  @override
  String get uiClose => 'மூடு';

  @override
  String get uiReviewJoin => 'சேர்வதற்கான கோரிக்கைகளைப் பார்த்து ஏற்கவும்';

  @override
  String get uiNoFeesDue => 'நிலுவைக் கட்டணம் இல்லை';

  @override
  String uiFeesDueFrom(String amount, String count) {
    return '$count உறுப்பினர்களிடம் $amount நிலுவை';
  }

  @override
  String get uiEveryonePaid => 'அனைவரும் செலுத்திவிட்டனர்';

  @override
  String get uiNothingLastMonth => 'கடந்த மாதம் எதுவும் பதிவாகவில்லை';

  @override
  String get uiCheckins7 => 'வருகைகள், 7 நாட்கள்';

  @override
  String get uiBirthdays => 'இன்றைய பிறந்தநாட்கள்';

  @override
  String get uiMen => 'ஆண்கள்';

  @override
  String get uiWomen => 'பெண்கள்';

  @override
  String get uiOther => 'மற்றவர்';

  @override
  String get uiAged60 => '60+ வயது';

  @override
  String get uiWithTrainer => 'பயிற்சியாளருடன்';

  @override
  String get uiGenderNotSet => 'பாலினம் குறிப்பிடவில்லை';

  @override
  String get uiFrontDeskHint =>
      'ஜிம் QR-ஐ நுழைவாயிலில் வைக்கவும் அல்லது முன் மேசையில் வருகை பதியவும்.';

  @override
  String get uiOpenFrontDesk => 'முன் மேசையைத் திற';

  @override
  String get uiJoinRequests => 'சேர்வதற்கான கோரிக்கைகள்';

  @override
  String get uiMemberSections => 'உறுப்பினர் பிரிவுகள்';

  @override
  String get uiPaymentApprovals => 'கட்டண ஒப்புதல்கள்';

  @override
  String get uiGymCode => 'ஜிம் குறியீடு, கோரிக்கைகள்';

  @override
  String get uiAddMembers => 'உறுப்பினர்களைச் சேர்';

  @override
  String get uiNoPaymentsWaiting =>
      'எதுவும் காத்திருக்கவில்லை. புதிய கட்டணங்கள் இங்கே தெரியும்.';

  @override
  String get uiNoPaymentsHere => 'இங்கே கட்டணங்கள் இல்லை.';

  @override
  String get siteBlocked => 'Repsi ஆல் நிறுத்தப்பட்டது';

  @override
  String get siteBlockedHint =>
      'பார்வையாளர்களால் இப்போது உங்கள் வலைத்தளத்தைத் திறக்க முடியாது. ஜிம்மின் மற்ற அனைத்தும் இயங்கும்.';

  @override
  String homeVisitsToday(int count) {
    return 'இன்று $count வருகைகள்';
  }

  @override
  String get homeCollected => 'இந்த மாதம் வசூல்';

  @override
  String homeCollectedOf(String percent, String total) {
    return '$total இல் $percent';
  }

  @override
  String get homeStillToCollect => 'வர வேண்டியது';

  @override
  String homeFromMembers(int count) {
    return '$count உறுப்பினர்களிடம்';
  }

  @override
  String get homePlansEnding => 'முடியும் திட்டங்கள்';

  @override
  String get homeNext7Days => 'அடுத்த 7 நாட்களில்';

  @override
  String get homePaymentsDue => 'நிலுவைத் தொகைகள்';

  @override
  String get homeRemind => 'நினைவூட்டு';

  @override
  String get homeReminded => 'அனுப்பப்பட்டது';

  @override
  String get homeCheckinsByHour => 'மணிநேர வருகை';

  @override
  String get homeToday => 'இன்று';

  @override
  String get homePlansEndingWeek => 'இந்த வாரம் முடியும் திட்டங்கள்';

  @override
  String get homeNoPlansEnding =>
      'அடுத்த 7 நாட்களில் எந்தத் திட்டமும் முடியவில்லை.';

  @override
  String get homeJustCheckedIn => 'இப்போது வந்தவர்கள்';

  @override
  String get homeNoVisitsYet => 'இன்று இன்னும் யாரும் வரவில்லை.';

  @override
  String homeDaysLate(int count) {
    return '$count நாள் தாமதம்';
  }

  @override
  String get homeDueToday => 'இன்று செலுத்த வேண்டும்';

  @override
  String homeDueOn(String date) {
    return '$date அன்று செலுத்த வேண்டும்';
  }

  @override
  String get homeEndsToday => 'இன்று முடிகிறது';

  @override
  String homeEndsOn(String day) {
    return '$day முடிகிறது';
  }

  @override
  String get homeSeeAll => 'அனைத்தும்';

  @override
  String homeWantToJoin(int count) {
    return '$count பேர் சேர விரும்புகிறார்கள்';
  }

  @override
  String get loginWelcome => 'Repsi-க்கு வரவேற்கிறோம்';

  @override
  String get loginOwnerSub =>
      'உங்கள் ஜிம், ஸ்டுடியோ அல்லது ஃபிட்னஸ் வணிகத்தை நடத்த உள்நுழையவும். பணியாளர்களும் பயிற்சியாளர்களும் கூட.';

  @override
  String get loginPersonSub =>
      'தனியாகவோ நீங்கள் உறுப்பினராக உள்ள இடத்திலோ பயிற்சி செய்ய உள்நுழையவும்.';

  @override
  String get loginMobileSub =>
      'உங்கள் எண்ணுக்கு WhatsApp-இல் 6 இலக்கக் குறியீட்டை அனுப்புவோம்.';

  @override
  String get loginNewOwner =>
      'புதியவரா? தொடருங்கள், பின்னர் உங்கள் வணிகத்தைச் சேர்க்கவும். சுமார் 3 நிமிடங்கள் ஆகும்.';

  @override
  String get loginNewPerson =>
      'புதியவரா? தொடருங்கள். ஒரு நிமிடத்தில் உங்கள் இலவச கணக்கு தயார்.';

  @override
  String get signupOwnerTitle => 'உங்கள் வணிகக் கணக்கை உருவாக்கவும்';

  @override
  String get signupOwnerText =>
      'முதலில் உங்கள் கணக்கு. அடுத்து உங்கள் ஜிம், ஸ்டுடியோ அல்லது ஃபிட்னஸ் வணிகம்; சுமார் 3 நிமிடங்கள்.';

  @override
  String get signupPersonTitle => 'உங்கள் இலவச கணக்கை உருவாக்கவும்';

  @override
  String get signupPersonText =>
      'பயிற்சி, ஓட்டம், அடிகள், உணவைப் பதிவு செய்யுங்கள். உறுப்பினராக இருக்க வேண்டியதில்லை.';

  @override
  String get aiReport => 'இந்தப் பதிலைப் புகாரளி';

  @override
  String get aiReportTitle => 'இந்தப் பதிலில் என்ன தவறு?';

  @override
  String get aiReportDesc =>
      'இந்தப் பதிலும் நீங்கள் இங்கே எழுதுவதும் Repsi குழுவுக்கு அனுப்பப்படும். உங்கள் புகாரை வேறு யாரும் பார்க்க முடியாது.';

  @override
  String get aiReportWrong => 'இது தவறானது அல்லது பொருளற்றது';

  @override
  String get aiReportUnsafe => 'இது யாரையாவது காயப்படுத்தலாம்';

  @override
  String get aiReportOffensive => 'இது புண்படுத்துகிறது';

  @override
  String get aiReportSent => 'நன்றி. Repsi குழு இதை மதிப்பாய்வு செய்யும்.';

  @override
  String get aiAgeTitle => 'நீங்கள் எப்போது பிறந்தீர்கள்?';

  @override
  String get aiAgeText =>
      'AI பயன்படுத்தும் முன் இதை ஒருமுறை மட்டும் கேட்கிறோம். மாதமும் ஆண்டும் மட்டுமே சேமிக்கப்படும். பிறகு மாற்ற முடியாது, எனவே சரிபார்க்கவும்.';

  @override
  String get aiAgeMonth => 'மாதம்';

  @override
  String get aiAgeYear => 'ஆண்டு';

  @override
  String get aiAdultsOnly =>
      'AI 18 வயது மற்றும் அதற்கு மேற்பட்டவர்களுக்கு மட்டுமே.';

  @override
  String get aiUse => 'AI பயன்படுத்து';
}
