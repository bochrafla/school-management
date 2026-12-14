import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/business_rules.dart';
import '../../core/l10n/strings.dart';
import '../../core/widgets/school_logo.dart';
import '../shell/home_shell.dart';
import 'auth_controller.dart';
import 'lock_page.dart';
import 'setup_teacher_page.dart';

/// Chooses the screen from the auth state and re-locks the app after it spent more than
/// [BusinessRules.autoLockAfter] in the background (student data is personal).
class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({super.key});

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> with WidgetsBindingObserver {
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _backgroundedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final since = _backgroundedAt;
      _backgroundedAt = null;
      if (since != null && DateTime.now().difference(since) > BusinessRules.autoLockAfter) {
        ref.read(authControllerProvider.notifier).lock();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    return auth.when(
      loading: () => const Scaffold(body: Center(child: SchoolLogo(size: 96))),
      error: (_, _) => const Scaffold(body: Center(child: Padding(padding: EdgeInsets.all(24), child: Text(S.genericError)))),
      data: (state) => switch (state) {
        AuthNeedsSetup() => const SetupTeacherPage(),
        AuthLocked(:final teacher) => LockPage(teacher: teacher),
        AuthUnlocked() => const HomeShell(),
      },
    );
  }
}
