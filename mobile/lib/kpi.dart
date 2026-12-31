import 'package:material_ui/material_ui.dart';

import 'core.dart';
import 'leads.dart';
import 'lists.dart';
import 'ui.dart';
import 'web.dart';

String pct(num a, num b) => b == 0 ? '-' : '${(a * 100 / b).round()}%';
String per(num n, num m) => m == 0 ? '' : ' · 1 per ${nn((n / m * 10).round() / 10)}';
int k(Rec r, String c) => intOf(r[c]);
Rec sumRows(Iterable<Rec> a) => {
      for (final c in ['calls', 'connected', 'talk', 'given', 'owned', 'untouched', 'touched', 'meet', 'att', 'deal', 'pending', 'overdue', 'ni', 'fu']) c: a.fold<num>(0, (x, r) => x + (numOf(r[c]) ?? 0))
    };
Future<List<Rec>> kpiRows(String range) async => ((await sb.rpc('kpi', params: {'since': sinceIso(range)}) as List?) ?? []).cast<Rec>();

class Funnel extends StatelessWidget {
  final List<(String, int)> steps;
  const Funnel(this.steps, {super.key});
  @override
  Widget build(BuildContext context) {
    final mx = steps.first.$2 < 1 ? 1 : steps.first.$2;
    return Column(children: [
      for (var i = 0; i < steps.length; i++)
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(width: 108, child: Text(steps[i].$1, style: tMu)),
              Expanded(
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(value: (steps[i].$2 / mx).clamp(steps[i].$2 > 0 ? .03 : 0, 1).toDouble(), minHeight: 12, backgroundColor: cLine, color: cPr))),
              SizedBox(width: 48, child: Text('${steps[i].$2}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
              SizedBox(width: 46, child: Text(i > 0 && steps[i - 1].$2 > 0 ? pct(steps[i].$2, steps[i - 1].$2) : '', textAlign: TextAlign.right, style: tMu)),
            ])),
    ]);
  }
}

class KpiCard extends StatelessWidget {
  final String title;
  final Rec r;
  final bool fe;
  const KpiCard(this.title, this.r, this.fe, {super.key});
  @override
  Widget build(BuildContext context) => Box(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: tH),
        const SizedBox(height: 8),
        Funnel(fe
            ? [('Meetings given', k(r, 'meet')), ('Attended', k(r, 'att')), ('Deals closed', k(r, 'deal'))]
            : [('Data given', k(r, 'given')), ('Data touched', k(r, 'touched')), ('Meetings fixed', k(r, 'meet')), ('Attended', k(r, 'att')), ('Deals closed', k(r, 'deal'))]),
        const Divider(height: 18),
        if (fe) ...[
          KV('Attended out of given', pct(k(r, 'att'), k(r, 'meet'))),
          KV('Deals out of attended', pct(k(r, 'deal'), k(r, 'att'))),
          KV('Pending meetings', '${k(r, 'pending')}${k(r, 'overdue') > 0 ? ' (${k(r, 'overdue')} overdue)' : ''}', color: k(r, 'overdue') > 0 ? cEr : null),
          KV('Not interested, follow-up', '${k(r, 'ni')}, ${k(r, 'fu')}'),
        ] else ...[
          KV('Unused data', '${k(r, 'untouched')} of ${k(r, 'owned')}', color: k(r, 'untouched') > 0 ? cWr : null),
          KV('Meetings out of data touched', '${pct(k(r, 'meet'), k(r, 'touched'))}${per(k(r, 'touched'), k(r, 'meet'))}'),
          KV('Attended out of fixed', pct(k(r, 'att'), k(r, 'meet'))),
          KV('Deals out of attended', pct(k(r, 'deal'), k(r, 'att'))),
        ],
        KV('Calls, talk time', '${k(r, 'calls')}, ${talkShort(k(r, 'talk'))}'),
        KV('Connected calls', '${pct(k(r, 'connected'), k(r, 'calls'))}${k(r, 'connected') > 0 ? ' · average ${fmtDur(k(r, 'talk') / k(r, 'connected'))}' : ''}'),
      ]));
}

