import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';

class CollectionsScreen extends StatelessWidget {
  const CollectionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Collections'),
          bottom: const TabBar(tabs: [Tab(text: 'Customer payments'), Tab(text: 'Handovers')]),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _newSheet(context),
          icon: const Icon(Icons.add),
          label: const Text('Record'),
        ),
        body: ListenableBuilder(
          listenable: app,
          builder: (context, _) {
            final feed = app.visibleFeed();
            final me = app.myCollector;
            final week = weekStart(DateTime.now());
            return Column(children: [
              SummaryBanner(
                items: me == null
                    ? [
                        ('Customer debt', usd(app.totalCustomerDebt())),
                        ('Collectors hold', usd(app.totalCollectorHeld())),
                        ('Own cash', usd(app.ownCash())),
                      ]
                    : [
                        ('I hold', usd(app.collectorHeld(me))),
                        ('Collected this week', usd(app.collectedTotal(me, from: week))),
                        ('Handed over this week', usd(app.handedOverTotal(me, from: week))),
                      ],
              ),
              Expanded(
                child: TabBarView(children: [
                  _list(feed.where((t) => t.type == TxType.receipt).toList(), 'No customer payments yet'),
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                    children: [
                      SectionTitle(me == null ? 'Cash held by collectors' : 'Cash I hold'),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(children: [
                          for (final c in app.collectors.where((c) => me == null || c.id == me))
                            ListTile(
                              leading: const Icon(Icons.person_pin_circle_outlined, color: Brand.info),
                              title: Text(c.name),
                              subtitle: Text(c.id),
                              trailing: Text(usd(app.collectorHeld(c.id)), style: const TextStyle(fontWeight: FontWeight.w700)),
                              onTap: () => go(context, HandoverFormScreen(collectorId: c.id)),
                            ),
                        ]),
                      ),
                      const SectionTitle('Handover history'),
                      _card(feed.where((t) => t.type == TxType.handover).toList(), 'No handovers yet'),
                    ],
                  ),
                ]),
              ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _list(List<TxItem> items, String empty) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        children: [_card(items, empty)],
      );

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
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.payments_outlined, color: Brand.emerald),
            title: const Text('Customer payment'),
            subtitle: Text(app.isCollector ? 'A customer pays you' : 'A customer pays you or a collector'),
            onTap: () {
              Navigator.pop(sheet);
              go(context, const ReceiptFormScreen());
            },
          ),
          ListTile(
            leading: const Icon(Icons.move_down_rounded, color: Brand.info),
            title: const Text('Collector handover'),
            subtitle: Text(app.isCollector ? 'You hand USD over to the office' : 'A collector hands USD over to you'),
            onTap: () {
              Navigator.pop(sheet);
              go(context, const HandoverFormScreen());
            },
          ),
          const SizedBox(height: 12),
        ]),
      ),
    );
  }
}

// ───────────────────────────── Customer payment ─────────────────────────────

class ReceiptFormScreen extends StatefulWidget {
  const ReceiptFormScreen({super.key, this.customerId, this.allocationId});
  final String? customerId;
  final String? allocationId;

  @override
  State<ReceiptFormScreen> createState() => _ReceiptFormScreenState();
}

/// One outstanding item a payment can be applied to.
class _Item {
  _Item(this.key, this.title, this.subtitle, this.outstanding);
  final String key; // allocation id, or 'OPEN'
  final String title;
  final String subtitle;
  final double outstanding;
  final ctrl = TextEditingController();
}

class _ReceiptFormScreenState extends State<ReceiptFormScreen> {
  String? _customer;
  String _receiver = app.myCollector ?? kOwn;
  DateTime _ts = DateTime.now();
  final _total = TextEditingController();
  final _ref = TextEditingController();
  List<_Item> _items = [];

  @override
  void initState() {
    super.initState();
    _setCustomer(widget.customerId);
    if (widget.allocationId != null) {
      final it = _items.where((i) => i.key == widget.allocationId).firstOrNull;
      if (it != null) {
        it.ctrl.text = it.outstanding.toStringAsFixed(2);
        _total.text = it.outstanding.toStringAsFixed(2);
      }
    }
  }

  void _setCustomer(String? id) {
    _customer = id;
    _items = [];
    if (id == null) return;
    final c = app.account(id)!;
    final open = app.openingOutstanding(c);
    if (open > 0.005) _items.add(_Item('OPEN', 'Opening balance', 'OPEN:$id', open));
    for (final a in app.allocations.where((a) => a.customerId == id)) {
      final out = app.allocOutstanding(a);
      if (out > 0.005) {
        _items.add(_Item(a.id, a.id, '${fmtDate(a.ts)} · ${money(a.amount, app.allocCurrency(a))}', out));
      }
    }
  }

