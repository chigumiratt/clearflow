import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import 'collections.dart';
import 'deposits.dart';

class AllocationsScreen extends StatefulWidget {
  const AllocationsScreen({super.key});

  @override
  State<AllocationsScreen> createState() => _AllocationsScreenState();
}

class _AllocationsScreenState extends State<AllocationsScreen> {
  PayStatus? _status;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Allocations')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => go(context, const AllocationFormScreen()),
        icon: const Icon(Icons.add),
        label: const Text('New allocation'),
      ),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final items = app.allocations.reversed
              .where((a) => _status == null || app.allocStatus(a) == _status)
              .where((a) =>
                  _query.isEmpty ||
                  '${a.id} ${a.reference} ${a.depositId} ${app.nameOf(a.customerId)}'.toLowerCase().contains(_query))
              .toList();
          final outstanding = app.allocations.fold(0.0, (s, a) => s + app.allocOutstanding(a));
          return ListView(
            padding: const EdgeInsets.only(bottom: 90),
            children: [
              SummaryBanner(items: [
                ('Allocations', '${app.allocations.length}'),
                ('Outstanding', usd(outstanding)),
                ('Gross margin', usd(app.expectedProfit())),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: SearchField(hint: 'Search ID, reference or customer', onChanged: (v) => setState(() => _query = v.toLowerCase())),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  _chip('All', null),
                  for (final s in PayStatus.values) _chip(s.label, s),
                ]),
              ),
              if (items.isEmpty) const EmptyState('No allocations'),
              for (final a in items)
                Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: AllocationCard(a)),
            ],
          );
        },
      ),
    );
  }

  Widget _chip(String label, PayStatus? s) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(label: Text(label), selected: _status == s, onSelected: (_) => setState(() => _status = s)),
      );
}

class AllocationCard extends StatelessWidget {
  const AllocationCard(this.a, {super.key});
  final Allocation a;

  @override
  Widget build(BuildContext context) {
    final cur = app.allocCurrency(a);
    final paid = app.allocPaid(a);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => go(context, AllocationDetailScreen(allocationId: a.id)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(a.id, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              StatusChip(app.allocStatus(a)),
              const Spacer(),
              Text(fmtDate(a.ts), style: TextStyle(fontSize: 12, color: mutedColor(context))),
            ]),
            const SizedBox(height: 6),
            Text('${app.nameOf(a.customerId)} · from ${a.depositId}', style: TextStyle(color: mutedColor(context))),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(money(a.amount, cur), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text('@ ${rate(a.sellRate)} · margin ${usd(round2(app.allocProfit(a)))}',
                      style: TextStyle(fontSize: 12, color: mutedColor(context))),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(usd(a.usdDue), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                Text('paid ${usd(paid)}', style: TextStyle(fontSize: 12, color: mutedColor(context))),
              ]),
            ]),
          ]),
        ),
      ),
    );
  }
}

class AllocationDetailScreen extends StatelessWidget {
  const AllocationDetailScreen({super.key, required this.allocationId});
  final String allocationId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final a = app.allocation(allocationId)!;
        final d = app.deposit(a.depositId)!;
        final cur = d.currency;
        final out = app.allocOutstanding(a);
        final receipts = app.paymentLines(customerId: a.customerId).where((e) => e.$2.allocationId == a.id).toList();
        return Scaffold(
          appBar: AppBar(title: Text(a.id)),
          floatingActionButton: out > 0.005
              ? FloatingActionButton.extended(
                  onPressed: () => go(context, ReceiptFormScreen(customerId: a.customerId, allocationId: a.id)),
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Record payment'),
                )
              : null,
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    Row(children: [
                      Expanded(child: Text(app.nameOf(a.customerId), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                      StatusChip(app.allocStatus(a)),
                    ]),
                    const SizedBox(height: 8),
                    InfoRow('Transfer date', fmtDateTime(a.ts)),
                    InfoRow('Transfer reference', a.reference),
                    InfoRow('Amount given', money(a.amount, cur)),
                    InfoRow('Selling rate', '${rate(a.sellRate)} $cur/USD'),
                    const Divider(height: 20),
                    InfoRow('Customer USD due', usd(a.usdDue), bold: true),
                    InfoRow('USD paid', usd(app.allocPaid(a))),
                    InfoRow('USD outstanding', usd(out), bold: true, color: out > 0.005 ? Brand.danger : Brand.emerald),
                  ]),
                ),
              ),
              const SectionTitle('Source deposit & margin'),
              Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => go(context, DepositDetailScreen(depositId: d.id)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(children: [
                      InfoRow('Deposit', '${d.id} · ${app.nameOf(d.funderId)}'),
                      InfoRow('Buy rate', '${rate(d.buyRate)} $cur/USD'),
                      InfoRow('Funder cost', usd(round2(app.allocCost(a)))),
                      InfoRow('Expected gross profit', usd(round2(app.allocProfit(a))), bold: true, color: Brand.emerald),
                    ]),
                  ),
                ),
              ),
              SectionTitle('Payments received (${receipts.length})'),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  if (receipts.isEmpty) const EmptyState('No payments yet'),
                  for (final (p, l) in receipts)
                    ListTile(
                      leading: const Icon(Icons.payments_outlined, color: Brand.emerald),
                      title: Text('${l.lineId} · to ${app.nameOf(p.receiverId)}'),
                      subtitle: Text('${fmtDateTime(p.ts)} · ${p.reference}'),
                      trailing: Text(usd(l.usd), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                ]),
              ),
            ],
          ),
        );
      },
    );
  }
}

