import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models/patient.dart';
import '../data/repositories/auth_repository.dart';

// ---------------------------------------------------------------------------
// Language choice (saved on the device)
// ---------------------------------------------------------------------------

class LocaleNotifier extends StateNotifier<Locale> {
  LocaleNotifier() : super(const Locale('ar')) {
    _load();
  }

  static const _key = 'lira_language';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString(_key);
      if (code == 'ar' || code == 'en') state = Locale(code!);
    } catch (_) {
      // Keep Arabic if storage isn't available.
    }
  }

  Future<void> set(String code) async {
    state = Locale(code);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, code);
    } catch (_) {}
  }

  Future<void> toggle() => set(state.languageCode == 'ar' ? 'en' : 'ar');
}

final localeProvider = StateNotifierProvider<LocaleNotifier, Locale>((ref) => LocaleNotifier());

// ---------------------------------------------------------------------------
// All app text, Arabic + English.  Use:  final s = S.of(context);  s.login
// ---------------------------------------------------------------------------

class S {
  const S(this.ar);

  final bool ar;

  static S of(BuildContext context) => S(Localizations.localeOf(context).languageCode == 'ar');

  String tr(String arabic, String english) => ar ? arabic : english;

  // ---- language ----
  String get switchLanguage => tr('English', 'العربية');
  String get otherLanguageCode => tr('EN', 'ع');

  // ---- general ----
  String get appTagline => tr('محطة التأهيل الذكية', 'Smart rehab station');
  String get cancel => tr('إلغاء', 'Cancel');
  String get save => tr('حفظ', 'Save');
  String get done => tr('تم', 'Done');
  String get copy => tr('نسخ', 'Copy');
  String get copied => tr('تم النسخ', 'Copied');
  String get requiredField => tr('مطلوب', 'Required');
  String get loading => tr('جاري التحميل...', 'Loading...');
  String get signOut => tr('تسجيل الخروج', 'Sign out');
  String get changePassword => tr('تغيير كلمة السر', 'Change password');
  String get dash => '—';

  // ---- login ----
  String get patient => tr('مريض', 'Patient');
  String get therapist => tr('معالج', 'Therapist');
  String get welcomeBack => tr('أهلاً بعودتك', 'Welcome back');
  String get loginHint => tr('سجّل دخولك لتتابع خطة التأهيل', 'Sign in to follow your rehab plan');
  String get email => tr('الإيميل', 'Email');
  String get username => tr('اسم المستخدم', 'Username');
  String get usernameFromTherapist => tr('اسم المستخدم اللي أعطاك ياه المعالج', 'The username your therapist gave you');
  String get password => tr('كلمة السر', 'Password');
  String get forgotPassword => tr('نسيت كلمة السر؟', 'Forgot password?');
  String get signIn => tr('تسجيل الدخول', 'Sign in');
  String get newTherapist => tr('معالج جديد؟ أنشئ حساباً', 'New therapist? Create an account');
  String get noAccountPatient =>
      tr('ما عندك حساب؟ معالجك هو اللي بيعملك ياه.', "No account? Your therapist creates it for you.");
  String get askTherapistForPassword =>
      tr('تواصل مع معالجك ليعطيك كلمة سر جديدة', 'Ask your therapist for a new password');
  String get typeEmailFirst => tr('اكتب إيميلك أولاً', 'Type your email first');
  String get resetSent => tr('أرسلنا رابط تغيير كلمة السر إلى إيميلك', 'We sent a reset link to your email');

  // ---- therapist sign-up ----
  String get createTherapistAccount => tr('حساب معالج جديد', 'New therapist account');
  String get signupHint => tr('بعد التسجيل بتقدر تضيف مرضاك وتتابعهم', 'After signing up you can add and follow your patients');
  String get fullName => tr('الاسم الكامل', 'Full name');
  String get typeYourName => tr('اكتب اسمك', 'Type your name');
  String get invalidEmail => tr('إيميل غير صحيح', 'Invalid email');
  String get confirmPassword => tr('تأكيد كلمة السر', 'Confirm password');
  String get passwordsDontMatch => tr('كلمتا السر غير متطابقتين', "Passwords don't match");
  String get min6 => tr('6 أحرف على الأقل', 'At least 6 characters');
  String get createAccount => tr('إنشاء الحساب', 'Create account');

  // ---- change password ----
  String get currentPassword => tr('كلمة السر الحالية', 'Current password');
  String get newPassword => tr('كلمة السر الجديدة', 'New password');
  String get passwordChanged => tr('تم تغيير كلمة السر', 'Password changed');

