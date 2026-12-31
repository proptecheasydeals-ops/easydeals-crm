import 'package:material_ui/material_ui.dart';

import 'core.dart';
import 'leads.dart';
import 'ui.dart';

/// A page with its own header, for lists opened from Home or the menu.
class PageOf extends StatelessWidget {
  final String title;
  final Widget body;
  const PageOf(this.title, this.body, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(title)), body: body);
}

const _open = ['new', 'callback', 'ringing', 'followup'];
const _met = ['meeting_assigned', 'meeting_done', 'online_meet_done'];

/// Telecaller's leads to call, oldest first. Search and status filter look in all of the person's leads.
class CallingPage extends StatefulWidget {
  const CallingPage({super.key});
  @override
  State<CallingPage> createState() => _CallingPageState();
}

class _CallingPageState extends State<CallingPage> {
  String tab = 'open';
  @override
  Widget build(BuildContext context) => LeadList(
      dep: tab,
      withStatus: true,
      base: (q, f) {
        final x = myLeads();
        if (q.isNotEmpty || f.stt.isNotEmpty) return x;
        return tab == 'open' ? x.inFilter('status', _open) : x.eq('status', tab);
      },
      order: const [('created_at', true)],
      empty: 'No leads to call. Ask the admin to give you more data.',
      header: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Chips<String>(tab, const [('open', 'All to call'), ('new', 'New'), ('callback', 'Call Back'), ('ringing', 'Ringing'), ('followup', 'Follow Up')], (v) => setState(() => tab = v))));
}

class FollowPage extends StatefulWidget {
  final String tab;
  const FollowPage({super.key, this.tab = 'all'});
  @override
  State<FollowPage> createState() => _FollowPageState();
}

class _FollowPageState extends State<FollowPage> {
  late String tab = widget.tab;
  @override
  Widget build(BuildContext context) => LeadList(
      dep: tab,
      base: (q, f) {
        final x = myLeads().inFilter('status', me.isFe && tab == 'all' ? _open : const ['followup', 'callback']), t = today();
        return switch (tab) {
          'due' => x.lte('follow_date', t),
          'late' => x.lt('follow_date', t),
          'today' => x.eq('follow_date', t),
          'next' => x.gt('follow_date', t),
          'none' => x.isFilter('follow_date', null),
          _ => x,
        };
      },
      order: const [('follow_date', true), ('follow_time', true)],
      empty: tab == 'today' || tab == 'due' ? 'No follow-up is due.' : 'No follow-ups here.',
      header: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Chips<String>(
              tab,
              const [('all', 'All'), ('due', 'Due now'), ('late', 'Overdue'), ('today', 'Today'), ('next', 'Upcoming'), ('none', 'No date')],
              (v) => setState(() => tab = v))));
}

class MeetingsPage extends StatefulWidget {
  final String tab;
  const MeetingsPage({super.key, this.tab = 'next'});
  @override
  State<MeetingsPage> createState() => _MeetingsPageState();
}

class _MeetingsPageState extends State<MeetingsPage> {
  late String tab = widget.tab;
  @override
  Widget build(BuildContext context) => LeadList(
      dep: tab,
      base: (q, f) {
        final x = myLeads(), t = today(), n = DateTime.now();
        return switch (tab) {
          'today' => x.inFilter('status', _met).eq('meeting_date', t),
          'late' => x.eq('status', 'meeting_assigned').lt('meeting_date', t),
          'month' => x.inFilter('status', _met).gte('meeting_date', iso(DateTime(n.year, n.month))).lt('meeting_date', iso(DateTime(n.year, n.month + 1))),
          'done' => x.inFilter('status', const ['meeting_done', 'online_meet_done']),
          'all' => x.inFilter('status', _met),
          _ => x.eq('status', 'meeting_assigned').gte('meeting_date', t),
        };
      },
      order: [('meeting_date', tab == 'next' || tab == 'today' || tab == 'late'), ('meeting_time', true)],
      empty: 'No meetings here.',
      header: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Chips<String>(tab, const [('next', 'Upcoming'), ('today', 'Today'), ('late', 'Overdue'), ('month', 'This month'), ('done', 'Done'), ('all', 'All')],
              (v) => setState(() => tab = v))));
}

