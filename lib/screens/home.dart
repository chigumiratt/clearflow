import 'package:flutter/material.dart';

import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import 'accounts.dart';
import 'allocations.dart';
import 'collections.dart';
import 'deposits.dart';
import 'reports.dart';
import 'settlements.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onSeeAllActivity});
  final VoidCallback onSeeAllActivity;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final exceptions = app.checks().where((c) => !c.ok && !c.info).length;
        final recent = app.feed().take(5).toList();
        return Scaffold(
          appBar: AppBar(
            title: const Row(children: [ClearFlowLogo(size: 30), SizedBox(width: 10), Text('ClearFlow')]),
            actions: [
              IconButton(
                tooltip: 'Checks',
                icon: Badge(
                  isLabelVisible: exceptions > 0,
                  label: Text('$exceptions'),
                  child: const Icon(Icons.notifications_outlined),
                ),
                onPressed: () => go(context, const ChecksScreen()),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              Text('Welcome, ${app.userName}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              Text('${app.role} · ${fmtDate(DateTime.now())}', style: TextStyle(color: mutedColor(context))),
              const SizedBox(height: 16),
              _CashHero(),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.45,
                children: [
                  KpiCard(
                    label: 'Customer debt',
                    value: usd(app.totalCustomerDebt()),
                    icon: Icons.groups_2_outlined,
                    color: Brand.danger,
                    caption: 'Owed by agents & clients',
                    onTap: () => go(context, const AccountsScreen(initialTab: 1)),
                  ),
                  KpiCard(
                    label: 'Funder payable',
                    value: usd(app.totalFunderPayable()),
                    icon: Icons.account_balance_outlined,
                    color: Brand.warning,
                    caption: app.totalFunderAdvances() > 0 ? 'Advances ${usd(app.totalFunderAdvances())}' : 'Owed to funders',
                    onTap: () => go(context, const AccountsScreen(initialTab: 0)),
                  ),
                  KpiCard(
                    label: 'Collector cash',
                    value: usd(app.totalCollectorHeld()),
                    icon: Icons.person_pin_circle_outlined,
                    color: Brand.info,
                    caption: 'Awaiting handover',
                    onTap: () => go(context, const AccountsScreen(initialTab: 2)),
                  ),
                  KpiCard(
                    label: 'Expected profit',
                    value: usd(app.profitAfterFees()),
                    icon: Icons.trending_up_rounded,
                    color: Brand.emerald,
                    caption: 'After collector fees',
                    onTap: () => go(context, const DailySummaryScreen()),
                  ),
                ],
              ),
              const SectionTitle('Quick actions'),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.92,
                children: const [
                  _Module('Accounts', 'Manage accounts', Icons.people_alt_outlined, Brand.teal, AccountsScreen()),
                  _Module('Deposits', 'Receive funding', Icons.account_balance_outlined, Brand.info, DepositsScreen()),
                  _Module('Allocations', 'Distribute funds', Icons.call_split_rounded, Brand.purple, AllocationsScreen()),
                  _Module('Collections', 'Receive payments', Icons.payments_outlined, Brand.emerald, CollectionsScreen()),
                  _Module('Settlements', 'Manage obligations', Icons.handshake_outlined, Brand.warning, SettlementsScreen()),
                  _Module('Reports', 'Financial insights', Icons.insights_outlined, Brand.midnight, ReportsScreen(standalone: true)),
                ],
              ),
              SectionTitle('Recent activity', action: 'See all', onAction: onSeeAllActivity),
              Card(
                clipBehavior: Clip.antiAlias,
                child: recent.isEmpty
                    ? const EmptyState('No transactions yet')
                    : Column(children: [
                        for (var i = 0; i < recent.length; i++) ...[
                          if (i > 0) const Divider(indent: 14, endIndent: 14),
                          TxTile(recent[i]),
                        ],
                      ]),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CashHero extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Brand.teal, Color(0xFF12706A), Brand.emerald],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [
            Icon(Icons.account_balance_wallet_outlined, color: Colors.white70, size: 18),
            SizedBox(width: 6),
            Text('Available USD cash', style: TextStyle(color: Colors.white70)),
          ]),
          const SizedBox(height: 8),
          FittedBox(
            child: Text(usd(app.ownCash()),
                style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 14),
          Row(children: [
            _heroStat('Unpaid fees', usd(app.feesUnpaid(null))),
            _heroStat('Gross margin', usd(app.expectedProfit())),
            _heroStat('Open deposits', '${app.deposits.where((d) => app.depositRemaining(d) > 0.005).length}'),
          ]),
        ],
      ),
    );
  }

  Widget _heroStat(String label, String value) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11.5)),
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ]),
      );
}

