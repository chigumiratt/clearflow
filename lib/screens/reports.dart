import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import 'accounts.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key, this.standalone = false});

  /// True when pushed from Home (shows a back button) rather than shown as a tab.
  final bool standalone;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Daily summary', 'Movements and closing balances for a date', Icons.today_outlined, Brand.emerald, const DailySummaryScreen()),
      ('Account balances', 'Current balance or balance as of a date', Icons.account_balance_wallet_outlined, Brand.info, const BalancesScreen()),
      ('Statements', 'Funder, client and collector statements', Icons.description_outlined, Brand.purple, const AccountsScreen()),
      ('Checks & reconciliation', 'Exceptions and USD custody reconciliation', Icons.rule_rounded, Brand.warning, const ChecksScreen()),
      ('Acceptance test', 'Run the worked example from the design', Icons.verified_outlined, Brand.teal, const AcceptanceTestScreen()),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Reports'), automaticallyImplyLeading: standalone),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.45,
              children: [
                KpiCard(label: 'Gross trading profit', value: usd(app.expectedProfit()), icon: Icons.trending_up, color: Brand.emerald),
                KpiCard(label: 'Collector fees charged', value: usd(app.feesCharged(null)), icon: Icons.receipt_long_outlined, color: Brand.danger),
                KpiCard(label: 'Profit after fees', value: usd(app.profitAfterFees()), icon: Icons.savings_outlined, color: Brand.teal),
                KpiCard(label: 'Allocations', value: '${app.allocations.length}', icon: Icons.call_split_rounded, color: Brand.purple),
              ],
            ),
            const SectionTitle('Reports'),
            for (final (title, subtitle, icon, color, screen) in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: color.withValues(alpha: 0.13), child: Icon(icon, color: color)),
                    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(subtitle),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => go(context, screen),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Daily summary ─────────────────────────────

class DailySummaryScreen extends StatefulWidget {
  const DailySummaryScreen({super.key});

  @override
  State<DailySummaryScreen> createState() => _DailySummaryScreenState();
}

class _DailySummaryScreenState extends State<DailySummaryScreen> {
  DateTime _date = dayStart(DateTime.now());
  String _currency = 'ZAR';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Daily summary')),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final start = _date;
          final end = nextDay(_date);
          bool inDay(DateTime t) => !t.isBefore(start) && t.isBefore(end);
          double mv(double Function({DateTime? before}) f) => f(before: end) - f(before: start);

          final deps = app.deposits.where((d) => d.currency == _currency && inDay(d.ts));
          final allocs = app.allocations.where((a) => app.allocCurrency(a) == _currency && inDay(a.ts));
          final pays = app.payments.where((p) => inDay(p.ts));
          double sum(Iterable<double> xs) => xs.fold(0.0, (s, x) => s + x);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.event_outlined),
                    label: Text(fmtDate(_date)),
                    onPressed: () async {
                      final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2100));
                      if (d != null) setState(() => _date = dayStart(d));
                    },
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 130,
                  child: DropdownButtonFormField<String>(
                    initialValue: _currency,
                    isDense: true,
                    decoration: const InputDecoration(labelText: 'Currency', isDense: true),
                    items: [for (final c in app.currencies) DropdownMenuItem(value: c.code, child: Text(c.code))],
                    onChanged: (v) => setState(() => _currency = v ?? _currency),
                  ),
                ),
              ]),
              const SizedBox(height: 6),
              Text('Local day 00:00 to 24:00 (Africa/Harare).', style: TextStyle(fontSize: 12, color: mutedColor(context))),
              const SectionTitle('Movements for the day'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    InfoRow('Funding received', money(sum(deps.map((d) => d.amount)), _currency)),
                    InfoRow('USD obligation created', usd(sum(deps.map((d) => d.usdOwed)))),
                    InfoRow('Funding allocated', money(sum(allocs.map((a) => a.amount)), _currency)),
                    InfoRow('Customer USD due created', usd(sum(allocs.map((a) => a.usdDue)))),
                    InfoRow('Expected gross profit', usd(round2(sum(allocs.map(app.allocProfit))))),
                    const Divider(height: 20),
                    InfoRow('Customer payments to OWN', usd(sum(pays.where((p) => p.receiverId == null).map((p) => p.total)))),
                    InfoRow('Customer payments to collectors', usd(sum(pays.where((p) => p.receiverId != null).map((p) => p.total)))),
                    InfoRow('Collector handovers', usd(sum(app.handovers.where((h) => inDay(h.ts)).map((h) => h.usd)))),
                    InfoRow('Funder payments', usd(sum(app.funderPayments.where((p) => inDay(p.ts)).map((p) => p.usd)))),
                    InfoRow('Collector fees charged', usd(mv(({before}) => app.feesCharged(null, before: before)))),
                    InfoRow('Collector fees paid', usd(mv(({before}) => app.feesPaid(null, before: before)))),
                  ]),
                ),
              ),
              SectionTitle('Closing balances · ${fmtDate(_date)}'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    InfoRow('Your USD cash', usd(app.ownCash(before: end)), bold: true),
                    InfoRow('Customer debt', usd(app.totalCustomerDebt(before: end))),
                    InfoRow('Collector cash held', usd(app.totalCollectorHeld(before: end))),
                    InfoRow('Funder payable', usd(app.totalFunderPayable(before: end))),
                    InfoRow('Funder advances', usd(app.totalFunderAdvances(before: end))),
                    InfoRow('Unpaid collector fees', usd(app.feesUnpaid(null, before: end))),
                    InfoRow('Unallocated $_currency', money(app.unallocatedIn(_currency, before: end), _currency)),
                    const Divider(height: 20),
                    InfoRow('Expected trading profit', usd(app.expectedProfit(before: end))),
                    InfoRow('Expected profit after fees', usd(app.profitAfterFees(before: end)), bold: true, color: Brand.emerald),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Close day & record cash count'),
                onPressed: () => toast(context, 'Daily close with cash counts arrives with the backend.'),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ───────────────────────────── Balances ─────────────────────────────

class BalancesScreen extends StatefulWidget {
  const BalancesScreen({super.key});

  @override
  State<BalancesScreen> createState() => _BalancesScreenState();
}

class _BalancesScreenState extends State<BalancesScreen> {
  DateTime? _asOf;

  @override
  Widget build(BuildContext context) {
    final before = _asOf == null ? null : nextDay(_asOf!);
    return Scaffold(
      appBar: AppBar(title: Text(_asOf == null ? 'Current balances' : 'Balances as of date')),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Current balance')),
                ButtonSegment(value: true, label: Text('As of date')),
              ],
              selected: {_asOf != null},
              onSelectionChanged: (s) async {
                if (!s.first) return setState(() => _asOf = null);
                final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100));
                if (d != null) setState(() => _asOf = dayStart(d));
              },
            ),
            if (_asOf != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Including everything up to the end of ${fmtDate(_asOf!)}', style: TextStyle(color: mutedColor(context))),
              ),
            const SectionTitle('Own'),
            Card(child: ListTile(title: const Text('OWN USD cash'), trailing: Text(usd(app.ownCash(before: before)), style: const TextStyle(fontWeight: FontWeight.w700)))),
            for (final (title, type) in [('Funders', AccountType.funder), ('Customers', AccountType.customer), ('Collectors', AccountType.collector)]) ...[
              SectionTitle(title),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  for (final a in app.ofType(type, activeOnly: false))
                    ListTile(
                      dense: true,
                      title: Text(a.name),
                      subtitle: Text('${a.id} · opening ${usd(a.openingUsd)}'),
                      trailing: Text(usd(switch (type) {
                        AccountType.funder => app.funderBalance(a.id, before: before),
                        AccountType.customer => app.customerDebt(a.id, before: before),
                        AccountType.collector => app.collectorHeld(a.id, before: before),
                      }), style: const TextStyle(fontWeight: FontWeight.w700)),
                      onTap: () => go(context, StatementScreen(accountId: a.id)),
                    ),
                ]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Checks ─────────────────────────────

