import 'package:flutter/material.dart';

import '../../core/l10n/strings.dart';
import '../dashboard/dashboard_page.dart';
import '../more/more_page.dart';
import '../progress/progress_page.dart';
import '../sessions/sessions_page.dart';
import '../students/students_page.dart';

/// Bottom navigation for the most-used sections; the rest live under "المزيد".
/// "الحفظ والمراجعة" is shortened to "الحفظ" in the bar (five labels do not fit a 360dp phone);
/// its page title is the full name.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _pages = <Widget>[DashboardPage(), StudentsPage(), SessionsPage(), ProgressPage(), MorePage()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack keeps each tab's state (scroll position, half-typed forms) when switching.
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: S.navHome),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups_rounded), label: S.navStudents),
          NavigationDestination(icon: Icon(Icons.event_note_outlined), selectedIcon: Icon(Icons.event_note_rounded), label: S.navSessions),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book_rounded), label: S.navProgressShort, tooltip: S.navProgress),
          NavigationDestination(icon: Icon(Icons.apps_outlined), selectedIcon: Icon(Icons.apps_rounded), label: S.navMore),
        ],
      ),
    );
  }
}
