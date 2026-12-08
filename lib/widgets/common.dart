import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../theme.dart';
import '../util/format.dart';

AppState get app => AppState.instance;

void go(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

void toast(BuildContext context, String message, {bool error = false, SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? Brand.danger : null,
      behavior: SnackBarBehavior.floating,
      action: action,
    ));
}

Color mutedColor(BuildContext context) => Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6);

// ───────────────────────────── Branding ─────────────────────────────

class ClearFlowLogo extends StatelessWidget {
  const ClearFlowLogo({super.key, this.size = 40});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: const LinearGradient(
          colors: [Brand.emerald, Color(0xFF1FC2A9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Icon(Icons.waves_rounded, color: Colors.white, size: size * 0.6),
    );
  }
}

// ───────────────────────────── Cards & rows ─────────────────────────────

class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.caption,
    this.onTap,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? caption;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: color, size: 18),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 12.5, color: mutedColor(context))),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                  ),
                  if (caption != null)
                    Text(caption!, style: TextStyle(fontSize: 11, color: mutedColor(context)), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Row(
        children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.bold = false, this.color});
  final String label;
  final String value;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 5, child: Text(label, style: TextStyle(color: mutedColor(context)))),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Text(value,
                textAlign: TextAlign.right,
                style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w500, color: color)),
          ),
        ],
      ),
    );
  }
}

/// Tinted box that shows live calculations inside forms.
class PreviewCard extends StatelessWidget {
  const PreviewCard({super.key, required this.title, required this.rows, this.warning});
  final String title;
  final List<(String, String)> rows;
  final String? warning;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Brand.emerald.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Brand.emerald.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.calculate_outlined, size: 18, color: Brand.emerald),
            const SizedBox(width: 6),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.emerald)),
          ]),
          const SizedBox(height: 4),
          for (final r in rows) InfoRow(r.$1, r.$2),
          if (warning != null) ...[
            const SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.warning_amber_rounded, size: 18, color: Brand.warning),
              const SizedBox(width: 6),
              Expanded(child: Text(warning!, style: const TextStyle(color: Brand.warning, fontWeight: FontWeight.w600))),
            ]),
          ],
        ],
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final PayStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      PayStatus.unpaid => Brand.danger,
      PayStatus.partPaid => Brand.warning,
      PayStatus.paid => Brand.emerald,
      PayStatus.overpaid => Brand.purple,
    };
    return Pill(status.label, color);
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, this.color, {super.key});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.message, {super.key, this.icon = Icons.inbox_outlined});
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(children: [
        Icon(icon, size: 48, color: mutedColor(context)),
        const SizedBox(height: 10),
        Text(message, textAlign: TextAlign.center, style: TextStyle(color: mutedColor(context))),
      ]),
    );
  }
}

class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.onChanged, this.hint = 'Search'});
  final ValueChanged<String> onChanged;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onChanged,
      decoration: InputDecoration(hintText: hint, prefixIcon: const Icon(Icons.search), isDense: true),
    );
  }
}

// ───────────────────────────── Transactions ─────────────────────────────

IconData txIcon(TxType t) => switch (t) {
      TxType.deposit => Icons.account_balance_outlined,
      TxType.allocation => Icons.call_split_rounded,
      TxType.receipt => Icons.payments_outlined,
      TxType.handover => Icons.move_down_rounded,
      TxType.funderPayment => Icons.north_east_rounded,
      TxType.feeCharge => Icons.receipt_long_outlined,
      TxType.feePayment => Icons.price_check_rounded,
    };

Color txColor(TxType t) => switch (t) {
      TxType.deposit => Brand.info,
      TxType.allocation => Brand.purple,
      TxType.receipt => Brand.emerald,
      TxType.handover => const Color(0xFF138D75),
      TxType.funderPayment => Brand.warning,
      TxType.feeCharge => Brand.danger,
      TxType.feePayment => const Color(0xFF7D6608),
    };

class TxTile extends StatelessWidget {
  const TxTile(this.item, {super.key});
  final TxItem item;

  @override
  Widget build(BuildContext context) {
    final c = txColor(item.type);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: CircleAvatar(backgroundColor: c.withValues(alpha: 0.14), child: Icon(txIcon(item.type), color: c, size: 20)),
      title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text('${item.type.label} · ${item.id}\n${fmtDateTime(item.ts)}',
          style: TextStyle(fontSize: 12, color: mutedColor(context))),
      isThreeLine: true,
      trailing: Text(item.amount, style: const TextStyle(fontWeight: FontWeight.w700)),
      onTap: () => showDetailsSheet(context, item.type.label, item.details),
    );
  }
}