class AllocationFormScreen extends StatefulWidget {
  const AllocationFormScreen({super.key, this.depositId, this.customerId, this.amount});
  final String? depositId;
  final String? customerId;
  final double? amount;

  @override
  State<AllocationFormScreen> createState() => _AllocationFormScreenState();
}

class _AllocationFormScreenState extends State<AllocationFormScreen> {
  String? _deposit;
  String? _customer;
  DateTime _ts = DateTime.now();
  final _amount = TextEditingController();
  final _rate = TextEditingController();
  final _ref = TextEditingController();

  @override
  void initState() {
    super.initState();
    _deposit = widget.depositId;
    _customer = widget.customerId;
    if (widget.amount != null) _amount.text = widget.amount!.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final open = app.deposits.where((d) => app.depositRemaining(d) > 0.005).toList();
    final d = _deposit == null ? null : app.deposit(_deposit!);
    final remaining = d == null ? null : app.depositRemaining(d);
    final amount = parseAmount(_amount.text);
    final sell = parseAmount(_rate.text);
    final due = amount != null && sell != null && sell > 0 ? round2(amount / sell) : null;
    final cost = amount != null && d != null ? amount / d.buyRate : null;
    final over = amount != null && remaining != null && amount > remaining + 0.005;
    return FormScaffold(
      title: 'Allocate funding',
      idLabel: app.nextAllocationId,
      submitLabel: 'Post allocation',
      permission: Perm.recordFunding,
      onSubmit: _save,
      children: [
        DateTimeTile(label: 'Transfer date and time', value: _ts, onChanged: (v) => setState(() => _ts = v)),
        DropdownButtonFormField<String>(
          initialValue: open.any((x) => x.id == _deposit) ? _deposit : null,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Source deposit', helperText: 'One deposit and one selling rate per line.'),
          items: [
            for (final x in open)
              DropdownMenuItem(
                value: x.id,
                child: Text('${x.id} · ${app.nameOf(x.funderId)} · ${money(app.depositRemaining(x), x.currency)} left'),
              ),
          ],
          onChanged: (v) => setState(() => _deposit = v),
        ),
        if (d != null)
          Wrap(spacing: 8, runSpacing: 6, children: [
            Pill('Funder ${app.nameOf(d.funderId)}', Brand.info),
            Pill('Buy ${rate(d.buyRate)} ${d.currency}/USD', Brand.warning),
            Pill('Recipient ${app.nameOf(d.recipientId)}', Brand.purple),
          ]),
        accountPicker(label: 'Customer (agent or client)', items: app.customers, value: _customer, onChanged: (v) => setState(() => _customer = v)),
        textField(_ref, 'Transfer reference', icon: Icons.numbers, helper: 'Reuse the same reference when one transfer spans several lines.'),
        amountField(_amount, 'Amount given', suffix: d?.currency,
            helper: remaining == null ? null : 'Available: ${money(remaining, d!.currency)}', onChanged: (_) => setState(() {})),
        amountField(_rate, 'Selling rate', suffix: d == null ? 'per USD' : '${d.currency} per USD',
            helper: 'A lower rate means more USD due from the customer.', onChanged: (_) => setState(() {})),
        PreviewCard(
          title: 'Calculated',
          rows: [
            ('Customer USD due', due == null ? '—' : usd(due)),
            ('Funder cost of this allocation', cost == null ? '—' : usd(round2(cost))),
            ('Expected gross profit', due == null || cost == null ? '—' : usd(round2(due - cost))),
            ('Remaining on deposit after', remaining == null || amount == null ? '—' : money(remaining - amount, d!.currency)),
          ],
          warning: over ? 'This is more than the funding remaining on ${d!.id}.' : null,
        ),
      ],
    );
  }

  void _save() {
    final id = app.nextAllocationId;
    final err = app.addAllocation(Allocation(
      id: id,
      ts: _ts,
      reference: _ref.text.trim(),
      depositId: _deposit ?? '',
      customerId: _customer ?? '',
      amount: parseAmount(_amount.text) ?? 0,
      sellRate: parseAmount(_rate.text) ?? 0,
    ));
    if (err != null) return toast(context, err, error: true);
    final a = app.allocation(id)!;
    Navigator.pop(context);
    toast(context, '$id posted · ${app.nameOf(a.customerId)} owes ${usd(a.usdDue)}.');
  }
}
