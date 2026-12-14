-- Reference DDL: mirrors lib/data/database/tables.dart (Drift is the source of truth in the app).
-- Used by tool/verify_schema.py to prove the integrity rules against a real SQLite engine.
-- Dates are TEXT 'YYYY-MM-DD'; months 'YYYY-MM'; times of day = minutes since midnight (school-local);
-- instants (created_at ...) are UTC unix seconds; money = integer DZD.
PRAGMA foreign_keys = ON;

CREATE TABLE teachers (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  full_name TEXT NOT NULL CHECK (length(trim(full_name)) > 0),
  role TEXT NOT NULL DEFAULT 'teacher' CHECK (role IN ('teacher','admin')),
  phone TEXT,
  pin_hash TEXT NOT NULL, pin_salt TEXT NOT NULL, pin_iterations INTEGER NOT NULL,
  failed_attempts INTEGER NOT NULL DEFAULT 0, locked_until INTEGER,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  deleted_at INTEGER
);

CREATE TABLE progress_levels (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  kind TEXT NOT NULL CHECK (kind IN ('memorization','revision')),
  name TEXT NOT NULL CHECK (length(trim(name)) > 0),
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_default INTEGER NOT NULL DEFAULT 0 CHECK (is_default IN (0,1)),
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  UNIQUE (kind, name)
);

CREATE TABLE quran_surahs (
  id INTEGER PRIMARY KEY CHECK (id BETWEEN 1 AND 114),
  name_ar TEXT NOT NULL,
  ayah_count INTEGER NOT NULL CHECK (ayah_count > 0)
);

CREATE TABLE quran_ayahs (
  id INTEGER PRIMARY KEY CHECK (id BETWEEN 1 AND 6236),   -- global ayah number
  surah_id INTEGER NOT NULL REFERENCES quran_surahs (id),
  ayah_number INTEGER NOT NULL CHECK (ayah_number >= 1),
  page INTEGER CHECK (page IS NULL OR page BETWEEN 1 AND 604),
  text_uthmani TEXT,
  UNIQUE (surah_id, ayah_number)
);

CREATE TABLE quran_juz (
  id INTEGER PRIMARY KEY CHECK (id BETWEEN 1 AND 30),
  start_surah_id INTEGER NOT NULL, start_ayah INTEGER NOT NULL,
  end_surah_id INTEGER NOT NULL, end_ayah INTEGER NOT NULL,
  FOREIGN KEY (start_surah_id, start_ayah) REFERENCES quran_ayahs (surah_id, ayah_number),
  FOREIGN KEY (end_surah_id, end_ayah) REFERENCES quran_ayahs (surah_id, ayah_number)
);

CREATE TABLE quran_juz_ayahs (
  ayah_id INTEGER PRIMARY KEY REFERENCES quran_ayahs (id),   -- each ayah belongs to exactly one juz
  juz_id INTEGER NOT NULL REFERENCES quran_juz (id)
);

CREATE TABLE learning_groups (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL CHECK (length(trim(name)) > 0),
  description TEXT,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  deleted_at INTEGER
);

