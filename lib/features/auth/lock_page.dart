import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/business_rules.dart';
import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../data/database/app_database.dart';
import 'auth_controller.dart';
import 'auth_header.dart';
import 'pin_pad.dart';

class LockPage extends ConsumerStatefulWidget {
  const LockPage({super.key, required this.teacher});
  final Teacher teacher;

  @override
  ConsumerState<LockPage> createState() => _LockPageState();
}

class _LockPageState extends ConsumerState<LockPage> {
  String _pin = '';
  String? _message;
  bool _busy = false;

  void _digit(String d) {
    if (_busy || _pin.length >= BusinessRules.pinMaxLength) return;
    setState(() {
      _pin += d;
      _message = null;
    });
  }

  void _back() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _submit() async {
    if (_busy || _pin.length < BusinessRules.pinMinLength) return;
    setState(() => _busy = true);
    final result = await ref.read(authControllerProvider.notifier).unlock(_pin);
    if (!mounted || result.ok) return; // on success AuthGate swaps this page out
    setState(() {
      _busy = false;
      _pin = '';
      _message = result.isLocked
          ? S.lockedFor(result.lockedFor!.inSeconds + 1)
          : '${S.wrongPin}. ${S.attemptsLeft(result.attemptsLeft ?? 0)}';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        AuthHeader(subtitle: S.welcome(widget.teacher.fullName)),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(children: [
              const Text(S.enterPin, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.emerald)),
              const SizedBox(height: 6),
              SizedBox(
                height: 44,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(_message ?? '',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600, height: 1.4)),
                ),
              ),
              PinPad(
                length: _pin.length,
                maxLength: BusinessRules.pinMaxLength,
                onDigit: _digit,
                onBackspace: _back,
                onSubmit: _submit,
                enabled: !_busy,
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
