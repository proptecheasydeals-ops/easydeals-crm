import 'package:material_ui/material_ui.dart';

import 'buyers.dart';
import 'core.dart';
import 'fx.dart';
import 'kpi.dart';
import 'lists.dart';
import 'native.dart';
import 'props.dart';
import 'store.dart';
import 'ui.dart';
import 'web.dart';

/// Photo banner with the greeting and up to three numbers.
class Hero1 extends StatelessWidget {
  final List<(String, String)> nums;
  const Hero1(this.nums, {super.key});
  @override
  Widget build(BuildContext context) {
    final h = DateTime.now().hour;
    return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(children: [
              Positioned.fill(child: Image.asset('assets/home-banner.jpg', fit: BoxFit.cover)),
              const Positioned.fill(
                  child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xF00D3F68), Color(0xB3103F66)])))),
              Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Good ${h < 12 ? 'morning' : h < 17 ? 'afternoon' : 'evening'}, ${firstWord(me.name)}', style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700)),
                    Text(dLong(DateTime.now()), style: const TextStyle(color: Color(0xFFDCE9F4), fontSize: 14)),
                    if (nums.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Row(children: [
                        for (final x in nums)
                          Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            FittedBox(fit: BoxFit.scaleDown, child: CountText(x.$2, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700))),
                            Text(x.$1, style: const TextStyle(color: Color(0xFFDCE9F4), fontSize: 13)),
                          ]))
                      ]),
                    ],
                  ])),
            ])));
  }
}

