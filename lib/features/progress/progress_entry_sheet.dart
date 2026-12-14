import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/iso_date.dart';
import '../../core/widgets/pill.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../../domain/enums.dart';
import '../../domain/quran_structure.dart';
import '../../domain/validators.dart';
import '../quran/quran_pickers.dart';

/// The teacher's fast workflow: pick a student, record new memorization and/or revision, save,
/// and jump straight to the next student who still needs recording (no navigating back and forth).
Future<void> showProgressEntry(BuildContext context, {required int sessionId, required String sessionDate, required int studentId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.ivory,
    builder: (_) => FractionallySizedBox(heightFactor: 0.92, child: _ProgressEntry(sessionId: sessionId, sessionDate: sessionDate, startStudentId: studentId)),
  );
}

class _ProgressEntry extends ConsumerStatefulWidget {
  const _ProgressEntry({required this.sessionId, required this.sessionDate, required this.startStudentId});
  final int sessionId;
  final String sessionDate;
  final int startStudentId;

  @override
  ConsumerState<_ProgressEntry> createState() => _ProgressEntryState();
}

class _ProgressEntryState extends ConsumerState<_ProgressEntry> {
  late int _studentId = widget.startStudentId;
  int? _loadedFor;
  bool _memorization = true;
  SurahInfo? _surah;
  int? _start, _end, _levelId;
  final _comments = TextEditingController();
  Map<String, String> _errors = {};
  bool _saving = false;

  @override
  void dispose() {
    _comments.dispose();
    super.dispose();
  }

  /// Pre-fills the surah and first ayah from where the student stopped (memorization only).
  Future<void> _loadStudent() async {
    final id = _studentId;
    final detail = await ref.read(studentDetailProvider(id).future);
    final surahs = await ref.read(surahsProvider.future);
    if (!mounted || _studentId != id) return;
    setState(() {
      _errors = {};
      _levelId = null;
      _comments.clear();
      _end = null;
      final pos = detail?.currentPosition;
      if (_memorization && pos != null) {
        final next = QuranStructure.next(pos.surahId, pos.ayah);
        _surah = surahs.firstWhere((s) => s.id == next.surahId);
        _start = next.ayah;
      } else {
        _surah = null;
        _start = null;
      }
    });
  }