/// Leads with one status; [sub] narrows it down (for the "Needs attention" rows).
class StatusPage extends StatelessWidget {
  final String k, sub;
  const StatusPage(this.k, {super.key, this.sub = ''});
  @override
  Widget build(BuildContext context) => PageOf(
      switch (sub) { 'late' => 'Overdue follow-ups', 'today' => 'Meetings today', 'notc' => 'New leads, no telecaller', _ => st[k] ?? k },
      LeadList(
          base: (q, f) {
            final x = (me.isFe ? myLeads() : leadsQ()).eq('status', k), t = today();
            return switch (sub) { 'late' => x.lt('follow_date', t), 'today' => x.eq('meeting_date', t), 'notc' => x.isFilter('tc_id', null), _ => x };
          },
          order: sub == 'late' ? const [('follow_date', true)] : sub == 'today' ? const [('meeting_time', true)] : const [('created_at', false)],
          empty: 'No leads with this status.'));
}

class SearchPage extends StatelessWidget {
  const SearchPage({super.key});
  @override
  Widget build(BuildContext context) => PageOf('Search my leads', LeadList(base: (q, f) => myLeads(), autofocus: true, withStatus: true));
}

class TaggedPage extends StatelessWidget {
  const TaggedPage({super.key});
  @override
  Widget build(BuildContext context) => PageOf(
      'Tagged leads',
      Loader<(List<Rec>, Map<String, Rec>)>(load: () async {
        final sh = await sb.from('lead_shares').select('lead_id,by_id,at').eq('user_id', me.id).order('at', ascending: false).limit(1000);
        final ids = [for (final x in sh) x['lead_id']], l = <Rec>[];
        for (var i = 0; i < ids.length; i += 150) {
          l.addAll(await sb.from('leads').select('*').inFilter('id', ids.skip(i).take(150).toList()).order('created_at', ascending: false));
        }
        return (l, {for (final x in sh) s(x['lead_id']): x});
      }, builder: (c, d) {
        if (d.$1.isEmpty) return ListView(children: const [Empty('Nobody has tagged you on a lead yet.')]);
        return ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: d.$1.length,
            itemBuilder: (c, i) {
              final l = d.$1[i];
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                    padding: const EdgeInsets.fromLTRB(2, 4, 2, 6),
                    child: Text(joinDot(['Tagged by ${pName(d.$2[s(l['id'])]?['by_id'])}', if (has(pName(l['tc_id']))) 'Telecaller: ${pName(l['tc_id'])}']), style: tMu)),
                LeadCard(l),
              ]);
            });
      }));
}

/// "Who is calling?" The database answers for every lead, also those of other people.
class LookupPage extends StatefulWidget {
  const LookupPage({super.key});
  @override
  State<LookupPage> createState() => _LookupPageState();
}

class _LookupPageState extends State<LookupPage> {
  final c = TextEditingController();
  List<Rec>? res;
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final n = ph10(c.text);
    if (n.length < 10) return toast('Enter a 10-digit number', err: true);
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => res = null);
    final r = (await sb.rpc('lookup_number', params: {'n': n}) as List).cast<Rec>();
    if (mounted) setState(() => res = r);
  }

  @override
  Widget build(BuildContext context) => PageOf(
      'Number lookup',
      ListView(padding: const EdgeInsets.all(14), children: [
        const Text('Someone called? Enter the number to see if it is in our data and who has it.', style: tMu),
        const SizedBox(height: 12),
        TextField(controller: c, autofocus: true, keyboardType: TextInputType.phone, decoration: const InputDecoration(hintText: 'Mobile number', prefixIcon: Icon(Icons.dialpad))),
        const SizedBox(height: 10),
        SaveBtn('Look up', _go, icon: Icons.search),
        const SizedBox(height: 14),
        if (res != null && res!.isEmpty) const Empty('This number is not in the CRM. It is a new contact.', icon: Icons.person_search),
        if (res != null)
          for (final l in res!)
            Box(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text(has(l['name']) ? s(l['name']) : 'No name', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))), statusPill(l['status'])]),
              if (has(l['property']) || has(l['locality'])) Text([l['property'], l['locality']].where(has).join(', ')),
              Text(joinDot([l['bhk'], l['price'], l['phone']]), style: tMu),
              Text(
                  joinDot([if (has(l['tc_name'])) 'Telecaller: ${l['tc_name']}', if (has(l['fe_name'])) 'Field executive: ${l['fe_name']}', if (!has(l['tc_name']) && !has(l['fe_name'])) 'Not given to anyone yet']),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              if (has(l['meeting_date'])) Text('Meeting: ${dayWord(s(l['meeting_date']))} ${fmtT(l['meeting_time'])}', style: const TextStyle(color: cVi, fontWeight: FontWeight.w600)),
            ])),
      ]));
}

