# -*- coding: utf-8 -*-
"""Runs the business rules of the spec against the real SQLite engine.
   python3 tool/verify_schema.py"""
import pathlib, sqlite3, sys
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from quran_data import SURAHS, JUZ_STARTS, ayah_stream, juz_of_stream, juz_ends

T = pathlib.Path(__file__).parent
db = sqlite3.connect(":memory:", isolation_level=None)
db.execute("PRAGMA foreign_keys = ON")
db.executescript((T / "schema_reference.sql").read_text(encoding="utf-8"))
db.executescript((T / "schema_extras.sql").read_text(encoding="utf-8"))

# --- seed the canonical Quran exactly like the app does
db.execute("BEGIN")
db.executemany("INSERT INTO quran_surahs VALUES (?,?,?)", SURAHS)
db.executemany("INSERT INTO quran_ayahs (id, surah_id, ayah_number) VALUES (?,?,?)", list(ayah_stream()))
ids = {(s, a): g for g, s, a in ayah_stream()}
for i, ((ss, sa), (es, ea)) in enumerate(zip(JUZ_STARTS, juz_ends()), 1):
    db.execute("INSERT INTO quran_juz VALUES (?,?,?,?,?)", (i, ss, sa, es, ea))
db.executemany("INSERT INTO quran_juz_ayahs VALUES (?,?)", list(juz_of_stream()))
db.execute("COMMIT")

passed = failed = 0
def ok(name, cond):
    global passed, failed
    if cond: passed += 1; print("  PASS", name)
    else: failed += 1; print("  FAIL", name)

def rejects(name, sql, args=(), contains=None):
    global passed, failed
    try:
        db.execute(sql, args)
    except sqlite3.Error as e:
        if contains is None or contains in str(e):
            passed += 1; print("  PASS", name, "->", str(e)[:70]); return
        failed += 1; print("  FAIL", name, "wrong error:", e); return
    failed += 1; print("  FAIL", name, "(was accepted!)")

def one(sql, args=()):
    r = db.execute(sql, args).fetchone(); return r[0] if r else None

print("Quran reference data")
ok("114 surahs", one("SELECT COUNT(*) FROM quran_surahs") == 114)
ok("6236 ayahs", one("SELECT COUNT(*) FROM quran_ayahs") == 6236)
ok("30 juz / every ayah in exactly one juz", one("SELECT COUNT(*) FROM quran_juz") == 30 and one("SELECT COUNT(*) FROM quran_juz_ayahs") == 6236)
ok("2:142 is the first ayah of juz 2", one("SELECT juz_id FROM quran_juz_ayahs j JOIN quran_ayahs a ON a.id=j.ayah_id WHERE surah_id=2 AND ayah_number=142") == 2)
ok("2:141 is still juz 1", one("SELECT juz_id FROM quran_juz_ayahs j JOIN quran_ayahs a ON a.id=j.ayah_id WHERE surah_id=2 AND ayah_number=141") == 1)
ok("114:6 is the last ayah (global id 6236)", one("SELECT id FROM quran_ayahs WHERE surah_id=114 AND ayah_number=6") == 6236)

# --- fixtures
db.execute("INSERT INTO teachers (full_name, pin_hash, pin_salt, pin_iterations) VALUES ('إكرام','h','s',1)")
db.executemany("INSERT INTO progress_levels (kind,name,sort_order) VALUES (?,?,?)",
               [("memorization","مبتدئة",1),("memorization","ممتازة",4),("revision","ضعيف",1)])
db.execute("INSERT INTO learning_groups (name) VALUES ('الفوج الأول')")
for code, cat in [("OK-W-0001","woman"),("OK-C-0001","child")]:
    db.execute("INSERT INTO students (student_code,first_name,last_name,registration_date,category) VALUES (?, 'سارة','بن علي','2026-09-01',?)", (code, cat))
db.execute("INSERT INTO sessions (group_id,session_date,start_minutes,end_minutes) VALUES (1,'2026-12-04',480,720)")
db.execute("INSERT INTO session_students (session_id,student_id) VALUES (1,1)")
db.execute("INSERT INTO session_students (session_id,student_id) VALUES (1,2)")