  // ---- therapist home ----
  String helloDoctor(String name) => tr('أهلاً د. $name', 'Hello Dr. $name');
  String get myPatients => tr('مرضاي', 'My patients');
  String get activePatients => tr('مريض نشط', 'active patients');
  String get archived => tr('مؤرشف', 'archived');
  String archivedFilter(int n) => tr('المؤرشفين ($n)', 'Archived ($n)');
  String get searchPatients => tr('ابحث بالاسم أو اسم المستخدم', 'Search by name or username');
  String get noPatientsYet =>
      tr('ما في مرضى لسا.\nاضغط "مريض جديد" لتضيف أول مريض.', 'No patients yet.\nTap "New patient" to add your first one.');
  String get noResults => tr('ما في نتائج', 'No results');
  String get newPatient => tr('مريض جديد', 'New patient');
  String get couldNotLoadPatients => tr('تعذّر تحميل المرضى', "Couldn't load patients");
  String targetShort(int pct) => tr('الهدف $pct%', 'Target $pct%');
  String weeksAfterSurgery(int w) => tr('$w أسبوع بعد العملية', '$w wk after surgery');

  // ---- legs ----
  String leg(InjuredLeg l) => switch (l) {
        InjuredLeg.left => tr('اليسرى', 'Left'),
        InjuredLeg.right => tr('اليمنى', 'Right'),
        InjuredLeg.none => tr('غير محددة', 'Not set'),
      };
  String injuredChip(InjuredLeg l) =>
      l == InjuredLeg.none ? tr('بدون إصابة محددة', 'No injured leg set') : tr('المصابة: ${leg(l)}', 'Injured: ${leg(l)}');
  String get leftFoot => tr('اليسرى', 'Left');
  String get rightFoot => tr('اليمنى', 'Right');
  String allowed(int tol) => tr('المسموح ±$tol%', 'Allowed ±$tol%');

  // ---- patient form ----
  String get editPatient => tr('تعديل بيانات المريض', 'Edit patient');
  String get personalInfo => tr('البيانات الشخصية', 'Personal info');
  String get fullNameRequired => tr('الاسم الكامل *', 'Full name *');
  String get typePatientName => tr('اكتب اسم المريض', "Type the patient's name");
  String get age => tr('العمر', 'Age');
  String get invalidAge => tr('عمر غير صحيح', 'Invalid age');
  String get phone => tr('رقم الهاتف', 'Phone');
  String get loginDetails => tr('بيانات الدخول للمريض', "Patient's login");
  String get usernameRequired => tr('اسم المستخدم *', 'Username *');
  String get usernameHelp => tr('أحرف إنجليزية صغيرة وأرقام، مثلاً ahmad.k', 'Lowercase letters and numbers, e.g. ahmad.k');
  String get usernameRule => tr('3–30 حرف: a-z أو 0-9 أو . _ -', '3–30 characters: a-z, 0-9, . _ -');
  String get tempPassword => tr('كلمة سر مؤقتة *', 'Temporary password *');
  String get tempPasswordHelp => tr('المريض بيقدر يغيّرها من التطبيق', 'The patient can change it in the app');
  String get generatePassword => tr('توليد كلمة سر', 'Generate password');
  String get rehabPlan => tr('الإصابة وخطة التأهيل', 'Injury & rehab plan');
  String get injuredLeg => tr('الرجل المصابة', 'Injured leg');
  String get surgeryDateOptional => tr('تاريخ العملية (اختياري)', 'Surgery date (optional)');
  String surgeryDateValue(String d) => tr('تاريخ العملية: $d', 'Surgery date: $d');
  String get removeDate => tr('إزالة التاريخ', 'Remove date');
  String get surgeryDate => tr('تاريخ العملية', 'Surgery date');
  String get targetNoneHint =>
      tr('الهدف: 50 / 50 (اختر الرجل المصابة لتغييره)', 'Target: 50 / 50 (pick the injured leg to change it)');
  String targetHint(int pct) => tr('الهدف: $pct% من الوزن على الرجل المصابة', 'Target: $pct% of body weight on the injured leg');
  String get allowedAround => tr('المسموح حول الهدف', 'Allowed around the target');
  String get therapistNotes => tr('ملاحظات المعالج', "Therapist's notes");
  String get notesHint => tr('نوع العملية، القيود، ملاحظات من الجلسات...', 'Surgery type, restrictions, session notes...');
  String get createPatient => tr('إنشاء حساب المريض', 'Create patient account');
  String get saveChanges => tr('حفظ التعديلات', 'Save changes');
  String get saved => tr('تم الحفظ', 'Saved');
  String get patientCreated => tr('تم إنشاء حساب المريض', 'Patient account created');
  String get giveCredentials =>
      tr('أعطِ المريض بيانات الدخول هاي. ما رح تقدر تشوف كلمة السر مرة ثانية.',
          "Give these login details to the patient. You won't be able to see the password again.");
  String credentialsText(String u, String p) =>
      tr('حسابك على تطبيق LIRA\nاسم المستخدم: $u\nكلمة السر: $p', 'Your LIRA account\nUsername: $u\nPassword: $p');

