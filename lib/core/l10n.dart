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
  String get loading => tr('جارٍ التحميل...', 'Loading...');
  String get signOut => tr('تسجيل الخروج', 'Sign out');
  String get changePassword => tr('تغيير كلمة السر', 'Change password');
  String get dash => '—';

  // ---- login ----
  String get patient => tr('مريض', 'Patient');
  String get therapist => tr('معالج', 'Therapist');
  String get welcomeBack => tr('أهلاً بعودتك', 'Welcome back');
  String get loginHint => tr('سجّل دخولك لتتابع خطة التأهيل', 'Sign in to follow your rehab plan');
  String get email => tr('البريد الإلكتروني', 'Email');
  String get username => tr('اسم المستخدم', 'Username');
  String get usernameFromTherapist => tr('اسم المستخدم الذي أعطاك إياه المعالج', 'The username your therapist gave you');
  String get password => tr('كلمة السر', 'Password');
  String get forgotPassword => tr('نسيت كلمة السر؟', 'Forgot password?');
  String get signIn => tr('تسجيل الدخول', 'Sign in');
  String get newTherapist => tr('معالج جديد؟ أنشئ حساباً', 'New therapist? Create an account');
  String get noAccountPatient =>
      tr('ليس لديك حساب؟ معالجك هو من يُنشئه لك.', "No account? Your therapist creates it for you.");
  String get askTherapistForPassword =>
      tr('تواصل مع معالجك ليعطيك كلمة سر جديدة', 'Ask your therapist for a new password');
  String get typeEmailFirst => tr('اكتب بريدك الإلكتروني أولاً', 'Type your email first');
  String get resetSent => tr('أرسلنا رابط تغيير كلمة السر إلى بريدك الإلكتروني', 'We sent a reset link to your email');

  // ---- therapist sign-up ----
  String get createTherapistAccount => tr('حساب معالج جديد', 'New therapist account');
  String get signupHint => tr('بعد التسجيل يمكنك إضافة مرضاك ومتابعتهم', 'After signing up you can add and follow your patients');
  String get fullName => tr('الاسم الكامل', 'Full name');
  String get typeYourName => tr('اكتب اسمك', 'Type your name');
  String get invalidEmail => tr('بريد إلكتروني غير صحيح', 'Invalid email');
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
      tr('لا يوجد مرضى بعد.\nاضغط "مريض جديد" لإضافة أول مريض.', 'No patients yet.\nTap "New patient" to add your first one.');
  String get noResults => tr('لا توجد نتائج', 'No results');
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
  String get tempPasswordHelp => tr('يستطيع المريض تغييرها من التطبيق', 'The patient can change it in the app');
  String get generatePassword => tr('توليد كلمة سر', 'Generate password');
  String get rehabPlan => tr('الإصابة وخطة التأهيل', 'Injury & rehab plan');
  String get injuredLeg => tr('الساق المصابة', 'Injured leg');
  String get surgeryDateOptional => tr('تاريخ العملية (اختياري)', 'Surgery date (optional)');
  String surgeryDateValue(String d) => tr('تاريخ العملية: $d', 'Surgery date: $d');
  String get removeDate => tr('إزالة التاريخ', 'Remove date');
  String get surgeryDate => tr('تاريخ العملية', 'Surgery date');
  String get targetNoneHint =>
      tr('الهدف: 50 / 50 (اختر الساق المصابة لتغييره)', 'Target: 50 / 50 (pick the injured leg to change it)');
  String targetHint(int pct) => tr('الهدف: $pct% من الوزن على الساق المصابة', 'Target: $pct% of body weight on the injured leg');
  String get allowedAround => tr('المسموح حول الهدف', 'Allowed around the target');
  String get therapistNotes => tr('ملاحظات المعالج', "Therapist's notes");
  String get notesHint => tr('نوع العملية، القيود، ملاحظات من الجلسات...', 'Surgery type, restrictions, session notes...');
  String get createPatient => tr('إنشاء حساب المريض', 'Create patient account');
  String get saveChanges => tr('حفظ التعديلات', 'Save changes');
  String get saved => tr('تم الحفظ', 'Saved');
  String get patientCreated => tr('تم إنشاء حساب المريض', 'Patient account created');
  String get giveCredentials =>
      tr('أعطِ المريض بيانات الدخول هذه. لن تتمكن من رؤية كلمة السر مرة أخرى.',
          "Give these login details to the patient. You won't be able to see the password again.");
  String credentialsText(String u, String p) =>
      tr('حسابك على تطبيق LIRA\nاسم المستخدم: $u\nكلمة السر: $p', 'Your LIRA account\nUsername: $u\nPassword: $p');

  // ---- patient detail ----
  String get edit => tr('تعديل', 'Edit');
  String get archivePatient => tr('أرشفة المريض', 'Archive patient');
  String get unarchivePatient => tr('إرجاع من الأرشيف', 'Restore from archive');
  String get archiveQ => tr('أرشفة المريض؟', 'Archive patient?');
  String get unarchiveQ => tr('إرجاع المريض؟', 'Restore patient?');
  String archiveBody(String n) => tr('سيُخفى $n من القائمة الرئيسية، وتبقى جميع بياناته محفوظة. يمكنك إرجاعه في أي وقت.',
      '$n will be hidden from the main list. All their data stays saved and you can restore them anytime.');
  String unarchiveBody(String n) => tr('سيعود $n إلى قائمة المرضى النشطين.', '$n will return to the active patients.');
  String get archive => tr('أرشفة', 'Archive');
  String get restore => tr('إرجاع', 'Restore');
  String get archivedDone => tr('تمت الأرشفة', 'Archived');
  String get restoredDone => tr('تم إرجاع المريض', 'Patient restored');
  String get patientArchivedBanner => tr('هذا المريض مؤرشف', 'This patient is archived');
  String get patientNotFound => tr('المريض غير موجود', 'Patient not found');
  String get targetOnInjured => tr('الهدف على الساق المصابة', 'Target on injured leg');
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
  String get evenTarget => tr('حاول أن توزّع وزنك بالتساوي على الساقين.', 'Try to spread your weight evenly on both legs.');
  String targetSentence(int pct, InjuredLeg l) =>
      tr('حاول أن تضع نحو $pct% من وزنك على الساق ${leg(l)}.', 'Try to put about $pct% of your weight on your ${leg(l).toLowerCase()} leg.');
  String setBy(String name) => tr('حدّد الهدف: د. $name', 'Set by Dr. $name');
  String get startSession => tr('ابدأ الجلسة', 'Start session');
  String get mySessions => tr('جلساتي', 'My sessions');
  String get weeksLabel => tr('أسبوع بعد العملية', 'weeks after surgery');
  String get sessionsLabel => tr('جلسة', 'sessions');
  String get profileMissing => tr('لم نعثر على ملفك. تواصل مع معالجك.', "We couldn't find your profile. Contact your therapist.");
  String profilePaused(String t) =>
      tr('ملفك موقوف حالياً.\nتواصل مع معالجك${t.isEmpty ? '' : ' (د. $t)'}', 'Your profile is paused.\nContact your therapist${t.isEmpty ? '' : ' (Dr. $t)'}.');

  // ---- sessions ----
  String get noSessionsYet => tr('لا توجد جلسات بعد', 'No sessions yet');
  String get couldNotLoadSessions => tr('تعذّر تحميل الجلسات', "Couldn't load sessions");
  String minutes(String mmss) => tr('$mmss دقيقة', '$mmss min');
  String inTarget(int pct) => tr('ضمن الهدف $pct%', '$pct% in target');

  // ---- add-patient steps ----
  String stepOf(int n, int total) => tr('الخطوة $n من $total', 'Step $n of $total');
  String get next => tr('التالي', 'Next');
  String get back => tr('رجوع', 'Back');
  String get stepPersonal => tr('من هو المريض؟', 'Who is the patient?');
  String get stepInjury => tr('الإصابة والعملية', 'Injury & surgery');
  String get stepTarget => tr('هدف المنصة', 'Platform target');
  String get stepLogin => tr('حساب الدخول', 'Login');
  String get stepTargetHint =>
      tr('ما نسبة الوزن التي تريد أن يضعها المريض على الساق المصابة الآن؟ يمكنك تغييرها في أي وقت.',
          'How much weight should the patient put on the injured leg now? You can change it anytime.');
  String get optional => tr('اختياري', 'optional');
  String get injuryDate => tr('تاريخ الإصابة', 'Injury date');
  String get howInjured => tr('كيف حدثت الإصابة؟', 'How did it happen?');
  String cause(String c) => switch (c) {
        'sport' => tr('رياضة', 'Sport'),
        'fall' => tr('سقوط', 'Fall'),
        'accident' => tr('حادث', 'Accident'),
        _ => tr('غير ذلك', 'Other'),
      };
  String get surgeryType => tr('نوع العملية (الـ graft)', 'Surgery type (graft)');
  String graft(String g) => switch (g) {
        'hamstring' => tr('أوتار خلفية (Hamstring)', 'Hamstring'),
        'patellar' => tr('وتر الرضفة (Patellar)', 'Patellar tendon'),
        'quadriceps' => tr('وتر الفخذ الأمامي (Quadriceps)', 'Quadriceps'),
        'allograft' => tr('من متبرّع (Allograft)', 'Allograft'),
        _ => tr('غير ذلك', 'Other'),
      };
  String get noSurgeryYet => tr('لم تُجرَ عملية بعد', 'No surgery yet');
  String get associatedInjuries => tr('إصابات مرافقة', 'Associated injuries');
  String assoc(String a) => switch (a) {
        'meniscus_medial' => tr('غضروف هلالي داخلي', 'Medial meniscus'),
        'meniscus_lateral' => tr('غضروف هلالي خارجي', 'Lateral meniscus'),
        'mcl' => tr('رباط جانبي داخلي (MCL)', 'MCL'),
        'lcl' => tr('رباط جانبي خارجي (LCL)', 'LCL'),
        'pcl' => tr('رباط صليبي خلفي (PCL)', 'PCL'),
        'cartilage' => tr('غضروف مفصلي', 'Cartilage'),
        _ => a,
      };
  String get restrictions => tr('قيود وملاحظات طبية', 'Restrictions & medical notes');
  String get restrictionsHint =>
      tr('المحظورات، الأدوية، تعليمات الطبيب...', "Don'ts, medication, doctor's instructions...");
  String get pickDate => tr('اختر التاريخ', 'Pick a date');
  String get pickInjuredLeg => tr('اختر الساق المصابة', 'Pick the injured leg');

  // ---- progress ----
  String get progress => tr('التقدّم', 'Progress');
  String get file => tr('الملف', 'File');
  String get addCheck => tr('تقييم جديد', 'New check');
  String get editCheck => tr('تعديل التقييم', 'Edit check');
  String get deleteCheck => tr('حذف التقييم', 'Delete check');
  String get deleteCheckQ => tr('حذف هذا التقييم؟', 'Delete this check?');
  String get delete => tr('حذف', 'Delete');
  String get checkDate => tr('تاريخ التقييم', 'Check date');
  String get flexion => tr('ثني الركبة', 'Knee bend');
  String get flexionHint => tr('كلما زاد كان أفضل', 'Higher is better');
  String get extensionLag => tr('نقص المد', 'Straightening lag');
  String get extensionLagHint => tr('0 = الساق مستقيمة تماماً', '0 = fully straight');
  String get pain => tr('الألم', 'Pain');
  String get swelling => tr('التورّم', 'Swelling');
  String swellingLevel(int? v) => switch (v) {
        0 => tr('لا يوجد', 'None'),
        1 => tr('خفيف', 'Mild'),
        2 => tr('متوسط', 'Moderate'),
        3 => tr('شديد', 'Severe'),
        _ => '—',
      };
  String get rehabPhase => tr('مرحلة التأهيل', 'Rehab phase');
  String phaseName(int? p) => switch (p) {
        1 => tr('الحماية بعد العملية', 'Post-op protection'),
        2 => tr('استعادة الحركة', 'Regaining motion'),
        3 => tr('التقوية والتوازن', 'Strength & balance'),
        4 => tr('الجري والحركة المتقدمة', 'Running & advanced'),
        5 => tr('العودة للرياضة', 'Return to sport'),
        _ => tr('غير محددة', 'Not set'),
      };
  String phaseShort(int p) => tr('المرحلة $p', 'Phase $p');
  String get noProgressYet =>
      tr('لا توجد تقييمات بعد.\nاضغط "تقييم جديد" لتسجيل أول قياس.', 'No checks yet.\nTap "New check" to record the first one.');
  String get latest => tr('آخر تقييم', 'Latest check');
  String get flexionOverTime => tr('ثني الركبة مع الوقت', 'Knee bend over time');
  String get painOverTime => tr('الألم مع الوقت', 'Pain over time');
  String get history => tr('سجل التقييمات', 'Check history');
  String get myProgress => tr('تقدّمي', 'My progress');
  String sinceLast(String v) => tr('$v مقارنة بالمرة السابقة', '$v since last');
  String get injuryAndSurgery => tr('الإصابة والعملية', 'Injury & surgery');
  String get platformPlan => tr('خطة المنصة', 'Platform plan');
  String get none => tr('لا يوجد', 'None');
  String get checkSaved => tr('تم حفظ التقييم', 'Check saved');

  // ---- session flow (therapist runs it) ----
  String get startSessionFor => tr('ابدأ جلسة', 'Start session');
  String get newSession => tr('جلسة جديدة', 'New session');
  String get stepMeasure => tr('القياس', 'Measure');
  String get stepMotor => tr('جلسة المحرك', 'Motor session');
  String get stepExercises => tr('التمارين', 'Exercises');
  String get stepSummary => tr('الملخص', 'Summary');
  String get measureInstruction => tr('اطلب من المريض أن يقف على المنصة، كل قدم على لوح، وأن يبقى ثابتاً.',
      'Ask the patient to stand on the platform, one foot on each plate, and keep still.');
  String get measuring => tr('جارٍ القياس... يجب أن يبقى ثابتاً', 'Measuring... keep still');
  String get waitingForPatient => tr('بانتظار المريض على المنصة', 'Waiting for the patient on the platform');
  String get captured => tr('تم القياس', 'Captured');
  String get measureAgain => tr('قياس من جديد', 'Measure again');
  String get totalWeight => tr('الوزن الكلي', 'Total weight');
  String get kg => tr('كغ', 'kg');
  String get injuredCarries => tr('تحمل الساق المصابة', 'Injured leg carries');
  String get motorInstruction => tr('اطلب من المريض أن يجلس على الكرسي، ثبّت ساقه، ثم ابدأ.',
      "Ask the patient to sit on the chair with the leg strapped in, then start.");
  String get sendAndStart => tr('أرسل القياس وشغّل المحرك', 'Send measurement & start motor');
  String get motorRunning => tr('المحرك يعمل', 'Motor running');
  String get motorDone => tr('انتهت جلسة المحرك', 'Motor session finished');
  String get motorStopped => tr('توقف المحرك', 'Motor stopped');
  String get stopMotor => tr('إيقاف المحرك', 'Stop motor');
  String get kneeAngle => tr('زاوية الركبة', 'Knee angle');
  String get maxAngle => tr('أكبر زاوية', 'Max angle');
  String get reps => tr('التكرارات', 'Reps');
  String get force => tr('القوة', 'Force');
  String get sentToStation => tr('أُرسل إلى المحطة', 'Sent to the station');
  String get exercisesInstruction => tr('يؤدي المريض التمارين أمام الكاميرا. ضع علامة على كل تمرين عند انتهائه.',
      'The patient does the exercises in front of the camera. Tick each one when done.');
  String exercise(String code) => switch (code) {
        'full_stand' => tr('وقوف كامل', 'Full stand'),
        'squat' => tr('القرفصاء', 'Squat'),
        'sit_to_stand' => tr('النهوض من الجلوس', 'Sit to stand'),
        'seated' => tr('تمرين في وضعية الجلوس', 'Seated exercise'),
        _ => code,
      };
  String get cameraSoon => tr('سيظهر تحليل الكاميرا هنا', 'Camera analysis will appear here');
  String get markDone => tr('تم', 'Done');
  String get skip => tr('تخطّي', 'Skip');
  String exercisesDone(int n, int total) => tr('$n من $total تمارين', '$n of $total exercises');
  String get sessionNote => tr('ملاحظة عن الجلسة', 'Session note');
  String get sessionNoteHint => tr('كيف كانت حالة المريض اليوم؟ أي ألم أو ملاحظة...', 'How was the patient today? Any pain or remarks...');
  String get saveSession => tr('حفظ الجلسة', 'Save session');
  String get finishSession => tr('إنهاء الجلسة', 'Finish session');
  String get measurement => tr('القياس', 'Measurement');
  String get exercisesLabel => tr('التمارين', 'Exercises');
  String get notDone => tr('لم يُنفَّذ', 'Not done');
  String get discardSessionQ => tr('إلغاء الجلسة؟', 'Discard this session?');
  String get discardSessionBody => tr('لم تُحفظ الجلسة بعد. إذا خرجت فستفقدها.', "This session isn't saved yet. Leaving will lose it.");
  String get discard => tr('إلغاء الجلسة', 'Discard');
  String get stationNotConnected => tr('المحطة غير متصلة', 'Station not connected');
  String get continueLabel => tr('متابعة', 'Continue');
  String get patientViewSessionsHint =>
      tr('يبدأ المعالج الجلسات من المحطة.', 'Sessions are started by your therapist at the station.');

  // ---- station settings ----
  String get stationSettings => tr('إعدادات المحطة', 'Station settings');
  String get realStation => tr('المحطة الحقيقية (ESP32)', 'Real station (ESP32)');
  String get demoStation => tr('وضع تجريبي بدون محطة', 'Demo mode, no station');
  String get stationAddress => tr('عنوان المحطة', 'Station address');
  String get stationAddressHelp => tr('عنوان IP الظاهر في Serial Monitor للـ ESP، أو lira.local',
      'The IP shown in the ESP Serial Monitor, or lira.local');
  String get tare => tr('تصفير المنصة', 'Zero the platform');
  String get tareHint => tr('تأكد أن المنصة فارغة، ثم اضغط للتصفير.', 'Make sure the platform is empty, then zero it.');
  String get tareDone => tr('أُرسل أمر التصفير', 'Zero command sent');
  String stationError(String code) => switch (code) {
        'bad_config' => tr('إعدادات المحرك غير صحيحة', 'Motor settings are not valid'),
        'motor_not_responding' =>
          tr('المحرك لا يستجيب. تحقق من توصيل الأردوينو.', 'The motor is not responding. Check the Arduino wiring.'),
        'no_answer' => tr('المحطة لم ترد', 'The station did not answer'),
        _ => tr('خطأ في المحطة: $code', 'Station error: $code'),
      };

  // ---- motor settings ----
  String get motorSettings => tr('إعدادات المحرك', 'Motor settings');
  String get fromAngle => tr('من زاوية', 'From angle');
  String get toAngle => tr('إلى زاوية', 'To angle');
  String get speed => tr('السرعة', 'Speed');
  String get degPerSec => tr('°/ث', '°/s');
  String get motorPlanSaved =>
      tr('تُحفظ هذه الإعدادات لهذا المريض في الجلسات القادمة.', 'These settings are kept for this patient’s next sessions.');

  // ---- camera ----
  String get cameraReady => tr('الكاميرا جاهزة', 'Camera ready');
  String get cameraNotRunning => tr('برنامج الكاميرا لا يعمل على اللابتوب', 'The camera program is not running on the laptop');
  String get cameraNoFrames => tr('لا تصل صورة من الكاميرا', 'No image from the camera');
  String get personNotVisible => tr('المريض غير ظاهر بالكامل', 'The patient is not fully in view');
  String get startWithCamera => tr('ابدأ مع الكاميرا', 'Start with camera');
  String get stopTracking => tr('إنهاء التمرين', 'Finish exercise');
  String get tracking => tr('جارٍ التتبع', 'Tracking');
  String get seconds => tr('ثانية', 's');
  String get holdTime => tr('مدة الثبات', 'Hold time');
  String camFeedback(String? code) => switch (code) {
        'get_ready' => tr('استعد', 'Get ready'),
        'not_visible' => tr('ابتعد قليلاً ليظهر جسمك كاملاً', 'Step back so the whole body is in view'),
        'go_down' => tr('انزل', 'Go down'),
        'go_lower' => tr('انزل أكثر...', 'Lower...'),
        'good_stand_up' => tr('جيد، قف الآن', 'Good, stand up'),
        'not_deep_enough' => tr('انزل أعمق في المرة القادمة', 'A bit deeper next time'),
        'good' => tr('أحسنت!', 'Good!'),
        'stand_up' => tr('قف', 'Stand up'),
        'sit_down' => tr('اجلس', 'Sit down'),
        'hold' => tr('اثبت', 'Hold it'),
        'stand_straight' => tr('قف مستقيماً', 'Stand up straight'),
        'straighten' => tr('افرد ركبتك', 'Straighten your knee'),
        'bend' => tr('اثنِ ركبتك', 'Bend your knee'),
        _ => '',
      };

  // ---- live session (patient side) ----
  String get liveSessionNow => tr('جلستك جارية الآن', 'Your session is running');
  String get stopMotorPatient => tr('أوقف المحرك', 'Stop the motor');
  String get stopHint => tr('اضغط إذا شعرت بألم أو انزعاج. زر الطوارئ على الكرسي يعمل دائماً.',
      'Press if you feel pain or discomfort. The emergency button on the chair always works.');
  String get stopSent => tr('أُرسل طلب الإيقاف', 'Stop request sent');
  String get patientStopRequested => tr('طلب المريض إيقاف المحرك', 'The patient asked to stop the motor');

  // ---- trends across sessions ----
  String get acrossSessions => tr('التطور عبر الجلسات', 'Across sessions');
  String get injuredShare => tr('الوزن على الساق المصابة', 'Weight on the injured leg');
  String get maxAngleOverSessions => tr('أكبر زاوية للركبة', 'Max knee angle');
  String get needTwoSessions => tr('تظهر الرسوم بعد جلستين على الأقل.', 'Charts appear after at least two sessions.');

  // ---- session details ----
  String get sessionDetails => tr('تفاصيل الجلسة', 'Session details');
  String get startTime => tr('وقت البدء', 'Started at');
  String get motionRange => tr('مدى الحركة', 'Range of motion');
  String get noNote => tr('لا توجد ملاحظة', 'No note');
  String get byCamera => tr('بالكاميرا', 'by camera');
  String get byHand => tr('يدوياً', 'by hand');
  String get howEnded => tr('طريقة الانتهاء', 'How it ended');
  String endedBy(String? code) => switch (code) {
        'completed' => tr('اكتملت', 'Completed'),
        'estopped' => tr('إيقاف طوارئ', 'Emergency stop'),
        'error' => tr('انقطع الاتصال', 'Connection lost'),
        _ => '—',
      };

  // ---- live balance session ----
  String get balanceSession => tr('جلسة التوازن', 'Balance session');
  String get stationConnecting => tr('جارٍ الاتصال بالمحطة...', 'Connecting to the station...');
  String get stationConnected => tr('المحطة متصلة', 'Station connected');
  String get stationDisconnected => tr('المحطة غير متصلة', 'Station disconnected');
  String get pressStart => tr('اضغط "ابدأ" ثم قف على المنصة', 'Press "Start" and stand on the platform');
  String get stepOnPlatform => tr('اصعد على المنصة', 'Step on the platform');
  String get greatInTarget => tr('ممتاز، ضمن الهدف', 'Great, on target');
  String get moreOnInjured => tr('ضع وزناً أكبر على الساق المصابة', 'Put more weight on the injured leg');
  String get lessOnInjured => tr('خفّف الوزن عن الساق المصابة', 'Take some weight off the injured leg');
  String moreOn(String side) => tr('ضع وزناً أكبر على القدم $side', 'Put more weight on your ${side.toLowerCase()} foot');
  String offTarget(String pct) => tr('الفرق عن الهدف $pct%', '$pct% off target');
  String get start => tr('ابدأ', 'Start');
  String get stop => tr('إنهاء', 'Stop');
  String get emergencyStop => tr('إيقاف طوارئ', 'E-STOP');
  String get sessionTime => tr('مدة الجلسة', 'Session time');
  String get last30s => tr('آخر 30 ثانية', 'Last 30 seconds');
  String get targetZone => tr('منطقة الهدف', 'Target zone');
  String get challenge30 => tr('تحدي 30 ثانية', '30-second challenge');
  String get challengeHint => tr('ابقَ ضمن الهدف لتمتلئ الدائرة', 'Stay on target to fill the circle');
  String get challengeKeepGoing => tr('ممتاز، استمر هكذا...', 'Great, keep going...');
  String get challengeBack => tr('عد إلى منطقة الهدف', 'Get back to the target zone');
  String get challengeDone => tr('أحسنت! بقيت 30 ثانية ضمن الهدف', 'Well done! 30 seconds on target');
  String get secondsLeft => tr('ثانية متبقية', 'seconds left');
  String get restart => tr('إعادة', 'Restart');
  String get sessionSummary => tr('ملخص الجلسة', 'Session summary');
  String get duration => tr('المدة', 'Duration');
  String get timeInTarget => tr('الوقت ضمن الهدف', 'Time on target');
  String get avgSplit => tr('متوسط التوزيع', 'Average split');
  String get maxOffTarget => tr('أكبر ابتعاد عن الهدف', 'Biggest miss');
  String get challengeCompleted => tr('التحدي: نجح', 'Challenge: completed');
  String get sessionSaved => tr('تم حفظ الجلسة', 'Session saved');
  String get sessionSavedOffline => tr('حُفظت الجلسة على هذا الجهاز، وستُرفع عند الاتصال بالإنترنت.',
      'Session saved on this device. It will upload when there is internet.');
  String get sessionNotSaved => tr('لم تُحفظ الجلسة', "Session wasn't saved");
  String get close => tr('إغلاق', 'Close');
  String get leaveSessionQ => tr('إنهاء الجلسة والخروج؟', 'End the session and leave?');
  String get leaveSessionBody =>
      tr('الجلسة ما زالت جارية. إذا خرجت فستنتهي ويُحفظ ملخصها.', 'The session is still running. Leaving ends it and saves the summary.');
  String get endAndLeave => tr('إنهاء وخروج', 'End and leave');
  String get injuredTag => tr('مصابة', 'injured');
  String get demoData => tr('بيانات تجريبية (المحطة غير موصولة بعد)', 'Demo data (station not connected yet)');

  // ---- app start ----
  String get firebaseNotConfigured => tr('Firebase غير مُعدّ بعد.', 'Firebase is not configured yet.');
  String get couldNotLoadAccount => tr('تعذّر تحميل الحساب', "Couldn't load the account");
  String get preparingAccount => tr('جارٍ تجهيز الحساب...', 'Preparing your account...');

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
        'reserved-email' => tr('لا يمكن استخدام هذا البريد الإلكتروني', "This email can't be used"),
        'permission-denied' => tr('ليس لديك صلاحية لهذه العملية', "You don't have permission for this"),
        _ => tr('حدث خطأ: ${e.detail ?? e.code}', 'Something went wrong: ${e.detail ?? e.code}'),
      };
    }
    return error(AuthFailure.from(e));
  }
}
