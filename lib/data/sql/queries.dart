/// Every SQL statement the app runs, in one place.
/// `tool/verify_queries.py` extracts each constant below and executes it against the verified
/// schema, so a typo here fails in CI, not on the teacher's phone.
///
/// Conventions: positional numbered parameters (?1, ?2 ...); `@T` is replaced by
/// `memorization_records` / `revision_records`; dates are 'YYYY-MM-DD', months 'YYYY-MM'.
abstract final class Q {
  // ------------------------------------------------------------------ students
  static const studentsList = '''
SELECT s.id, s.student_code, s.first_name, s.last_name, s.category, s.status, s.phone, s.mother_phone,
       s.registration_date, g.id AS group_id, g.name AS group_name,
       ml.name AS memorization_level, rl.name AS revision_level
FROM students s
LEFT JOIN group_memberships gm ON gm.student_id = s.id AND gm.left_on IS NULL
LEFT JOIN learning_groups g ON g.id = gm.group_id
LEFT JOIN progress_levels ml ON ml.id = s.memorization_level_id
LEFT JOIN progress_levels rl ON rl.id = s.revision_level_id
WHERE s.deleted_at IS NULL
  AND (?1 IS NULL OR s.category = ?1)
  AND (?2 = 'all' OR s.status = ?2)
  AND (?3 IS NULL OR gm.group_id = ?3)
  AND (?4 = '' OR s.first_name LIKE '%' || ?4 || '%' OR s.last_name LIKE '%' || ?4 || '%'
       OR s.student_code LIKE '%' || ?4 || '%' OR s.phone LIKE '%' || ?4 || '%'
       OR s.mother_phone LIKE '%' || ?4 || '%')
ORDER BY s.last_name, s.first_name
''';

  static const studentById = '''
SELECT s.id, s.student_code, s.first_name, s.last_name, s.date_of_birth, s.registration_date, s.category,
       s.status, s.phone, s.mother_phone, s.address, s.notes, s.archived_at,
       s.memorization_level_id, s.revision_level_id, s.initial_surah_id, s.initial_ayah,
       g.id AS group_id, g.name AS group_name,
       ml.name AS memorization_level, rl.name AS revision_level,
       (SELECT m.surah_id FROM memorization_records m WHERE m.student_id = s.id AND m.voided_at IS NULL
        ORDER BY m.record_date DESC, m.id DESC LIMIT 1) AS last_surah_id,
       (SELECT m.end_ayah FROM memorization_records m WHERE m.student_id = s.id AND m.voided_at IS NULL
        ORDER BY m.record_date DESC, m.id DESC LIMIT 1) AS last_ayah
FROM students s
LEFT JOIN group_memberships gm ON gm.student_id = s.id AND gm.left_on IS NULL
LEFT JOIN learning_groups g ON g.id = gm.group_id
LEFT JOIN progress_levels ml ON ml.id = s.memorization_level_id
LEFT JOIN progress_levels rl ON rl.id = s.revision_level_id
WHERE s.id = ?1
''';

  static const nextStudentNumber = '''
SELECT COALESCE(MAX(CAST(substr(student_code, 6) AS INTEGER)), 0) + 1 AS n
FROM students WHERE category = ?1
''';

  static const studentInsert = '''
INSERT INTO students (student_code, first_name, last_name, date_of_birth, registration_date, category,
  phone, mother_phone, address, memorization_level_id, revision_level_id, initial_surah_id, initial_ayah, notes)
VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14)
''';

  static const studentUpdate = '''
UPDATE students SET first_name = ?1, last_name = ?2, date_of_birth = ?3, registration_date = ?4,
  category = ?5, phone = ?6, mother_phone = ?7, address = ?8, memorization_level_id = ?9,
  revision_level_id = ?10, initial_surah_id = ?11, initial_ayah = ?12, notes = ?13
WHERE id = ?14
''';