const kpiNote = Padding(
    padding: EdgeInsets.fromLTRB(2, 0, 2, 12),
    child: Text('Calls, data, meetings and deals are for the chosen period. Pending, overdue and unused data are the numbers right now.', style: tMu));

/// Admin: the whole team's KPI.
class KpiPage extends StatefulWidget {
  const KpiPage({super.key});
  @override
  State<KpiPage> createState() => _KpiPageState();
}

class _KpiPageState extends State<KpiPage> {
  String range = '7', tab = 'all';
  @override
  Widget build(BuildContext context) => PageOf(
      'Team KPI',
      Loader<List<Rec>>(
          dep: range,
          load: () => kpiRows(range),
          builder: (c, rows) {
            final tc = rows.where((r) => r['role'] == 'telecaller').toList()..sort((a, b) => k(b, 'meet') - k(a, 'meet'));
            final fe = rows.where((r) => r['role'] == 'fe').toList()..sort((a, b) => k(b, 'deal') - k(a, 'deal'));
            final t = sumRows(tc), f = sumRows(fe);
            return ListView(padding: const EdgeInsets.all(14), children: [
              RangeBar(range, (v) => setState(() => range = v)),
              Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SizedBox(height: 42, child: OverflowBox(maxWidth: MediaQuery.sizeOf(c).width, child: Chips<String>(tab, const [('all', 'Overview'), ('tc', 'Telecallers'), ('fe', 'Field executives')], (v) => setState(() => tab = v))))),
              if (tab == 'all') ...[
                StatRow([Stat('Team calls', inr(t['calls'])), Stat('Talk time', talkShort(t['talk'])), Stat('Overdue meetings', '${k(f, 'overdue')}', color: k(f, 'overdue') > 0 ? cEr : null)]),
                KpiCard('Telecallers together', t, false),
                KpiCard('Field executives together', f, true),
              ],
              if (tab == 'tc')
                for (final r in tc) KpiCard(s(r['name']), r, false),
              if (tab == 'fe')
                for (final r in fe) KpiCard(s(r['name']), r, true),
              kpiNote,
              OutlinedButton.icon(onPressed: () => openWeb(c, 'index.html', 'Team KPI', js: "go('rep')"), icon: const Icon(Icons.download), label: const Text('Excel report')),
            ]);
          }));
}

/// One person's work on one day (admin).
class DailyPage extends StatefulWidget {
  final String uid;
  const DailyPage(this.uid, {super.key});
  @override
  State<DailyPage> createState() => _DailyPageState();
}

class _DailyPageState extends State<DailyPage> {
  String day = today();
  bool get fe => people[widget.uid]?['role'] == 'fe';
  Future<(List<Rec>, List<Rec>, List<Rec>, List<Rec>, Map<String, Rec>)> _load() async {
    final a = DateTime.parse(day), b = DateTime(a.year, a.month, a.day + 1), A = a.toUtc().toIso8601String(), B = b.toUtc().toIso8601String();
    Future<List<Rec>> inDay(String col) => sb.from('leads').select('*').eq(fe ? 'fe_id' : 'tc_id', widget.uid).gte(col, A).lt(col, B).then((v) => v);
    final r = await Future.wait<List<Rec>>([
      pageAll(() => sb.from('calls').select('*').eq('by_id', widget.uid).gte('created_at', A).lt('created_at', B).order('created_at', ascending: false)),
      inDay('meet_at'),
      inDay('att_at'),
      inDay('deal_at'),
    ]);
    return (r[0], r[1], r[2], r[3], await leadsOf(r[0]));
  }