print("Groups & students")
rejects("student ids unique", "INSERT INTO students (student_code,first_name,last_name,registration_date,category) VALUES ('OK-W-0001','a','b','2026-09-01','woman')", contains="UNIQUE")
rejects("category must be child|woman", "INSERT INTO students (student_code,first_name,last_name,registration_date,category) VALUES ('X','a','b','2026-09-01','man')", contains="CHECK")
rejects("bad date format rejected", "INSERT INTO students (student_code,first_name,last_name,registration_date,category) VALUES ('Y','a','b','04/12/2026','child')", contains="CHECK")
db.execute("INSERT INTO group_memberships (student_id,group_id,joined_on) VALUES (1,1,'2026-09-01')")
rejects("only one OPEN group membership per student", "INSERT INTO group_memberships (student_id,group_id,joined_on) VALUES (1,1,'2026-10-01')", contains="UNIQUE")
db.execute("UPDATE group_memberships SET left_on='2026-11-30' WHERE id=1")
db.execute("INSERT INTO group_memberships (student_id,group_id,joined_on) VALUES (1,1,'2026-12-01')")
ok("membership history preserved after a move", one("SELECT COUNT(*) FROM group_memberships WHERE student_id=1") == 2)
rejects("students are never hard-deleted", "DELETE FROM students WHERE id=1", contains="history is preserved")
rejects("group names unique among live groups", "INSERT INTO learning_groups (name) VALUES ('الفوج الأول')", contains="UNIQUE")
rejects("invalid initial position (1:8) rejected by composite FK", "UPDATE students SET initial_surah_id=1, initial_ayah=8 WHERE id=1", contains="FOREIGN KEY")

print("Sessions & attendance")
rejects("duplicate session for same group/date/time", "INSERT INTO sessions (group_id,session_date,start_minutes,end_minutes) VALUES (1,'2026-12-04',480,720)", contains="UNIQUE")
rejects("end time must be after start time", "INSERT INTO sessions (group_id,session_date,start_minutes,end_minutes) VALUES (1,'2026-12-11',720,480)", contains="CHECK")
rejects("cannot complete session before attendance is recorded", "UPDATE sessions SET status='completed' WHERE id=1", contains="attendance must be recorded")
db.execute("INSERT INTO attendance (session_id,student_id,status,student_category) VALUES (1,1,'present','woman')")
rejects("attendance unique per student per session", "INSERT INTO attendance (session_id,student_id,status,student_category) VALUES (1,1,'absent','woman')", contains="UNIQUE")
db.execute("INSERT INTO students (student_code,first_name,last_name,registration_date,category) VALUES ('OK-W-0002','مريم','حمدي','2026-09-01','woman')")
rejects("attendance only for students on the session roster", "INSERT INTO attendance (session_id,student_id,status,student_category) VALUES (1,3,'absent','woman')", contains="FOREIGN KEY")
rejects("'present' cannot carry an absence reason", "UPDATE attendance SET reason='مرض' WHERE session_id=1 AND student_id=1", contains="CHECK")
db.execute("INSERT INTO attendance (session_id,student_id,status,student_category,absence_reason_code,reason) VALUES (1,2,'excused','child','illness','زكام')")
db.execute("UPDATE sessions SET status='completed' WHERE id=1")
ok("session completes once everyone has attendance", one("SELECT status FROM sessions WHERE id=1") == "completed")
rejects("attendance history is never hard-deleted", "DELETE FROM attendance WHERE id=1", contains="history is preserved")

print("Quran memorization & revision")
ins = ("INSERT INTO {t} (student_id,session_id,record_date,surah_id,start_ayah,end_ayah,ayah_count,juz_from,juz_to,"
       "evaluation_level_id,recorded_by) VALUES (1,1,'2026-12-04',?,?,?,?,?,?,2,1)")