  static const studentArchive =
      "UPDATE students SET status = 'inactive', archived_at = CAST(strftime('%s','now') AS INTEGER) WHERE id = ?1";
  static const studentRestore = "UPDATE students SET status = 'active', archived_at = NULL WHERE id = ?1";

  static const studentMemberships = '''
SELECT gm.id, g.name AS group_name, gm.joined_on, gm.left_on
FROM group_memberships gm JOIN learning_groups g ON g.id = gm.group_id
WHERE gm.student_id = ?1 ORDER BY gm.joined_on DESC, gm.id DESC
''';

  // ------------------------------------------------------------------ groups
  static const groupsList = '''
SELECT g.id, g.name, g.description,
  (SELECT COUNT(*) FROM group_memberships gm JOIN students s ON s.id = gm.student_id
    WHERE gm.group_id = g.id AND gm.left_on IS NULL AND s.deleted_at IS NULL AND s.status = 'active') AS member_count
FROM learning_groups g WHERE g.deleted_at IS NULL ORDER BY g.name
''';

  static const groupById =
      'SELECT id, name, description FROM learning_groups WHERE id = ?1 AND deleted_at IS NULL';
  static const groupInsert = 'INSERT INTO learning_groups (name, description) VALUES (?1, ?2)';
  static const groupUpdate = 'UPDATE learning_groups SET name = ?1, description = ?2 WHERE id = ?3';
  static const groupArchive =
      "UPDATE learning_groups SET is_active = 0, deleted_at = CAST(strftime('%s','now') AS INTEGER) WHERE id = ?1";

  static const groupMembers = '''
SELECT s.id, s.student_code, s.first_name, s.last_name, s.category, gm.joined_on
FROM group_memberships gm JOIN students s ON s.id = gm.student_id
WHERE gm.group_id = ?1 AND gm.left_on IS NULL AND s.deleted_at IS NULL AND s.status = 'active'
ORDER BY s.last_name, s.first_name
''';

  static const groupSchedules = '''
SELECT id, weekday, start_minutes, end_minutes, valid_from, valid_to
FROM group_schedules WHERE group_id = ?1 AND is_active = 1 ORDER BY weekday, start_minutes
''';
  static const scheduleInsert =
      'INSERT INTO group_schedules (group_id, weekday, start_minutes, end_minutes, valid_from) VALUES (?1, ?2, ?3, ?4, ?5)';
  static const scheduleDeactivate =
      'UPDATE group_schedules SET is_active = 0, valid_to = MAX(?2, valid_from) WHERE id = ?1';
  static const schedulesForGeneration = '''
SELECT gs.id, gs.group_id, gs.weekday, gs.start_minutes, gs.end_minutes, gs.valid_from, gs.valid_to
FROM group_schedules gs JOIN learning_groups g ON g.id = gs.group_id
WHERE gs.is_active = 1 AND g.is_active = 1 AND g.deleted_at IS NULL
''';

  static const membershipOpenGroup =
      'SELECT group_id FROM group_memberships WHERE student_id = ?1 AND left_on IS NULL';
  static const membershipClose =
      'UPDATE group_memberships SET left_on = ?2 WHERE student_id = ?1 AND left_on IS NULL';
  static const membershipReopen =
      'UPDATE group_memberships SET left_on = NULL WHERE student_id = ?1 AND group_id = ?2 AND joined_on = ?3 AND left_on IS NOT NULL';
  static const membershipInsert =
      'INSERT INTO group_memberships (student_id, group_id, joined_on) VALUES (?1, ?2, ?3)';

