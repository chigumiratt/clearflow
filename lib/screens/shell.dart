import 'package:flutter/material.dart';

import '../widgets/common.dart';
import 'accounts.dart';
import 'activity.dart';
import 'home.dart';
import 'profile.dart';
import 'reports.dart';

/// Main app frame with the bottom navigation bar.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    // A collector's own login sees only their operation.
    final me = app.myCollector;
    void seeAll() => setState(() => _index = 1);
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          if (me == null) HomeScreen(onSeeAllActivity: seeAll) else CollectorHomeScreen(onSeeAllActivity: seeAll),
          const ActivityScreen(),
          if (me == null) const ReportsScreen() else StatementScreen(accountId: me),
          const ProfileScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        key: ValueKey(me),
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
          const NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Activity'),
          NavigationDestination(
              icon: const Icon(Icons.insights_outlined),
              selectedIcon: const Icon(Icons.insights),
              label: me == null ? 'Reports' : 'Statement'),
          const NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