  void _autoDistribute() {
    // Clear manual entries; the plan then applies everything oldest-first.
    for (final i in _items) {
      i.ctrl.clear();
    }
    final plan = _plan(parseAmount(_total.text) ?? 0);
    for (final i in _items) {
      final v = plan.applied[i.key] ?? 0;
      i.ctrl.text = v > 0 ? v.toStringAsFixed(2) : '';
    }
    setState(() {});
  }

  /// How a received [total] is applied. Amounts typed against an item are used
  /// as given; whatever is left goes to the oldest outstanding items first, and
  /// anything beyond the total debt is kept as customer credit. Any amount can
  /// therefore be posted: less than owed (part payment) or more (credit).
  ({Map<String, double> applied, double credit, String? error}) _plan(double total) {
    final applied = <String, double>{};
    var typed = 0.0;
    for (final i in _items) {
      final v = parseAmount(i.ctrl.text) ?? 0;
      if (v > i.outstanding + 0.005) {
        return (applied: applied, credit: 0, error: '${i.title}: ${usd(v)} is more than the ${usd(i.outstanding)} outstanding.');
      }
      if (v > 0) applied[i.key] = v;
      typed += v;
    }
    if (typed > total + 0.005) {
      return (applied: applied, credit: 0, error: 'You have applied ${usd(typed)}, more than the ${usd(total)} received.');
    }
    var left = round2(total - typed);
    for (final i in _items) {
      if (left <= 0.005) break;
      final room = round2(i.outstanding - (applied[i.key] ?? 0));
      if (room <= 0.005) continue;
      final take = left < room ? left : room;
      applied[i.key] = round2((applied[i.key] ?? 0) + take);
      left = round2(left - take);
    }
    return (applied: applied, credit: left > 0.005 ? left : 0, error: null);
  }

  @override
  Widget build(BuildContext context) {
    final total = parseAmount(_total.text) ?? 0;
    final owed = _items.fold(0.0, (s, i) => s + i.outstanding);
    final plan = _plan(total);
    final appliedTotal = plan.applied.values.fold(0.0, (s, v) => s + v);
    final debtNow = _customer == null ? 0.0 : app.customerDebt(_customer!);
    final after = debtNow - total;
    return FormScaffold(
      title: 'Record customer payment',
      idLabel: 'Payment group ${app.nextPaymentId}',
      submitLabel: 'Post payment',
      permission: Perm.recordCollections,
      onSubmit: _customer != null && total > 0 && plan.error == null ? () => _save(plan) : null,
      children: [
        DateTimeTile(label: 'Paid date and time', value: _ts, onChanged: (v) => setState(() => _ts = v)),
        accountPicker(
          label: 'Customer',
          items: app.customers,
          value: _customer,
          onChanged: (v) => setState(() => _setCustomer(v)),
        ),
        if (app.isCollector)
          InfoRow('Received by', '${app.nameOf(app.myCollector)} (you)')
        else
          accountPicker(
            label: 'Who received the USD?',
            items: app.collectors,
            value: _receiver,
            includeOwn: true,
            ownLabel: 'OWN (paid to me directly)',
            helper: _receiver == kOwn ? 'Your USD cash increases.' : 'The collector’s cash held increases until handover.',
            onChanged: (v) => setState(() => _receiver = v ?? kOwn),
          ),
        textField(_ref, 'Payment reference', icon: Icons.numbers),
        amountField(_total, 'USD received', prefix: '\$ ',
            helper: _customer == null ? null : 'Any amount: less than owed, the full debt, or more.',
            onChanged: (_) => setState(() {})),
        if (_customer != null) ...[
          Row(children: [
            Expanded(
              child: Text('Owes ${usd(owed)} · applied oldest first',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            TextButton.icon(
                onPressed: _autoDistribute, icon: const Icon(Icons.auto_fix_high, size: 18), label: const Text('Fill in')),
          ]),
          if (_items.isEmpty)
            const Card(child: EmptyState('Nothing outstanding: the payment is kept as credit', icon: Icons.check_circle_outline)),
          for (final i in _items)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(i.subtitle, style: TextStyle(fontSize: 12, color: mutedColor(context))),
                      Text('Outstanding ${usd(i.outstanding)}', style: const TextStyle(fontSize: 12.5, color: Brand.danger)),
                    ]),
                  ),
                  SizedBox(
                    width: 120,
                    child: TextField(
                      controller: i.ctrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        prefixText: '\$ ',
                        isDense: true,
                        // Shows what will be applied automatically when left blank.
                        hintText: (plan.applied[i.key] ?? 0).toStringAsFixed(2),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          PreviewCard(
            title: 'After posting',
            rows: [
              ('Received', usd(total)),
              ('Applied to debts', usd(appliedTotal)),
              if (plan.credit > 0) ('Kept as customer credit', usd(plan.credit)),
              (
                after > 0.005
                    ? 'Customer still owes'
                    : after < -0.005
                        ? 'Customer credit'
                        : 'Customer balance',
                usd(after.abs())
              ),
            ],
            warning: plan.error,
          ),
        ],
      ],
    );
  }

  void _save(({Map<String, double> applied, double credit, String? error}) plan) {
    final id = app.nextPaymentId;
    var n = 0;
    final lines = <PaymentLine>[
      for (final i in _items)
        if ((plan.applied[i.key] ?? 0) > 0)
          PaymentLine(lineId: '$id-${++n}', allocationId: i.key == 'OPEN' ? null : i.key, usd: plan.applied[i.key]!),
      if (plan.credit > 0) PaymentLine(lineId: '$id-${++n}', allocationId: kCredit, usd: round2(plan.credit)),
    ];
    final err = app.addPayment(Payment(
      groupId: id,
      ts: _ts,
      customerId: _customer ?? '',
      receiverId: _receiver == kOwn ? null : _receiver,
      reference: _ref.text.trim(),
      lines: lines,
    ));
    if (err != null) return toast(context, err, error: true);
    Navigator.pop(context);
    final debt = app.customerDebt(_customer!);
    toast(context,
        '$id posted · ${app.nameOf(_customer)} ${debt < -0.005 ? 'has ${usd(-debt)} credit' : 'now owes ${usd(debt)}'}.');
  }
}

// ───────────────────────────── Handover ─────────────────────────────

class HandoverFormScreen extends StatefulWidget {
  const HandoverFormScreen({super.key, this.collectorId});
  final String? collectorId;