  // ------------------------------------------------------------------ sessions
  static const sessionsRange = '''
SELECT se.id, se.session_date, se.start_minutes, se.end_minutes, se.status, g.id AS group_id, g.name AS group_name,
  (SELECT COUNT(*) FROM session_students ss WHERE ss.session_id = se.id) AS roster_count,
  (SELECT COUNT(*) FROM attendance a WHERE a.session_id = se.id) AS marked_count,
  (SELECT COUNT(*) FROM attendance a WHERE a.session_id = se.id AND a.status = 'present') AS present_count
FROM sessions se JOIN learning_groups g ON g.id = se.group_id
WHERE se.deleted_at IS NULL AND se.session_date >= ?1 AND se.session_date < ?2
  AND (?3 IS NULL OR se.group_id = ?3) AND (?4 IS NULL OR se.status = ?4)
ORDER BY se.session_date, se.start_minutes
''';

  static const sessionById = '''
SELECT se.id, se.session_date, se.start_minutes, se.end_minutes, se.status, se.notes, g.id AS group_id, g.name AS group_name
FROM sessions se JOIN learning_groups g ON g.id = se.group_id WHERE se.id = ?1
''';

  static const sessionInsert = '''
INSERT INTO sessions (group_id, schedule_id, session_date, start_minutes, end_minutes, created_by, notes)
VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)
''';
  static const sessionInsertIgnore = '''
INSERT OR IGNORE INTO sessions (group_id, schedule_id, session_date, start_minutes, end_minutes, created_by, notes)
VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)
''';
  static const sessionSetStatus = 'UPDATE sessions SET status = ?2 WHERE id = ?1';
  static const sessionStartIfScheduled =
      "UPDATE sessions SET status = 'inProgress' WHERE id = ?1 AND status = 'scheduled'";

  static const rosterSync = '''
INSERT OR IGNORE INTO session_students (session_id, student_id)
SELECT se.id, gm.student_id
FROM sessions se
JOIN group_memberships gm ON gm.group_id = se.group_id
JOIN students s ON s.id = gm.student_id
WHERE se.id = ?1 AND gm.joined_on <= se.session_date AND (gm.left_on IS NULL OR gm.left_on > se.session_date)
  AND s.deleted_at IS NULL AND s.status = 'active'
''';
  static const rosterSyncRange = '''
INSERT OR IGNORE INTO session_students (session_id, student_id)
SELECT se.id, gm.student_id
FROM sessions se
JOIN group_memberships gm ON gm.group_id = se.group_id
JOIN students s ON s.id = gm.student_id
WHERE se.session_date >= ?1 AND se.session_date < ?2 AND se.status IN ('scheduled', 'inProgress')
  AND se.deleted_at IS NULL AND gm.joined_on <= se.session_date
  AND (gm.left_on IS NULL OR gm.left_on > se.session_date)
  AND s.deleted_at IS NULL AND s.status = 'active'
''';
  static const rosterAdd = 'INSERT OR IGNORE INTO session_students (session_id, student_id) VALUES (?1, ?2)';
  static const rosterRemove = 'DELETE FROM session_students WHERE session_id = ?1 AND student_id = ?2';

  static const rosterList = '''
SELECT ss.student_id, s.student_code, s.first_name, s.last_name, s.category,
  a.status AS att_status, a.absence_reason_code, a.reason, a.teacher_notes,
  (SELECT COUNT(*) FROM memorization_records m WHERE m.session_id = ss.session_id AND m.student_id = ss.student_id AND m.voided_at IS NULL) AS mem_count,
  (SELECT COUNT(*) FROM revision_records r WHERE r.session_id = ss.session_id AND r.student_id = ss.student_id AND r.voided_at IS NULL) AS rev_count
FROM session_students ss
JOIN students s ON s.id = ss.student_id
LEFT JOIN attendance a ON a.session_id = ss.session_id AND a.student_id = ss.student_id
WHERE ss.session_id = ?1
ORDER BY s.last_name, s.first_name
''';

  static const attendanceUpsert = '''
INSERT INTO attendance (session_id, student_id, status, student_category, absence_reason_code, reason, teacher_notes, recorded_by)
SELECT ?1, ?2, ?3, s.category, ?4, ?5, ?6, ?7 FROM students s WHERE s.id = ?2
ON CONFLICT (session_id, student_id) DO UPDATE SET
  status = excluded.status, absence_reason_code = excluded.absence_reason_code, reason = excluded.reason,
  teacher_notes = excluded.teacher_notes, recorded_by = excluded.recorded_by,
  recorded_at = CAST(strftime('%s','now') AS INTEGER)
''';

