/// Domain enums. Values are stored by `name` in SQLite (see CHECK constraints in tables.dart),
/// so never rename a value without writing a migration.
enum UserRole {
  teacher('معلمة'),
  admin('مشرفة');

  const UserRole(this.label);
  final String label;
}

enum StudentCategory {
  child('طفلة', 'الأطفال'),
  woman('امرأة', 'النساء');

  const StudentCategory(this.label, this.pluralLabel);
  final String label;
  final String pluralLabel;
}

enum StudentStatus {
  active('نشطة'),
  inactive('غير نشطة');

  const StudentStatus(this.label);
  final String label;
}

enum LevelKind { memorization, revision }

enum SessionStatus {
  scheduled('مجدولة'),
  inProgress('جارية'),
  completed('مكتملة'),
  cancelled('ملغاة');

  const SessionStatus(this.label);
  final String label;
}

enum AttendanceStatus {
  present('حاضرة'),
  absent('غائبة'),
  excused('غياب مبرر');

  const AttendanceStatus(this.label);
  final String label;
  bool get isAbsence => this != AttendanceStatus.present;
}

enum AbsenceReason {
  illness('مرض'),
  travel('سفر'),
  family('ظرف عائلي'),
  exams('امتحانات'),
  weather('أحوال جوية'),
  other('سبب آخر');

  const AbsenceReason(this.label);
  final String label;
}

/// Used for subscription months (unpaid | partial | paid). A payment row itself is only paid | partial.
enum PaymentStatus {
  unpaid('غير مدفوع'),
  partial('دفع جزئي'),
  paid('مدفوع');

  const PaymentStatus(this.label);
  final String label;
}

enum PaymentMethod {
  cash('نقداً'),
  ccp('بريد الجزائر / بريدي موب'),
  bankTransfer('تحويل بنكي'),
  other('أخرى');

  const PaymentMethod(this.label);
  final String label;
}

enum SyncOperation { insert, update, delete }
