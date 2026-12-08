import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'auth.dart';
import 'reports.dart';
import 'settlements.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile'), automaticallyImplyLeading: false),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Brand.emerald,
                  child: Text(app.user.initials,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(app.userName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    Text(app.userEmail, style: TextStyle(color: mutedColor(context))),
                    const SizedBox(height: 6),
                    Pill(app.role, Brand.emerald),
                  ]),
                ),
              ]),
            ),
          ),
          const SectionTitle('Permissions for your role'),
          Card(
            child: Column(children: [
              for (final p in Perm.values)
                // Collectors don't see anything about fees.
                if (!app.isCollector || (p != Perm.settle && p != Perm.setFees)) _Perm(p.label, app.can(p)),
            ]),
          ),
          const SectionTitle('Preferences'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              ValueListenableBuilder(
                valueListenable: app.themeMode,
                builder: (context, mode, _) => SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Dark mode'),
                  value: mode == ThemeMode.dark,
                  onChanged: (v) => app.themeMode.value = v ? ThemeMode.dark : ThemeMode.light,
                ),
              ),
              const ListTile(
                leading: Icon(Icons.public),
                title: Text('Reporting time zone'),
                trailing: Text('Africa/Harare'),
              ),
              const ListTile(
                leading: Icon(Icons.attach_money),
                title: Text('Reporting currency'),
                trailing: Text('USD'),
              ),
            ]),
          ),
          if (app.can(Perm.setFees)) ...[
            const SectionTitle('Administration'),
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: const Icon(Icons.price_change_outlined, color: Brand.warning),
                title: const Text('Collector weekly fees'),
                subtitle: const Text('Change the agreed fee per collector'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => go(context, const WeeklyFeesScreen()),
              ),
            ),
          ],
          const SectionTitle('Demo data'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.refresh),
                title: const Text('Reset demo data'),
                subtitle: const Text('A week of sample funding and collections'),
                onTap: () {
                  app.loadDemo();
                  toast(context, 'Demo data restored.');
                },
              ),
              ListTile(
                leading: const Icon(Icons.verified_outlined),
                title: const Text('Worked example'),
                subtitle: const Text('Acceptance test from the design'),
                onTap: () => go(context, const AcceptanceTestScreen()),
              ),
            ]),
          ),
          const SectionTitle('About'),
          const Card(
            child: ListTile(
              leading: ClearFlowLogo(size: 36),
              title: Text('ClearFlow Mobile v0.1.0'),
              subtitle: Text('Prototype · mock data · EiffelTech Digital Solutions'),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Brand.danger, minimumSize: const Size.fromHeight(48)),
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
            onPressed: () => Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const LoginScreen()),
              (_) => false,
            ),
          ),
        ],
      ),
    );
  }
}

class _Perm extends StatelessWidget {
  const _Perm(this.label, this.allowed);
  final String label;
  final bool allowed;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      title: Text(label),
      trailing: Icon(allowed ? Icons.check_circle : Icons.remove_circle_outline,
          color: allowed ? Brand.emerald : mutedColor(context)),
    );
  }
}