  static const attendanceMarkAllPresent = '''
INSERT INTO attendance (session_id, student_id, status, student_category, recorded_by)
SELECT ss.session_id, ss.student_id, 'present', s.category, ?2
FROM session_students ss JOIN students s ON s.id = ss.student_id
WHERE ss.session_id = ?1
ON CONFLICT (session_id, student_id) DO NOTHING
''';

  // ------------------------------------------------------------------ attendance reports
  static const attendanceSummary = '''
SELECT a.student_category AS category,
  SUM(a.status = 'present') AS present, SUM(a.status = 'absent') AS absent, SUM(a.status = 'excused') AS excused, COUNT(*) AS total
FROM attendance a JOIN sessions se ON se.id = a.session_id
WHERE se.deleted_at IS NULL AND se.status <> 'cancelled' AND se.session_date >= ?1 AND se.session_date < ?2
  AND (?3 IS NULL OR se.group_id = ?3)
GROUP BY a.student_category
''';

  static const attendanceByStudent = '''
SELECT s.id, s.student_code, s.first_name, s.last_name, MAX(g.name) AS group_name,
  SUM(a.status = 'present') AS present, SUM(a.status = 'absent') AS absent, SUM(a.status = 'excused') AS excused, COUNT(*) AS total
FROM attendance a
JOIN sessions se ON se.id = a.session_id
JOIN students s ON s.id = a.student_id
JOIN learning_groups g ON g.id = se.group_id
WHERE a.student_category = ?1 AND se.deleted_at IS NULL AND se.status <> 'cancelled'
  AND se.session_date >= ?2 AND se.session_date < ?3 AND (?4 IS NULL OR se.group_id = ?4)
GROUP BY s.id ORDER BY s.last_name, s.first_name
''';

  static const absenceDetails = '''
SELECT se.session_date, se.start_minutes, s.id AS student_id, s.student_code, s.first_name, s.last_name,
  g.name AS group_name, a.status, a.absence_reason_code, a.reason, a.teacher_notes
FROM attendance a
JOIN sessions se ON se.id = a.session_id
JOIN students s ON s.id = a.student_id
JOIN learning_groups g ON g.id = se.group_id
WHERE a.status <> 'present' AND a.student_category = ?1 AND se.deleted_at IS NULL
  AND se.session_date >= ?2 AND se.session_date < ?3
  AND (?4 IS NULL OR se.group_id = ?4) AND (?5 IS NULL OR se.id = ?5)
  AND (?6 = 'all' OR (?6 = 'justified' AND a.status = 'excused') OR (?6 = 'unjustified' AND a.status = 'absent'))
ORDER BY se.session_date DESC, se.start_minutes, s.last_name
''';

  static const sessionsWithCategory = '''
SELECT DISTINCT se.id, se.session_date, se.start_minutes, g.name AS group_name
FROM sessions se
JOIN learning_groups g ON g.id = se.group_id
JOIN session_students ss ON ss.session_id = se.id
JOIN students s ON s.id = ss.student_id AND s.category = ?1
WHERE se.deleted_at IS NULL AND se.status <> 'cancelled' AND se.session_date >= ?2 AND se.session_date < ?3
ORDER BY se.session_date DESC, se.start_minutes
''';

  static const studentAttendanceStats = '''
SELECT SUM(a.status = 'present') AS present, SUM(a.status = 'absent') AS absent,
       SUM(a.status = 'excused') AS excused, COUNT(*) AS total
FROM attendance a JOIN sessions se ON se.id = a.session_id
WHERE a.student_id = ?1 AND se.deleted_at IS NULL AND se.status <> 'cancelled'
  AND se.session_date >= ?2 AND se.session_date < ?3
''';

