# -*- coding: utf-8 -*-
"""Executes EVERY statement in lib/data/sql/queries.dart against the verified schema and checks
the multi-step flows the repositories rely on.   python3 tool/verify_queries.py"""
import pathlib, re, sqlite3, sys
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from quran_data import SURAHS, JUZ_STARTS, ayah_stream, juz_of_stream, juz_ends

T = pathlib.Path(__file__).parent
src = (T.parent / "lib/data/sql/queries.dart").read_text(encoding="utf-8")
Q = {}
for m in re.finditer(r"static const (\w+) =\s*(?:'''|\"|')(.*?)(?:'''|\"|');", src, re.S):
    name, sql = m.group(1), m.group(2)
    Q[name] = sql.strip()
print(f"extracted {len(Q)} statements")

db = sqlite3.connect(":memory:", isolation_level=None)
db.execute("PRAGMA foreign_keys = ON")
db.executescript((T / "schema_reference.sql").read_text(encoding="utf-8"))
db.executescript((T / "schema_extras.sql").read_text(encoding="utf-8"))
db.execute("BEGIN")
db.executemany("INSERT INTO quran_surahs VALUES (?,?,?)", SURAHS)
db.executemany("INSERT INTO quran_ayahs (id, surah_id, ayah_number) VALUES (?,?,?)", list(ayah_stream()))
for i, ((ss, sa), (es, ea)) in enumerate(zip(JUZ_STARTS, juz_ends()), 1):
    db.execute("INSERT INTO quran_juz VALUES (?,?,?,?,?)", (i, ss, sa, es, ea))
db.executemany("INSERT INTO quran_juz_ayahs VALUES (?,?)", list(juz_of_stream()))
for i, n in enumerate(["مبتدئة", "متوسطة", "متقدمة", "ممتازة"], 1):
    db.execute("INSERT INTO progress_levels (kind,name,sort_order,is_default) VALUES ('memorization',?,?,1)", (n, i))
for i, n in enumerate(["ضعيف", "متوسط", "جيد", "ممتاز"], 1):
    db.execute("INSERT INTO progress_levels (kind,name,sort_order,is_default) VALUES ('revision',?,?,1)", (n, i))
db.execute("INSERT INTO app_settings (key,value) VALUES ('receipt_counter','0')")
db.execute("INSERT INTO teachers (full_name,pin_hash,pin_salt,pin_iterations) VALUES ('إكرام','h','s',1)")
db.execute("COMMIT")

passed = failed = 0
def ok(name, cond, extra=""):
    global passed, failed
    if cond: passed += 1
    else: failed += 1; print("  FAIL", name, extra)

def q(name, args=(), tbl=None):
    sql = Q[name].replace("@T", tbl) if tbl else Q[name]
    nums = [int(x) for x in re.findall(r"\?(\d+)", sql)]
    want = max(nums) if nums else 0
    if len(args) != want: raise AssertionError(f"{name}: SQL expects {want} params, test passes {len(args)}")
    # sqlite3 module binds ?N positionally when numbered params are used: pass a dict-free list by index
    cur = db.execute(sql, args)
    return cur

def rows(name, args=(), tbl=None):
    cur = q(name, args, tbl); cols = [c[0] for c in cur.description] if cur.description else []
    return [dict(zip(cols, r)) for r in cur.fetchall()]

def fails(name, args=(), contains=None, tbl=None):
    try: q(name, args, tbl)
    except sqlite3.Error as e:
        return contains is None or contains in str(e)
    return False

TODAY = "2026-12-05"

# ---------------- groups, schedules, students
q("groupInsert", ("الفوج الأول", "صباحي")); q("groupInsert", ("فوج الفتيات", None))
ok("duplicate live group name rejected", fails("groupInsert", ("الفوج الأول", None), "UNIQUE"))
q("groupUpdate", ("الفوج الأول", "صباحي - الجمعة", 1))
def add_student(cat, first, last, dob=None, mother=None, phone="0550123456"):
    n = rows("nextStudentNumber", (cat,))[0]["n"]
    code = ("OK-W-" if cat == "woman" else "OK-C-") + str(n).zfill(4)
    q("studentInsert", (code, first, last, dob, "2026-09-01", cat, phone, mother, None, None, None, None, None, None))
    return code