  @override
  State<HandoverFormScreen> createState() => _HandoverFormScreenState();
}

class _HandoverFormScreenState extends State<HandoverFormScreen> {
  String? _collector;
  DateTime _ts = DateTime.now();
  final _amount = TextEditingController();
  final _ref = TextEditingController();

  @override
  void initState() {
    super.initState();
    _collector = app.myCollector ?? widget.collectorId;
  }

  @override
  Widget build(BuildContext context) {
    final held = _collector == null ? null : app.collectorHeld(_collector!);
    final amount = parseAmount(_amount.text);
    final tooMuch = held != null && amount != null && amount > held + 0.005;
    return FormScaffold(
      title: 'Record collector handover',
      idLabel: app.nextHandoverId,
      submitLabel: 'Post handover',
      permission: Perm.recordCollections,
      onSubmit: held == null || amount == null || amount <= 0 || tooMuch ? null : _save,
      children: [
        DateTimeTile(value: _ts, onChanged: (v) => setState(() => _ts = v)),
        if (app.isCollector)
          InfoRow('Collector', '${app.nameOf(_collector)} (you)')
        else
        accountPicker(label: 'Collector', items: app.collectors, value: _collector, onChanged: (v) => setState(() => _collector = v)),
        amountField(_amount, 'USD received from collector', prefix: '\$ ',
            helper: held == null
                ? null
                : 'Up to ${usd(held < 0 ? 0 : held)}: collected and not yet handed over',
            onChanged: (_) => setState(() {})),
        if (held != null && held > 0.005)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.done_all, size: 18),
              label: Text('Hand over all ${usd(held)}'),
              onPressed: () => setState(() => _amount.text = held.toStringAsFixed(2)),
            ),
          ),
        textField(_ref, 'Reference', icon: Icons.numbers),
        PreviewCard(
          title: 'After posting',
          rows: [
            ('Collector cash held', held == null || amount == null ? '—' : usd(held - amount)),
            ('Your USD cash', amount == null ? '—' : usd(app.ownCash() + amount)),
          ],
          warning: tooMuch
              ? 'A collector can’t hand over more than they collected and still hold (${usd(held)}). Lower the amount to post.'
              : null,
        ),
        Text('Customer debt was already reduced when the payment to the collector was recorded.',
            style: TextStyle(fontSize: 12.5, color: mutedColor(context))),
      ],
    );
  }

  void _save() {
    final id = app.nextHandoverId;
    final err = app.addHandover(Handover(
      id: id,
      ts: _ts,
      collectorId: _collector ?? '',
      usd: parseAmount(_amount.text) ?? 0,
      reference: _ref.text.trim(),
    ));
    if (err != null) return toast(context, err, error: true);
    Navigator.pop(context);
    toast(context, '$id posted · your USD cash is now ${usd(app.ownCash())}.');
  }
}