class _Module extends StatelessWidget {
  const _Module(this.title, this.subtitle, this.icon, this.color, this.screen);
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Widget screen;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).brightness == Brightness.dark && color == Brand.midnight ? Colors.white70 : color;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => go(context, screen),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            CircleAvatar(radius: 22, backgroundColor: c.withValues(alpha: 0.13), child: Icon(icon, color: c)),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            Text(subtitle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: mutedColor(context))),
          ]),
        ),
      ),
    );
  }
}

/// Dashboard for a collector's own login: only their collections and handovers.
class CollectorHomeScreen extends StatelessWidget {
  const CollectorHomeScreen({super.key, required this.onSeeAllActivity});
  final VoidCallback onSeeAllActivity;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final me = app.myCollector!;
        final today = dayStart(DateTime.now());
        final week = weekStart(DateTime.now());
        final weekPayments = app.collectedBy(me, from: week).toList();
        final customers = weekPayments.map((p) => p.customerId).toSet().length;
        final recent = app.visibleFeed().take(5).toList();
        return Scaffold(
          appBar: AppBar(
            title: const Row(children: [ClearFlowLogo(size: 30), SizedBox(width: 10), Text('ClearFlow')]),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              Text('Welcome, ${app.userName}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              Text('Collector $me · ${fmtDate(DateTime.now())}', style: TextStyle(color: mutedColor(context))),
              const SizedBox(height: 16),
              _HeroCard(
                label: 'Cash I hold',
                icon: Icons.account_balance_wallet_outlined,
                value: usd(app.collectorHeld(me)),
                stats: [
                  ('Collected all time', usd(app.collectedTotal(me))),
                  ('Handed over', usd(app.handedOverTotal(me))),
                  ('Payments taken', '${app.collectedBy(me).length}'),
                ],
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.45,
                children: [
                  KpiCard(
                    label: 'Collected today',
                    value: usd(app.collectedTotal(me, from: today)),
                    icon: Icons.today_outlined,
                    color: Brand.emerald,
                    caption: _count(app.collectedBy(me, from: today).length, 'payment'),
                  ),
                  KpiCard(
                    label: 'Collected this week',
                    value: usd(weekPayments.fold(0.0, (s, p) => s + p.total)),
                    icon: Icons.payments_outlined,
                    color: Brand.info,
                    caption: '$customers customer${customers == 1 ? '' : 's'} since ${fmtDate(week)}',
                  ),
                  KpiCard(
                    label: 'Handed over this week',
                    value: usd(app.handedOverTotal(me, from: week)),
                    icon: Icons.move_down_rounded,
                    color: Brand.purple,
                    caption: _count(app.handedOverBy(me, from: week).length, 'handover'),
                  ),
                  KpiCard(
                    label: 'Awaiting handover',
                    value: usd(app.collectorHeld(me)),
                    icon: Icons.account_balance_wallet_outlined,
                    color: Brand.warning,
                    caption: 'Hand over to the office',
                    onTap: () => go(context, const HandoverFormScreen()),
                  ),
                ],
              ),
              const SectionTitle('Quick actions'),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.92,
                children: [
                  const _Module('Collect', 'Customer payment', Icons.add_card_outlined, Brand.emerald, ReceiptFormScreen()),
                  const _Module('Hand over', 'Cash to office', Icons.move_down_rounded, Brand.info, HandoverFormScreen()),
                  const _Module('My collections', 'Payments & handovers', Icons.payments_outlined, Brand.purple, CollectionsScreen()),
                ],
              ),
              SectionTitle('My recent activity', action: 'See all', onAction: onSeeAllActivity),
              Card(
                clipBehavior: Clip.antiAlias,
                child: recent.isEmpty
                    ? const EmptyState('No collections yet')
                    : Column(children: [
                        for (var i = 0; i < recent.length; i++) ...[
                          if (i > 0) const Divider(indent: 14, endIndent: 14),
                          TxTile(recent[i]),
                        ],
                      ]),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.label, required this.icon, required this.value, required this.stats});
  final String label;
  final IconData icon;
  final String value;
  final List<(String, String)> stats;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Brand.teal, Color(0xFF12706A), Brand.emerald],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: Colors.white70, size: 18),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: Colors.white70)),
        ]),
        const SizedBox(height: 8),
        FittedBox(
          child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 14),
        Row(children: [
          for (final (l, v) in stats)
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l, style: const TextStyle(color: Colors.white60, fontSize: 11.5)),
                Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ]),
            ),
        ]),
      ]),
    );
  }
}

String _count(int n, String word) => '$n $word${n == 1 ? '' : 's'}';
