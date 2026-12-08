import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import 'allocations.dart';

class DepositsScreen extends StatefulWidget {
  const DepositsScreen({super.key});

  @override
  State<DepositsScreen> createState() => _DepositsScreenState();
}

class _DepositsScreenState extends State<DepositsScreen> {
  String _query = '';
  bool _openOnly = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Deposits')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => go(context, const DepositFormScreen()),
        icon: const Icon(Icons.add),
        label: const Text('New deposit'),
      ),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final items = app.deposits.reversed
              .where((d) => !_openOnly || app.depositRemaining(d) > 0.005)
              .where((d) =>
                  _query.isEmpty ||
                  '${d.id} ${d.reference} ${app.nameOf(d.funderId)} ${app.nameOf(d.recipientId)}'.toLowerCase().contains(_query))
              .toList();
          return ListView(
            padding: const EdgeInsets.only(bottom: 90),
            children: [
              SummaryBanner(items: [
                for (final c in app.currencies.where((c) => app.receivedIn(c.code) > 0))
                  ('${c.code} unallocated', _short(app.unallocatedIn(c.code))),
                ('USD owed', _short(app.totalFunderPayable())),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: SearchField(hint: 'Search ID, reference or name', onChanged: (v) => setState(() => _query = v.toLowerCase())),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  FilterChip(
                    label: const Text('With funding remaining'),
                    selected: _openOnly,
                    onSelected: (v) => setState(() => _openOnly = v),
                  ),
                ]),
              ),
              if (items.isEmpty) const EmptyState('No deposits'),
              for (final d in items)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: DepositCard(d),
                ),
            ],
          );
        },
      ),
    );
  }

  String _short(double v) => v.abs() >= 100000 ? '${(v / 1000).toStringAsFixed(0)}k' : _group(v);
  String _group(double v) => money(v, '').trim();
}

class DepositCard extends StatelessWidget {
  const DepositCard(this.d, {super.key});
  final Deposit d;

  @override
  Widget build(BuildContext context) {
    final remaining = app.depositRemaining(d);
    final used = (d.amount - remaining) / d.amount;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => go(context, DepositDetailScreen(depositId: d.id)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(d.id, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              if (d.recipientId != null) const Pill('Direct to customer', Brand.purple),
              const Spacer(),
              Text(fmtDate(d.ts), style: TextStyle(fontSize: 12, color: mutedColor(context))),
            ]),
            const SizedBox(height: 6),
            Text('${app.nameOf(d.funderId)} → ${app.nameOf(d.recipientId)}', style: TextStyle(color: mutedColor(context))),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: Text(money(d.amount, d.currency), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(usd(d.usdOwed), style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.warning)),
                Text('@ ${rate(d.buyRate)}', style: TextStyle(fontSize: 12, color: mutedColor(context))),
              ]),
            ]),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: used.clamp(0, 1).toDouble(),
                minHeight: 7,
                color: Brand.emerald,
                backgroundColor: Brand.emerald.withValues(alpha: 0.15),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              remaining > 0.005 ? '${money(remaining, d.currency)} remaining' : 'Fully allocated',
              style: TextStyle(fontSize: 12, color: mutedColor(context)),
            ),
          ]),
        ),
      ),
    );
  }
}

class DepositDetailScreen extends StatelessWidget {
  const DepositDetailScreen({super.key, required this.depositId});
  final String depositId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final d = app.deposit(depositId)!;
        final remaining = app.depositRemaining(d);
        final allocs = app.allocationsOf(d);
        return Scaffold(
          appBar: AppBar(title: Text(d.id)),
          floatingActionButton: remaining > 0.005
              ? FloatingActionButton.extended(
                  onPressed: () => go(context, AllocationFormScreen(depositId: d.id, customerId: d.recipientId)),
                  icon: const Icon(Icons.call_split_rounded),
                  label: const Text('Allocate'),
                )
              : null,
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    InfoRow('Date and time', fmtDateTime(d.ts)),
                    InfoRow('Funder', app.nameOf(d.funderId)),
                    InfoRow('Actual recipient', app.nameOf(d.recipientId)),
                    InfoRow('Bank reference', d.reference),
                    InfoRow('Funding amount', money(d.amount, d.currency)),
                    InfoRow('Buy rate', '${rate(d.buyRate)} ${d.currency}/USD'),
                    const Divider(height: 20),
                    InfoRow('USD owed to funder', usd(d.usdOwed), bold: true, color: Brand.warning),
                    InfoRow('Allocated', money(d.amount - remaining, d.currency)),
                    InfoRow('Funding remaining', money(remaining, d.currency), bold: true, color: Brand.emerald),
                  ]),
                ),
              ),
              SectionTitle('Allocations (${allocs.length})'),
              if (allocs.isEmpty) const Card(child: EmptyState('Not allocated yet')),
              for (final a in allocs)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: AllocationCard(a)),
            ],
          ),
        );
      },
    );
  }
}

