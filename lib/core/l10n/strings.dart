/// All user-facing Arabic strings live here (single place to review wording).
abstract final class S {
  static const appName = 'مدرسة عمر بن الخطاب';
  static const appFullName = 'مدرسة عمر بن الخطاب لتحفيظ القرآن الكريم وتعليمه للنساء والفتيات';
  static String welcome(String teacherName) => 'مرحباً بكِ معلمة $teacherName 🌸';

  // navigation
  static const navHome = 'الرئيسية';
  static const navStudents = 'الطالبات';
  static const navSessions = 'الحصص';
  static const navProgress = 'الحفظ والمراجعة';
  static const navProgressShort = 'الحفظ';
  static const navAttendance = 'الحضور والغياب';
  static const navGroups = 'الأفواج';
  static const navPayments = 'المدفوعات';
  static const navReports = 'التقارير';
  static const navSettings = 'الإعدادات';
  static const navMore = 'المزيد';

  // generic
  static const save = 'حفظ';
  static const cancel = 'إلغاء';
  static const required = 'هذا الحقل مطلوب';

  // auth
  static const setupTitle = 'إعداد حساب المعلمة';
  static const setupSubtitle = 'أنشئي رمزاً سرياً لحماية بيانات الطالبات. يبقى كل شيء على هذا الجهاز.';
  static const teacherName = 'اسم المعلمة';
  static const pin = 'الرمز السري';
  static const pinConfirm = 'تأكيد الرمز السري';
  static const pinRules = 'من 4 إلى 6 أرقام، دون أرقام متكررة أو متسلسلة';
  static const pinInvalidLength = 'الرمز السري يجب أن يتكون من 4 إلى 6 أرقام';
  static const pinTooWeak = 'الرمز السري سهل التخمين، اختاري رمزاً آخر';
  static const pinMismatch = 'الرمزان غير متطابقين';
  static const createAccount = 'إنشاء الحساب';
  static const enterPin = 'أدخلي الرمز السري';
  static const wrongPin = 'الرمز السري غير صحيح';
  static String attemptsLeft(int n) => 'المحاولات المتبقية: $n';
  static String lockedFor(int seconds) =>
      'تم تعليق المحاولات مؤقتاً. حاولي بعد $seconds ثانية';

  // settings
  static const teacherProfile = 'ملف المعلمة';
  static const editName = 'تعديل الاسم';
  static const lockNow = 'قفل التطبيق الآن';
  static const dataStaysOnDevice = 'جميع البيانات مخزّنة ومشفّرة على هذا الجهاز ولا تحتاج إلى إنترنت.';
  static const nameSaved = 'تم حفظ الاسم';

  // dashboard
  static const dashStudents = 'الطالبات';
  static const dashSessions = 'الحصص';
  static const dashFinance = 'المالية';
  static const dashAbsences = 'الغياب هذا الشهر';
  static const totalStudents = 'إجمالي الطالبات';
  static const totalGirls = 'الأطفال (بنات)';
  static const totalWomen = 'النساء';
  static const activeStudents = 'الطالبات النشطات';
  static const totalGroups = 'الأفواج';
  static const sessionsToday = 'حصص اليوم';
  static const sessionsUpcoming = 'الحصص القادمة';
  static const monthlyIncome = 'مداخيل الشهر';
  static const paidSubs = 'اشتراكات مدفوعة';
  static const unpaidSubs = 'اشتراكات غير مدفوعة';
  static const absencesAll = 'مجموع الغيابات';
  static const absencesWomen = 'غيابات النساء';
  static const absencesChildren = 'غيابات الأطفال';

  static const comingInPhase = 'هذا القسم قيد الإنشاء';
  static String phaseNote(int phase) => 'سيتوفر في المرحلة $phase من خارطة التطوير.';
  static const genericError = 'حدث خطأ غير متوقع. أعيدي المحاولة.';
}
