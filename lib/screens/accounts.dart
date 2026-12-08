import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import 'allocations.dart';
import 'collections.dart';
import 'settlements.dart';

/// (label, amount, colour) for an account's current balance.
(String, double, Color) balanceOf(Account a) {
  switch (a.type) {
    case AccountType.funder:
      final b = app.funderBalance(a.id);
      return b < -0.005 ? ('Advance', -b, Brand.info) : ('Payable', b, Brand.warning);
    case AccountType.customer:
      final b = app.customerDebt(a.id);
      return b < -0.005 ? ('Credit', -b, Brand.info) : ('Owes', b, b > 0.005 ? Brand.danger : Brand.emerald);
    case AccountType.collector:
      return ('Holds', app.collectorHeld(a.id), Brand.info);
  }
}

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      initialIndex: widget.initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Accounts'),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [Tab(text: 'Funders'), Tab(text: 'Customers'), Tab(text: 'Collectors'), Tab(text: 'Currencies')],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => go(context, const AccountFormScreen()),
          icon: const Icon(Icons.person_add_alt_1_outlined),
          label: const Text('New account'),
        ),
        body: ListenableBuilder(
          listenable: app,
          builder: (context, _) => Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SearchField(hint: 'Search by name or ID', onChanged: (v) => setState(() => _query = v.toLowerCase())),
            ),
            Expanded(
              child: TabBarView(children: [
                _list(AccountType.funder),
                _list(AccountType.customer),
                _list(AccountType.collector),
                _currencies(),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _list(AccountType type) {
    final items = app
        .ofType(type, activeOnly: false)
        .where((a) => _query.isEmpty || a.name.toLowerCase().contains(_query) || a.id.toLowerCase().contains(_query))
        .toList();
    final total = switch (type) {
      AccountType.funder => ('Total payable', usd(app.totalFunderPayable())),
      AccountType.customer => ('Total customer debt', usd(app.totalCustomerDebt())),
      AccountType.collector => ('Total cash held', usd(app.totalCollectorHeld())),
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Text('${items.length} accounts', style: TextStyle(color: mutedColor(context))),
            const Spacer(),
            Text('${total.$1}: ', style: TextStyle(color: mutedColor(context))),
            Text(total.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ),
        if (items.isEmpty) const EmptyState('No matching accounts'),
        for (final a in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                onTap: () => go(context, StatementScreen(accountId: a.id)),
                leading: CircleAvatar(
                  backgroundColor: Brand.teal.withValues(alpha: 0.12),
                  child: Text(a.name.characters.first.toUpperCase(),
                      style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.emerald)),
                ),
                title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text([
                  a.id,
                  a.typeLabel,
                  if (a.type == AccountType.collector && a.mobile.isNotEmpty) a.mobile,
                  if (a.type == AccountType.collector) 'Fee ${usd(a.weeklyFee)}/wk',
                  if (!a.active) 'Inactive',
                ].join(' · ')),
                trailing: Builder(builder: (context) {
                  final (label, amount, color) = balanceOf(a);
                  return Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(usd(amount), style: TextStyle(fontWeight: FontWeight.w700, color: color)),
                    Text(label, style: TextStyle(fontSize: 11.5, color: mutedColor(context))),
                  ]);
                }),
              ),
            ),
          ),
      ],
    );
  }

  Widget _currencies() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(onPressed: _addCurrency, icon: const Icon(Icons.add), label: const Text('Add currency')),
        ),
        for (final c in app.currencies)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(c.code, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    const SizedBox(width: 8),
                    Pill('${c.precision} dp', Brand.info),
                    const Spacer(),
                    Pill(c.active ? 'Active' : 'Inactive', c.active ? Brand.emerald : Brand.danger),
                  ]),
                  const SizedBox(height: 6),
                  InfoRow('Received', money(app.receivedIn(c.code), c.code)),
                  InfoRow('Allocated', money(app.allocatedIn(c.code), c.code)),
                  InfoRow('Unallocated', money(app.unallocatedIn(c.code), c.code), bold: true),
                ]),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _addCurrency() async {
    final c = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add funding currency'),
        content: TextField(
          controller: c,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(labelText: 'Currency code', hintText: 'e.g. BWP'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, c.text), child: const Text('Add')),
        ],
      ),
    );
    if (code == null || !mounted) return;
    final err = app.addCurrency(code);
    toast(context, err ?? '${code.toUpperCase()} added.', error: err != null);
  }
}

// ───────────────────────────── New account ─────────────────────────────

class AccountFormScreen extends StatefulWidget {
  const AccountFormScreen({super.key});

