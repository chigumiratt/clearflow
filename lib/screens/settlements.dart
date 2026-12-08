import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import 'accounts.dart';

class SettlementsScreen extends StatelessWidget {
  const SettlementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Settlements'),
          bottom: const TabBar(tabs: [Tab(text: 'Funder payments'), Tab(text: 'Collector fees')]),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _newSheet(context),
          icon: const Icon(Icons.add),
          label: const Text('Record'),
        ),
        body: ListenableBuilder(
          listenable: app,
          builder: (context, _) {
            final feed = app.feed();
            return TabBarView(children: [
              ListView(
                padding: const EdgeInsets.only(bottom: 90),
                children: [
                  SummaryBanner(items: [
                    ('Payable', usd(app.totalFunderPayable())),
                    ('Advances', usd(app.totalFunderAdvances())),
                    ('Own cash', usd(app.ownCash())),
                  ]),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(children: [
                      const SectionTitle('Funder balances'),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(children: [
                          for (final f in app.funders)
                            Builder(builder: (context) {
                              final (label, amount, color) = balanceOf(f);
                              return ListTile(
                                leading: const Icon(Icons.account_balance_outlined, color: Brand.warning),
                                title: Text(f.name),
                                subtitle: Text(label),
                                trailing: Text(usd(amount), style: TextStyle(fontWeight: FontWeight.w700, color: color)),
                                onTap: () => go(context, StatementScreen(accountId: f.id)),
                              );
                            }),
                        ]),
                      ),
                      const SectionTitle('Payment history'),
                      _card(feed.where((t) => t.type == TxType.funderPayment).toList(), 'No funder payments yet'),
                    ]),
                  ),
                ],
              ),
              ListView(
                padding: const EdgeInsets.only(bottom: 90),
                children: [
                  SummaryBanner(items: [
                    ('Charged', usd(app.feesCharged(null))),
                    ('Paid', usd(app.feesPaid(null))),
                    ('Unpaid', usd(app.feesUnpaid(null))),
                  ]),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(children: [
                      SectionTitle('By collector',
                          action: app.can(Perm.setFees) ? 'Set weekly fees' : 'Weekly fees',
                          onAction: () => go(context, const WeeklyFeesScreen())),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(children: [
                          for (final c in app.collectors)
                            ListTile(
                              leading: const Icon(Icons.person_pin_circle_outlined, color: Brand.info),
                              title: Text(c.name),
                              subtitle: Text('Agreed fee ${usd(c.weeklyFee)}/week'),
                              trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                                Text(usd(app.feesUnpaid(c.id)), style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text('unpaid', style: TextStyle(fontSize: 11.5, color: mutedColor(context))),
                              ]),
                              onTap: () => go(context, StatementScreen(accountId: c.id)),
                            ),
                        ]),
                      ),
                      const SectionTitle('Fee ledger'),
                      _card(feed.where((t) => t.type == TxType.feeCharge || t.type == TxType.feePayment).toList(), 'No fee entries yet'),
                    ]),
                  ),
                ],
              ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _card(List<TxItem> items, String empty) => Card(
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          if (items.isEmpty) EmptyState(empty),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(indent: 14, endIndent: 14),
            TxTile(items[i]),
          ],
        ]),
      );

  void _newSheet(BuildContext context) {
    void open(BuildContext sheet, Widget screen) {
      Navigator.pop(sheet);
      go(context, screen);
    }

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.north_east_rounded, color: Brand.warning),
            title: const Text('Pay a funder'),
            subtitle: const Text('Reduces your cash and the funder balance'),
            onTap: () => open(sheet, const FunderPaymentFormScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.receipt_long_outlined, color: Brand.danger),
            title: const Text('Charge weekly collector fee'),
            subtitle: const Text('One charge per collector per week'),
            onTap: () => open(sheet, const FeeFormScreen(kind: FeeKind.charge)),
          ),
          ListTile(
            leading: const Icon(Icons.price_check_rounded, color: Brand.emerald),
            title: const Text('Pay collector fee'),
            subtitle: const Text('Reduces your cash and unpaid fees'),
            onTap: () => open(sheet, const FeeFormScreen(kind: FeeKind.payment)),
          ),
          const SizedBox(height: 12),
        ]),
      ),
    );
  }
}