  // ---- patient detail ----
  String get edit => tr('تعديل', 'Edit');
  String get archivePatient => tr('أرشفة المريض', 'Archive patient');
  String get unarchivePatient => tr('إرجاع من الأرشيف', 'Restore from archive');
  String get archiveQ => tr('أرشفة المريض؟', 'Archive patient?');
  String get unarchiveQ => tr('إرجاع المريض؟', 'Restore patient?');
  String archiveBody(String n) => tr('رح يختفي $n من القائمة الرئيسية، وبتضل كل بياناته محفوظة. بتقدر ترجعه بأي وقت.',
      '$n will be hidden from the main list. All their data stays saved and you can restore them anytime.');
  String unarchiveBody(String n) => tr('رح يرجع $n لقائمة المرضى النشطين.', '$n will return to the active patients.');
  String get archive => tr('أرشفة', 'Archive');
  String get restore => tr('إرجاع', 'Restore');
  String get archivedDone => tr('تمت الأرشفة', 'Archived');
  String get restoredDone => tr('تم إرجاع المريض', 'Patient restored');
  String get patientArchivedBanner => tr('هذا المريض مؤرشف', 'This patient is archived');
  String get patientNotFound => tr('المريض غير موجود', 'Patient not found');
  String get targetOnInjured => tr('الهدف على الرجل المصابة', 'Target on injured leg');
  String get sinceSurgery => tr('منذ العملية', 'Since surgery');
  String weeks(int w) => tr('$w أسبوع', '$w weeks');
  String get dateAdded => tr('تاريخ الإضافة', 'Added');
  String get lastEdited => tr('آخر تعديل', 'Last edited');
  String get noNotes => tr('لا توجد ملاحظات', 'No notes');
  String get sessions => tr('الجلسات', 'Sessions');
  String get couldNotSave => tr('تعذّر الحفظ', "Couldn't save");

  // ---- patient home ----
  String hello(String firstName) => tr('أهلاً $firstName', 'Hi $firstName');
  String weekN(int w) => tr('الأسبوع $w بعد العملية', 'Week $w after surgery');
  String get yourTarget => tr('هدفك على المنصة', 'Your target on the platform');
  String get evenTarget => tr('حاول توزّع وزنك بالتساوي على الرجلين.', 'Try to spread your weight evenly on both legs.');
  String targetSentence(int pct, InjuredLeg l) =>
      tr('حاول تحط حوالي $pct% من وزنك على الرجل ${leg(l)}.', 'Try to put about $pct% of your weight on your ${leg(l).toLowerCase()} leg.');
  String setBy(String name) => tr('حدّد الهدف: د. $name', 'Set by Dr. $name');
  String get startSession => tr('ابدأ الجلسة', 'Start session');
  String get mySessions => tr('جلساتي', 'My sessions');
  String get weeksLabel => tr('أسبوع بعد العملية', 'weeks after surgery');
  String get sessionsLabel => tr('جلسة', 'sessions');
  String get profileMissing => tr('ما لقينا ملفك. تواصل مع معالجك.', "We couldn't find your profile. Contact your therapist.");
  String profilePaused(String t) =>
      tr('ملفك موقوف حالياً.\nتواصل مع معالجك${t.isEmpty ? '' : ' (د. $t)'}', 'Your profile is paused.\nContact your therapist${t.isEmpty ? '' : ' (Dr. $t)'}.');

  // ---- sessions ----
  String get noSessionsYet => tr('ما في جلسات لسا', 'No sessions yet');
  String get couldNotLoadSessions => tr('تعذّر تحميل الجلسات', "Couldn't load sessions");
  String minutes(String mmss) => tr('$mmss دقيقة', '$mmss min');
  String inTarget(int pct) => tr('ضمن الهدف $pct%', '$pct% in target');