class ChecksScreen extends StatelessWidget {
  const ChecksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Checks & reconciliation')),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final checks = app.checks();
          final failing = checks.where((c) => !c.ok && !c.info).length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              Card(
                color: (failing == 0 ? Brand.emerald : Brand.danger).withValues(alpha: 0.12),
                child: ListTile(
                  leading: Icon(failing == 0 ? Icons.verified_rounded : Icons.error_outline_rounded,
                      color: failing == 0 ? Brand.emerald : Brand.danger, size: 32),
                  title: Text(failing == 0 ? 'All checks passed' : '$failing exception${failing == 1 ? '' : 's'} found',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Exceptions link back to the source transactions.'),
                ),
              ),
              const SizedBox(height: 12),
              for (final c in checks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: Icon(
                        c.info ? Icons.info_outline : (c.ok ? Icons.check_circle_outline : Icons.cancel_outlined),
                        color: c.info ? Brand.info : (c.ok ? Brand.emerald : Brand.danger),
                      ),
                      title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(c.detail),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ───────────────────────────── Acceptance test ─────────────────────────────

class AcceptanceTestScreen extends StatelessWidget {
  const AcceptanceTestScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final results = AppState.runAcceptanceTest();
    final passed = results.where((r) => (r.$2 - r.$3).abs() < 0.005).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Acceptance test')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          const Text(
            'ZAR 18,000 deposit at 18.00 → allocate ZAR 8,500 at 17.00 → customer pays USD 200 to OWN and USD 300 to a '
            'collector → collector hands over USD 250 → pay funder USD 400 → charge a USD 20 fee and pay USD 10.',
          ),
          const SizedBox(height: 12),
          Card(
            color: (passed == results.length ? Brand.emerald : Brand.danger).withValues(alpha: 0.12),
            child: ListTile(
              leading: Icon(passed == results.length ? Icons.verified_rounded : Icons.error_outline,
                  color: passed == results.length ? Brand.emerald : Brand.danger),
              title: Text('$passed of ${results.length} figures match', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              for (final (label, expected, actual) in results)
                ListTile(
                  dense: true,
                  leading: Icon(
                    (expected - actual).abs() < 0.005 ? Icons.check_circle : Icons.cancel,
                    color: (expected - actual).abs() < 0.005 ? Brand.emerald : Brand.danger,
                  ),
                  title: Text(label),
                  subtitle: Text('Expected ${usd(expected).replaceFirst('\$', '')}'),
                  trailing: Text(usd(actual).replaceFirst('\$', ''), style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
            ]),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            icon: const Icon(Icons.play_circle_outline),
            label: const Text('Load this example into the app'),
            onPressed: () {
              app.loadWorkedExample();
              toast(context, 'Worked example loaded. Browse the app to see each balance.');
            },
          ),
        ],
      ),
    );
  }
}