class HomePage extends StatefulWidget {
  /// Switches to a bottom tab by its key.
  final void Function(String tab) go;
  const HomePage(this.go, {super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

/// A number that could not be loaded is null and its row says so; it is never shown as zero.
Future<int?> _n(Future<int> q) => q.then<int?>((v) => v, onError: (_) => null);
Future<List<Rec>> _l(Future<dynamic> q) => q.then((v) => (v as List? ?? []).cast<Rec>(), onError: (_) => <Rec>[]);
String _v(int? n) => n == null ? '?' : '$n';

class _HomeData {
  List<Rec> kpi = [], missed = [], low = [], buyers = [], counts = [];
  Map<String, int?> n = {};
}

class _HomePageState extends State<HomePage> {
  String range = 'today';

  Future<_HomeData> _load() async {
    final d = _HomeData(), t = today();
    final since = DateTime.now().subtract(const Duration(days: 7)).toUtc().toIso8601String();
    Future<void> put(String k, Future<int> q) async => d.n[k] = await _n(q);
    await Future.wait([
      kpiRows(range).then((v) => d.kpi = v),
      _l(sb.from('call_events').select('*').eq('missed', true).eq('called_back', false).inFilter('bucket', ['paid_owner', 'buyer']).gte('at', since).order('at', ascending: false).then((v) => v))
          .then((v) => d.missed = v),
      _l(sb.rpc('low_lead_alerts').then((v) => v)).then((v) => d.low = v),
      if (me.isAdmin) ...[
        _l(sb.rpc('lead_counts').then((v) => v)).then((v) => d.counts = v),
        put('late', sb.from('leads').count().eq('status', 'followup').lt('follow_date', t)),
        put('meet', sb.from('leads').count().eq('status', 'meeting_assigned').eq('meeting_date', t)),
        put('notc', sb.from('leads').count().eq('status', 'new').isFilter('tc_id', null)),
        put('bnew', sb.from('buyer_leads').count().eq('status', 'New')),
        put('norm', sb.from('buyer_leads').count().eq('assignees', '{}')),
        put('noprop', sb.from('buyer_leads').count().isFilter('property_id', null)),
        put('wa', sb.from('dc_help').count().eq('reason', 'message').isFilter('done_at', null)),
        put('dup', sb.from('dup_requests').count().eq('status', 'pending')),
      ] else ...[
        put('due', sb.from('leads').count().eq(me.ownCol, me.id).inFilter('status', ['followup', 'callback']).lte('follow_date', t)),
        put('meet', sb.from('leads').count().eq(me.ownCol, me.id).eq('status', 'meeting_assigned').eq('meeting_date', t)),
        put('mlate', sb.from('leads').count().eq(me.ownCol, me.id).eq('status', 'meeting_assigned').lt('meeting_date', t)),
        if (me.isTc) put('new', sb.from('leads').count().eq('tc_id', me.id).eq('status', 'new')),
        if (me.canBuyers) _l(loadBuyers()).then((v) => d.buyers = v),
      ],
    ]);
    countUpNow();
    return d;
  }

  @override
  Widget build(BuildContext context) => Loader<_HomeData>(
      dep: range,
      load: _load,
      builder: (c, d) => ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 30), children: [
            ...(me.isAdmin ? _admin(d) : _team(d)),
          ]));

  List<Widget> _admin(_HomeData d) {
    final t = sumRows(d.kpi.where((r) => r['role'] != 'admin')), tc = sumRows(d.kpi.where((r) => r['role'] == 'telecaller'));
    Widget row(String key, IconData i, String title, String sub, bool red, VoidCallback go) =>
        d.n[key] == 0 ? const SizedBox() : NumRow(i, title, sub: sub, value: _v(d.n[key]), fg: red ? cEr : cWr, bg: red ? cErSoft : cWrSoft, onTap: go);
    final att = [
      row('wa', Icons.chat_outlined, 'WhatsApp needs an answer', 'Buyers and owners waiting', true, () => openWeb(context, 'buyers.html#chats', 'WhatsApp chats')),
      row('late', Icons.history, 'Overdue follow-ups', 'Owner leads', true, () => push(context, const StatusPage('followup', sub: 'late'))),
      row('meet', Icons.event, 'Meetings today', 'Given to field executives', false, () => push(context, const StatusPage('meeting_assigned', sub: 'today'))),
      row('notc', Icons.person_add_alt, 'New leads, no telecaller', 'Give them to someone', false, () => push(context, const StatusPage('new', sub: 'notc'))),
      row('bnew', Icons.fiber_new_outlined, 'Buyers still New', 'Not contacted yet', false, () => push(context, const PageOf('Buyers', BuyersPage(tab: 'new')))),
      row('norm', Icons.group_add_outlined, 'Buyers without RM', 'Nobody is calling them', true, () => push(context, const PageOf('Buyers', BuyersPage(tab: 'norm')))),
      row('noprop', Icons.link_off, 'Buyers without property', 'Link needed', true, () => openWeb(context, 'buyers.html#un', 'Buyers without property')),
      row('dup', Icons.content_copy, 'Duplicate requests', 'Allow or reject', false, () => widget.go('team')),
    ].where((w) => w is! SizedBox).toList();
    final cnt = <String, int>{};
    for (final x in d.counts) {
      cnt.update(s(x['status']), (v) => v + intOf(x['n']), ifAbsent: () => intOf(x['n']));
    }
    return [
      Hero1([('Calls', inr(t['calls'])), ('Talk time', talkShort(t['talk'])), ('Meetings fixed', '${k(tc, 'meet')}')]),
      RangeBar(range, (v) => setState(() => range = v)),
      ..._missed(d.missed),
      const Sec('Needs attention'),
      if (att.isEmpty) const Empty('Nothing is pending.', icon: Icons.task_alt) else Group(att),
      ..._low(d.low),
      Sec('Leads by status', right: '${inr(cnt.values.fold(0, (a, b) => a + b))} total'),
      Group([
        for (final e in st.entries)
          InkWell(
              onTap: () => push(context, StatusPage(e.key)),
              child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [
                    statusPill(e.key),
                    const Spacer(),
                    CountText(d.counts.isEmpty ? '?' : inr(cnt[e.key] ?? 0), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const Icon(Icons.chevron_right, color: cMu),
                  ]))),
      ]),
      const Sec('Telecallers'),
      Group([
        for (final r in d.kpi.where((r) => r['role'] == 'telecaller'))
          NumRow(Icons.headset_mic_outlined, s(r['name']), sub: '${k(r, 'calls')} calls · ${talkShort(r['talk'])} · ${k(r, 'meet')} meetings', onTap: () => push(context, DailyPage(s(r['uid'])))),
        NumRow(Icons.bar_chart, 'Full team KPI', onTap: () => push(context, const KpiPage())),
      ]),
    ];
  }