Future<void> showDetailsSheet(BuildContext context, String title, List<(String, String)> rows,
    {List<Widget> actions = const []}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.92,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final r in rows) ...[InfoRow(r.$1, r.$2), const Divider()],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              toast(context, 'Reversals will be available once the backend is connected.');
            },
            icon: const Icon(Icons.undo_rounded),
            label: const Text('Request reversal'),
          ),
          ...actions,
        ],
      ),
    ),
  );
}

// ───────────────────────────── Form helpers ─────────────────────────────

Widget amountField(TextEditingController c, String label,
    {String? prefix, String? suffix, String? helper, ValueChanged<String>? onChanged}) {
  return TextField(
    controller: c,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    onChanged: onChanged,
    decoration: InputDecoration(labelText: label, prefixText: prefix, suffixText: suffix, helperText: helper),
  );
}

Widget textField(TextEditingController c, String label, {String? helper, IconData? icon}) {
  return TextField(
    controller: c,
    decoration: InputDecoration(labelText: label, helperText: helper, prefixIcon: icon == null ? null : Icon(icon)),
  );
}

/// Account picker. When [includeOwn] is set, the value [kOwn] means OWN.
Widget accountPicker({
  required String label,
  required List<Account> items,
  required String? value,
  required ValueChanged<String?> onChanged,
  bool includeOwn = false,
  String ownLabel = 'OWN (my business)',
  String? helper,
}) {
  return DropdownButtonFormField<String>(
    key: ValueKey('$label-$value-${items.length}'),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label, helperText: helper),
    items: [
      if (includeOwn) DropdownMenuItem(value: kOwn, child: Text(ownLabel)),
      for (final a in items) DropdownMenuItem(value: a.id, child: Text('${a.name} · ${a.id}')),
    ],
    onChanged: onChanged,
  );
}

class DateTimeTile extends StatelessWidget {
  const DateTimeTile({super.key, required this.value, required this.onChanged, this.label = 'Effective date and time'});
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final v = await pickDateTime(context, value);
        if (v != null) onChanged(v);
      },
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.event_outlined)),
        child: Text(fmtDateTime(value)),
      ),
    );
  }
}

Future<DateTime?> pickDateTime(BuildContext context, DateTime initial) async {
  final d = await showDatePicker(context: context, initialDate: initial, firstDate: DateTime(2020), lastDate: DateTime(2100));
  if (d == null || !context.mounted) return null;
  final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
  if (t == null) return null;
  return DateTime(d.year, d.month, d.day, t.hour, t.minute);
}

/// Standard scaffold for an entry form: scrollable fields and a pinned submit button.
class FormScaffold extends StatelessWidget {
  const FormScaffold({super.key, required this.title, required this.children, required this.submitLabel, required this.onSubmit, this.idLabel, this.permission});
  final String title;
  final String? idLabel;
  final List<Widget> children;
  final String submitLabel;
  final VoidCallback? onSubmit;

  /// When set and the signed-in role lacks it, posting is disabled.
  final Perm? permission;

  @override
  Widget build(BuildContext context) {
    final allowed = permission == null || app.can(permission!);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          if (!allowed)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Card(
                color: Brand.warning.withValues(alpha: 0.12),
                child: ListTile(
                  leading: const Icon(Icons.lock_outline, color: Brand.warning),
                  title: Text('${app.role} accounts can’t do this'),
                  subtitle: Text('Needs permission: ${permission!.label}. Sign in as another demo account to post.'),
                ),
              ),
            ),
          if (idLabel != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(children: [
                Icon(Icons.tag, size: 16, color: mutedColor(context)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(idLabel!,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: mutedColor(context), fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: 8),
                const Pill('Draft', Brand.info),
              ]),
            ),
          for (final c in children) Padding(padding: const EdgeInsets.only(bottom: 14), child: c),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(onPressed: allowed ? onSubmit : null, child: Text(submitLabel)),
        ),
      ),
    );
  }
}

class SummaryBanner extends StatelessWidget {
  const SummaryBanner({super.key, required this.items});
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Brand.teal, Color(0xFF16606B)]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (final i in items)
            Expanded(
              child: Column(children: [
                Text(i.$1, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
                const SizedBox(height: 4),
                FittedBox(child: Text(i.$2, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16))),
              ]),
            ),
        ],
      ),
    );
  }
}