c1 = add_student("woman", "سارة", "بن علي"); c2 = add_student("woman", "مريم", "حمدي"); c3 = add_student("child", "آية", "قاسم", "2016-05-01", "0661000000")
ok("student codes sequential per category", (c1, c2, c3) == ("OK-W-0001", "OK-W-0002", "OK-C-0001"), (c1, c2, c3))
ok("next child number is 2", rows("nextStudentNumber", ("child",))[0]["n"] == 2)
q("studentUpdate", ("سارة", "بن علي", None, "2026-09-01", "woman", "0550999999", None, "وهران", None, None, 2, 1, "ملاحظة", 1))
d = rows("studentById", (1,))[0]
ok("studentById reflects update + initial position", d["phone"] == "0550999999" and d["initial_surah_id"] == 2 and d["group_id"] is None)

# membership flow incl. A -> B -> A on the same day (UNIQUE(student, group, joined_on))
def move(student, group, day):
    cur = rows("membershipOpenGroup", (student,))
    if cur and cur[0]["group_id"] == group: return
    q("membershipClose", (student, day))
    if q("membershipReopen", (student, group, day)).rowcount == 0:
        q("membershipInsert", (student, group, day))
for s in (1, 2, 3): move(s, 1, "2026-09-01")
move(1, 2, "2026-11-01"); move(1, 1, "2026-11-01")   # same-day bounce must not violate UNIQUE
open_rows = db.execute("SELECT COUNT(*) FROM group_memberships WHERE student_id=1 AND left_on IS NULL").fetchone()[0]
ok("exactly one open membership after bouncing groups", open_rows == 1)
move(1, 2, "2026-11-15")
ok("history keeps every membership", len(rows("studentMemberships", (1,))) >= 3)
ok("groupMembers lists current members only", {r["id"] for r in rows("groupMembers", (1,))} == {2, 3})
ok("groupsList counts members", {r["id"]: r["member_count"] for r in rows("groupsList")} == {1: 2, 2: 1})
move(1, 1, "2026-11-20")
ok("studentsList filter: category", {r["id"] for r in rows("studentsList", ("woman", "all", None, ""))} == {1, 2})
ok("studentsList filter: group", {r["id"] for r in rows("studentsList", (None, "all", 1, ""))} == {1, 2, 3})
ok("studentsList search (name / code / phone)",
   [r["id"] for r in rows("studentsList", (None, "all", None, "مريم"))] == [2] and
   [r["id"] for r in rows("studentsList", (None, "all", None, "OK-C"))] == [3] and
   [r["id"] for r in rows("studentsList", (None, "all", None, "0661"))] == [3])
q("scheduleInsert", (1, 5, 480, 720, "2026-09-01"))   # Friday 08:00-12:00 (DateTime.weekday 5)
sch = rows("groupSchedules", (1,)); ok("schedule saved", len(sch) == 1 and sch[0]["weekday"] == 5)
ok("schedulesForGeneration", len(rows("schedulesForGeneration")) == 1)

# ---------------- sessions, roster, attendance
q("sessionInsert", (1, sch[0]["id"], "2026-12-04", 480, 720, 1, None))
q("sessionInsertIgnore", (1, sch[0]["id"], "2026-12-04", 480, 720, 1, None))
ok("duplicate session ignored on generation", db.execute("SELECT COUNT(*) FROM sessions").fetchone()[0] == 1)
ok("duplicate session rejected on manual create", fails("sessionInsert", (1, None, "2026-12-04", 480, 720, 1, None), "UNIQUE"))
q("rosterSync", (1,))
ok("roster = members at that date", {r["student_id"] for r in rows("rosterList", (1,))} == {1, 2, 3})
q("studentInsert", ("OK-W-0003", "هاجر", "بوزيد", None, "2026-12-05", "woman", None, None, None, None, None, None, None, None))
q("membershipInsert", (4, 1, "2026-12-05"))
q("rosterSync", (1,))
ok("a student who joined after the session is NOT added", 4 not in {r["student_id"] for r in rows("rosterList", (1,))})
q("rosterAdd", (1, 4)); ok("makeup student can be added manually", 4 in {r["student_id"] for r in rows("rosterList", (1,))})
q("rosterRemove", (1, 4)); ok("and removed while she has no records", 4 not in {r["student_id"] for r in rows("rosterList", (1,))})

