import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/iso_date.dart';
import '../../core/widgets/async_body.dart';
import '../../core/widgets/date_field.dart';
import '../../core/widgets/select_field.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../../domain/enums.dart';
import '../../domain/validators.dart';
import '../quran/quran_pickers.dart';

/// Add (studentId == null) or edit a student.
class StudentFormPage extends ConsumerWidget {
  const StudentFormPage({super.key, this.studentId});
  final int? studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (studentId == null) return const _StudentForm(initial: null);
    final detail = ref.watch(studentDetailProvider(studentId!));
    return Scaffold(
      appBar: appBar('تعديل بيانات الطالبة'),
      body: AsyncBody<StudentDetail?>(
        value: detail,
        builder: (d) => d == null ? const Center(child: Text('الطالبة غير موجودة')) : _StudentForm(initial: d, embedded: true),
      ),
    );
  }
}

class _StudentForm extends ConsumerStatefulWidget {
  const _StudentForm({required this.initial, this.embedded = false});
  final StudentDetail? initial;
  final bool embedded;

  @override
  ConsumerState<_StudentForm> createState() => _StudentFormState();
}

class _StudentFormState extends ConsumerState<_StudentForm> {
  late final _first = TextEditingController(text: widget.initial?.firstName);
  late final _last = TextEditingController(text: widget.initial?.lastName);
  late final _phone = TextEditingController(text: widget.initial?.phone);
  late final _mother = TextEditingController(text: widget.initial?.motherPhone);
  late final _address = TextEditingController(text: widget.initial?.address);
  late final _notes = TextEditingController(text: widget.initial?.notes);
  late StudentCategory _category = widget.initial?.category ?? StudentCategory.woman;
  late String? _dob = widget.initial?.dateOfBirth;
  late String _registration = widget.initial?.registrationDate ?? IsoDate.fromDateTime(DateTime.now());
  late int? _groupId = widget.initial?.groupId;
  late int? _memLevel = widget.initial?.memorizationLevelId;
  late int? _revLevel = widget.initial?.revisionLevelId;
  late int? _surahId = widget.initial?.initialSurahId;
  late int? _ayah = widget.initial?.initialAyah;
  Map<String, String> _errors = {};
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_first, _last, _phone, _mother, _address, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  StudentInput _input() => StudentInput(
        firstName: _first.text,
        lastName: _last.text,
        category: _category,
        registrationDate: _registration,
        dateOfBirth: _dob,
        phone: _phone.text,
        motherPhone: _mother.text,
        address: _address.text,
        notes: _notes.text,
        groupId: _groupId,
        memorizationLevelId: _memLevel,
        revisionLevelId: _revLevel,
        initialSurahId: _surahId,
        initialAyah: _ayah,
      );

