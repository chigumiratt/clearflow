// In-memory ledger for the ClearFlow prototype.
//
// Every balance is derived from the transaction lists using the rules from the
// accounts workbook, so posting a form updates every screen. Later this class
// is replaced by repositories that call the ASP.NET Core API.

import 'package:flutter/material.dart';

import '../util/format.dart';

// ───────────────────────────── Models ─────────────────────────────

enum AccountType { funder, customer, collector }

enum CustomerKind { agent, client }

/// Sentinel used in pickers for "my business" (OWN).
const kOwn = 'OWN';

class Account {
  Account({
    required this.id,
    required this.name,
    required this.type,
    this.kind = CustomerKind.agent,
    this.openingUsd = 0,
    this.weeklyFee = 0,
    this.active = true,
    this.username = '',
    this.mobile = '',
    this.email = '',
  });

  final String id;
  String name;
  final AccountType type;
  CustomerKind kind;

  /// Funder: opening USD payable. Customer: opening USD debt.
  /// Collector: opening USD cash held.
  double openingUsd;

  /// Collector only: current agreed weekly fee.
  double weeklyFee;
  bool active;

  /// Collector only: sign-in username, mobile number and optional email.
  String username;
  String mobile;
  String email;

  String get typeLabel => switch (type) {
        AccountType.funder => 'Funder',
        AccountType.customer => kind == CustomerKind.agent ? 'Agent' : 'Client',
        AccountType.collector => 'Collector',
      };
}

class Currency {
  Currency(this.code, {this.precision = 2});
  final String code;
  final int precision;
  bool active = true;
}

class Deposit {
  Deposit({
    required this.id,
    required this.ts,
    required this.funderId,
    required this.recipientId,
    required this.reference,
    required this.currency,
    required this.amount,
    required this.buyRate,
  });

  final String id;
  final DateTime ts;
  final String funderId;

  /// null = OWN, otherwise a customer id.
  final String? recipientId;
  final String reference;
  final String currency;
  final double amount;

  /// Funding-currency units per USD.
  final double buyRate;

  /// USD owed to funder = round(funding amount ÷ buy rate, 2)
  double get usdOwed => round2(amount / buyRate);
}

class Allocation {
  Allocation({
    required this.id,
    required this.ts,
    required this.reference,
    required this.depositId,
    required this.customerId,
    required this.amount,
    required this.sellRate,
  });

  final String id;
  final DateTime ts;
  final String reference;
  final String depositId;
  final String customerId;
  final double amount;
  final double sellRate;

  /// Customer USD due = round(allocated amount ÷ selling rate, 2)
  double get usdDue => round2(amount / sellRate);
}

class PaymentLine {
  PaymentLine({required this.lineId, required this.allocationId, required this.usd});
  final String lineId;

  /// null = opening-balance debt of the customer (OPEN:customerId);
  /// [kCredit] = paid beyond what was owed, kept as customer credit.
  final String? allocationId;
  final double usd;

  bool get isCredit => allocationId == kCredit;
  String target(String customerId) => switch (allocationId) {
        null => 'OPEN:$customerId',
        kCredit => 'Customer credit',
        final id => id,
      };
}

/// Payment-line target for money received beyond what the customer owed.
const kCredit = 'CREDIT';

class Payment {
  Payment({
    required this.groupId,
    required this.ts,
    required this.customerId,
    required this.receiverId,
    required this.reference,
    required this.lines,
  });

  final String groupId;
  final DateTime ts;
  final String customerId;

  /// null = OWN, otherwise a collector id.
  final String? receiverId;
  final String reference;
  final List<PaymentLine> lines;

  double get total => lines.fold(0.0, (s, l) => s + l.usd);
}

class Handover {
  Handover({required this.id, required this.ts, required this.collectorId, required this.usd, required this.reference});
  final String id;
  final DateTime ts;
  final String collectorId;
  final double usd;
  final String reference;
}

class FunderPayment {
  FunderPayment({required this.id, required this.ts, required this.funderId, required this.usd, required this.reference});
  final String id;
  final DateTime ts;
  final String funderId;
  final double usd;
  final String reference;
}

enum FeeKind { charge, payment }

/// A change to a collector's agreed weekly fee, effective from a Monday.
/// Past charges keep the amount actually charged.
class FeeRateChange {
  FeeRateChange({
    required this.collectorId,
    required this.effectiveWeek,
    required this.previous,
    required this.usd,
    required this.ts,
    required this.by,
    this.note = '',
  });
  final String collectorId;
  final DateTime effectiveWeek;
  final double previous;
  final double usd;
  final DateTime ts;
  final String by;
  final String note;
}

class FeeEntry {
  FeeEntry({
    required this.id,
    required this.collectorId,
    required this.weekStart,
    required this.kind,
    required this.ts,
    required this.usd,
    required this.reference,
  });
  final String id;
  final String collectorId;
  final DateTime weekStart;
  final FeeKind kind;
  final DateTime ts;
  final double usd;
  final String reference;
}

enum PayStatus { unpaid, partPaid, paid, overpaid }

extension PayStatusLabel on PayStatus {
  String get label => switch (this) {
        PayStatus.unpaid => 'Unpaid',
        PayStatus.partPaid => 'Part paid',
        PayStatus.paid => 'Paid',
        PayStatus.overpaid => 'Overpaid',
      };
}

enum TxType { deposit, allocation, receipt, handover, funderPayment, feeCharge, feePayment }

extension TxTypeLabel on TxType {
  String get label => switch (this) {
        TxType.deposit => 'Deposit',
        TxType.allocation => 'Allocation',
        TxType.receipt => 'Customer payment',
        TxType.handover => 'Handover',
        TxType.funderPayment => 'Funder payment',
        TxType.feeCharge => 'Fee charge',
        TxType.feePayment => 'Fee payment',
      };
}

/// One row in the unified activity feed.
class TxItem {
  TxItem({
    required this.type,
    required this.id,
    required this.ts,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.details,
    this.search = '',
    this.collectorId,
  });
  final TxType type;