rejects("ayah that does not exist (1:8) rejected", ins.format(t="memorization_records"), (1, 1, 8, 8, 1, 1), contains="FOREIGN KEY")
rejects("end ayah before start ayah rejected", ins.format(t="memorization_records"), (2, 10, 5, -4, 1, 1), contains="CHECK")
rejects("wrong ayah_count rejected", ins.format(t="memorization_records"), (2, 1, 5, 9, 1, 1), contains="CHECK")
db.execute(ins.format(t="memorization_records"), (2, 141, 143, 3, 1, 2))    # spans juz 1 -> 2
db.execute(ins.format(t="revision_records"), (78, 1, 40, 40, 30, 30))
ok("memorization + revision stored", one("SELECT COUNT(*) FROM memorization_records") == 1 and one("SELECT COUNT(*) FROM revision_records") == 1)
rejects("memorization cannot be overwritten", "UPDATE memorization_records SET end_ayah=150, ayah_count=10 WHERE id=1", contains="append-only")
rejects("revision comments cannot be overwritten", "UPDATE revision_records SET teacher_comments='x' WHERE id=1", contains="append-only")
db.execute("UPDATE memorization_records SET voided_at=1, void_reason='خطأ في الإدخال' WHERE id=1")
ok("a record can be voided (history kept)", one("SELECT COUNT(*) FROM memorization_records") == 1)
rejects("memorization is never hard-deleted", "DELETE FROM memorization_records WHERE id=1", contains="history is preserved")
rejects("progress for student not on roster rejected", ins.format(t="revision_records").replace("VALUES (1,1,", "VALUES (3,1,"), (2, 1, 5, 5, 1, 1), contains="FOREIGN KEY")

print("Payments (independent from attendance)")
db.execute("INSERT INTO subscription_periods (student_id,period,amount_due) VALUES (1,'2026-12',500)")
pay = ("INSERT INTO payments (subscription_period_id,student_id,period,amount,paid_on,status,method,covered_sessions,receipt_no,idempotency_key,confirmed_by) "
       "VALUES (1,1,'2026-12',?,'2026-12-04',?, 'cash',?,?,?,1)")
rejects("a month can't be billed twice to the same student", "INSERT INTO subscription_periods (student_id,period,amount_due) VALUES (1,'2026-12',500)", contains="UNIQUE")
db.execute(pay, (300, "partial", 2, "2026-000001", "k1"))
ok("partial payment -> period 'partial'", one("SELECT status FROM subscription_periods WHERE id=1") == "partial")
rejects("double-tap (same idempotency key) rejected", pay, (200, "paid", 4, "2026-000002", "k1"), contains="UNIQUE")
db.execute(pay, (200, "paid", 4, "2026-000002", "k2"))
ok("remaining 200 -> period 'paid'", one("SELECT status FROM subscription_periods WHERE id=1") == "paid")
rejects("duplicate/over payment rejected", pay, (500, "paid", 4, "2026-000003", "k3"), contains="exceeds")
rejects("payments are never hard-deleted", "DELETE FROM payments WHERE id=1", contains="history is preserved")
db.execute("UPDATE payments SET voided_at=1, void_reason='خطأ' WHERE id=2")
ok("voiding a payment re-opens the balance -> 'partial'", one("SELECT status FROM subscription_periods WHERE id=1") == "partial")
db.execute("UPDATE payments SET voided_at=NULL, void_reason=NULL WHERE id=2")
before = one("SELECT status FROM subscription_periods WHERE id=1")
db.execute("INSERT INTO sessions (group_id,session_date,start_minutes,end_minutes) VALUES (1,'2026-12-11',480,720)")
db.execute("INSERT INTO session_students (session_id,student_id) VALUES (2,1)")
db.execute("INSERT INTO attendance (session_id,student_id,status,student_category) VALUES (2,1,'absent','woman')")
ok("an ABSENCE never changes payment status", one("SELECT status FROM subscription_periods WHERE id=1") == before == "paid")

print("Housekeeping")
db.execute("UPDATE students SET notes='x', updated_at=1 WHERE id=1"); db.execute("UPDATE students SET notes='y' WHERE id=1")
ok("updated_at maintained by trigger", one("SELECT updated_at FROM students WHERE id=1") > 1)
ok("foreign key violations: none in database", len(db.execute("PRAGMA foreign_key_check").fetchall()) == 0)

print(f"\n{passed} passed, {failed} failed")
sys.exit(1 if failed else 0)