  // ------------------------------------------------------------------ Quran & progress
  static const surahsAll = 'SELECT id, name_ar, ayah_count FROM quran_surahs ORDER BY id';
  static const juzSizes = 'SELECT juz_id AS juz, COUNT(*) AS ayahs FROM quran_juz_ayahs GROUP BY juz_id ORDER BY juz_id';

  static const progressInsert = '''
INSERT INTO @T (student_id, session_id, record_date, surah_id, start_ayah, end_ayah, ayah_count, juz_from, juz_to,
  evaluation_level_id, teacher_comments, recorded_by, supersedes_id)
VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?6 - ?5 + 1,
  (SELECT j.juz_id FROM quran_juz_ayahs j JOIN quran_ayahs a ON a.id = j.ayah_id WHERE a.surah_id = ?4 AND a.ayah_number = ?5),
  (SELECT j.juz_id FROM quran_juz_ayahs j JOIN quran_ayahs a ON a.id = j.ayah_id WHERE a.surah_id = ?4 AND a.ayah_number = ?6),
  ?7, ?8, ?9, ?10)
''';
  static const progressVoid =
      "UPDATE @T SET voided_at = CAST(strftime('%s','now') AS INTEGER), void_reason = ?2 WHERE id = ?1 AND voided_at IS NULL";

  static const studentProgressHistory = '''
SELECT * FROM (
  SELECT 'memorization' AS kind, m.id, m.record_date, m.session_id, sr.name_ar AS surah, m.surah_id, m.start_ayah, m.end_ayah,
         m.ayah_count, m.juz_from, m.juz_to, pl.name AS evaluation, m.teacher_comments, m.voided_at IS NOT NULL AS voided
  FROM memorization_records m JOIN quran_surahs sr ON sr.id = m.surah_id JOIN progress_levels pl ON pl.id = m.evaluation_level_id
  WHERE m.student_id = ?1
  UNION ALL
  SELECT 'revision', r.id, r.record_date, r.session_id, sr.name_ar, r.surah_id, r.start_ayah, r.end_ayah,
         r.ayah_count, r.juz_from, r.juz_to, pl.name, r.teacher_comments, r.voided_at IS NOT NULL
  FROM revision_records r JOIN quran_surahs sr ON sr.id = r.surah_id JOIN progress_levels pl ON pl.id = r.evaluation_level_id
  WHERE r.student_id = ?1
) ORDER BY record_date DESC, id DESC
''';

  static const sessionStudentProgress = '''
SELECT * FROM (
  SELECT 'memorization' AS kind, m.id, sr.name_ar AS surah, m.start_ayah, m.end_ayah, m.ayah_count, pl.name AS evaluation, m.teacher_comments
  FROM memorization_records m JOIN quran_surahs sr ON sr.id = m.surah_id JOIN progress_levels pl ON pl.id = m.evaluation_level_id
  WHERE m.session_id = ?1 AND m.student_id = ?2 AND m.voided_at IS NULL
  UNION ALL
  SELECT 'revision', r.id, sr.name_ar, r.start_ayah, r.end_ayah, r.ayah_count, pl.name, r.teacher_comments
  FROM revision_records r JOIN quran_surahs sr ON sr.id = r.surah_id JOIN progress_levels pl ON pl.id = r.evaluation_level_id
  WHERE r.session_id = ?1 AND r.student_id = ?2 AND r.voided_at IS NULL
) ORDER BY kind, id
''';

  static const juzCoverage = '''
SELECT j.juz_id AS juz, COUNT(DISTINCT a.id) AS ayahs
FROM @T m
JOIN quran_ayahs a ON a.surah_id = m.surah_id AND a.ayah_number BETWEEN m.start_ayah AND m.end_ayah
JOIN quran_juz_ayahs j ON j.ayah_id = a.id
WHERE m.student_id = ?1 AND m.voided_at IS NULL
GROUP BY j.juz_id ORDER BY j.juz_id
''';