  Future<void> _save() async {
    final input = _input();
    final errors = input.validate(DateTime.now());
    // also check the ayah belongs to the surah
    final surahs = ref.read(surahsProvider).value ?? const <SurahInfo>[];
    if (_surahId != null && _ayah != null) {
      final s = surahs.where((x) => x.id == _surahId);
      if (s.isNotEmpty && (_ayah! < 1 || _ayah! > s.first.ayahCount)) errors['initialPosition'] = 'السورة فيها ${s.first.ayahCount} آية فقط';
    }
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;

    setState(() => _saving = true);
    final repo = ref.read(studentsRepositoryProvider);
    try {
      if (widget.initial == null) {
        await repo.create(input);
      } else {
        await repo.update(widget.initial!.id, input);
      }
      if (mounted) {
        showMessage(context, widget.initial == null ? 'تمت إضافة الطالبة بنجاح' : 'تم حفظ التعديلات');
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showMessage(context, arabicMessageFor(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(groupsProvider).value ?? const <GroupRow>[];
    final memLevels = (ref.watch(levelsProvider(LevelKind.memorization)).value ?? const <LevelItem>[]).where((l) => l.isActive || l.id == _memLevel);
    final revLevels = (ref.watch(levelsProvider(LevelKind.revision)).value ?? const <LevelItem>[]).where((l) => l.isActive || l.id == _revLevel);
    final surahs = ref.watch(surahsProvider).value ?? const <SurahInfo>[];
    final surah = surahs.where((s) => s.id == _surahId).isEmpty ? null : surahs.firstWhere((s) => s.id == _surahId);
    final isChild = _category == StudentCategory.child;

    final body = ListView(padding: const EdgeInsets.all(16), children: [
      SegmentedButton<StudentCategory>(
        segments: const [
          ButtonSegment(value: StudentCategory.woman, label: Text('النساء'), icon: Icon(Icons.woman_rounded)),
          ButtonSegment(value: StudentCategory.child, label: Text('الأطفال'), icon: Icon(Icons.child_care_rounded)),
        ],
        selected: {_category},
        onSelectionChanged: (s) => setState(() => _category = s.first),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _first,
        textInputAction: TextInputAction.next,
        decoration: AppTheme.input('الاسم *').copyWith(errorText: _errors['firstName']),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _last,
        textInputAction: TextInputAction.next,
        decoration: AppTheme.input('اللقب *').copyWith(errorText: _errors['lastName']),
      ),
      const SizedBox(height: 12),
      DateField(
        label: isChild ? 'تاريخ الميلاد *' : 'تاريخ الميلاد (اختياري)',
        value: _dob,
        allowClear: true,
        errorText: _errors['birthDate'],
        lastDate: DateTime.now(),
        initialPickDate: isChild ? DateTime(DateTime.now().year - 10, 1, 1) : DateTime(DateTime.now().year - 30, 1, 1),
        onChanged: (v) => setState(() => _dob = v),
      ),
      const SizedBox(height: 12),
      DateField(
        label: 'تاريخ التسجيل *',
        value: _registration,
        errorText: _errors['registrationDate'],
        lastDate: DateTime.now(),
        onChanged: (v) => setState(() => _registration = v ?? _registration),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        textDirection: TextDirection.ltr,
        decoration: AppTheme.input(isChild ? 'هاتف الطفلة (اختياري)' : 'رقم الهاتف').copyWith(errorText: _errors['phone']),
      ),
      if (isChild) ...[
        const SizedBox(height: 12),
        TextField(
          controller: _mother,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          decoration: AppTheme.input('هاتف الأم *').copyWith(errorText: _errors['motherPhone']),
        ),
      ],
      const SizedBox(height: 12),
      TextField(controller: _address, textInputAction: TextInputAction.next, decoration: AppTheme.input('العنوان (اختياري)')),
      const SizedBox(height: 12),
      SelectField<int>(
        label: 'الفوج',
        value: _groupId,
        allowClear: true,
        clearLabel: 'بدون فوج',
        options: [for (final g in groups) SelectOption(g.id, g.name)],
        onChanged: (v) => setState(() => _groupId = v),
      ),
      const SizedBox(height: 12),
      SelectField<int>(
        label: 'مستوى الحفظ',
        value: _memLevel,
        allowClear: true,
        options: [for (final l in memLevels) SelectOption(l.id, l.name)],
        onChanged: (v) => setState(() => _memLevel = v),
      ),
      const SizedBox(height: 12),
      SelectField<int>(
        label: 'مستوى المراجعة',
        value: _revLevel,
        allowClear: true,
        options: [for (final l in revLevels) SelectOption(l.id, l.name)],
        onChanged: (v) => setState(() => _revLevel = v),
      ),
      const SizedBox(height: 20),
      const Text('موضع الحفظ عند الانضمام (اختياري)', style: AppText.sectionTitle),
      const SizedBox(height: 4),
      const Text('إن كانت قد حفظت سابقاً فحدّدي آخر موضع وصلت إليه.', style: AppText.statLabel),
      const SizedBox(height: 10),
      SurahField(
        surahs: surahs,
        value: surah,
        errorText: _errors['initialPosition'],
        onChanged: (s) => setState(() {
          _surahId = s.id;
          _ayah ??= 1;
        }),
      ),
      if (_surahId != null) ...[
        const SizedBox(height: 10),
        AyahStepper(label: 'آخر آية', value: _ayah, max: surah?.ayahCount, onChanged: (v) => setState(() => _ayah = v)),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => setState(() {
              _surahId = null;
              _ayah = null;
            }),
            icon: const Icon(Icons.close_rounded),
            label: const Text('بدون موضع سابق'),
          ),
        ),
      ],
      const SizedBox(height: 12),
      TextField(controller: _notes, maxLines: 3, decoration: AppTheme.input('ملاحظات')),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: _saving
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
            : Text(widget.initial == null ? 'إضافة الطالبة' : 'حفظ التعديلات'),
      ),
      const SizedBox(height: 24),
    ]);

    if (widget.embedded) return body;
    return Scaffold(appBar: appBar('طالبة جديدة'), body: body);
  }
}