CREATE TABLE group_schedules (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  group_id INTEGER NOT NULL REFERENCES learning_groups (id),
  weekday INTEGER NOT NULL CHECK (weekday BETWEEN 1 AND 7),          -- DateTime.weekday: Mon=1 .. Sun=7
  start_minutes INTEGER NOT NULL, end_minutes INTEGER NOT NULL,
  valid_from TEXT NOT NULL CHECK (valid_from GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  valid_to TEXT CHECK (valid_to IS NULL OR valid_to GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  CHECK (start_minutes >= 0 AND end_minutes <= 1440 AND end_minutes > start_minutes),
  CHECK (valid_to IS NULL OR valid_to >= valid_from)
);

CREATE TABLE students (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  student_code TEXT NOT NULL UNIQUE,
  first_name TEXT NOT NULL CHECK (length(trim(first_name)) > 0),
  last_name TEXT NOT NULL CHECK (length(trim(last_name)) > 0),
  date_of_birth TEXT CHECK (date_of_birth IS NULL OR date_of_birth GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  registration_date TEXT NOT NULL CHECK (registration_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  category TEXT NOT NULL CHECK (category IN ('child','woman')),
  phone TEXT, mother_phone TEXT, address TEXT,
  memorization_level_id INTEGER REFERENCES progress_levels (id),
  revision_level_id INTEGER REFERENCES progress_levels (id),
  initial_surah_id INTEGER, initial_ayah INTEGER,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active','inactive')),
  notes TEXT, archived_at INTEGER,
  created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  deleted_at INTEGER,
  CHECK ((initial_surah_id IS NULL) = (initial_ayah IS NULL)),
  FOREIGN KEY (initial_surah_id, initial_ayah) REFERENCES quran_ayahs (surah_id, ayah_number)
);

CREATE TABLE group_memberships (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  student_id INTEGER NOT NULL REFERENCES students (id),
  group_id INTEGER NOT NULL REFERENCES learning_groups (id),
  joined_on TEXT NOT NULL CHECK (joined_on GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  left_on TEXT CHECK (left_on IS NULL OR left_on GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  UNIQUE (student_id, group_id, joined_on),
  CHECK (left_on IS NULL OR left_on >= joined_on)
);

CREATE TABLE sessions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  group_id INTEGER NOT NULL REFERENCES learning_groups (id),
  schedule_id INTEGER REFERENCES group_schedules (id),
  session_date TEXT NOT NULL CHECK (session_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  start_minutes INTEGER NOT NULL, end_minutes INTEGER NOT NULL,
  status TEXT NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled','inProgress','completed','cancelled')),
  notes TEXT,
  created_by INTEGER REFERENCES teachers (id),
  created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  deleted_at INTEGER,
  UNIQUE (group_id, session_date, start_minutes),
  CHECK (start_minutes >= 0 AND end_minutes <= 1440 AND end_minutes > start_minutes)
);

CREATE TABLE session_students (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  session_id INTEGER NOT NULL REFERENCES sessions (id),
  student_id INTEGER NOT NULL REFERENCES students (id),
  added_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  UNIQUE (session_id, student_id)
);

CREATE TABLE attendance (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  session_id INTEGER NOT NULL REFERENCES sessions (id),
  student_id INTEGER NOT NULL REFERENCES students (id),
  status TEXT NOT NULL CHECK (status IN ('present','absent','excused')),
  student_category TEXT NOT NULL CHECK (student_category IN ('child','woman')),  -- snapshot at the time
  absence_reason_code TEXT CHECK (absence_reason_code IS NULL OR absence_reason_code IN ('illness','travel','family','exams','weather','other')),
  reason TEXT,
  teacher_notes TEXT,
  recorded_by INTEGER REFERENCES teachers (id),
  recorded_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  UNIQUE (session_id, student_id),
  CHECK (status <> 'present' OR (absence_reason_code IS NULL AND reason IS NULL)),
  FOREIGN KEY (session_id, student_id) REFERENCES session_students (session_id, student_id)
);

CREATE TABLE memorization_records (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  student_id INTEGER NOT NULL REFERENCES students (id),
  session_id INTEGER NOT NULL REFERENCES sessions (id),
  record_date TEXT NOT NULL CHECK (record_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  surah_id INTEGER NOT NULL REFERENCES quran_surahs (id),
  start_ayah INTEGER NOT NULL, end_ayah INTEGER NOT NULL,
  ayah_count INTEGER NOT NULL,
  juz_from INTEGER NOT NULL REFERENCES quran_juz (id),
  juz_to INTEGER NOT NULL REFERENCES quran_juz (id),
  evaluation_level_id INTEGER NOT NULL REFERENCES progress_levels (id),
  teacher_comments TEXT,
  recorded_by INTEGER NOT NULL REFERENCES teachers (id),
  supersedes_id INTEGER REFERENCES memorization_records (id),
  voided_at INTEGER, void_reason TEXT,
  created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  CHECK (start_ayah >= 1 AND end_ayah >= start_ayah),
  CHECK (ayah_count = end_ayah - start_ayah + 1),
  CHECK (juz_to >= juz_from),
  FOREIGN KEY (surah_id, start_ayah) REFERENCES quran_ayahs (surah_id, ayah_number),
  FOREIGN KEY (surah_id, end_ayah) REFERENCES quran_ayahs (surah_id, ayah_number),
  FOREIGN KEY (session_id, student_id) REFERENCES session_students (session_id, student_id)
);

CREATE TABLE revision_records (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  student_id INTEGER NOT NULL REFERENCES students (id),
  session_id INTEGER NOT NULL REFERENCES sessions (id),
  record_date TEXT NOT NULL CHECK (record_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  surah_id INTEGER NOT NULL REFERENCES quran_surahs (id),
  start_ayah INTEGER NOT NULL, end_ayah INTEGER NOT NULL,
  ayah_count INTEGER NOT NULL,
  juz_from INTEGER NOT NULL REFERENCES quran_juz (id),
  juz_to INTEGER NOT NULL REFERENCES quran_juz (id),
  evaluation_level_id INTEGER NOT NULL REFERENCES progress_levels (id),
  teacher_comments TEXT,
  recorded_by INTEGER NOT NULL REFERENCES teachers (id),
  supersedes_id INTEGER REFERENCES revision_records (id),
  voided_at INTEGER, void_reason TEXT,
  created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  CHECK (start_ayah >= 1 AND end_ayah >= start_ayah),
  CHECK (ayah_count = end_ayah - start_ayah + 1),
  CHECK (juz_to >= juz_from),
  FOREIGN KEY (surah_id, start_ayah) REFERENCES quran_ayahs (surah_id, ayah_number),
  FOREIGN KEY (surah_id, end_ayah) REFERENCES quran_ayahs (surah_id, ayah_number),
  FOREIGN KEY (session_id, student_id) REFERENCES session_students (session_id, student_id)
);

CREATE TABLE subscription_periods (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  student_id INTEGER NOT NULL REFERENCES students (id),
  period TEXT NOT NULL CHECK (period GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]'),
  amount_due INTEGER NOT NULL CHECK (amount_due >= 0),       -- DZD, whole dinars
  sessions_covered INTEGER NOT NULL DEFAULT 4 CHECK (sessions_covered > 0),
  status TEXT NOT NULL DEFAULT 'unpaid' CHECK (status IN ('unpaid','partial','paid')),
  notes TEXT,
  created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  UNIQUE (student_id, period),
  UNIQUE (id, student_id)
);

CREATE TABLE payments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  subscription_period_id INTEGER NOT NULL REFERENCES subscription_periods (id),
  student_id INTEGER NOT NULL REFERENCES students (id),
  period TEXT NOT NULL CHECK (period GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]'),
  amount INTEGER NOT NULL CHECK (amount > 0),
  paid_on TEXT NOT NULL CHECK (paid_on GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  status TEXT NOT NULL CHECK (status IN ('paid','partial')),
  method TEXT NOT NULL DEFAULT 'cash' CHECK (method IN ('cash','ccp','bankTransfer','other')),
  covered_sessions INTEGER NOT NULL DEFAULT 0 CHECK (covered_sessions >= 0),
  receipt_no TEXT NOT NULL UNIQUE,
  idempotency_key TEXT NOT NULL UNIQUE,
  confirmed_by INTEGER NOT NULL REFERENCES teachers (id),    -- only a teacher confirms a payment
  notes TEXT,
  voided_at INTEGER, void_reason TEXT,
  created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  FOREIGN KEY (subscription_period_id, student_id) REFERENCES subscription_periods (id, student_id)
);

CREATE TABLE notifications (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  kind TEXT NOT NULL, title TEXT NOT NULL, body TEXT,
  related_table TEXT, related_id INTEGER,
  scheduled_for INTEGER, read_at INTEGER,
  created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER))
);

CREATE TABLE sync_queue (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  entity_table TEXT NOT NULL, entity_id INTEGER NOT NULL,
  operation TEXT NOT NULL CHECK (operation IN ('insert','update','delete')),
  payload_json TEXT, attempts INTEGER NOT NULL DEFAULT 0, last_error TEXT,
  created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)),
  synced_at INTEGER
);

CREATE TABLE app_settings (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER))
);

-- Plain indexes (mirrored by @TableIndex in tables.dart)
CREATE INDEX idx_students_category_status ON students (category, status);
CREATE INDEX idx_students_name ON students (last_name, first_name);
CREATE INDEX idx_group_memberships_group ON group_memberships (group_id, left_on);
CREATE INDEX idx_group_memberships_student ON group_memberships (student_id);
CREATE INDEX idx_sessions_date ON sessions (session_date);
CREATE INDEX idx_session_students_student ON session_students (student_id);
CREATE INDEX idx_attendance_student ON attendance (student_id);
CREATE INDEX idx_attendance_category_status ON attendance (student_category, status);
CREATE INDEX idx_memorization_student_date ON memorization_records (student_id, record_date);
CREATE INDEX idx_memorization_session ON memorization_records (session_id);
CREATE INDEX idx_revision_student_date ON revision_records (student_id, record_date);
CREATE INDEX idx_revision_session ON revision_records (session_id);
CREATE INDEX idx_payments_period ON payments (subscription_period_id);
CREATE INDEX idx_payments_paid_on ON payments (paid_on);
CREATE INDEX idx_subscription_periods_month ON subscription_periods (period, status);
CREATE INDEX idx_quran_juz_ayahs_juz ON quran_juz_ayahs (juz_id);
CREATE INDEX idx_notifications_unread ON notifications (read_at, scheduled_for);
CREATE INDEX idx_sync_queue_pending ON sync_queue (synced_at, id);