  List<Widget> _team(_HomeData d) {
    final m = d.kpi.where((r) => r['uid'] == me.id).firstOrNull ?? <String, dynamic>{};
    final due = d.n['due'], meet = d.n['meet'], late = d.n['mlate'];
    final b = d.buyers;
    final todo = <Widget>[
      if (me.isFe && meet != 0) NumRow(Icons.event, 'Meetings today', sub: 'Open today\'s list', value: _v(meet), onTap: () => widget.go('today')),
      if (late != 0)
        NumRow(Icons.warning_amber_rounded, 'Overdue meetings', sub: 'Update what happened', value: _v(late), fg: cEr, bg: cErSoft, onTap: () => push(context, const PageOf('Meetings', MeetingsPage(tab: 'late')))),
      if (due != 0)
        NumRow(Icons.notifications_active_outlined, 'Call backs due', sub: 'Today and overdue', value: _v(due), fg: cWr, bg: cWrSoft, onTap: () => push(context, const PageOf('Follow-up', FollowPage(tab: 'due')))),
      if (me.isTc && meet != 0) NumRow(Icons.event, 'Meetings today', value: _v(meet), onTap: () => push(context, const PageOf('Meetings', MeetingsPage(tab: 'today')))),
      if (me.isTc && d.n['new'] != 0) NumRow(Icons.call_outlined, 'New leads to call', value: _v(d.n['new']), onTap: () => widget.go('call')),
      if (b.any(bNew)) NumRow(Icons.fiber_new_outlined, 'New buyers', sub: 'Not contacted yet', value: '${b.where(bNew).length}', onTap: () => push(context, const PageOf('Buyers', BuyersPage(tab: 'new')))),
      if (b.any(bDue))
        NumRow(Icons.update, 'Buyer follow-ups due', value: '${b.where(bDue).length}', fg: cWr, bg: cWrSoft, onTap: () => push(context, const PageOf('Buyers', BuyersPage(tab: 'due')))),
      if (b.any(bVisitToday)) NumRow(Icons.home_work_outlined, 'Site visits today', value: '${b.where(bVisitToday).length}', onTap: () => push(context, const PageOf('Buyers', BuyersPage(tab: 'visit')))),
    ];
    return [
      Hero1(me.isTc
          ? [('Calls', '${k(m, 'calls')}'), ('Talk time', talkShort(m['talk'])), ('Meetings fixed', '${k(m, 'meet')}')]
          : [('Meetings today', _v(meet)), ('Pending', '${k(m, 'pending')}'), ('Deals', '${k(m, 'deal')}')]),
      ValueListenableBuilder(
          valueListenable: Native.ready,
          builder: (c, ok, _) => ok
              ? const SizedBox()
              : Box(
                  color: cWrSoft,
                  border: const Color(0xFFF2D08A),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Turn on caller name and call log', style: tH),
                    const Text('The app then shows who is calling, and saves talk time of calls with CRM leads. Other calls never leave this phone.', style: tMu),
                    const SizedBox(height: 10),
                    FilledButton(onPressed: Native.request, child: const Text('Turn on')),
                  ]))),
      Box(
          onTap: () => push(context, const LookupPage()),
          child: const Row(children: [
            Icon(Icons.person_search, color: cPr),
            SizedBox(width: 12),
            Expanded(child: Text('Who is calling? Check a number', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
            Icon(Icons.chevron_right, color: cMu),
          ])),
      ..._missed(d.missed),
      const Sec('Do this first'),
      if (todo.isEmpty) const Empty('Nothing is pending right now.', icon: Icons.task_alt) else Group(todo),
      ..._low(d.low),
      const Sec('My work'),
      RangeBar(range, (v) => setState(() => range = v)),
      KpiCard(me.isFe ? 'My meetings' : 'My leads', m, me.isFe),
      kpiNote,
    ];
  }

  List<Widget> _missed(List<Rec> l) => l.isEmpty
      ? []
      : [
          Sec('Missed calls, call back', right: '${l.length}'),
          Group([
            for (final x in l.take(10))
              Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                  child: Row(children: [
                    const Icon(Icons.call_missed, color: cEr),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(has(x['title']) ? s(x['title']).replaceFirst(RegExp(r'^[^A-Za-z0-9]+'), '') : s(x['phone']), style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(joinDot([s(x['detail']).split('\n').first, dTime(x['at']), if (me.isAdmin) pName(x['user_id'])]), style: tMu),
                    ])),
                    IconButton(tooltip: 'Call back', icon: const Icon(Icons.call_outlined, color: cPr), onPressed: () => dial(x['phone'])),
                    IconButton(tooltip: 'Mark as done', icon: const Icon(Icons.check, color: cOk), onPressed: () => _back(x)),
                  ])),
          ]),
        ];

  Future<void> _back(Rec x) async {
    try {
      final r = await sb.from('call_events').update({'called_back': true}).eq('id', x['id']).select('id');
      toast(r.isEmpty ? 'Could not save' : 'Done', err: r.isEmpty);
      dataChanged();
    } catch (e) {
      toast(errText(e), err: true);
    }
  }

  List<Widget> _low(List<Rec> l) => l.isEmpty
      ? []
      : [
          Sec('Low enquiries', right: '${l.length}'),
          Group([
            for (final x in l)
              NumRow(Icons.trending_down, [x['bhk'], x['project'], x['locality']].where(has).join(', '),
                  sub: '${x['property_id']} · ${dShort(x['from_d'])} to ${dShort(x['to_d'])}: ${x['n']} of ${x['target']} enquiries. Check price, photos and listing, then call the owner.',
                  fg: cWr,
                  bg: cWrSoft,
                  onTap: () => push(context, PropPage(s(x['property_id'])))),
          ]),
        ];
}