// ---------- field executive ----------
/// Left and right arrows with the date in the middle.
class DayBar extends StatelessWidget {
  final String day;
  final ValueChanged<String> onDay;
  final bool noFuture;
  const DayBar(this.day, this.onDay, {super.key, this.noFuture = false});
  @override
  Widget build(BuildContext context) => Row(children: [
        IconButton.outlined(tooltip: 'Previous day', onPressed: () => onDay(shiftDay(day, -1)), icon: const Icon(Icons.chevron_left)),
        const SizedBox(width: 6),
        Expanded(
            child: OutlinedButton.icon(
                onPressed: () async {
                  final d = await pickDate(context, day);
                  if (d != null && !(noFuture && d.compareTo(today()) > 0)) onDay(d);
                },
                icon: const Icon(Icons.event, size: 19),
                label: Text(dayWord(day)))),
        const SizedBox(width: 6),
        IconButton.outlined(tooltip: 'Next day', onPressed: noFuture && day.compareTo(today()) >= 0 ? null : () => onDay(shiftDay(day, 1)), icon: const Icon(Icons.chevron_right)),
        if (day != today()) TextButton(onPressed: () => onDay(today()), child: const Text('Today')),
      ]);
}

const _pend = ['meeting_assigned', 'followup', 'callback'], _done = ['meeting_done', 'online_meet_done', 'deal_closed'];

class FeTodayPage extends StatefulWidget {
  const FeTodayPage({super.key});
  @override
  State<FeTodayPage> createState() => _FeTodayPageState();
}

class _FeTodayPageState extends State<FeTodayPage> {
  String day = today();
  String? f;
  bool late = false;
  @override
  Widget build(BuildContext context) => Loader<(List<Rec>, List<Rec>)>(
      dep: day,
      load: () async {
        final t = today(), d = day;
        final r = await Future.wait<List<Rec>>([
          myLeads().eq('meeting_date', d).not('status', 'in', '(followup,callback)').order('meeting_time', ascending: true, nullsFirst: false),
          if (d == t) myLeads().eq('status', 'meeting_assigned').lt('meeting_date', t).order('meeting_date', ascending: true),
        ]);
        return (r[0], r.length > 1 ? r[1] : <Rec>[]);
      },
      builder: (c, d) {
        final all = d.$1, done = all.where((l) => _done.contains(l['status'])).toList(), pend = all.where((l) => _pend.contains(l['status'])).toList();
        final k = f ?? (day == today() ? 'pend' : 'all'), show = k == 'pend' ? pend : k == 'done' ? done : all;
        return ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 90), children: [
          DayBar(day, (v) => setState(() {
                day = v;
                f = null;
              })),
          const SizedBox(height: 10),
          SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(selectedBackgroundColor: cPrSoft, selectedForegroundColor: cPr, backgroundColor: Colors.white, side: const BorderSide(color: cBd)),
                  segments: [
                    ButtonSegment(value: 'pend', label: Text('Pending ${pend.length}')),
                    ButtonSegment(value: 'done', label: Text('Done ${done.length}')),
                    ButtonSegment(value: 'all', label: Text('All ${all.length}')),
                  ],
                  selected: {k},
                  onSelectionChanged: (x) => setState(() => f = x.first))),
          const SizedBox(height: 10),
          if (d.$2.isNotEmpty)
            Group([
              NumRow(Icons.warning_amber_rounded, 'Overdue meetings',
                  sub: late ? 'Tap to hide' : 'Old meetings without an update', value: '${d.$2.length}', fg: cEr, bg: cErSoft, onTap: () => setState(() => late = !late))
            ]),
          if (late)
            for (final l in d.$2) LeadCard(l, key: ValueKey('o${l['id']}')),
          if (late && d.$2.isNotEmpty) Sec(dayWord(day)),
          if (show.isEmpty) Empty(k == 'pend' ? 'No pending meeting for ${dayWord(day).toLowerCase()}.' : 'No meetings here.', icon: Icons.event_available),
          for (final l in show) LeadCard(l, key: ValueKey(l['id'])),
        ]);
      });
}

class _CallRow {
  final String ph, dir;
  final int sec;
  final DateTime at;
  final dynamic lid;
  final String src, title;
  _CallRow(this.ph, this.dir, this.sec, this.at, this.lid, this.src, [this.title = '']);
}

/// All calls of one day made or received on this person's phone.
class MyCallsPage extends StatefulWidget {
  const MyCallsPage({super.key});
  @override
  State<MyCallsPage> createState() => _MyCallsPageState();
}