// ───────────────────────────── Funder payment ─────────────────────────────

class FunderPaymentFormScreen extends StatefulWidget {
  const FunderPaymentFormScreen({super.key, this.funderId});
  final String? funderId;

  @override
  State<FunderPaymentFormScreen> createState() => _FunderPaymentFormScreenState();
}

class _FunderPaymentFormScreenState extends State<FunderPaymentFormScreen> {
  String? _funder;
  DateTime _ts = DateTime.now();
  final _amount = TextEditingController();
  final _ref = TextEditingController();

  @override
  void initState() {
    super.initState();
    _funder = widget.funderId;
  }

  @override
  Widget build(BuildContext context) {
    final bal = _funder == null ? null : app.funderBalance(_funder!);
    final amount = parseAmount(_amount.text);
    final after = bal == null || amount == null ? null : bal - amount;
    return FormScaffold(
      title: 'Pay funder',
      idLabel: app.nextFunderPaymentId,
      submitLabel: 'Post payment',
      permission: Perm.settle,
      onSubmit: _save,
      children: [
        DateTimeTile(value: _ts, onChanged: (v) => setState(() => _ts = v)),
        accountPicker(label: 'Funder', items: app.funders, value: _funder, onChanged: (v) => setState(() => _funder = v)),
        amountField(_amount, 'USD amount paid', prefix: '\$ ',
            helper: bal == null ? null : (bal >= 0 ? 'You owe ${usd(bal)}' : 'Funder already has an advance of ${usd(-bal)}'),
            onChanged: (_) => setState(() {})),
        textField(_ref, 'Reference', icon: Icons.numbers),
        PreviewCard(
          title: 'After posting',
          rows: [
            ('Funder balance', after == null ? '—' : (after >= -0.005 ? '${usd(after)} payable' : '${usd(-after)} advance')),
            ('Your USD cash', amount == null ? '—' : usd(app.ownCash() - amount)),
          ],
          warning: after != null && after < -0.005 ? 'This payment is larger than the payable and will be recorded as an advance.' : null,
        ),
      ],
    );
  }

  void _save() {
    final id = app.nextFunderPaymentId;
    final err = app.addFunderPayment(FunderPayment(
      id: id,
      ts: _ts,
      funderId: _funder ?? '',
      usd: parseAmount(_amount.text) ?? 0,
      reference: _ref.text.trim(),
    ));
    if (err != null) return toast(context, err, error: true);
    Navigator.pop(context);
    toast(context, '$id posted.');
  }
}

// ───────────────────────────── Collector fee ─────────────────────────────

class FeeFormScreen extends StatefulWidget {
  const FeeFormScreen({super.key, required this.kind, this.collectorId});
  final FeeKind kind;
  final String? collectorId;

  @override
  State<FeeFormScreen> createState() => _FeeFormScreenState();
}

class _FeeFormScreenState extends State<FeeFormScreen> {
  late FeeKind _kind = widget.kind;
  String? _collector;
  DateTime _week = weekStart(DateTime.now());
  DateTime _ts = DateTime.now();
  final _amount = TextEditingController();
  final _ref = TextEditingController();

  @override
  void initState() {
    super.initState();
    _setCollector(widget.collectorId);
  }

  void _setCollector(String? id) {
    _collector = id;
    if (id == null) return;
    final v = _kind == FeeKind.charge ? app.weeklyFeeFor(id, _week) : app.feesUnpaid(id);
    _amount.text = v > 0 ? v.toStringAsFixed(2) : '';
  }