  static const monthlyProgress = '''
SELECT substr(record_date, 1, 7) AS month, SUM(ayah_count) AS ayahs
FROM @T WHERE voided_at IS NULL AND record_date >= ?2 AND (?1 IS NULL OR student_id = ?1)
GROUP BY month ORDER BY month
''';

  static const recentProgress = '''
SELECT * FROM (
  SELECT 'memorization' AS kind, m.id, m.record_date, s.first_name || ' ' || s.last_name AS student, s.id AS student_id,
         sr.name_ar AS surah, m.start_ayah, m.end_ayah, pl.name AS evaluation, m.voided_at IS NOT NULL AS voided
  FROM memorization_records m JOIN students s ON s.id = m.student_id JOIN quran_surahs sr ON sr.id = m.surah_id
  JOIN progress_levels pl ON pl.id = m.evaluation_level_id
  UNION ALL
  SELECT 'revision', r.id, r.record_date, s.first_name || ' ' || s.last_name, s.id, sr.name_ar, r.start_ayah, r.end_ayah, pl.name, r.voided_at IS NOT NULL
  FROM revision_records r JOIN students s ON s.id = r.student_id JOIN quran_surahs sr ON sr.id = r.surah_id
  JOIN progress_levels pl ON pl.id = r.evaluation_level_id
) WHERE (?1 = 'all' OR kind = ?1) AND voided = 0
ORDER BY record_date DESC, id DESC LIMIT ?2
''';

  static const levelsByKind =
      'SELECT id, name, sort_order, is_default, is_active FROM progress_levels WHERE kind = ?1 ORDER BY sort_order, id';
  static const levelInsert = '''
INSERT INTO progress_levels (kind, name, sort_order)
VALUES (?1, ?2, (SELECT COALESCE(MAX(sort_order), 0) + 1 FROM progress_levels WHERE kind = ?1))
''';
  static const levelRename = 'UPDATE progress_levels SET name = ?2 WHERE id = ?1';
  static const levelSetActive = 'UPDATE progress_levels SET is_active = ?2 WHERE id = ?1';

  // ------------------------------------------------------------------ payments
  static const periodsEnsure = '''
INSERT OR IGNORE INTO subscription_periods (student_id, period, amount_due, sessions_covered)
SELECT s.id, ?1, ?2, ?3 FROM students s
WHERE s.deleted_at IS NULL AND s.status = 'active' AND substr(s.registration_date, 1, 7) <= ?1
''';

  static const paymentsMonthList = '''
SELECT sp.id AS period_id, s.id AS student_id, s.student_code, s.first_name, s.last_name, s.category,
  sp.amount_due, sp.sessions_covered, sp.status,
  COALESCE((SELECT SUM(p.amount) FROM payments p WHERE p.subscription_period_id = sp.id AND p.voided_at IS NULL), 0) AS paid
FROM subscription_periods sp JOIN students s ON s.id = sp.student_id
WHERE sp.period = ?1 AND s.deleted_at IS NULL AND (?2 = 'all' OR sp.status = ?2)
  AND (?3 = '' OR s.first_name LIKE '%' || ?3 || '%' OR s.last_name LIKE '%' || ?3 || '%' OR s.student_code LIKE '%' || ?3 || '%')
ORDER BY CASE sp.status WHEN 'unpaid' THEN 0 WHEN 'partial' THEN 1 ELSE 2 END, s.last_name, s.first_name
''';

  static const paymentsMonthSummary = '''
SELECT COALESCE(SUM(sp.amount_due), 0) AS expected,
  COALESCE(SUM((SELECT SUM(p.amount) FROM payments p WHERE p.subscription_period_id = sp.id AND p.voided_at IS NULL)), 0) AS collected,
  SUM(sp.status = 'paid') AS paid_count, SUM(sp.status = 'partial') AS partial_count, SUM(sp.status = 'unpaid') AS unpaid_count
FROM subscription_periods sp JOIN students s ON s.id = sp.student_id
WHERE sp.period = ?1 AND s.deleted_at IS NULL
''';