class DepositFormScreen extends StatefulWidget {
  const DepositFormScreen({super.key});

  @override
  State<DepositFormScreen> createState() => _DepositFormScreenState();
}

class _DepositFormScreenState extends State<DepositFormScreen> {
  String? _funder;
  String _recipient = kOwn;
  String _currency = 'ZAR';
  DateTime _ts = DateTime.now();
  final _amount = TextEditingController();
  final _rate = TextEditingController();
  final _ref = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final amount = parseAmount(_amount.text);
    final r = parseAmount(_rate.text);
    final owed = amount != null && r != null && r > 0 ? round2(amount / r) : null;
    return FormScaffold(
      title: 'Record funder deposit',
      idLabel: app.nextDepositId,
      submitLabel: 'Post deposit',
      permission: Perm.recordFunding,
      onSubmit: _save,
      children: [
        DateTimeTile(value: _ts, onChanged: (v) => setState(() => _ts = v)),
        accountPicker(label: 'Funder', items: app.funders, value: _funder, onChanged: (v) => setState(() => _funder = v)),
        accountPicker(
          label: 'Who received the funding?',
          items: app.customers,
          value: _recipient,
          includeOwn: true,
          helper: 'Choose a customer for a direct deposit to an agent or client.',
          onChanged: (v) => setState(() => _recipient = v ?? kOwn),
        ),
        textField(_ref, 'Bank reference', icon: Icons.numbers),
        DropdownButtonFormField<String>(
          initialValue: _currency,
          decoration: const InputDecoration(labelText: 'Funding currency'),
          items: [for (final c in app.currencies) DropdownMenuItem(value: c.code, child: Text(c.code))],
          onChanged: (v) => setState(() => _currency = v ?? _currency),
        ),
        amountField(_amount, 'Funding amount', suffix: _currency, onChanged: (_) => setState(() {})),
        amountField(_rate, 'Buy rate', suffix: '$_currency per USD',
            helper: 'e.g. 18.00 means $_currency 18,000 creates USD 1,000 payable', onChanged: (_) => setState(() {})),
        PreviewCard(title: 'Calculated', rows: [
          ('USD owed to funder', owed == null ? '—' : usd(owed)),
          ('Funding available to allocate', amount == null ? '—' : money(amount, _currency)),
        ]),
      ],
    );
  }

  void _save() {
    final amount = parseAmount(_amount.text) ?? 0;
    final r = parseAmount(_rate.text) ?? 0;
    final id = app.nextDepositId;
    final recipient = _recipient == kOwn ? null : _recipient;
    final err = app.addDeposit(Deposit(
      id: id,
      ts: _ts,
      funderId: _funder ?? '',
      recipientId: recipient,
      reference: _ref.text.trim(),
      currency: _currency,
      amount: amount,
      buyRate: r,
    ));
    if (err != null) return toast(context, err, error: true);
    if (recipient != null) {
      // Direct deposit: the allocation to the same customer creates their debt.
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => AllocationFormScreen(depositId: id, customerId: recipient, amount: amount),
      ));
      toast(context, '$id posted. Now allocate it to ${app.nameOf(recipient)} to record their debt.');
    } else {
      Navigator.pop(context);
      toast(context, '$id posted · ${usd(round2(amount / r))} owed to ${app.nameOf(_funder)}.');
    }
  }
}