  @override
  State<AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends State<AccountFormScreen> {
  AccountType _type = AccountType.customer;
  CustomerKind _kind = CustomerKind.agent;
  final _name = TextEditingController();
  final _opening = TextEditingController();
  final _fee = TextEditingController();
  final _username = TextEditingController();
  final _mobile = TextEditingController();
  final _email = TextEditingController();
  bool _usernameEdited = false;

  /// Suggest a username from the first name until the user types their own.
  void _suggestUsername(String name) {
    if (_usernameEdited) return;
    final first = name.trim().split(RegExp(r'\s+')).first.toLowerCase().replaceAll(RegExp(r'[^a-z0-9._]'), '');
    _username.text = first;
  }

  @override
  Widget build(BuildContext context) {
    final id = app.nextAccountId(_type, _kind);
    final openingLabel = switch (_type) {
      AccountType.funder => 'Opening USD payable to funder',
      AccountType.customer => 'Opening USD debt',
      AccountType.collector => 'Opening USD cash held',
    };
    return FormScaffold(
      title: 'New account',
      idLabel: 'Account ID $id',
      submitLabel: 'Create account',
      permission: Perm.manageAccounts,
      onSubmit: _save,
      children: [
        SegmentedButton<AccountType>(
          segments: const [
            ButtonSegment(value: AccountType.funder, label: Text('Funder')),
            ButtonSegment(value: AccountType.customer, label: Text('Customer')),
            ButtonSegment(value: AccountType.collector, label: Text('Collector')),
          ],
          selected: {_type},
          onSelectionChanged: (s) => setState(() => _type = s.first),
        ),
        if (_type == AccountType.customer)
          SegmentedButton<CustomerKind>(
            segments: const [
              ButtonSegment(value: CustomerKind.agent, label: Text('Agent')),
              ButtonSegment(value: CustomerKind.client, label: Text('Client')),
            ],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() => _kind = s.first),
          ),
        if (_type == AccountType.collector) ...[
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            onChanged: (v) => setState(() => _suggestUsername(v)),
            decoration: const InputDecoration(labelText: 'Full name *', prefixIcon: Icon(Icons.badge_outlined)),
          ),
          TextField(
            controller: _username,
            autocorrect: false,
            onChanged: (_) => _usernameEdited = true,
            decoration: const InputDecoration(
              labelText: 'Username *',
              prefixIcon: Icon(Icons.alternate_email),
              helperText: 'Used to sign in. Letters, numbers, dot or underscore.',
            ),
          ),
          TextField(
            controller: _mobile,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Mobile number *',
              hintText: '+263 77 123 4567',
              prefixIcon: Icon(Icons.phone_iphone),
            ),
          ),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Email (optional)',
              prefixIcon: Icon(Icons.mail_outline),
              helperText: 'The collector can also sign in with this.',
            ),
          ),
        ] else
          textField(_name, 'Display name', icon: Icons.badge_outlined,
              helper: 'The name can change later without affecting history.'),
        amountField(_opening, openingLabel, prefix: '\$ ', helper: 'As at the cutover date ${fmtDate(app.cutover)}'),
        if (_type == AccountType.collector) amountField(_fee, 'Agreed weekly fee', prefix: '\$ '),
      ],
    );
  }

  void _save() {
    final err = app.addAccount(Account(
      id: app.nextAccountId(_type, _kind),
      name: _name.text.trim(),
      type: _type,
      kind: _kind,
      openingUsd: parseAmount(_opening.text) ?? 0,
      weeklyFee: parseAmount(_fee.text) ?? 0,
      username: _type == AccountType.collector ? _username.text : '',
      mobile: _type == AccountType.collector ? _mobile.text : '',
      email: _type == AccountType.collector ? _email.text : '',
    ));
    if (err != null) return toast(context, err, error: true);
    Navigator.pop(context);
    toast(
        context,
        _type == AccountType.collector
            ? '${_name.text.trim()} created · signs in as "${_username.text.trim().toLowerCase()}" (demo password "$kDemoPassword").'
            : '${_name.text.trim()} created.');
  }
}

// ───────────────────────────── Statement ─────────────────────────────