  static const periodById = '''
SELECT sp.id, sp.student_id, sp.period, sp.amount_due, sp.sessions_covered, sp.status,
  COALESCE((SELECT SUM(p.amount) FROM payments p WHERE p.subscription_period_id = sp.id AND p.voided_at IS NULL), 0) AS paid,
  COALESCE((SELECT SUM(p.covered_sessions) FROM payments p WHERE p.subscription_period_id = sp.id AND p.voided_at IS NULL), 0) AS covered
FROM subscription_periods sp WHERE sp.id = ?1
''';

  static const paymentInsert = '''
INSERT INTO payments (subscription_period_id, student_id, period, amount, paid_on, status, method, covered_sessions,
  receipt_no, idempotency_key, confirmed_by, notes)
VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12)
''';
  static const receiptCounterBump =
      "UPDATE app_settings SET value = CAST(CAST(value AS INTEGER) + 1 AS TEXT) WHERE key = 'receipt_counter'";
  static const receiptCounterGet = "SELECT CAST(value AS INTEGER) AS n FROM app_settings WHERE key = 'receipt_counter'";
  static const paymentVoid =
      "UPDATE payments SET voided_at = CAST(strftime('%s','now') AS INTEGER), void_reason = ?2 WHERE id = ?1 AND voided_at IS NULL";

  static const studentPayments = '''
SELECT p.id, p.period, p.amount, p.paid_on, p.status, p.method, p.covered_sessions, p.receipt_no, p.notes,
       p.voided_at IS NOT NULL AS voided, p.void_reason
FROM payments p WHERE p.student_id = ?1 ORDER BY p.paid_on DESC, p.id DESC
''';

  static const studentPeriods = '''
SELECT sp.period, sp.amount_due, sp.status,
  COALESCE((SELECT SUM(p.amount) FROM payments p WHERE p.subscription_period_id = sp.id AND p.voided_at IS NULL), 0) AS paid
FROM subscription_periods sp WHERE sp.student_id = ?1 ORDER BY sp.period DESC
''';

  static const paymentReceipt = '''
SELECT p.id, p.receipt_no, p.period, p.amount, p.paid_on, p.status, p.method, p.covered_sessions, p.notes,
  s.student_code, s.first_name, s.last_name, t.full_name AS teacher_name, sp.amount_due,
  COALESCE((SELECT SUM(x.amount) FROM payments x WHERE x.subscription_period_id = sp.id AND x.voided_at IS NULL), 0) AS total_paid
FROM payments p
JOIN students s ON s.id = p.student_id
JOIN teachers t ON t.id = p.confirmed_by
JOIN subscription_periods sp ON sp.id = p.subscription_period_id
WHERE p.id = ?1
''';

  static const paymentsInMonth = '''
SELECT p.paid_on, p.receipt_no, s.student_code, s.first_name, s.last_name, p.amount, p.method, p.status, p.covered_sessions
FROM payments p JOIN students s ON s.id = p.student_id
WHERE p.voided_at IS NULL AND p.paid_on >= ?1 AND p.paid_on < ?2
ORDER BY p.paid_on, p.id
''';

  static const incomeTrend = '''
SELECT substr(paid_on, 1, 7) AS month, SUM(amount) AS total
FROM payments WHERE voided_at IS NULL AND paid_on >= ?1 GROUP BY month ORDER BY month
''';

  // ------------------------------------------------------------------ dashboard & reports
  static const upcomingSessions = '''
SELECT se.id, se.session_date, se.start_minutes, se.end_minutes, g.name AS group_name
FROM sessions se JOIN learning_groups g ON g.id = se.group_id
WHERE se.deleted_at IS NULL AND se.status IN ('scheduled', 'inProgress') AND se.session_date >= ?1
ORDER BY se.session_date, se.start_minutes LIMIT ?2
''';

