import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/business_rules.dart';
import '../../core/l10n/strings.dart';
import '../../domain/validators_pin.dart';
import '../../core/theme/app_theme.dart';
import 'auth_controller.dart';
import 'auth_header.dart';

/// First launch: create the teacher account (name + PIN). No data ever leaves the device.
class SetupTeacherPage extends ConsumerStatefulWidget {
  const SetupTeacherPage({super.key});

  @override
  ConsumerState<SetupTeacherPage> createState() => _SetupTeacherPageState();
}

class _SetupTeacherPageState extends ConsumerState<SetupTeacherPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(text: 'إكرام'); // the school's first teacher; editable
  final _pin = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _pin.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _validatePin(String? v) {
    final pin = v ?? '';
    if (pin.length < BusinessRules.pinMinLength || pin.length > BusinessRules.pinMaxLength) {
      return S.pinInvalidLength;
    }
    if (PinRules.isTooWeak(pin)) return S.pinTooWeak;
    return null;
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate() || _busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(authControllerProvider.notifier).completeSetup(fullName: _name.text, pin: _pin.text);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(S.genericError)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(children: [
          const AuthHeader(subtitle: S.setupSubtitle),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text(S.setupTitle, style: AppText.pageTitle),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  decoration: AppTheme.input(S.teacherName),
                  validator: (v) => (v == null || v.trim().isEmpty) ? S.required : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _pin,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  maxLength: BusinessRules.pinMaxLength,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: AppTheme.input(S.pin, helper: S.pinRules).copyWith(counterText: ''),
                  validator: _validatePin,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _confirm,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: BusinessRules.pinMaxLength,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: AppTheme.input(S.pinConfirm).copyWith(counterText: ''),
                  validator: (v) => v != _pin.text ? S.pinMismatch : null,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                      : const Text(S.createAccount),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