class StatementScreen extends StatefulWidget {
  const StatementScreen({super.key, required this.accountId});
  final String accountId;

  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  DateTimeRange? _range;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final a = app.account(widget.accountId)!;
        final (label, amount, color) = balanceOf(a);
        var lines = app.statement(a.id);
        double? broughtForward;
        if (_range != null) {
          final start = dayStart(_range!.start);
          final end = nextDay(_range!.end);
          final before = lines.where((l) => l.ts.isBefore(start));
          broughtForward = before.isEmpty ? 0 : before.last.balance;
          lines = lines.where((l) => !l.ts.isBefore(start) && l.ts.isBefore(end)).toList();
        }
        final title = switch (a.type) {
          AccountType.funder => 'Funder statement',
          AccountType.customer => 'Client statement',
          AccountType.collector => 'Collector statement',
        };
        return Scaffold(
          appBar: AppBar(
            title: Text(title),
            actions: [
              IconButton(
                tooltip: 'Export',
                icon: const Icon(Icons.ios_share_outlined),
                onPressed: () => toast(context, 'PDF/Excel export will be available with the backend.'),
              ),
            ],
          ),
          floatingActionButton: _action(context, a),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(a.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    Text('${a.id} · ${a.typeLabel}', style: TextStyle(color: mutedColor(context))),
                    const SizedBox(height: 12),
                    Text('Current balance · $label', style: TextStyle(color: mutedColor(context))),
                    Text(usd(amount), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: color)),
                    if (a.type == AccountType.collector) ...[
                      const Divider(height: 24),
                      if (a.username.isNotEmpty) InfoRow('Username', a.username),
                      if (a.mobile.isNotEmpty) InfoRow('Mobile', a.mobile),
                      InfoRow('Email', a.email.isEmpty ? '—' : a.email),
                      // Fees are an office matter: hidden from the collector's own login.
                      if (!app.isCollector) ...[
                        InfoRow('Weekly fee', usd(a.weeklyFee)),
                        InfoRow('Fees charged', usd(app.feesCharged(a.id))),
                        InfoRow('Fees paid', usd(app.feesPaid(a.id))),
                        InfoRow('Unpaid fees', usd(app.feesUnpaid(a.id)), bold: true),
                      ],
                    ],
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.date_range_outlined),
                    label: Text(_range == null ? 'All dates' : '${fmtDate(_range!.start)} – ${fmtDate(_range!.end)}'),
                    onPressed: () async {
                      final r = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                        initialDateRange: _range,
                      );
                      if (r != null) setState(() => _range = r);
                    },
                  ),
                ),
                if (_range != null)
                  IconButton(onPressed: () => setState(() => _range = null), icon: const Icon(Icons.close)),
              ]),
              if (a.type == AccountType.customer) ..._outstanding(context, a),
              SectionTitle(a.type == AccountType.collector ? 'Cash custody' : 'Transactions'),
              _lines(context, lines, broughtForward),
              if (a.type == AccountType.collector && !app.isCollector) ...[
                const SectionTitle('Fee ledger'),
                _lines(context, app.feeLedger(a.id), null),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget? _action(BuildContext context, Account a) => switch (a.type) {
        AccountType.funder => FloatingActionButton.extended(
            onPressed: () => go(context, FunderPaymentFormScreen(funderId: a.id)),
            icon: const Icon(Icons.north_east_rounded),
            label: const Text('Pay funder')),
        AccountType.customer => FloatingActionButton.extended(
            onPressed: () => go(context, ReceiptFormScreen(customerId: a.id)),
            icon: const Icon(Icons.payments_outlined),
            label: const Text('Record payment')),
        AccountType.collector => FloatingActionButton.extended(
            onPressed: () => go(context, HandoverFormScreen(collectorId: a.id)),
            icon: const Icon(Icons.move_down_rounded),
            label: const Text('Record handover')),
      };

  List<Widget> _outstanding(BuildContext context, Account a) {
    final open = app.openingOutstanding(a);
    final allocs = app.allocations.where((x) => x.customerId == a.id && app.allocOutstanding(x) > 0.005).toList();
    return [
      const SectionTitle('Outstanding items'),
      Card(
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          if (open <= 0.005 && allocs.isEmpty) const EmptyState('Nothing outstanding', icon: Icons.check_circle_outline),
          if (open > 0.005)
            ListTile(title: const Text('Opening balance'), subtitle: Text('OPEN:${a.id}'), trailing: Text(usd(open))),
          for (final x in allocs)
            ListTile(
              onTap: () => go(context, AllocationDetailScreen(allocationId: x.id)),
              title: Text(x.id),
              subtitle: Text('${fmtDate(x.ts)} · due ${usd(x.usdDue)}'),
              trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(usd(app.allocOutstanding(x)), style: const TextStyle(fontWeight: FontWeight.w700)),
                StatusChip(app.allocStatus(x)),
              ]),
            ),
        ]),
      ),
    ];
  }

  Widget _lines(BuildContext context, List<StatementLine> lines, double? broughtForward) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        if (broughtForward != null)
          ListTile(
            dense: true,
            title: const Text('Balance brought forward', style: TextStyle(fontWeight: FontWeight.w600)),
            trailing: Text(usd(broughtForward), style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        if (lines.isEmpty) const EmptyState('No transactions in this period'),
        for (final l in lines) ...[
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.description, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                  Text('${fmtDateTime(l.ts)} · ${l.reference}', style: TextStyle(fontSize: 12, color: mutedColor(context))),
                ]),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${l.change >= 0 ? '+' : ''}${usd(l.change)}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: l.change >= 0 ? Brand.emerald : Brand.danger)),
                Text('Bal ${usd(l.balance)}', style: TextStyle(fontSize: 12, color: mutedColor(context))),
              ]),
            ]),
          ),
        ],
      ]),
    );
  }
}