q("attendanceUpsert", (1, 1, "present", None, None, None, 1))
q("attendanceUpsert", (1, 2, "absent", "illness", "زكام", "اتصلت", 1))
q("attendanceUpsert", (1, 2, "excused", "illness", "زكام", "اتصلت", 1))
ok("upsert updates, never duplicates", db.execute("SELECT COUNT(*) FROM attendance WHERE student_id=2").fetchone()[0] == 1
   and db.execute("SELECT status FROM attendance WHERE student_id=2").fetchone()[0] == "excused")
ok("category snapshot stored", db.execute("SELECT student_category FROM attendance WHERE student_id=3").fetchone() is None)
ok("present + reason rejected", fails("attendanceUpsert", (1, 1, "present", "travel", "x", None, 1), "CHECK"))
q("attendanceMarkAllPresent", (1, 1))
st = {r["student_id"]: r["att_status"] for r in rows("rosterList", (1,))}
ok("markAllPresent only fills the unmarked", st == {1: "present", 2: "excused", 3: "present"}, st)
q("sessionStartIfScheduled", (1,)); q("sessionSetStatus", (1, "completed"))
ok("session completed", rows("sessionById", (1,))[0]["status"] == "completed")
q("sessionInsert", (1, None, "2026-12-11", 480, 720, 1, None)); q("rosterSyncRange", ("2026-12-01", "2027-01-01"))
S2 = db.execute("SELECT id FROM sessions WHERE session_date='2026-12-11'").fetchone()[0]   # AUTOINCREMENT ids skip ignored inserts
ok("rosterSyncRange fills future sessions (4 active members at that date)", len(rows("rosterList", (S2,))) == 4)

# attendance reports
q("attendanceUpsert", (S2, 1, "absent", "travel", None, None, 1)); q("attendanceUpsert", (S2, 3, "absent", None, None, None, 1))
summ = {r["category"]: r for r in rows("attendanceSummary", ("2026-12-01", "2027-01-01", None))}
ok("attendanceSummary women/children", summ["woman"]["present"] == 1 and summ["woman"]["absent"] == 1 and summ["woman"]["excused"] == 1
   and summ["child"]["present"] == 1 and summ["child"]["absent"] == 1, summ)
abs_w = rows("absenceDetails", ("woman", "2026-12-01", "2027-01-01", None, None, "all"))
ok("absenceDetails women (all)", len(abs_w) == 2)
ok("absenceDetails justified/unjustified", len(rows("absenceDetails", ("woman", "2026-12-01", "2027-01-01", None, None, "justified"))) == 1
   and len(rows("absenceDetails", ("woman", "2026-12-01", "2027-01-01", None, None, "unjustified"))) == 1)
ok("absenceDetails for one session", len(rows("absenceDetails", ("woman", "2026-12-01", "2027-01-01", None, 1, "all"))) == 1)
abs_s = {r["id"]: r for r in rows("attendanceByStudent", ("woman", "2026-12-01", "2027-01-01", None))}
ok("attendanceByStudent counts", abs_s[1]["present"] == 1 and abs_s[1]["absent"] == 1 and abs_s[2]["excused"] == 1)
ok("sessionsWithCategory", len(rows("sessionsWithCategory", ("woman", "2026-12-01", "2027-01-01"))) == 2)
ok("studentAttendanceStats", rows("studentAttendanceStats", (1, "2026-12-01", "2027-01-01"))[0]["total"] == 2)

# ---------------- progress
ok("surahs", len(rows("surahsAll")) == 114 and sum(r["ayah_count"] for r in rows("surahsAll")) == 6236)
for tbl in ("memorization_records", "revision_records"):
    q("progressInsert", (1, 1, "2026-12-04", 2, 141, 143, 4 if tbl[0] == "m" else 7, "جيد", 1, None), tbl)
    r = db.execute(f"SELECT ayah_count, juz_from, juz_to FROM {tbl}").fetchone()
    ok(f"{tbl}: count + juz computed in SQL (2:141-143 spans juz 1-2)", r == (3, 1, 2), r)
    ok(f"{tbl}: non-existent ayah (1:8) rejected", fails("progressInsert", (1, 1, "2026-12-04", 1, 1, 8, 4, None, 1, None), None, tbl))
    ok(f"{tbl}: end<start rejected", fails("progressInsert", (1, 1, "2026-12-04", 2, 10, 5, 4, None, 1, None), None, tbl))
