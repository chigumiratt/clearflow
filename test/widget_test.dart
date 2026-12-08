import 'package:cash_it/data/app_state.dart';
import 'package:cash_it/main.dart';
import 'package:cash_it/screens/accounts.dart';
import 'package:cash_it/screens/collections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Worked example matches every figure in the design', () {
    for (final (label, expected, actual) in AppState.runAcceptanceTest()) {
      expect(actual, closeTo(expected, 0.005), reason: label);
    }
  });

  test('Over-allocation is rejected', () {
    final s = AppState.instance..loadWorkedExample();
    final err = s.addAllocation(
      Allocation(
        id: 'X',
        ts: DateTime.now(),
        reference: '',
        depositId: 'DEP-0001',
        customerId: 'A01',
        amount: 9600,
        sellRate: 17,
      ),
    );
    expect(err, isNotNull);
    s.loadDemo();
  });

  test('Demo accounts sign in with their own role and permissions', () {
    final s = AppState.instance;
    expect(s.signIn('viewer@clearflow.app', 'wrong'), isNotNull);
    expect(s.signIn('nobody@clearflow.app', kDemoPassword), isNotNull);
    expect(s.signIn(' Admin@ClearFlow.app ', kDemoPassword), isNull);
    expect(s.role, 'Admin');
    expect(s.can(Perm.reverse), isTrue);
    expect(s.signIn('viewer@clearflow.app', kDemoPassword), isNull);
    expect(s.can(Perm.recordFunding), isFalse);
    expect(s.signIn('operator@clearflow.app', kDemoPassword), isNull);
  });

  test('A collector login sees only their own operation', () {
    final s = AppState.instance..loadDemo();
    expect(s.signIn('farai', kDemoPassword), isNull);
    expect(s.myCollector, 'C02');
    final feed = s.visibleFeed();
    expect(feed, isNotEmpty);
    expect(feed.every((t) => t.collectorId == 'C02'), isTrue);
    expect(feed.any((t) => t.type == TxType.deposit), isFalse);
    expect(
      feed.any(
        (t) => t.type == TxType.feeCharge || t.type == TxType.feePayment,
      ),
      isFalse,
      reason: 'collectors never see fees',
    );
    expect(s.signIn('operator@clearflow.app', kDemoPassword), isNull);
    expect(s.visibleFeed().length, s.feed().length);
  });

  test(
    'Under- and over-payments are accepted; the extra becomes customer credit',
    () {
      final s = AppState.instance..loadDemo();
      final c = s.customers.first.id;
      final owed = s.customerDebt(c);
      final items = s.itemsOutstanding(c);
      expect(owed, greaterThan(0));

      // Pays nothing towards items but asks for credit: rejected.
      expect(
        s.addPayment(
          Payment(
            groupId: 'T1',
            ts: DateTime.now(),
            customerId: c,
            receiverId: 'C02',
            reference: '',
            lines: [
              PaymentLine(lineId: 'T1-1', allocationId: kCredit, usd: 50),
            ],
          ),
        ),
        isNotNull,
      );

      // Pays every item in full plus $50 extra.
      final lines = <PaymentLine>[
        if (s.openingOutstanding(s.account(c)!) > 0.005)
          PaymentLine(
            lineId: 'T2-o',
            allocationId: null,
            usd: s.openingOutstanding(s.account(c)!),
          ),
        for (final a in s.allocations.where(
          (a) => a.customerId == c && s.allocOutstanding(a) > 0.005,
        ))
          PaymentLine(
            lineId: 'T2-${a.id}',
            allocationId: a.id,
            usd: s.allocOutstanding(a),
          ),
        PaymentLine(lineId: 'T2-c', allocationId: kCredit, usd: 50),
      ];
      final held = s.collectorHeld('C02');
      expect(
        s.addPayment(
          Payment(
            groupId: 'T2',
            ts: DateTime.now(),
            customerId: c,
            receiverId: 'C02',
            reference: '',
            lines: lines,
          ),
        ),
        isNull,
      );
      expect(s.customerDebt(c), closeTo(owed - items - 50, 0.005));
      expect(s.customerCredit(c), closeTo(50, 0.005));
      expect(s.collectorHeld('C02'), closeTo(held + items + 50, 0.005));
      expect(s.checks().first.ok, isTrue, reason: 'custody still reconciles');
      s.loadDemo();
    },
  );

  test(
    'Only an Admin can change a weekly fee; it applies from the chosen week',
    () {
      final s = AppState.instance..loadDemo();
      final now = DateTime.now();
      final thisWeek = DateTime(
        now.year,
        now.month,
        now.day - (now.weekday - 1),
      );
      final nextWeek = thisWeek.add(const Duration(days: 7));
      final charged = s.feesCharged('C02');

      expect(s.signIn('operator@clearflow.app', kDemoPassword), isNull);
      expect(s.setWeeklyFee('C02', 25, nextWeek), isNotNull);

      expect(s.signIn('admin@clearflow.app', kDemoPassword), isNull);
      expect(s.setWeeklyFee('C02', -1, nextWeek), isNotNull);
      expect(s.setWeeklyFee('C02', 25, nextWeek), isNull);
      expect(s.weeklyFeeFor('C02', thisWeek), 15);
      expect(s.weeklyFeeFor('C02', nextWeek), 25);
      expect(s.scheduledFee('C02')?.usd, 25);
      expect(s.feesCharged('C02'), charged, reason: 'past charges unchanged');

      expect(s.setWeeklyFee('C02', 18, thisWeek), isNull);
      expect(s.weeklyFeeFor('C02', thisWeek), 18);
      expect(s.account('C02')!.weeklyFee, 18);
      expect(s.weeklyFeeFor('C02', nextWeek), 25);

      s.signIn('operator@clearflow.app', kDemoPassword);
      s.loadDemo();
    },
  );

  test(
    'New collector needs full name, username and mobile; email optional; can sign in',
    () {
      final s = AppState.instance..loadDemo();
      Account col({
        String name = 'Rufaro Banda',
        String user = 'rufaro',
        String mobile = '+263 77 555 0101',
        String email = '',
      }) => Account(
        id: s.nextAccountId(AccountType.collector, CustomerKind.agent),
        name: name,
        type: AccountType.collector,
        username: user,
        mobile: mobile,
        email: email,
      );

      expect(s.addAccount(col(name: '')), isNotNull);
      expect(
        s.addAccount(col(user: 'x')),
        isNotNull,
        reason: 'username too short',
      );
      expect(
        s.addAccount(col(user: 'farai')),
        isNotNull,
        reason: 'username taken',
      );
      expect(
        s.addAccount(col(user: 'admin')),
        isNotNull,
        reason: 'staff username taken',
      );
      expect(s.addAccount(col(mobile: '12')), isNotNull);
      expect(
        s.addAccount(col(mobile: '+263772000202')),
        isNotNull,
        reason: 'mobile already used',
      );
      expect(s.addAccount(col(email: 'not-an-email')), isNotNull);
      expect(
        s.addAccount(col(email: 'tanaka@clearflow.app')),
        isNotNull,
        reason: 'email already used',
      );
      expect(s.addAccount(col()), isNull, reason: 'email is optional');
      expect(s.account('C03')!.mobile, '+263775550101');

      expect(s.signIn('Rufaro', kDemoPassword), isNull);
      expect(s.myCollector, 'C03');
      expect(
        s.signIn('tanaka@clearflow.app', kDemoPassword),
        isNull,
        reason: 'email also works',
      );
      expect(s.signIn('operator', kDemoPassword), isNull);
      s.loadDemo();
    },
  );

  test(
    'A collector cannot hand over more than they collected and still hold',
    () {
      final s = AppState.instance..loadDemo();
      final held = s.collectorHeld('C02');
      Handover ho(double v) => Handover(
        id: 'T',
        ts: DateTime.now(),
        collectorId: 'C02',
        usd: v,
        reference: '',
      );
      expect(s.addHandover(ho(held + 0.01)), isNotNull);
      expect(s.addHandover(ho(held)), isNull);
      expect(s.collectorHeld('C02'), closeTo(0, 0.005));
      expect(s.addHandover(ho(1)), isNotNull);
      s.loadDemo();
    },
  );

  testWidgets('New account form shows the collector fields', (tester) async {
    AppState.instance.signIn('admin', kDemoPassword);
    await tester.pumpWidget(const MaterialApp(home: AccountFormScreen()));
    expect(find.text('Username *'), findsNothing);
    await tester.tap(find.text('Collector'));
    await tester.pumpAndSettle();
    for (final label in [
      'Full name *',
      'Username *',
      'Mobile number *',
      'Email (optional)',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await tester.enterText(
      find.widgetWithText(TextField, 'Full name *'),
      'Rufaro Banda',
    );
    await tester.pump();
    expect(
      find.text('rufaro'),
      findsOneWidget,
      reason: 'username suggested from first name',
    );
    AppState.instance.signIn('operator', kDemoPassword);
  });

  testWidgets(
    'A collector can post any amount: part payment or more than owed',
    (tester) async {
      final s = AppState.instance..loadDemo();
      s.signIn('farai', kDemoPassword);
      tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final owed = s.customerDebt('A02');
      final held = s.collectorHeld('C02');

      Future<void> pay(String amount) async {
        // A fresh app each time (the previous form popped its own route).
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: const ReceiptFormScreen(customerId: 'A02'),
          ),
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'USD received'),
          amount,
        );
        await tester.pump();
        await tester.tap(find.text('Post payment'));
        await tester.pump();
      }

      await pay('10'); // far less than owed
      expect(s.customerDebt('A02'), closeTo(owed - 10, 0.005));
      await pay('9999'); // far more than owed
      expect(s.customerDebt('A02'), closeTo(owed - 10 - 9999, 0.005));
      expect(s.customerCredit('A02'), greaterThan(0));
      expect(s.collectorHeld('C02'), closeTo(held + 10009, 0.005));
      expect(s.checks().first.ok, isTrue);

      s.signIn('operator', kDemoPassword);
      s.loadDemo();
    },
  );

  testWidgets('App starts on the splash and reaches the login screen', (
    tester,
  ) async {
    await tester.pumpWidget(const ClearFlowApp());
    expect(find.text('ClearFlow'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
  });
}