  /// The collector this transaction belongs to, if any (for collector logins).
  final String? collectorId;
  final String id;
  final DateTime ts;
  final String title;
  final String subtitle;
  final String amount;
  final List<(String, String)> details;
  final String search;
}

class StatementLine {
  StatementLine({required this.ts, required this.description, required this.reference, required this.change});
  final DateTime ts;
  final String description;
  final String reference;
  final double change;
  double balance = 0;
}

class CheckResult {
  CheckResult(this.title, this.detail, {this.ok = true, this.info = false});
  final String title;
  final String detail;
  final bool ok;

  /// Informational only (not an exception).
  final bool info;
}

// ───────────────────────────── Users ─────────────────────────────

/// What a signed-in user may do. Checked by entry forms and shown on Profile.
enum Perm {
  viewDashboard('View dashboard & reports'),
  recordFunding('Record deposits & allocations'),
  recordCollections('Record collections & handovers'),
  manageAccounts('Manage accounts'),
  settle('Pay funders & collector fees'),
  setFees('Set collector weekly fees'),
  reverse('Reverse transactions');

  const Perm(this.label);
  final String label;
}

class DemoUser {
  const DemoUser(this.name, this.email, this.role, this.perms, {required this.username, this.collectorId});
  final String name;

  /// May be empty for collectors (email is optional); they sign in with [username].
  final String email;
  final String username;
  final String role;
  final Set<Perm> perms;

  /// Set for a collector's own login: they only see their own operation.
  final String? collectorId;

  String get initials => name.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join().toUpperCase();
}

/// Prototype sign-in accounts. Every one uses the password [kDemoPassword].
/// Each collector account also gets its own login (see [AppState.users]).
const kDemoPassword = 'demo';
const kStaffUsers = <DemoUser>[
  DemoUser('Demo Admin', 'admin@clearflow.app', 'Admin', {...Perm.values}, username: 'admin'),
  DemoUser('Demo Operator', 'operator@clearflow.app', 'Operator', {
    Perm.viewDashboard,
    Perm.recordFunding,
    Perm.recordCollections,
  }, username: 'operator'),
  DemoUser('Demo Viewer', 'viewer@clearflow.app', 'Viewer', {Perm.viewDashboard}, username: 'viewer'),
];

// ───────────────────────────── State ─────────────────────────────

class AppState extends ChangeNotifier {
  AppState._();

  static final AppState instance = AppState._()..loadDemo();

  final themeMode = ValueNotifier<ThemeMode>(ThemeMode.light);
  DemoUser user = kStaffUsers[1];
  String get userName => user.name;
  String get userEmail => user.email.isNotEmpty ? user.email : '@${user.username}';
  String get role => user.role;
  bool can(Perm p) => user.perms.contains(p);

  /// The collector the signed-in user is, or null for office staff.
  String? get myCollector => user.collectorId;
  bool get isCollector => myCollector != null;

  /// Staff logins plus one login per active collector (their username or email).
  List<DemoUser> get users => [
        ...kStaffUsers,
        for (final c in ofType(AccountType.collector))
          if (c.username.isNotEmpty)
            DemoUser(
              c.name,
              c.email.toLowerCase(),
              'Collector',
              const {Perm.viewDashboard, Perm.recordCollections},
              username: c.username,
              collectorId: c.id,
            ),
      ];

  /// Returns an error message, or null when signed in.
  String? signIn(String email, String password) {
    final e = email.trim().toLowerCase();
    final match = users.where((u) => (u.email.isNotEmpty && u.email == e) || u.username == e);
    if (e.isEmpty || match.isEmpty || password != kDemoPassword) return 'Username/email or password is incorrect.';
    user = match.first;
    notifyListeners();
    return null;
  }

  final accounts = <Account>[];
  final currencies = <Currency>[];
  double ownOpeningCash = 0;
  DateTime cutover = DateTime(2026, 1, 1);

  final deposits = <Deposit>[];
  final allocations = <Allocation>[];
  final payments = <Payment>[];
  final handovers = <Handover>[];
  final funderPayments = <FunderPayment>[];
  final feeEntries = <FeeEntry>[];
  final feeRateChanges = <FeeRateChange>[];

  // ── Lookups ──

  Account? account(String? id) => id == null ? null : accounts.where((a) => a.id == id).firstOrNull;
  String nameOf(String? id) => id == null ? 'OWN' : (account(id)?.name ?? id);

  List<Account> ofType(AccountType t, {bool activeOnly = true}) =>
      accounts.where((a) => a.type == t && (!activeOnly || a.active)).toList();
  List<Account> get funders => ofType(AccountType.funder);
  List<Account> get customers => ofType(AccountType.customer);
  List<Account> get collectors => ofType(AccountType.collector);

  Deposit? deposit(String id) => deposits.where((d) => d.id == id).firstOrNull;
  Allocation? allocation(String id) => allocations.where((a) => a.id == id).firstOrNull;

  static bool _on(DateTime t, DateTime? before) => before == null || t.isBefore(before);
  static double _sum<T>(Iterable<T> xs, double Function(T) f) => xs.fold(0.0, (s, x) => s + f(x));

  // ── Deposits & allocations ──

  double allocatedFrom(Deposit d, {DateTime? before}) =>
      _sum(allocations.where((a) => a.depositId == d.id && _on(a.ts, before)), (a) => a.amount);
  double depositRemaining(Deposit d, {DateTime? before}) => d.amount - allocatedFrom(d, before: before);
  List<Allocation> allocationsOf(Deposit d) => allocations.where((a) => a.depositId == d.id).toList();

  String allocCurrency(Allocation a) => deposit(a.depositId)?.currency ?? '';

  /// Funder cost = allocated amount ÷ source deposit buy rate (unrounded).
  double allocCost(Allocation a) {
    final d = deposit(a.depositId);
    return d == null ? 0 : a.amount / d.buyRate;
  }

  /// Rounded USD due minus unrounded funder cost.
  double allocProfit(Allocation a) => a.usdDue - allocCost(a);