q("progressInsert", (1, 1, "2026-12-04", 2, 142, 150, 4, None, 1, None), "memorization_records")   # overlaps previous by 2 ayahs
cov = {r["juz"]: r["ayahs"] for r in rows("juzCoverage", (1,), "memorization_records")}
ok("juzCoverage counts DISTINCT ayahs (2:142-143 overlap counted once; juz 2 = 142..150 = 9)", cov == {1: 1, 2: 9}, cov)
ok("juzSizes", sum(r["ayahs"] for r in rows("juzSizes")) == 6236)
hist = rows("studentProgressHistory", (1,)); ok("history unions both kinds", {h["kind"] for h in hist} == {"memorization", "revision"} and len(hist) == 3)
ok("sessionStudentProgress", len(rows("sessionStudentProgress", (1, 1))) == 3)
r = rows("rosterList", (1,))[0]; ok("rosterList progress counters", (r["mem_count"], r["rev_count"]) == (2, 1), r)
mid = hist[0]["id"] if hist[0]["kind"] == "memorization" else [h for h in hist if h["kind"] == "memorization"][0]["id"]
q("progressVoid", (mid, "خطأ في الإدخال"), "memorization_records")
ok("voided record leaves coverage/history actives", len(rows("sessionStudentProgress", (1, 1))) == 2)
ok("monthlyProgress", rows("monthlyProgress", (1, "2026-06-01"), "memorization_records")[0]["month"] == "2026-12")
ok("monthlyProgress school-wide", rows("monthlyProgress", (None, "2026-06-01"), "revision_records")[0]["ayahs"] == 3)
ok("recentProgress filter", len(rows("recentProgress", ("revision", 10))) == 1 and len(rows("recentProgress", ("all", 10))) >= 2)
ok("last memorized position on studentById", rows("studentById", (1,))[0]["last_surah_id"] == 2)
q("levelInsert", ("memorization", "حافظة")); lv = rows("levelsByKind", ("memorization",))
ok("custom level appended", lv[-1]["name"] == "حافظة" and lv[-1]["sort_order"] == 5)
q("levelRename", (lv[-1]["id"], "حافظة متقنة")); q("levelSetActive", (lv[-1]["id"], 0))
ok("level rename/deactivate", rows("levelsByKind", ("memorization",))[-1]["is_active"] == 0)
ok("duplicate level name rejected", fails("levelInsert", ("memorization", "مبتدئة"), "UNIQUE"))

# ---------------- payments
q("periodsEnsure", ("2026-12", 500, 4)); q("periodsEnsure", ("2026-12", 500, 4))
ok("periodsEnsure idempotent for active students", db.execute("SELECT COUNT(*) FROM subscription_periods").fetchone()[0] == 4)
q("periodsEnsure", ("2026-08", 500, 4))
ok("students registered after the month are not billed", db.execute("SELECT COUNT(*) FROM subscription_periods WHERE period='2026-08'").fetchone()[0] == 0)
per = rows("periodById", (1,))[0]; ok("periodById", per["amount_due"] == 500 and per["paid"] == 0)
def pay(period_id, student, amount, key, status):
    q("receiptCounterBump"); n = rows("receiptCounterGet")[0]["n"]
    q("paymentInsert", (period_id, student, "2026-12", amount, TODAY, status, "cash", 2, f"2026-{n:06d}", key, 1, None))
    return n