  // ---- live balance session ----
  String get balanceSession => tr('جلسة التوازن', 'Balance session');
  String get stationConnecting => tr('جاري الاتصال بالمحطة...', 'Connecting to the station...');
  String get stationConnected => tr('المحطة متصلة', 'Station connected');
  String get stationDisconnected => tr('المحطة غير متصلة', 'Station disconnected');
  String get pressStart => tr('اضغط "ابدأ" وقف على المنصة', 'Press "Start" and stand on the platform');
  String get stepOnPlatform => tr('اصعد على المنصة', 'Step on the platform');
  String get greatInTarget => tr('ممتاز، ضمن الهدف', 'Great, on target');
  String get moreOnInjured => tr('حمّل وزن أكثر على الرجل المصابة', 'Put more weight on the injured leg');
  String get lessOnInjured => tr('خفّف الوزن عن الرجل المصابة', 'Take some weight off the injured leg');
  String moreOn(String side) => tr('حمّل أكثر على القدم $side', 'Put more weight on your ${side.toLowerCase()} foot');
  String offTarget(String pct) => tr('الفرق عن الهدف $pct%', '$pct% off target');
  String get start => tr('ابدأ', 'Start');
  String get stop => tr('إنهاء', 'Stop');
  String get emergencyStop => tr('إيقاف طوارئ', 'E-STOP');
  String get sessionTime => tr('مدة الجلسة', 'Session time');
  String get last30s => tr('آخر 30 ثانية', 'Last 30 seconds');
  String get targetZone => tr('منطقة الهدف', 'Target zone');
  String get challenge30 => tr('تحدي 30 ثانية', '30-second challenge');
  String get challengeHint => tr('اوقف ضمن الهدف لتعبّي الدائرة', 'Stay on target to fill the circle');
  String get challengeKeepGoing => tr('ممتاز، كمّل هيك...', 'Great, keep going...');
  String get challengeBack => tr('ارجع لمنطقة الهدف', 'Get back to the target zone');
  String get challengeDone => tr('أحسنت! ثبتّ 30 ثانية ضمن الهدف', 'Well done! 30 seconds on target');
  String get secondsLeft => tr('ثانية متبقية', 'seconds left');
  String get restart => tr('إعادة', 'Restart');
  String get sessionSummary => tr('ملخص الجلسة', 'Session summary');
  String get duration => tr('المدة', 'Duration');
  String get timeInTarget => tr('الوقت ضمن الهدف', 'Time on target');
  String get avgSplit => tr('متوسط التوزيع', 'Average split');
  String get maxOffTarget => tr('أكبر ابتعاد عن الهدف', 'Biggest miss');
  String get challengeCompleted => tr('التحدي: نجح', 'Challenge: completed');
  String get sessionSaved => tr('تم حفظ الجلسة', 'Session saved');
  String get sessionNotSaved => tr('ما انحفظت الجلسة', "Session wasn't saved");
  String get close => tr('إغلاق', 'Close');
  String get leaveSessionQ => tr('إنهاء الجلسة والخروج؟', 'End the session and leave?');
  String get leaveSessionBody =>
      tr('الجلسة لسا شغالة. إذا طلعت، بتنتهي وبينحفظ ملخصها.', 'The session is still running. Leaving ends it and saves the summary.');
  String get endAndLeave => tr('إنهاء وخروج', 'End and leave');
  String get injuredTag => tr('مصابة', 'injured');
  String get demoData => tr('بيانات تجريبية (المحطة غير موصولة بعد)', 'Demo data (station not connected yet)');

  // ---- app start ----
  String get firebaseNotConfigured => tr('Firebase غير مُعدّ بعد.', 'Firebase is not configured yet.');
  String get couldNotLoadAccount => tr('تعذّر تحميل الحساب', "Couldn't load the account");
  String get preparingAccount => tr('جاري تجهيز الحساب...', 'Preparing your account...');

  // ---- errors ----
  String error(Object e) {
    if (e is AuthFailure) {
      return switch (e.code) {
        'invalid-email' => invalidEmail,
        'user-disabled' => tr('هذا الحساب موقوف', 'This account is disabled'),
        'wrong-credentials' => tr('اسم المستخدم أو كلمة السر غير صحيحة', 'Wrong username or password'),
        'already-exists' => tr('هذا الحساب موجود مسبقاً', 'This account already exists'),
        'username-taken' => tr('اسم المستخدم "${e.detail}" مستخدم، اختر اسماً آخر', 'Username "${e.detail}" is taken, pick another'),
        'invalid-username' => usernameRule,
        'weak-password' => min6,
        'network' => tr('لا يوجد اتصال بالإنترنت', 'No internet connection'),
        'too-many-requests' => tr('محاولات كثيرة، جرّب بعد قليل', 'Too many attempts, try again shortly'),
        'not-signed-in' => tr('سجّل الدخول أولاً', 'Please sign in first'),
        'reserved-email' => tr('لا يمكن استخدام هذا الإيميل', "This email can't be used"),
        'permission-denied' => tr('ليس لديك صلاحية لهذه العملية', "You don't have permission for this"),
        _ => tr('حدث خطأ: ${e.detail ?? e.code}', 'Something went wrong: ${e.detail ?? e.code}'),
      };
    }
    return error(AuthFailure.from(e));
  }
}