  @override
  Widget build(BuildContext context) {
    final charge = _kind == FeeKind.charge;
    final duplicate = charge &&
        _collector != null &&
        app.feeEntries.any((f) => f.kind == FeeKind.charge && f.collectorId == _collector && f.weekStart == _week);
    return FormScaffold(
      title: charge ? 'Charge collector fee' : 'Pay collector fee',
      idLabel: app.nextFeeId,
      submitLabel: charge ? 'Post charge' : 'Post payment',
      permission: Perm.settle,
      onSubmit: _save,
      children: [
        SegmentedButton<FeeKind>(
          segments: const [
            ButtonSegment(value: FeeKind.charge, label: Text('Charge'), icon: Icon(Icons.receipt_long_outlined)),
            ButtonSegment(value: FeeKind.payment, label: Text('Payment'), icon: Icon(Icons.price_check_rounded)),
          ],
          selected: {_kind},
          onSelectionChanged: (s) => setState(() {
            _kind = s.first;
            _setCollector(_collector);
          }),
        ),
        accountPicker(label: 'Collector', items: app.collectors, value: _collector, onChanged: (v) => setState(() => _setCollector(v))),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final d = await showDatePicker(context: context, initialDate: _week, firstDate: DateTime(2020), lastDate: DateTime(2100));
            if (d != null) {
              setState(() {
                _week = weekStart(d);
                _setCollector(_collector); // fee may differ for that week
              });
            }
          },
          child: InputDecorator(
            decoration: const InputDecoration(labelText: 'Week starting (Monday)', suffixIcon: Icon(Icons.date_range_outlined)),
            child: Text(fmtDate(_week)),
          ),
        ),
        if (!charge) DateTimeTile(label: 'Payment date and time', value: _ts, onChanged: (v) => setState(() => _ts = v)),
        amountField(_amount, charge ? 'Fee charged (USD)' : 'Amount paid (USD)', prefix: '\$ ',
            helper: charge ? 'Defaults to the agreed weekly fee. History keeps the amount charged.' : null),
        textField(_ref, 'Reference', icon: Icons.numbers),
        if (_collector != null)
          PreviewCard(
            title: 'Fee position',
            rows: [
              ('Charged to date', usd(app.feesCharged(_collector))),
              ('Paid to date', usd(app.feesPaid(_collector))),
              ('Unpaid', usd(app.feesUnpaid(_collector))),
            ],
            warning: duplicate ? 'A charge already exists for this collector and week.' : null,
          ),
      ],
    );
  }

  void _save() {
    final id = app.nextFeeId;
    final err = app.addFee(FeeEntry(
      id: id,
      collectorId: _collector ?? '',
      weekStart: _week,
      kind: _kind,
      ts: _kind == FeeKind.charge ? DateTime.now() : _ts,
      usd: parseAmount(_amount.text) ?? 0,
      reference: _ref.text.trim(),
    ));
    if (err != null) return toast(context, err, error: true);
    Navigator.pop(context);
    toast(context, '$id posted · unpaid fees for ${app.nameOf(_collector)}: ${usd(app.feesUnpaid(_collector))}.');
  }
}

// ───────────────────────────── Weekly fee rates (Admin) ─────────────────────────────

