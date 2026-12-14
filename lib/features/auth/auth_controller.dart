import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/teachers_repository.dart';

sealed class AuthState {
  const AuthState();
}

/// First launch: no teacher account yet.
class AuthNeedsSetup extends AuthState {
  const AuthNeedsSetup();
}

class AuthLocked extends AuthState {
  const AuthLocked(this.teacher);
  final Teacher teacher;
}

class AuthUnlocked extends AuthState {
  const AuthUnlocked(this.teacher);
  final Teacher teacher;
}

final authControllerProvider = AsyncNotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends AsyncNotifier<AuthState> {
  TeachersRepository get _repo => ref.read(teachersRepositoryProvider);

  @override
  Future<AuthState> build() async {
    final teacher = await _repo.firstActiveTeacher();
    return teacher == null ? const AuthNeedsSetup() : AuthLocked(teacher);
  }

  Future<void> completeSetup({required String fullName, required String pin}) async {
    final teacher = await _repo.createTeacher(fullName: fullName, pin: pin);
    state = AsyncData(AuthUnlocked(teacher));
  }

  Future<PinCheck> unlock(String pin) async {
    final current = state.value;
    if (current is! AuthLocked) return const PinCheck.wrong(attemptsLeft: 0);
    final result = await _repo.verifyPin(current.teacher.id, pin);
    if (result.ok) {
      final fresh = await _repo.byId(current.teacher.id);
      state = AsyncData(AuthUnlocked(fresh ?? current.teacher));
    }
    return result;
  }

  void lock() {
    final current = state.value;
    if (current is AuthUnlocked) state = AsyncData(AuthLocked(current.teacher));
  }

  Future<void> rename(String fullName) async {
    final current = state.value;
    if (current is! AuthUnlocked) return;
    await _repo.rename(current.teacher.id, fullName);
    final fresh = await _repo.byId(current.teacher.id);
    if (fresh != null) state = AsyncData(AuthUnlocked(fresh));
  }
}