  Iterable<(Payment, PaymentLine)> paymentLines({String? customerId, DateTime? before}) sync* {
    for (final p in payments) {
      if (customerId != null && p.customerId != customerId) continue;
      if (!_on(p.ts, before)) continue;
      for (final l in p.lines) {
        yield (p, l);
      }
    }
  }

  double allocPaid(Allocation a, {DateTime? before}) => _sum(
      paymentLines(customerId: a.customerId, before: before).where((e) => e.$2.allocationId == a.id),
      (e) => e.$2.usd);
  double allocOutstanding(Allocation a, {DateTime? before}) => a.usdDue - allocPaid(a, before: before);
  PayStatus allocStatus(Allocation a) => statusFor(a.usdDue, allocPaid(a));

  /// Half-cent tolerance, as in the workbook.
  static PayStatus statusFor(double due, double paid) {
    final out = due - paid;
    if (out < -0.005) return PayStatus.overpaid;
    if (out.abs() <= 0.005) return PayStatus.paid;
    if (paid <= 0.005) return PayStatus.unpaid;
    return PayStatus.partPaid;
  }

  double openingPaid(String customerId, {DateTime? before}) => _sum(
      paymentLines(customerId: customerId, before: before).where((e) => e.$2.allocationId == null),
      (e) => e.$2.usd);
  double openingOutstanding(Account c) => c.openingUsd - openingPaid(c.id);

  // ── Account balances ──

  /// Opening funder balance + converted deposits − USD paid to the funder.
  /// Positive = you owe the funder; negative = advance.
  double funderBalance(String id, {DateTime? before}) =>
      (account(id)?.openingUsd ?? 0) +
      _sum(deposits.where((d) => d.funderId == id && _on(d.ts, before)), (d) => d.usdOwed) -
      _sum(funderPayments.where((p) => p.funderId == id && _on(p.ts, before)), (p) => p.usd);

  /// Opening debt + USD due on allocations − USD receipts credited.
  double customerDebt(String id, {DateTime? before}) =>
      (account(id)?.openingUsd ?? 0) +
      _sum(allocations.where((a) => a.customerId == id && _on(a.ts, before)), (a) => a.usdDue) -
      _sum(paymentLines(customerId: id, before: before), (e) => e.$2.usd);

  /// Opening held + USD received by the collector − USD handed over.
  double collectorHeld(String id, {DateTime? before}) =>
      (account(id)?.openingUsd ?? 0) +
      _sum(payments.where((p) => p.receiverId == id && _on(p.ts, before)), (p) => p.total) -
      _sum(handovers.where((h) => h.collectorId == id && _on(h.ts, before)), (h) => h.usd);

  double _fees(FeeKind kind, String? collectorId, DateTime? before) => _sum(
      feeEntries.where((f) =>
          f.kind == kind && (collectorId == null || f.collectorId == collectorId) && _on(f.ts, before)),
      (f) => f.usd);
  double feesCharged(String? collectorId, {DateTime? before}) => _fees(FeeKind.charge, collectorId, before);
  double feesPaid(String? collectorId, {DateTime? before}) => _fees(FeeKind.payment, collectorId, before);
  double feesUnpaid(String? collectorId, {DateTime? before}) =>
      feesCharged(collectorId, before: before) - feesPaid(collectorId, before: before);

  /// Opening own cash + receipts to OWN + handovers − funder payments − fee payments.
  double ownCash({DateTime? before}) =>
      ownOpeningCash +
      _sum(payments.where((p) => p.receiverId == null && _on(p.ts, before)), (p) => p.total) +
      _sum(handovers.where((h) => _on(h.ts, before)), (h) => h.usd) -
      _sum(funderPayments.where((p) => _on(p.ts, before)), (p) => p.usd) -
      feesPaid(null, before: before);

  double totalCustomerDebt({DateTime? before}) =>
      _sum(ofType(AccountType.customer, activeOnly: false), (a) => customerDebt(a.id, before: before));
  double totalFunderPayable({DateTime? before}) => _sum(ofType(AccountType.funder, activeOnly: false),
      (a) => funderBalance(a.id, before: before).clamp(0, double.infinity).toDouble());
  double totalFunderAdvances({DateTime? before}) => _sum(ofType(AccountType.funder, activeOnly: false),
      (a) => (-funderBalance(a.id, before: before)).clamp(0, double.infinity).toDouble());
  double totalCollectorHeld({DateTime? before}) =>
      _sum(ofType(AccountType.collector, activeOnly: false), (a) => collectorHeld(a.id, before: before));

  double expectedProfit({DateTime? before}) =>
      _sum(allocations.where((a) => _on(a.ts, before)), allocProfit);
  double profitAfterFees({DateTime? before}) => expectedProfit(before: before) - feesCharged(null, before: before);

  // ── Funding currencies ──

  double receivedIn(String cur, {DateTime? before}) =>
      _sum(deposits.where((d) => d.currency == cur && _on(d.ts, before)), (d) => d.amount);
  double allocatedIn(String cur, {DateTime? before}) =>
      _sum(allocations.where((a) => allocCurrency(a) == cur && _on(a.ts, before)), (a) => a.amount);
  double unallocatedIn(String cur, {DateTime? before}) =>
      receivedIn(cur, before: before) - allocatedIn(cur, before: before);

  // ── IDs ──

  String _next(String prefix, int count) => '$prefix-${(count + 1).toString().padLeft(4, '0')}';
  String get nextDepositId => _next('DEP', deposits.length);
  String get nextAllocationId => _next('ALC', allocations.length);
  String get nextPaymentId => _next('PAY', payments.length);
  String get nextHandoverId => _next('HO', handovers.length);
  String get nextFunderPaymentId => _next('FP', funderPayments.length);
  String get nextFeeId => _next('FEE', feeEntries.length);

