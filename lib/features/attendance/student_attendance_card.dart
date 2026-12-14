import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_body.dart';
import '../../data/models.dart';
import '../../data/repositories/reports_repository.dart';

class StudentAttendanceCard extends ConsumerWidget {
  const StudentAttendanceCard({super.key, required this.studentId});
  final int studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final month = ref.watch(studentMonthAttendanceProvider((studentId: studentId, month: DateTime(now.year, now.month, 1))));
    final all = ref.watch(studentAttendanceProvider(studentId));
    return AppCard(
      child: AsyncBody<AttendanceCounts>(
        value: all,
        builder: (a) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _Stat('نسبة الحضور', ReportsRepository.pct(a.rate), AppColors.emerald),
            _Stat('حاضرة', '${a.present}', AppColors.success),
            _Stat('غير مبررة', '${a.absent}', AppColors.danger),
            _Stat('مبررة', '${a.excused}', AppColors.warning),
          ]),
          const Divider(height: 24),
          Text('هذا الشهر: ${month.value == null ? '…' : '${month.value!.absences} غياب من ${month.value!.total} حصة مسجَّلة'}', style: AppText.statLabel),
        ]),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.color);
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: AppText.statLabel, textAlign: TextAlign.center),
        ]),
      );
}