  static const recentActivity = '''
SELECT * FROM (
  SELECT m.created_at AS ts, 'memorization' AS kind, s.first_name || ' ' || s.last_name AS who,
         sr.name_ar || ' ' || m.start_ayah || '–' || m.end_ayah AS detail
  FROM memorization_records m JOIN students s ON s.id = m.student_id JOIN quran_surahs sr ON sr.id = m.surah_id
  WHERE m.voided_at IS NULL
  UNION ALL
  SELECT r.created_at, 'revision', s.first_name || ' ' || s.last_name, sr.name_ar || ' ' || r.start_ayah || '–' || r.end_ayah
  FROM revision_records r JOIN students s ON s.id = r.student_id JOIN quran_surahs sr ON sr.id = r.surah_id
  WHERE r.voided_at IS NULL
  UNION ALL
  SELECT p.created_at, 'payment', s.first_name || ' ' || s.last_name, CAST(p.amount AS TEXT)
  FROM payments p JOIN students s ON s.id = p.student_id WHERE p.voided_at IS NULL
  UNION ALL
  SELECT s.created_at, 'student', s.first_name || ' ' || s.last_name, s.student_code
  FROM students s WHERE s.deleted_at IS NULL
) ORDER BY ts DESC LIMIT ?1
''';

  static const attendanceTrend = '''
SELECT substr(se.session_date, 1, 7) AS month, a.student_category AS category,
  SUM(a.status = 'present') AS present, COUNT(*) AS total
FROM attendance a JOIN sessions se ON se.id = a.session_id
WHERE se.deleted_at IS NULL AND se.status <> 'cancelled' AND se.session_date >= ?1
GROUP BY month, category ORDER BY month
''';

  static const schoolMonthFigures = '''
SELECT
  (SELECT COALESCE(SUM(ayah_count), 0) FROM memorization_records WHERE voided_at IS NULL AND record_date >= ?1 AND record_date < ?2) AS memorized_ayahs,
  (SELECT COALESCE(SUM(ayah_count), 0) FROM revision_records WHERE voided_at IS NULL AND record_date >= ?1 AND record_date < ?2) AS revised_ayahs,
  (SELECT COUNT(*) FROM sessions WHERE deleted_at IS NULL AND status = 'completed' AND session_date >= ?1 AND session_date < ?2) AS completed_sessions,
  (SELECT COUNT(*) FROM sessions WHERE deleted_at IS NULL AND status = 'cancelled' AND session_date >= ?1 AND session_date < ?2) AS cancelled_sessions,
  (SELECT COUNT(*) FROM students WHERE deleted_at IS NULL AND status = 'active') AS active_students
''';

  static const groupReport = '''
SELECT s.student_code, s.first_name, s.last_name, s.category,
  (SELECT COUNT(*) FROM attendance a JOIN sessions se ON se.id = a.session_id WHERE a.student_id = s.id AND a.status = 'present'
     AND se.group_id = ?1 AND se.session_date >= ?2 AND se.session_date < ?3 AND se.deleted_at IS NULL) AS present,
  (SELECT COUNT(*) FROM attendance a JOIN sessions se ON se.id = a.session_id WHERE a.student_id = s.id
     AND se.group_id = ?1 AND se.session_date >= ?2 AND se.session_date < ?3 AND se.deleted_at IS NULL) AS total,
  (SELECT COALESCE(SUM(m.ayah_count), 0) FROM memorization_records m WHERE m.student_id = s.id AND m.voided_at IS NULL
     AND m.record_date >= ?2 AND m.record_date < ?3) AS memorized
FROM group_memberships gm JOIN students s ON s.id = gm.student_id
WHERE gm.group_id = ?1 AND gm.left_on IS NULL AND s.deleted_at IS NULL AND s.status = 'active'
ORDER BY s.last_name, s.first_name
''';
}
