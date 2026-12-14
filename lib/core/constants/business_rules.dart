/// Business constants in one place. Fee/sessions are also stored in `app_settings`
/// (editable by the teacher); these are the defaults used when the database is first created.
abstract final class BusinessRules {
  static const int defaultMonthlyFeeDzd = 500; // whole dinars: money is never a float
  static const int defaultSessionsPerSubscription = 4;
  static const int repeatedAbsenceThreshold = 3; // absences/month that flag a student

  static const int pinMinLength = 4;
  static const int pinMaxLength = 6;
  static const int maxPinAttempts = 5; // then a growing lock-out
  static const Duration autoLockAfter = Duration(seconds: 60);
}