/// Admin view of every collector's agreed weekly fee, with change history.
class WeeklyFeesScreen extends StatelessWidget {
  const WeeklyFeesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final admin = app.can(Perm.setFees);
    return Scaffold(
      appBar: AppBar(title: const Text('Weekly fees')),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final history = [...app.feeRateChanges]..sort((a, b) => b.ts.compareTo(a.ts));
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              if (!admin)
                Card(
                  color: Brand.warning.withValues(alpha: 0.12),
                  child: const ListTile(
                    leading: Icon(Icons.lock_outline, color: Brand.warning),
                    title: Text('View only'),
                    subtitle: Text('Only an Admin can change weekly fees.'),
                  ),
                ),
              Text(
                'A new fee applies from the week you choose. Fees already charged keep their amount.',
                style: TextStyle(color: mutedColor(context)),
              ),
              const SectionTitle('Collectors'),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  if (app.collectors.isEmpty) const EmptyState('No collectors yet'),
                  for (var i = 0; i < app.collectors.length; i++) ...[
                    if (i > 0) const Divider(indent: 14, endIndent: 14),
                    Builder(builder: (context) {
                      final c = app.collectors[i];
                      final next = app.scheduledFee(c.id);
                      return ListTile(
                        leading: const Icon(Icons.person_pin_circle_outlined, color: Brand.info),
                        title: Text(c.name),
                        subtitle: Text(next == null
                            ? '${c.id} · unpaid fees ${usd(app.feesUnpaid(c.id))}'
                            : 'Changes to ${usd(next.usd)} from ${fmtDate(next.effectiveWeek)}'),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Text(usd(app.weeklyFeeFor(c.id, weekStart(DateTime.now()))),
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text('per week', style: TextStyle(fontSize: 11.5, color: mutedColor(context))),
                          ]),
                          if (admin) ...[
                            const SizedBox(width: 4),
                            const Icon(Icons.edit_outlined, size: 18),
                          ],
                        ]),
                        onTap: admin ? () => _edit(context, c) : null,
                      );
                    }),
                  ],
                ]),
              ),
              const SectionTitle('Change history'),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  if (history.isEmpty) const EmptyState('No fee changes yet', icon: Icons.history),
                  for (var i = 0; i < history.length; i++) ...[
                    if (i > 0) const Divider(indent: 14, endIndent: 14),
                    ListTile(
                      dense: true,
                      title: Text('${app.nameOf(history[i].collectorId)}: ${usd(history[i].previous)} → ${usd(history[i].usd)}'),
                      subtitle: Text([
                        'From week of ${fmtDate(history[i].effectiveWeek)}',
                        'by ${history[i].by} · ${fmtDateTime(history[i].ts)}',
                        if (history[i].note.isNotEmpty) history[i].note,
                      ].join('\n')),
                      isThreeLine: true,
                    ),
                  ],
                ]),
              ),
            ],
          );
        },
      ),
    );
  }

  void _edit(BuildContext context, Account c) {
    final thisWeek = weekStart(DateTime.now());
    final nextWeek = thisWeek.add(const Duration(days: 7));
    var week = nextWeek;
    final amount = TextEditingController(text: app.weeklyFeeFor(c.id, nextWeek).toStringAsFixed(2));
    final note = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(sheet).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Weekly fee · ${c.name}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Currently ${usd(app.weeklyFeeFor(c.id, thisWeek))} per week',
                style: TextStyle(color: mutedColor(sheet))),
            const SizedBox(height: 16),
            amountField(amount, 'New weekly fee (USD)', prefix: '\$ '),
            const SizedBox(height: 14),
            const Text('Applies from', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            SegmentedButton<DateTime>(
              segments: [
                ButtonSegment(value: thisWeek, label: Text('This week · ${fmtDate(thisWeek)}')),
                ButtonSegment(value: nextWeek, label: Text('Next week · ${fmtDate(nextWeek)}')),
              ],
              selected: {week},
              onSelectionChanged: (s) => setSheet(() => week = s.first),
            ),
            if (week == thisWeek && app.feeEntries.any((f) =>
                f.kind == FeeKind.charge && f.collectorId == c.id && f.weekStart == thisWeek))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('This week is already charged; that charge keeps its amount.',
                    style: TextStyle(color: Brand.warning, fontSize: 12.5)),
              ),
            const SizedBox(height: 14),
            textField(note, 'Reason (optional)', icon: Icons.notes),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                final err = app.setWeeklyFee(c.id, parseAmount(amount.text) ?? -1, week, note: note.text);
                if (err != null) return toast(sheet, err, error: true);
                Navigator.pop(sheet);
                toast(context, '${c.name}: ${usd(app.weeklyFeeFor(c.id, week))}/week from ${fmtDate(week)}.');
              },
              child: const Text('Save fee'),
            ),
          ]),
        ),
      ),
    );
  }
}