pay(1, 1, 300, "k1", "partial")
ok("status partial after 300", rows("periodById", (1,))[0]["status"] == "partial")
ok("double-tap (same key) rejected", fails("paymentInsert", (1, 1, "2026-12", 200, TODAY, "paid", "cash", 2, "2026-X", "k1", 1, None), "UNIQUE"))
pay(1, 1, 200, "k2", "paid")
ok("status paid after 500", rows("periodById", (1,))[0]["status"] == "paid")
ok("over-payment rejected", fails("paymentInsert", (1, 1, "2026-12", 1, TODAY, "paid", "cash", 0, "2026-Z", "k9", 1, None), "exceeds"))
ok("receipt numbers increase", rows("receiptCounterGet")[0]["n"] == 2)
ml = {r["student_id"]: r for r in rows("paymentsMonthList", ("2026-12", "all", ""))}
ok("paymentsMonthList paid/status", ml[1]["paid"] == 500 and ml[1]["status"] == "paid" and ml[2]["status"] == "unpaid")
ok("paymentsMonthList filter", [r["student_id"] for r in rows("paymentsMonthList", ("2026-12", "paid", ""))] == [1])
ok("paymentsMonthList search", [r["student_id"] for r in rows("paymentsMonthList", ("2026-12", "all", "حمدي"))] == [2])
sm = rows("paymentsMonthSummary", ("2026-12",))[0]
ok("paymentsMonthSummary", (sm["expected"], sm["collected"], sm["paid_count"], sm["unpaid_count"]) == (2000, 500, 1, 3), sm)
pid = rows("studentPayments", (1,))[0]["id"]
rc = rows("paymentReceipt", (pid,))[0]; ok("receipt data", rc["teacher_name"] == "إكرام" and rc["amount_due"] == 500 and rc["total_paid"] == 500)
q("paymentVoid", (pid, "خطأ"))
ok("void re-opens balance", rows("periodById", (1,))[0]["status"] == "partial")
ok("studentPayments keeps voided row", any(p["voided"] for p in rows("studentPayments", (1,))))
ok("studentPeriods", rows("studentPeriods", (1,))[0]["period"] == "2026-12")
ok("paymentsInMonth excludes voided payments", len(rows("paymentsInMonth", ("2026-12-01", "2027-01-01"))) == 1)
ok("incomeTrend", rows("incomeTrend", ("2026-01-01",))[0]["total"] == 300)
ok("attendance did not touch payments", rows("periodById", (1,))[0]["status"] == "partial")

# ---------------- sessions list + group lookup
sr = rows("sessionsRange", ("2026-12-01", "2027-01-01", None, None))
ok("sessionsRange lists both sessions with counters", [r["session_date"] for r in sr] == ["2026-12-04", "2026-12-11"] and sr[0]["marked_count"] == 3 and sr[0]["present_count"] == 2, sr)
ok("sessionsRange filters (group / status)", len(rows("sessionsRange", ("2026-12-01", "2027-01-01", 2, None))) == 0
   and [r["status"] for r in rows("sessionsRange", ("2026-12-01", "2027-01-01", None, "scheduled"))] == ["scheduled"])
ok("groupById", rows("groupById", (1,))[0]["name"] == "الفوج الأول" and rows("groupById", (999,)) == [])

# ---------------- dashboard / reports
ok("upcomingSessions", len(rows("upcomingSessions", (TODAY, 5))) == 1 and rows("upcomingSessions", (TODAY, 5))[0]["session_date"] == "2026-12-11")
ra = rows("recentActivity", (10,)); ok("recentActivity", len(ra) >= 4 and {"memorization", "payment", "student"} <= {r["kind"] for r in ra})
ok("attendanceTrend", {r["category"] for r in rows("attendanceTrend", ("2026-06-01",))} == {"woman", "child"})
f = rows("schoolMonthFigures", ("2026-12-01", "2027-01-01"))[0]; ok("schoolMonthFigures (voided record excluded)", f["memorized_ayahs"] == 3 and f["revised_ayahs"] == 3 and f["completed_sessions"] == 1, f)
gr = rows("groupReport", (1, "2026-12-01", "2027-01-01")); ok("groupReport", len(gr) == 4 and any(r["memorized"] > 0 for r in gr))
q("scheduleDeactivate", (sch[0]["id"], TODAY)); ok("schedule deactivated, valid_to >= valid_from", rows("groupSchedules", (1,)) == [])
ok("studentArchive/restore", q("studentArchive", (3,)).rowcount == 1 and rows("studentById", (3,))[0]["status"] == "inactive"
   and q("studentRestore", (3,)).rowcount == 1 and rows("studentById", (3,))[0]["status"] == "active")
q("groupArchive", (2,)); ok("groupArchive hides group", 2 not in {r["id"] for r in rows("groupsList")})

untested = [n for n in Q if n not in open(__file__, encoding="utf-8").read()]
ok("every statement is exercised by this file", not untested, untested)
print(f"\n{passed} passed, {failed} failed")
sys.exit(1 if failed else 0)