class _MyCallsPageState extends State<MyCallsPage> {
  String day = today();
  Future<(List<_CallRow>, Map<String, Rec>)> _load() async {
    final a = DateTime.parse(day), b = DateTime(a.year, a.month, a.day + 1), A = a.toUtc().toIso8601String(), B = b.toUtc().toIso8601String();
    final r = await Future.wait<List<Rec>>([
      pageAll(() => sb.from('device_calls').select('phone,direction,duration_sec,started_at,lead_id').eq('by_id', me.id).gte('started_at', A).lt('started_at', B).order('started_at', ascending: false)),
      sb.from('calls').select('lead_id,phone,duration_sec,created_at').eq('by_id', me.id).gte('created_at', A).lt('created_at', B).order('created_at', ascending: false),
      sb.from('call_events').select('phone,at,missed,title').eq('user_id', me.id).neq('bucket', 'unknown').gte('at', A).lt('at', B).then((v) => v, onError: (_) => <Rec>[]),
    ]);
    final rows = <_CallRow>[], seen = <String>{};
    for (final c in r[0]) {
      if (seen.add('${c['started_at']}${ph10(c['phone'])}')) rows.add(_CallRow(ph10(c['phone']), s(c['direction']), intOf(c['duration_sec']), dt(c['started_at'])!, c['lead_id'], 'phone'));
    }
    final log = rows.toList();
    for (final c in r[1]) {
      final p = ph10(c['phone']), at = dt(c['created_at'])!;
      // Already there from the phone's call log (the call is saved in the form a little after it ends).
      if (log.any((x) => x.ph == p && at.difference(x.at).inMinutes >= -1 && at.difference(x.at).inMinutes < 30)) continue;
      rows.add(_CallRow(p, 'out', intOf(c['duration_sec']), at, c['lead_id'], 'form'));
    }
    for (final e in r[2]) {
      final p = ph10(e['phone']), at = dt(e['at'])!;
      if (log.any((x) => x.ph == p && x.at.difference(at).inSeconds.abs() < 120)) continue;
      rows.add(_CallRow(p, e['missed'] == true ? 'missed' : 'in', 0, at, null, 'event', s(e['title']).replaceFirst(RegExp(r'^\S+\s'), '')));
    }
    rows.sort((x, y) => y.at.compareTo(x.at));
    final by = <String, Rec>{}, ids = {for (final x in rows) if (x.lid != null) x.lid}.toList();
    for (var i = 0; i < ids.length; i += 150) {
      for (final l in await sb.from('leads').select('*').inFilter('id', ids.skip(i).take(150).toList())) {
        by[ph10(l['phone'])] = l;
      }
    }
    return (rows, by);
  }

  @override
  Widget build(BuildContext context) => Loader<(List<_CallRow>, Map<String, Rec>)>(
      dep: day,
      load: _load,
      builder: (c, d) {
        final rows = d.$1, talk = rows.fold(0, (a, x) => a + x.sec), miss = rows.where((x) => x.dir == 'missed' || x.dir == 'rejected').length;
        return ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 30), children: [
          DayBar(day, noFuture: true, (v) => setState(() => day = v)),
          const SizedBox(height: 10),
          StatRow([
            Stat('Calls', '${rows.length}'),
            Stat('Connected', '${rows.where((x) => x.sec > 0).length}', color: cOk),
            Stat('Talk time', talkShort(talk)),
            Stat('Missed', '$miss', color: miss > 0 ? cEr : null),
          ]),
          if (rows.isEmpty) const Empty('No calls found for this day. Calls with CRM leads come here from the phone\'s call log.', icon: Icons.call_outlined),
          if (rows.isNotEmpty)
            Group([
              for (final x in rows)
                Builder(builder: (c) {
                  final l = d.$2[x.ph];
                  final (i, col) = switch (x.dir) { 'in' => (Icons.call_received, cOk), 'missed' => (Icons.call_missed, cEr), 'rejected' => (Icons.call_end, cWr), _ => (Icons.call_made, cPr) };
                  return ListTile(
                      leading: Icon(i, color: col),
                      title: Text(l != null && has(l['name']) ? s(l['name']) : x.title.isNotEmpty ? x.title : x.ph, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(joinDot([l?['property'], tm(x.at), x.sec > 0 ? fmtDur(x.sec) : x.dir == 'missed' ? 'missed' : 'not connected']), style: tMu),
                      trailing: IconButton(tooltip: 'Call', icon: const Icon(Icons.call_outlined, color: cPr), onPressed: () => dial(x.ph)),
                      onTap: l == null ? null : () => push(c, LeadPage(l)));
                }),
            ]),
        ]);
      });
}
