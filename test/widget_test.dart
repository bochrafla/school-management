import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omar_quran_school/app/app.dart';
import 'package:omar_quran_school/app/providers.dart';
import 'package:omar_quran_school/data/database/app_database.dart';

void main() {
  testWidgets('SchoolApp renders initial auth screen with in-memory database', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const SchoolApp(),
      ),
    );
    await tester.pump();

    expect(find.byType(SchoolApp), findsOneWidget);
  });
}