  @override
  Widget build(BuildContext context) => PageOf(
      pName(widget.uid),
      Loader<(List<Rec>, List<Rec>, List<Rec>, List<Rec>, Map<String, Rec>)>(
          dep: day,
          load: _load,
          builder: (c, d) {
            final calls = d.$1;
            Widget part(String t, List<Rec> l) => l.isEmpty
                ? const SizedBox()
                : Column(children: [
                    Sec(t, right: '${l.length}'),
                    Group([for (final x in l) NumRow(Icons.person_outline, has(x['name']) ? s(x['name']) : 'No name', sub: joinDot([x['property'], x['locality']]), onTap: () => push(c, LeadPage(x)))])
                  ]);
            return ListView(padding: const EdgeInsets.all(14), children: [
              DayBar(day, noFuture: true, (v) => setState(() => day = v)),
              const SizedBox(height: 10),
              StatRow([Stat('Calls', '${calls.length}'), Stat('Talk time', talkShort(calls.fold<int>(0, (a, x) => a + intOf(x['duration_sec'])))), Stat('Leads called', '${{for (final x in calls) x['lead_id']}.length}')]),
              StatRow([if (!fe) Stat('Meetings fixed', '${d.$2.length}', color: cVi), Stat('Attended', '${d.$3.length}', color: cOk), Stat('Deals', '${d.$4.length}', color: cOk)]),
              if (!fe) part('Meetings fixed', d.$2),
              part('Meetings attended', d.$3),
              part('Deals closed', d.$4),
              Sec('Calls saved', right: '${calls.length}'),
              if (calls.isEmpty) const Empty('No calls saved on this day.', icon: Icons.call_outlined),
              if (calls.isNotEmpty) Group([for (final x in calls) CallLine(x, d.$5[s(x['lead_id'])])]),
            ]);
          }));
}

Future<Map<String, Rec>> leadsOf(List<Rec> calls) async {
  final ids = {for (final c in calls) if (c['lead_id'] != null) c['lead_id']}.toList(), out = <String, Rec>{};
  for (var i = 0; i < ids.length; i += 150) {
    for (final l in await sb.from('leads').select('*').inFilter('id', ids.skip(i).take(150).toList())) {
      out[s(l['id'])] = l;
    }
  }
  return out;
}

class CallLine extends StatelessWidget {
  final Rec c;
  final Rec? l;
  final bool who;
  const CallLine(this.c, this.l, {super.key, this.who = false});
  @override
  Widget build(BuildContext context) => ListTile(
      title: Text(l != null && has(l!['name']) ? s(l!['name']) : s(c['phone'])),
      subtitle: Text(joinDot([who ? dTime(c['created_at']) : tm(c['created_at']), if (who) pName(c['by_id']), c['outcome']]), style: tMu),
      trailing: Text(fmtDur(c['duration_sec']), style: const TextStyle(fontWeight: FontWeight.w600)),
      onTap: l == null ? null : () => push(context, LeadPage(l!)));
}

/// Admin: all saved calls.
class CallLogPage extends StatefulWidget {
  const CallLogPage({super.key});
  @override
  State<CallLogPage> createState() => _CallLogPageState();
}

class _CallLogPageState extends State<CallLogPage> {
  String range = 'today', q = '';
  @override
  Widget build(BuildContext context) => PageOf(
      'Call log',
      Column(children: [
        SearchBox('Filter by number', (v) => setState(() => q = v.replaceAll(RegExp(r'\D'), ''))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: RangeBar(range, (v) => setState(() => range = v))),
        Expanded(
            child: Loader<(List<Rec>, int, Map<String, Rec>)>(
                dep: '$range|$q',
                load: () async {
                  var x = sb.from('calls').select('*');
                  final si = sinceIso(range);
                  if (si != null) x = x.gte('created_at', si);
                  if (q.isNotEmpty) x = x.ilike('phone', '%$q%');
                  final r = await x.order('created_at', ascending: false).limit(200).count();
                  return (r.data, r.count, await leadsOf(r.data));
                },
                builder: (c, d) => ListView(padding: const EdgeInsets.fromLTRB(14, 0, 14, 30), children: [
                      Text(d.$2 > d.$1.length ? '${d.$2} calls, latest ${d.$1.length} shown' : '${d.$2} calls', style: tMu),
                      const SizedBox(height: 8),
                      if (d.$1.isEmpty) const Empty('No calls in this period.', icon: Icons.call_outlined),
                      if (d.$1.isNotEmpty) Group([for (final x in d.$1) CallLine(x, d.$3[s(x['lead_id'])], who: true)]),
                    ]))),
      ]));
}