  Future<void> _save({required bool advance}) async {
    final errors = <String, String>{};
    if (_surah == null) errors['surah'] = 'اختاري السورة';
    if (_surah != null) {
      final e = Validators.ayahRange(surahAyahCount: _surah!.ayahCount, start: _start, end: _end);
      if (e != null) errors['ayah'] = e;
    }
    if (_levelId == null) errors['level'] = 'اختاري التقييم';
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;

    final teacher = ref.read(currentTeacherProvider);
    if (teacher == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(progressRepositoryProvider).addRecord(
            memorization: _memorization,
            studentId: _studentId,
            sessionId: widget.sessionId,
            date: IsoDate.parse(widget.sessionDate),
            surahId: _surah!.id,
            startAyah: _start,
            endAyah: _end,
            evaluationLevelId: _levelId!,
            teacherId: teacher.id,
            comments: _comments.text,
          );
      if (!mounted) return;
      showMessage(context, _memorization ? 'تم تسجيل الحفظ' : 'تم تسجيل المراجعة');
      setState(() {
        _saving = false;
        _start = _end! < _surah!.ayahCount ? _end! + 1 : null; // continue right after what was just recorded
        _end = null;
        _levelId = null;
        _comments.clear();
      });
      if (advance) _goNext();
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showMessage(context, arabicMessageFor(e), error: true);
      }
    }
  }

  /// Moves to the next present student (after the current one, wrapping around) who has no record yet
  /// in this session. When nobody is left the sheet closes.
  void _goNext() {
    final List<RosterEntry> roster = ref.read(rosterProvider(widget.sessionId)).value ?? const <RosterEntry>[];
    final idx = roster.indexWhere((e) => e.studentId == _studentId);
    final List<RosterEntry> ordered = [...roster.skip(idx + 1), ...roster.take(idx < 0 ? 0 : idx)]; // everyone but the current student
    final pending = ordered.where((e) => e.attendance == AttendanceStatus.present && !e.isDone).toList();
    if (pending.isEmpty) {
      showMessage(context, 'اكتمل تسجيل جميع الطالبات الحاضرات');
      Navigator.pop(context);
      return;
    }
    setState(() => _studentId = pending.first.studentId);
  }

  @override
  Widget build(BuildContext context) {
    if (_loadedFor != _studentId) {
      _loadedFor = _studentId;
      Future.microtask(_loadStudent);
    }

    final roster = ref.watch(rosterProvider(widget.sessionId)).value ?? const <RosterEntry>[];
    final entry = roster.where((e) => e.studentId == _studentId).isEmpty ? null : roster.firstWhere((e) => e.studentId == _studentId);
    final presentIds = [for (final e in roster) if (e.attendance == AttendanceStatus.present) e.studentId];
    final surahs = ref.watch(surahsProvider).value ?? const <SurahInfo>[];
    final levels = (ref.watch(levelsProvider(_memorization ? LevelKind.memorization : LevelKind.revision)).value ?? const <LevelItem>[]).where((l) => l.isActive);
    final saved = ref.watch(sessionStudentProgressProvider((sessionId: widget.sessionId, studentId: _studentId))).value ?? const <SessionProgressItem>[];
    final detail = ref.watch(studentDetailProvider(_studentId)).value;
    final pos = detail?.currentPosition;
    final posSurah = pos == null || surahs.isEmpty ? null : surahs.firstWhere((s) => s.id == pos.surahId, orElse: () => surahs.first);

    String? juzText;
    if (_surah != null && _start != null && _start! >= 1 && _start! <= _surah!.ayahCount) {
      final a = QuranStructure.juzOf(_surah!.id, _start!);
      final b = (_end != null && _end! >= _start! && _end! <= _surah!.ayahCount) ? QuranStructure.juzOf(_surah!.id, _end!) : a;
      juzText = a == b ? 'الجزء $a' : 'الجزآن $a ← $b';
    }
    final total = presentIds.length;
    final position = presentIds.indexOf(_studentId) + 1;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 12),
      child: Column(children: [
        Expanded(
          child: ListView(children: [
            Row(children: [
              Expanded(child: Text(entry?.fullName ?? '…', style: AppText.pageTitle)),
              if (position > 0) Pill('$position / $total', color: AppColors.emerald),
            ]),
            if (posSurah != null) Text('آخر موضع حفظ: سورة ${posSurah.name} (${pos!.ayah})', style: AppText.statLabel),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('حفظ جديد'), icon: Icon(Icons.auto_stories_rounded)),
                ButtonSegment(value: false, label: Text('مراجعة'), icon: Icon(Icons.replay_rounded)),
              ],
              selected: {_memorization},
              onSelectionChanged: (s) => setState(() {
                _memorization = s.first;
                _loadedFor = null; // re-prefill for the chosen type
              }),
            ),
            const SizedBox(height: 14),
            SurahField(surahs: surahs, value: _surah, errorText: _errors['surah'], onChanged: (s) => setState(() {
              _surah = s;
              _start = 1;
              _end = null;
            })),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: AyahStepper(label: 'من آية', value: _start, max: _surah?.ayahCount, onChanged: (v) => setState(() => _start = v))),
              const SizedBox(width: 10),
              Expanded(child: AyahStepper(label: 'إلى آية', value: _end, max: _surah?.ayahCount, errorText: _errors['ayah'], onChanged: (v) => setState(() => _end = v))),
            ]),
            if (juzText != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(juzText, style: const TextStyle(color: AppColors.goldDeep, fontWeight: FontWeight.w700))),
            if (_start != null && _end != null && _end! >= _start!) Text('${_end! - _start! + 1} آية', style: AppText.statLabel),
            const SizedBox(height: 12),
            const Text('التقييم', style: AppText.sectionTitle),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final l in levels)
                ChoiceChip(
                  label: Text(l.name),
                  selected: _levelId == l.id,
                  onSelected: (_) => setState(() => _levelId = l.id),
                  selectedColor: AppColors.emerald,
                  labelStyle: TextStyle(color: _levelId == l.id ? AppColors.ivory : AppColors.ink, fontWeight: FontWeight.w600),
                  showCheckmark: false,
                ),
            ]),
            if (_errors['level'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_errors['level']!, style: const TextStyle(color: AppColors.danger))),
            const SizedBox(height: 12),
            TextField(controller: _comments, maxLines: 2, decoration: AppTheme.input('ملاحظات المعلمة (اختياري)')),
            if (saved.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('مسجَّل في هذه الحصة', style: AppText.sectionTitle),
              for (final r in saved)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(r.isMemorization ? Icons.auto_stories_rounded : Icons.replay_rounded, color: AppColors.emerald),
                  title: Text('${r.isMemorization ? 'حفظ' : 'مراجعة'}: ${r.range}'),
                  subtitle: Text('${r.ayahCount} آية · ${r.evaluation}'),
                  trailing: IconButton(
                    tooltip: 'إلغاء هذا التسجيل',
                    icon: const Icon(Icons.undo_rounded, color: AppColors.danger),
                    onPressed: () async {
                      final reason = await askReason(context, title: 'إلغاء التسجيل');
                      if (reason == null || !context.mounted) return;
                      await guarded(context, () => ref.read(progressRepositoryProvider).voidRecord(memorization: r.isMemorization, id: r.id, reason: reason));
                    },
                  ),
                ),
            ],
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              onPressed: _saving ? null : () => _save(advance: false),
              child: const Text('حفظ وإضافة أخرى'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: FilledButton(
              onPressed: _saving ? null : () => _save(advance: true),
              child: _saving ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : const Text('حفظ والتالية'),
            ),
          ),
        ]),
        TextButton(onPressed: _goNext, child: const Text('تخطي هذه الطالبة')),
      ]),
    );
  }
}
