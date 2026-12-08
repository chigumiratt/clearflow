import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../util/format.dart';
import '../widgets/common.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

const _collectorTypes = {TxType.receipt, TxType.handover};

class _ActivityScreenState extends State<ActivityScreen> {
  final _types = <TxType>{};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Activity'), automaticallyImplyLeading: false),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final items = app
              .visibleFeed()
              .where((t) => _types.isEmpty || _types.contains(t.type))
              .where((t) => _query.isEmpty || '${t.id} ${t.title} ${t.search}'.toLowerCase().contains(_query))
              .toList();

          // Group by day.
          final children = <Widget>[];
          DateTime? day;
          for (final t in items) {
            final d = dayStart(t.ts);
            if (d != day) {
              day = d;
              children.add(Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
                child: Text(fmtDate(d), style: TextStyle(fontWeight: FontWeight.w700, color: mutedColor(context))),
              ));
            }
            children.add(Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Card(clipBehavior: Clip.antiAlias, child: TxTile(t)),
            ));
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              SearchField(hint: 'Search ID, reference or name', onChanged: (v) => setState(() => _query = v.toLowerCase())),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final t in TxType.values.where((t) => !app.isCollector || _collectorTypes.contains(t)))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        avatar: Icon(txIcon(t), size: 16, color: txColor(t)),
                        label: Text(t.label),
                        selected: _types.contains(t),
                        onSelected: (v) => setState(() => v ? _types.add(t) : _types.remove(t)),
                      ),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('${items.length} transactions', style: TextStyle(color: mutedColor(context))),
              ),
              if (items.isEmpty) const EmptyState('No matching transactions'),
              ...children,
            ],
          );
        },
      ),
    );
  }
}