  String nextAccountId(AccountType t, CustomerKind kind) {
    final prefix = switch (t) {
      AccountType.funder => 'F',
      AccountType.customer => kind == CustomerKind.agent ? 'A' : 'CL',
      AccountType.collector => 'C',
    };
    final re = RegExp('^$prefix(\\d+)\$');
    var max = 0;
    for (final a in accounts) {
      final m = re.firstMatch(a.id);
      if (m != null) max = [max, int.parse(m.group(1)!)].reduce((x, y) => x > y ? x : y);
    }
    return '$prefix${(max + 1).toString().padLeft(2, '0')}';
  }

  // ── Posting (validates before saving, like the API will) ──

  String? addAccount(Account a) {
    if (a.name.trim().isEmpty) return a.type == AccountType.collector ? 'Enter the full name.' : 'Enter a display name.';
    if (a.type == AccountType.collector) {
      a.username = a.username.trim().toLowerCase();
      a.mobile = a.mobile.replaceAll(RegExp(r'[\s-]'), '');
      a.email = a.email.trim().toLowerCase();
      if (!RegExp(r'^[a-z0-9._]{3,20}$').hasMatch(a.username)) {
        return 'Username must be 3–20 characters: letters, numbers, dot or underscore.';
      }
      if (users.any((u) => u.username == a.username)) return 'Username "${a.username}" is already taken.';
      if (!RegExp(r'^\+?\d{9,15}$').hasMatch(a.mobile)) return 'Enter a valid mobile number, e.g. +263771234567.';
      if (accounts.any((x) => x.mobile.isNotEmpty && x.mobile == a.mobile)) return 'Mobile number ${a.mobile} is already used.';
      if (a.email.isNotEmpty) {
        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(a.email)) return 'Enter a valid email address or leave it blank.';
        if (users.any((u) => u.email == a.email)) return 'Email ${a.email} is already used.';
      }
    }
    if (accounts.any((x) => x.id == a.id)) return 'Account ID ${a.id} already exists.';
    if (accounts.any((x) => x.type == a.type && x.name.toLowerCase() == a.name.trim().toLowerCase())) {
      return 'An account named "${a.name}" already exists.';
    }
    accounts.add(a);
    notifyListeners();
    return null;
  }

  String? addCurrency(String code) {
    final c = code.trim().toUpperCase();
    if (c.length < 3) return 'Enter a currency code such as USDT.';
    if (currencies.any((x) => x.code == c)) return '$c already exists.';
    currencies.add(Currency(c));
    notifyListeners();
    return null;
  }

  String? addDeposit(Deposit d) {
    if (account(d.funderId) == null) return 'Select a funder.';
    if (d.amount <= 0) return 'Funding amount must be greater than zero.';
    if (d.buyRate <= 0) return 'Buy rate must be greater than zero.';
    deposits.add(d);
    notifyListeners();
    return null;
  }

  String? addAllocation(Allocation a) {
    final d = deposit(a.depositId);
    if (d == null) return 'Select a source deposit.';
    if (account(a.customerId) == null) return 'Select a customer.';
    if (a.amount <= 0) return 'Amount must be greater than zero.';
    if (a.sellRate <= 0) return 'Selling rate must be greater than zero.';
    final remaining = depositRemaining(d);
    if (a.amount > remaining + 0.005) {
      return 'Over-allocation: only ${money(remaining, d.currency)} remains on ${d.id}.';
    }
    allocations.add(a);
    notifyListeners();
    return null;
  }

  String? addPayment(Payment p) {
    final lines = p.lines.where((l) => l.usd > 0).toList();
    if (lines.isEmpty) return 'Distribute the payment across at least one item.';
    final customer = account(p.customerId);
    if (customer == null) return 'Select a customer.';
    // Over-payment: anything beyond what is owed is kept as customer credit,
    // but only once every outstanding item is fully covered by this payment.
    final credit = _sum(lines.where((l) => l.isCredit), (l) => l.usd);
    if (credit > 0) {
      final applied = _sum(lines.where((l) => !l.isCredit), (l) => l.usd);
      final left = itemsOutstanding(p.customerId) - applied;
      if (left > 0.005) return 'Apply ${usd(left)} to the outstanding items before keeping any credit.';
    }
    if (p.receiverId != null && account(p.receiverId!) == null) return 'Select who received the USD.';
    for (final l in lines.where((l) => !l.isCredit)) {
      final out = l.allocationId == null
          ? openingOutstanding(customer)
          : allocOutstanding(allocation(l.allocationId!)!);
      if (l.usd > out + 0.005) {
        return '${l.allocationId ?? 'Opening balance'}: ${usd(l.usd)} exceeds the ${usd(out)} outstanding.';
      }
    }
    payments.add(Payment(
        groupId: p.groupId,
        ts: p.ts,
        customerId: p.customerId,
        receiverId: p.receiverId,
        reference: p.reference,
        lines: lines));
    notifyListeners();
    return null;
  }

  String? addHandover(Handover h) {
    if (account(h.collectorId) == null) return 'Select a collector.';
    if (h.usd <= 0) return 'Amount must be greater than zero.';
    final held = collectorHeld(h.collectorId);
    if (h.usd > held + 0.005) return 'The collector only holds ${usd(held)}.';
    handovers.add(h);
    notifyListeners();
    return null;
  }

  String? addFunderPayment(FunderPayment p) {
    if (account(p.funderId) == null) return 'Select a funder.';
    if (p.usd <= 0) return 'Amount must be greater than zero.';
    funderPayments.add(p);
    notifyListeners();
    return null;
  }

  String? addFee(FeeEntry f) {
    if (account(f.collectorId) == null) return 'Select a collector.';
    if (f.usd <= 0) return 'Amount must be greater than zero.';
    if (f.kind == FeeKind.charge &&
        feeEntries.any((x) =>
            x.kind == FeeKind.charge && x.collectorId == f.collectorId && x.weekStart == f.weekStart)) {
      return 'A fee charge already exists for this collector for the week of ${fmtDate(f.weekStart)}.';
    }
    feeEntries.add(f);
    notifyListeners();
    return null;
  }

  // ── Weekly fee rates ──

  List<FeeRateChange> feeHistory(String collectorId) =>
      feeRateChanges.where((c) => c.collectorId == collectorId).toList()
        ..sort((a, b) => b.ts.compareTo(a.ts));

  /// Agreed weekly fee for the week starting [week] (latest change effective by then).
  double weeklyFeeFor(String collectorId, DateTime week) {
    final changes = feeRateChanges.where((c) => c.collectorId == collectorId).toList()
      ..sort((a, b) {
        final w = a.effectiveWeek.compareTo(b.effectiveWeek);
        return w != 0 ? w : a.ts.compareTo(b.ts);
      });
    if (changes.isEmpty) return account(collectorId)?.weeklyFee ?? 0;
    final applied = changes.where((c) => !c.effectiveWeek.isAfter(week));
    return applied.isEmpty ? changes.first.previous : applied.last.usd;
  }

  /// A change waiting for a later week, if any.
  FeeRateChange? scheduledFee(String collectorId) {
    final now = weekStart(DateTime.now());
    final later = feeRateChanges.where((c) => c.collectorId == collectorId && c.effectiveWeek.isAfter(now)).toList()
      ..sort((a, b) => a.effectiveWeek.compareTo(b.effectiveWeek));
    return later.isEmpty ? null : later.first;
  }

  /// Admin only. Changes the agreed fee from [effectiveWeek]; past charges are untouched.
  String? setWeeklyFee(String collectorId, double fee, DateTime effectiveWeek, {String note = ''}) {
    if (!can(Perm.setFees)) return 'Only an Admin can change weekly fees.';
    final c = account(collectorId);
    if (c == null || c.type != AccountType.collector) return 'Select a collector.';
    if (fee < 0) return 'The fee cannot be negative.';
    final week = weekStart(effectiveWeek);
    final before = weeklyFeeFor(collectorId, week);
    if ((before - fee).abs() < 0.005) return '${c.name} already pays ${usd(fee)} from that week.';
    feeRateChanges.add(FeeRateChange(
        collectorId: collectorId,
        effectiveWeek: week,
        previous: before,
        usd: round2(fee),
        ts: DateTime.now(),
        by: userName,
        note: note.trim()));
    c.weeklyFee = weeklyFeeFor(collectorId, weekStart(DateTime.now()));
    notifyListeners();
    return null;
  }

  // ── Activity feed ──

  List<TxItem> feed() {
    final items = <TxItem>[];
    for (final d in deposits) {
      items.add(TxItem(
        type: TxType.deposit,
        id: d.id,
        ts: d.ts,
        title: '${nameOf(d.funderId)} → ${nameOf(d.recipientId)}',
        subtitle: '${money(d.amount, d.currency)} @ ${rate(d.buyRate)}',
        amount: usd(d.usdOwed),
        search: '${d.reference} ${nameOf(d.funderId)} ${nameOf(d.recipientId)}',
        details: [
          ('Deposit ID', d.id),
          ('Date and time', fmtDateTime(d.ts)),
          ('Funder', nameOf(d.funderId)),
          ('Recipient', nameOf(d.recipientId)),
          ('Bank reference', d.reference),
          ('Funding amount', money(d.amount, d.currency)),
          ('Buy rate', '${rate(d.buyRate)} ${d.currency}/USD'),
          ('USD owed to funder', usd(d.usdOwed)),
          ('Funding remaining', money(depositRemaining(d), d.currency)),
        ],
      ));
    }
    for (final a in allocations) {
      final cur = allocCurrency(a);
      items.add(TxItem(
        type: TxType.allocation,
        id: a.id,
        ts: a.ts,
        title: nameOf(a.customerId),
        subtitle: '${money(a.amount, cur)} @ ${rate(a.sellRate)} · ${allocStatus(a).label}',
        amount: usd(a.usdDue),
        search: '${a.reference} ${a.depositId} ${nameOf(a.customerId)}',
        details: [
          ('Allocation ID', a.id),
          ('Date and time', fmtDateTime(a.ts)),
          ('Source deposit', a.depositId),
          ('Customer', nameOf(a.customerId)),
          ('Transfer reference', a.reference),
          ('Amount given', money(a.amount, cur)),
          ('Selling rate', '${rate(a.sellRate)} $cur/USD'),
          ('Customer USD due', usd(a.usdDue)),
          ('Funder cost', usd(round2(allocCost(a)))),
          ('Expected gross profit', usd(round2(allocProfit(a)))),
          ('USD paid', usd(allocPaid(a))),
          ('USD outstanding', usd(allocOutstanding(a))),
          ('Status', allocStatus(a).label),
        ],
      ));
    }
    for (final p in payments) {
      items.add(TxItem(
        type: TxType.receipt,
        collectorId: p.receiverId,
        id: p.groupId,
        ts: p.ts,
        title: '${nameOf(p.customerId)} → ${nameOf(p.receiverId)}',
        subtitle: '${p.lines.length} line${p.lines.length == 1 ? '' : 's'} · ${p.reference}',
        amount: usd(p.total),
        search: '${p.reference} ${nameOf(p.customerId)} ${nameOf(p.receiverId)}',
        details: [
          ('Payment group ID', p.groupId),
          ('Paid date and time', fmtDateTime(p.ts)),
          ('Customer', nameOf(p.customerId)),
          ('Received by', nameOf(p.receiverId)),
          ('Payment reference', p.reference),
          ('Total USD', usd(p.total)),
          for (final l in p.lines) (l.lineId, '${l.target(p.customerId)} · ${usd(l.usd)}'),
        ],
      ));
    }
    for (final h in handovers) {
      items.add(TxItem(
        type: TxType.handover,
        collectorId: h.collectorId,
        id: h.id,
        ts: h.ts,
        title: '${nameOf(h.collectorId)} → OWN',
        subtitle: h.reference,
        amount: usd(h.usd),
        search: '${h.reference} ${nameOf(h.collectorId)}',
        details: [
          ('Handover ID', h.id),
          ('Date and time', fmtDateTime(h.ts)),
          ('Collector', nameOf(h.collectorId)),
          ('USD received', usd(h.usd)),
          ('Reference', h.reference),
        ],
      ));
    }
    for (final p in funderPayments) {
      items.add(TxItem(
        type: TxType.funderPayment,
        id: p.id,
        ts: p.ts,
        title: 'OWN → ${nameOf(p.funderId)}',
        subtitle: p.reference,
        amount: usd(p.usd),
        search: '${p.reference} ${nameOf(p.funderId)}',
        details: [
          ('Payment ID', p.id),
          ('Date and time', fmtDateTime(p.ts)),
          ('Funder', nameOf(p.funderId)),
          ('USD paid', usd(p.usd)),
          ('Reference', p.reference),
          ('Funder balance now', usd(funderBalance(p.funderId))),
        ],
      ));
    }
    for (final f in feeEntries) {
      final charge = f.kind == FeeKind.charge;
      items.add(TxItem(
        type: charge ? TxType.feeCharge : TxType.feePayment,
        collectorId: f.collectorId,
        id: f.id,
        ts: f.ts,
        title: nameOf(f.collectorId),
        subtitle: 'Week of ${fmtDate(f.weekStart)}',
        amount: usd(f.usd),
        search: '${f.reference} ${nameOf(f.collectorId)}',
        details: [
          ('Fee entry ID', f.id),
          ('Type', charge ? 'Charge' : 'Payment'),
          ('Collector', nameOf(f.collectorId)),
          ('Week starting', fmtDate(f.weekStart)),
          ('Date and time', fmtDateTime(f.ts)),
          ('Amount', usd(f.usd)),
          ('Reference', f.reference),
        ],
      ));
    }
    items.sort((a, b) => b.ts.compareTo(a.ts));
    return items;
  }

  /// What the signed-in user may see: everything for staff; for a collector,
  /// only their own collections and handovers (fees are not shown to them).
  List<TxItem> visibleFeed() {
    final me = myCollector;
    final all = feed();
    return me == null
        ? all
        : all
            .where((t) => t.collectorId == me && (t.type == TxType.receipt || t.type == TxType.handover))
            .toList();
  }

  // ── Collector operation ──

  Iterable<Payment> collectedBy(String id, {DateTime? from, DateTime? before}) =>
      payments.where((p) => p.receiverId == id && (from == null || !p.ts.isBefore(from)) && _on(p.ts, before));
  Iterable<Handover> handedOverBy(String id, {DateTime? from, DateTime? before}) =>
      handovers.where((h) => h.collectorId == id && (from == null || !h.ts.isBefore(from)) && _on(h.ts, before));
  double collectedTotal(String id, {DateTime? from, DateTime? before}) =>
      _sum(collectedBy(id, from: from, before: before), (p) => p.total);
  double handedOverTotal(String id, {DateTime? from, DateTime? before}) =>
      _sum(handedOverBy(id, from: from, before: before), (h) => h.usd);

  /// Customer credit from payments beyond what was owed (positive = credit).
  double customerCredit(String id) =>
      _sum(paymentLines(customerId: id).where((e) => e.$2.isCredit), (e) => e.$2.usd);

  /// Everything the customer still owes on open items (opening + allocations).
  double itemsOutstanding(String customerId) {
    final c = account(customerId);
    if (c == null) return 0;
    return openingOutstanding(c).clamp(0, double.infinity) +
        _sum(allocations.where((a) => a.customerId == customerId),
            (a) => allocOutstanding(a).clamp(0, double.infinity).toDouble());
  }

  // ── Statements ──

  List<StatementLine> statement(String accountId) {
    final a = account(accountId)!;
    final lines = <StatementLine>[];
    if (a.openingUsd != 0) {
      lines.add(StatementLine(ts: cutover, description: 'Opening balance', reference: 'Cutover', change: a.openingUsd));
    }
    switch (a.type) {
      case AccountType.funder:
        for (final d in deposits.where((d) => d.funderId == a.id)) {
          lines.add(StatementLine(
              ts: d.ts,
              description: '${d.id} · ${money(d.amount, d.currency)} @ ${rate(d.buyRate)}',
              reference: d.reference,
              change: d.usdOwed));
        }
        for (final p in funderPayments.where((p) => p.funderId == a.id)) {
          lines.add(StatementLine(ts: p.ts, description: '${p.id} · Repayment', reference: p.reference, change: -p.usd));
        }
      case AccountType.customer:
        for (final x in allocations.where((x) => x.customerId == a.id)) {
          lines.add(StatementLine(
              ts: x.ts,
              description: '${x.id} · ${money(x.amount, allocCurrency(x))} @ ${rate(x.sellRate)}',
              reference: x.reference,
              change: x.usdDue));
        }
        for (final (p, l) in paymentLines(customerId: a.id)) {
          lines.add(StatementLine(
              ts: p.ts,
              description: '${l.lineId} · Paid to ${nameOf(p.receiverId)} for ${l.isCredit ? 'customer credit' : l.allocationId ?? 'opening debt'}',
              reference: p.reference,
              change: -l.usd));
        }
      case AccountType.collector:
        for (final p in payments.where((p) => p.receiverId == a.id)) {
          lines.add(StatementLine(
              ts: p.ts,
              description: '${p.groupId} · Collected from ${nameOf(p.customerId)}',
              reference: p.reference,
              change: p.total));
        }
        for (final h in handovers.where((h) => h.collectorId == a.id)) {
          lines.add(StatementLine(ts: h.ts, description: '${h.id} · Handed over to OWN', reference: h.reference, change: -h.usd));
        }
    }
    return _running(lines);
  }

  List<StatementLine> feeLedger(String collectorId) {
    final lines = [
      for (final f in feeEntries.where((f) => f.collectorId == collectorId))
        StatementLine(
            ts: f.ts,
            description: '${f.id} · ${f.kind == FeeKind.charge ? 'Charge' : 'Payment'} · week of ${fmtDate(f.weekStart)}',
            reference: f.reference,
            change: f.kind == FeeKind.charge ? f.usd : -f.usd),
    ];
    return _running(lines);
  }

  List<StatementLine> _running(List<StatementLine> lines) {
    lines.sort((x, y) => x.ts.compareTo(y.ts));
    var bal = 0.0;
    for (final l in lines) {
      bal += l.change;
      l.balance = bal;
    }
    return lines;
  }

  // ── Checks & reconciliation ──

  List<CheckResult> checks() {
    final over = deposits.where((d) => depositRemaining(d) < -0.005).toList();
    final overpaid = allocations.where((a) => allocStatus(a) == PayStatus.overpaid).toList();
    final negHeld = ofType(AccountType.collector, activeOnly: false).where((c) => collectorHeld(c.id) < -0.005).toList();
    final advances = ofType(AccountType.funder, activeOnly: false).where((f) => funderBalance(f.id) < -0.005).toList();
    final unpaid = feesUnpaid(null);
    final inCredit = ofType(AccountType.customer, activeOnly: false).where((c) => customerDebt(c.id) < -0.005).toList();

    // Total USD that entered the operation vs where it is now.
    final expected = ownOpeningCash +
        _sum(ofType(AccountType.collector, activeOnly: false), (c) => c.openingUsd) +
        _sum(payments, (p) => p.total) -
        _sum(funderPayments, (p) => p.usd) -
        feesPaid(null);
    final actual = ownCash() + totalCollectorHeld();
    final diff = round2(expected - actual);

    return [
      CheckResult('USD custody reconciliation',
          'Expected ${usd(expected)} · own cash + collectors ${usd(actual)} · difference ${usd(diff)}',
          ok: diff.abs() < 0.005),
      CheckResult('Over-allocated deposits',
          over.isEmpty ? 'None' : over.map((d) => d.id).join(', '), ok: over.isEmpty),
      CheckResult('Overpaid allocations',
          overpaid.isEmpty ? 'None' : overpaid.map((a) => a.id).join(', '), ok: overpaid.isEmpty),
      CheckResult('Collectors with negative cash held',
          negHeld.isEmpty ? 'None' : negHeld.map((c) => c.name).join(', '), ok: negHeld.isEmpty),
      CheckResult('Own cash position',
          usd(ownCash()), ok: ownCash() >= -0.005),
      CheckResult('Funder advances',
          advances.isEmpty
              ? 'None'
              : advances.map((f) => '${f.name} ${usd(-funderBalance(f.id))}').join(', '),
          info: true),
      CheckResult('Unpaid collector fees', usd(unpaid), info: true),
      CheckResult('Customers in credit (paid more than owed)',
          inCredit.isEmpty ? 'None' : inCredit.map((c) => '${c.name} ${usd(-customerDebt(c.id))}').join(', '),
          info: true),
    ];
  }

  // ── Demo data ──

  void _clear() {
    accounts.clear();
    currencies.clear();
    deposits.clear();
    allocations.clear();
    payments.clear();
    handovers.clear();
    funderPayments.clear();
    feeEntries.clear();
    feeRateChanges.clear();
  }

  static DateTime _at(int daysAgo, int hour, [int minute = 0]) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day - daysAgo, hour, minute);
  }

  /// A realistic week of activity for demonstrations.
  void loadDemo() {
    _clear();
    cutover = dayStart(DateTime.now().subtract(const Duration(days: 30)));
    ownOpeningCash = 5000;
    currencies.addAll([Currency('ZAR'), Currency('USD'), Currency('USDT')]);
    accounts.addAll([
      Account(id: 'F01', name: 'Irfan', type: AccountType.funder),
      Account(id: 'F02', name: 'Moyo Capital', type: AccountType.funder),
      Account(id: 'A01', name: 'Tawanda', type: AccountType.customer, openingUsd: 150),
      Account(id: 'A02', name: 'Rudo', type: AccountType.customer),
      Account(id: 'CL01', name: 'Chipo Traders', type: AccountType.customer, kind: CustomerKind.client),
      Account(id: 'C01', name: 'Tanaka Moyo', type: AccountType.collector, weeklyFee: 20,
          username: 'tanaka', mobile: '+263771000101', email: 'tanaka@clearflow.app'),
      Account(id: 'C02', name: 'Farai Dube', type: AccountType.collector, weeklyFee: 15,
          username: 'farai', mobile: '+263772000202'),
    ]);
    deposits.addAll([
      Deposit(id: 'DEP-0001', ts: _at(6, 9, 15), funderId: 'F01', recipientId: null, reference: 'FNB 448120', currency: 'ZAR', amount: 180000, buyRate: 18.00),
      Deposit(id: 'DEP-0002', ts: _at(5, 11, 40), funderId: 'F02', recipientId: null, reference: 'TRC20 9f3a…c21', currency: 'USDT', amount: 5000, buyRate: 1.00),
      Deposit(id: 'DEP-0003', ts: _at(3, 10, 5), funderId: 'F01', recipientId: 'A02', reference: 'ABSA 771902', currency: 'ZAR', amount: 36000, buyRate: 18.20),
    ]);
    allocations.addAll([
      Allocation(id: 'ALC-0001', ts: _at(6, 13, 0), reference: 'TRF-1001', depositId: 'DEP-0001', customerId: 'A01', amount: 85000, sellRate: 17.00),
      Allocation(id: 'ALC-0002', ts: _at(4, 15, 30), reference: 'TRF-1002', depositId: 'DEP-0001', customerId: 'CL01', amount: 54000, sellRate: 17.20),
      Allocation(id: 'ALC-0003', ts: _at(5, 14, 10), reference: 'TRF-1003', depositId: 'DEP-0002', customerId: 'A02', amount: 3000, sellRate: 0.975),
      Allocation(id: 'ALC-0004', ts: _at(3, 10, 20), reference: 'TRF-1004', depositId: 'DEP-0003', customerId: 'A02', amount: 36000, sellRate: 17.60),
    ]);
    payments.addAll([
      Payment(groupId: 'PAY-0001', ts: _at(4, 9, 0), customerId: 'A01', receiverId: null, reference: 'Cash office', lines: [
        PaymentLine(lineId: 'PAY-0001-1', allocationId: null, usd: 150),
        PaymentLine(lineId: 'PAY-0001-2', allocationId: 'ALC-0001', usd: 2850),
      ]),
      Payment(groupId: 'PAY-0002', ts: _at(2, 12, 0), customerId: 'A01', receiverId: 'C01', reference: 'Mbare collection', lines: [
        PaymentLine(lineId: 'PAY-0002-1', allocationId: 'ALC-0001', usd: 1500),
      ]),
      Payment(groupId: 'PAY-0003', ts: _at(2, 16, 45), customerId: 'CL01', receiverId: 'C02', reference: 'Avondale collection', lines: [
        PaymentLine(lineId: 'PAY-0003-1', allocationId: 'ALC-0002', usd: 3139.53),
      ]),
      Payment(groupId: 'PAY-0004', ts: _at(1, 10, 30), customerId: 'A02', receiverId: null, reference: 'Cash office', lines: [
        PaymentLine(lineId: 'PAY-0004-1', allocationId: 'ALC-0003', usd: 1000),
      ]),
    ]);
    handovers.addAll([
      Handover(id: 'HO-0001', ts: _at(1, 17, 0), collectorId: 'C01', usd: 1000, reference: 'Evening drop'),
      Handover(id: 'HO-0002', ts: _at(1, 17, 20), collectorId: 'C02', usd: 2500, reference: 'Evening drop'),
    ]);
    funderPayments.addAll([
      FunderPayment(id: 'FP-0001', ts: _at(2, 9, 30), funderId: 'F01', usd: 6000, reference: 'Settlement #1'),
      FunderPayment(id: 'FP-0002', ts: _at(1, 11, 0), funderId: 'F02', usd: 2000, reference: 'Settlement #1'),
    ]);
    final wk = weekStart(DateTime.now().subtract(const Duration(days: 7)));
    feeEntries.addAll([
      FeeEntry(id: 'FEE-0001', collectorId: 'C01', weekStart: wk, kind: FeeKind.charge, ts: _at(1, 18, 0), usd: 20, reference: 'Weekly fee'),
      FeeEntry(id: 'FEE-0002', collectorId: 'C02', weekStart: wk, kind: FeeKind.charge, ts: _at(1, 18, 0), usd: 15, reference: 'Weekly fee'),
      FeeEntry(id: 'FEE-0003', collectorId: 'C01', weekStart: wk, kind: FeeKind.payment, ts: _at(1, 18, 30), usd: 20, reference: 'EcoCash'),
    ]);
    notifyListeners();
  }

  /// The end-to-end example from the design, starting from zero balances.
  void loadWorkedExample() {
    _clear();
    cutover = dayStart(DateTime.now().subtract(const Duration(days: 7)));
    ownOpeningCash = 0;
    currencies.addAll([Currency('ZAR'), Currency('USD')]);
    accounts.addAll([
      Account(id: 'F01', name: 'Irfan', type: AccountType.funder),
      Account(id: 'A01', name: 'Tawanda', type: AccountType.customer),
      Account(id: 'C01', name: 'Tanaka Moyo', type: AccountType.collector, weeklyFee: 20,
          username: 'tanaka', mobile: '+263771000101', email: 'tanaka@clearflow.app'),
    ]);
    deposits.add(Deposit(id: 'DEP-0001', ts: _at(1, 8), funderId: 'F01', recipientId: null, reference: 'EX-DEP', currency: 'ZAR', amount: 18000, buyRate: 18));
    allocations.add(Allocation(id: 'ALC-0001', ts: _at(1, 9), reference: 'EX-TRF', depositId: 'DEP-0001', customerId: 'A01', amount: 8500, sellRate: 17));
    payments.addAll([
      Payment(groupId: 'PAY-0001', ts: _at(1, 10), customerId: 'A01', receiverId: null, reference: 'EX-PAY-OWN', lines: [PaymentLine(lineId: 'PAY-0001-1', allocationId: 'ALC-0001', usd: 200)]),
      Payment(groupId: 'PAY-0002', ts: _at(1, 11), customerId: 'A01', receiverId: 'C01', reference: 'EX-PAY-COL', lines: [PaymentLine(lineId: 'PAY-0002-1', allocationId: 'ALC-0001', usd: 300)]),
    ]);
    handovers.add(Handover(id: 'HO-0001', ts: _at(1, 12), collectorId: 'C01', usd: 250, reference: 'EX-HO'));
    funderPayments.add(FunderPayment(id: 'FP-0001', ts: _at(1, 13), funderId: 'F01', usd: 400, reference: 'EX-FP'));
    final wk = weekStart(_at(1, 0));
    feeEntries.addAll([
      FeeEntry(id: 'FEE-0001', collectorId: 'C01', weekStart: wk, kind: FeeKind.charge, ts: _at(1, 14), usd: 20, reference: 'EX-CHG'),
      FeeEntry(id: 'FEE-0002', collectorId: 'C01', weekStart: wk, kind: FeeKind.payment, ts: _at(1, 15), usd: 10, reference: 'EX-FEE'),
    ]);
    notifyListeners();
  }

  /// Runs the worked example on a separate ledger and returns
  /// (measure, expected, actual) for every figure in the design.
  static List<(String, double, double)> runAcceptanceTest() {
    final s = AppState._()..loadWorkedExample();
    final dep = s.deposits.first;
    return [
      ('USD owed to funder on deposit', 1000, dep.usdOwed),
      ('Customer USD due on allocation', 500, s.allocations.first.usdDue),
      ('Expected gross profit', 27.78, round2(s.expectedProfit())),
      ('ZAR remaining on deposit', 9500, s.depositRemaining(dep)),
      ('Customer debt', 0, s.customerDebt('A01')),
      ('Own USD cash', 40, s.ownCash()),
      ('Collector cash held', 50, s.collectorHeld('C01')),
      ('Funder payable', 600, s.funderBalance('F01')),
      ('Unpaid collector fees', 10, s.feesUnpaid(null)),
      ('Expected profit after fees', 7.78, round2(s.profitAfterFees())),
    ];
  }
}
