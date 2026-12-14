import 'dart:math';

import 'package:drift/drift.dart';

import '../../core/constants/business_rules.dart';
import '../../core/security/pin_hasher.dart';
import '../../domain/enums.dart';
import '../database/app_database.dart';

/// Result of a PIN check.
class PinCheck {
  const PinCheck._({required this.ok, this.attemptsLeft, this.lockedFor});
  const PinCheck.success() : this._(ok: true);
  const PinCheck.wrong({required int attemptsLeft, Duration? lockedFor})
      : this._(ok: false, attemptsLeft: attemptsLeft, lockedFor: lockedFor);
  const PinCheck.locked(Duration lockedFor) : this._(ok: false, attemptsLeft: 0, lockedFor: lockedFor);

  final bool ok;
  final int? attemptsLeft;
  final Duration? lockedFor;
  bool get isLocked => lockedFor != null;
}

class TeachersRepository {
  TeachersRepository(this._db);
  final AppDatabase _db;

  SimpleSelectStatement<$TeachersTable, Teacher> get _activeTeachers =>
      _db.select(_db.teachers)..where((t) => t.isActive.equals(true) & t.deletedAt.isNull());

  /// The (single, for now) active teacher; null on first launch -> setup screen.
  Future<Teacher?> firstActiveTeacher() =>
      (_activeTeachers..orderBy([(t) => OrderingTerm.asc(t.id)])..limit(1)).getSingleOrNull();

  Future<Teacher?> byId(int id) => (_activeTeachers..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<Teacher> createTeacher({
    required String fullName,
    required String pin,
    UserRole role = UserRole.teacher,
    int iterations = PinHasher.defaultIterations, // lowered only by tests
  }) async {
    final salt = PinHasher.newSalt();
    final hash = await PinHasher.hash(pin, salt: salt, iterations: iterations);
    final id = await _db.into(_db.teachers).insert(TeachersCompanion.insert(
          fullName: fullName.trim(),
          pinHash: hash,
          pinSalt: PinHasher.toHex(salt),
          pinIterations: iterations,
          role: Value(role),
        ));
    return (_db.select(_db.teachers)..where((t) => t.id.equals(id))).getSingle();
  }

  Future<void> rename(int id, String fullName) => (_db.update(_db.teachers)..where((t) => t.id.equals(id)))
      .write(TeachersCompanion(fullName: Value(fullName.trim())));

  /// Verifies the PIN with a growing lock-out: every 5th consecutive failure locks the app for
  /// 30 s, 60 s, 120 s ... (max 15 min).
  Future<PinCheck> verifyPin(int teacherId, String pin) async {
    final teacher = await (_db.select(_db.teachers)..where((t) => t.id.equals(teacherId))).getSingle();
    final now = DateTime.now();
    final lockedUntil = teacher.lockedUntil;
    if (lockedUntil != null && lockedUntil.isAfter(now)) {
      return PinCheck.locked(lockedUntil.difference(now));
    }

    final ok = await PinHasher.verify(pin,
        hashHex: teacher.pinHash, saltHex: teacher.pinSalt, iterations: teacher.pinIterations);
    final update = _db.update(_db.teachers)..where((t) => t.id.equals(teacherId));

    if (ok) {
      await update.write(const TeachersCompanion(failedAttempts: Value(0), lockedUntil: Value(null)));
      return const PinCheck.success();
    }

    const perRound = BusinessRules.maxPinAttempts;
    final int failed = teacher.failedAttempts + 1;
    Duration? lock;
    if (failed % perRound == 0) {
      final round = failed ~/ perRound;
      lock = Duration(seconds: min(30 * (1 << (round - 1)), 900));
    }
    await update.write(TeachersCompanion(
      failedAttempts: Value(failed),
      lockedUntil: Value(lock == null ? null : now.add(lock)),
    ));
    return PinCheck.wrong(attemptsLeft: perRound - failed % perRound, lockedFor: lock);
  }
}
