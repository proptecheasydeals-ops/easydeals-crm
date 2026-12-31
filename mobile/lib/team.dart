import 'package:material_ui/material_ui.dart';

import 'core.dart';
import 'kpi.dart';
import 'lists.dart';
import 'ui.dart';
import 'web.dart';

/// Admin: who has how many leads, and the tools to manage the team.
class TeamPage extends StatelessWidget {
  const TeamPage({super.key});
  @override
  Widget build(BuildContext context) => Loader<(List<Rec>, int, int)>(
      load: () async {
        final r = await Future.wait<dynamic>([
          sb.rpc('lead_counts'),
          sb.from('dup_requests').count().eq('status', 'pending'),
          sb.from('areas').count().eq('status', 'pending').then<dynamic>((v) => v, onError: (_) => 0),
        ]);
        return ((r[0] as List).cast<Rec>(), r[1] as int, r[2] as int);
      },
      builder: (c, d) {
        final rows = d.$1;
        Widget person(String title, String sub, Iterable<Rec> mine, String? uid) {
          final by = <String, int>{};
          for (final x in mine) {
            by.update(s(x['status']), (v) => v + intOf(x['n']), ifAbsent: () => intOf(x['n']));
          }
          final total = by.values.fold(0, (a, b) => a + b);
          return Box(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)), Text(sub, style: tMu)])),
              Text('$total', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: cPr)),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in st.entries)
                if ((by[e.key] ?? 0) > 0) _count(e.key, by[e.key]!)
            ]),
            const SizedBox(height: 12),
            Row(children: [
              if (uid != null) ...[Expanded(child: FilledButton(onPressed: () => push(context, DailyPage(uid)), child: const Text('Daily report'))), const SizedBox(width: 8)],
              Expanded(
                  child: OutlinedButton(
                      onPressed: () => openWeb(context, 'index.html', 'Transfer leads', js: "openXfer('${uid ?? '__pool'}')"), child: Text(uid == null ? 'Give these leads' : 'Transfer leads'))),
            ]),
          ]));
        }

        final pool = rows.where((x) => x['tc_id'] == null && x['fe_id'] == null).toList();
        return ListView(padding: const EdgeInsets.all(14), children: [
          Group([
            NumRow(Icons.content_copy, 'Duplicate requests', sub: 'Allow or reject', value: d.$2 > 0 ? '${d.$2}' : null, onTap: () => push(context, const DupPage())),
            if (d.$3 > 0) NumRow(Icons.map_outlined, 'New area requests', value: '${d.$3}', onTap: () => openWeb(context, 'index.html', 'Zones and areas', js: "go('zones')")),
            NumRow(Icons.assignment_ind_outlined, 'Assign buyers and properties', onTap: () => openWeb(context, 'buyers.html#team', 'Assign work')),
            NumRow(Icons.manage_accounts_outlined, 'Names, roles, duplicate numbers', sub: 'Also the transfer history', onTap: () => openWeb(context, 'index.html', 'Team', js: "go('team')")),
          ]),
          const Sec('Who has how many leads'),
          for (final p in team('telecaller')) person(s(p['name']), 'Telecaller', rows.where((x) => x['tc_id'] == p['id']), s(p['id'])),
          for (final p in team('fe')) person(s(p['name']), 'Field Executive', rows.where((x) => x['fe_id'] == p['id']), s(p['id'])),
          if (pool.isNotEmpty) person('Not given to anyone', 'Pool', pool, null),
        ]);
      });

  Widget _count(String k, int n) {
    final p = statusPill(k);
    return Pill('${p.text} $n', fg: p.fg, bg: p.bg);
  }
}

class DupPage extends StatelessWidget {
  const DupPage({super.key});

  Future<void> _decide(BuildContext c, Rec x, bool ok) async {
    var note = '';
    if (ok) {
      if (!await ask(c, 'Allow this duplicate?', 'A new lead will be made with a DUPLICATE tag and given to ${pName(x['requested_by'])}.', 'Allow')) return;
    } else {
      final t = TextEditingController();
      final r = await showDialog<bool>(
          context: c,
          builder: (c) => AlertDialog(
              title: const Text('Reject this request?'),
              content: TextField(controller: t, decoration: const InputDecoration(hintText: 'Reason (optional)')),
              actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Reject'))]));
      if (r != true) return;
      note = t.text.trim();
    }
    try {
      ok ? await sb.rpc('approve_dup', params: {'p_id': x['id']}) : await sb.rpc('reject_dup', params: {'p_id': x['id'], 'p_note': note});
      toast(ok ? 'Allowed. New lead made.' : 'Rejected');
      dataChanged();
    } catch (e) {
      toast(errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) => PageOf(
      'Duplicate requests',
      Loader<(List<Rec>, Map<String, Rec>)>(load: () async {
        final r = await sb.from('dup_requests').select('*').order('requested_at', ascending: false).limit(60);
        return (r, await leadsOf([for (final x in r) {'lead_id': x['orig_lead_id']}]));
      }, builder: (c, d) {
        final wait = d.$1.where((x) => x['status'] == 'pending').toList(), done = d.$1.where((x) => x['status'] != 'pending').toList();
        Widget card(Rec x) {
          final n = x['row'] is Map ? Rec.from(x['row'] as Map) : <String, dynamic>{}, o = d.$2[s(x['orig_lead_id'])];
          return Box(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s(x['phone10']), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text('Asked by ${pName(x['requested_by'])} · ${dTime(x['requested_at'])}', style: tMu),
            const SizedBox(height: 6),
            Text('New: ${joinDot([n['name'], n['property'], n['bhk'], n['locality']])}'),
            Text(o == null ? 'Already in CRM: lead #${x['orig_lead_id']}' : 'Already in CRM: ${joinDot([o['name'], o['property'], st[o['status']], pName(o['tc_id']), pName(o['fe_id'])])}'),
            Text('Reason: ${s(x['reason'])}'),
            const SizedBox(height: 10),
            if (x['status'] == 'pending')
              Row(children: [
                Expanded(child: FilledButton(onPressed: () => _decide(context, x, true), child: const Text('Allow'))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton(onPressed: () => _decide(context, x, false), child: const Text('Reject'))),
              ])
            else
              Text(joinDot([x['status'] == 'approved' ? 'Allowed' : 'Rejected', pName(x['decided_by']), dTime(x['decided_at']), x['decision_note']]), style: tMu),
          ]));
        }

        return ListView(padding: const EdgeInsets.all(14), children: [
          if (wait.isEmpty) const Empty('No request is waiting.'),
          for (final x in wait) card(x),
          if (done.isNotEmpty) const Sec('Earlier'),
          for (final x in done) card(x),
        ]);
      }));
}
