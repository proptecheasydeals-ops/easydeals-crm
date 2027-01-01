import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core.dart';
import 'forms.dart';
import 'ui.dart';
import 'wa.dart';
import 'web.dart';

typedef LeadQ = PostgrestFilterBuilder<List<Rec>>;
LeadQ leadsQ() => sb.from('leads').select('*');
LeadQ myLeads() => me.isAdmin ? leadsQ() : leadsQ().eq(me.ownCol, me.id);

// ---------- filters ----------
class LeadFilter {
  Set<int> zn = {};
  Set<String> loc = {}, bhk = {}, stt = {}, tc = {}, fe = {};
  double? pmin, pmax;
  bool noPrice = false;
  String? d1, d2;
  int get count => [zn, loc, bhk, stt, tc, fe].where((x) => x.isNotEmpty).length + (noPrice || pmin != null || pmax != null ? 1 : 0) + (d1 != null || d2 != null ? 1 : 0);
  LeadFilter copy() => LeadFilter()
    ..zn = {...zn}
    ..loc = {...loc}
    ..bhk = {...bhk}
    ..stt = {...stt}
    ..tc = {...tc}
    ..fe = {...fe}
    ..pmin = pmin
    ..pmax = pmax
    ..noPrice = noPrice
    ..d1 = d1
    ..d2 = d2;
  LeadQ apply(LeadQ q) {
    if (zn.isNotEmpty) q = q.inFilter('zone_id', zn.toList());
    if (loc.isNotEmpty) q = q.inFilter('locality', loc.toList());
    if (bhk.isNotEmpty) q = q.inFilter('bhk', bhk.toList());
    if (stt.isNotEmpty) q = q.inFilter('status', stt.toList());
    if (tc.isNotEmpty) q = q.inFilter('tc_id', tc.toList());
    if (fe.isNotEmpty) q = q.inFilter('fe_id', fe.toList());
    if (noPrice) {
      q = q.isFilter('price_l', null);
    } else {
      if (pmin != null) q = q.gte('price_l', pmin!);
      if (pmax != null) q = q.lte('price_l', pmax!);
    }
    if (d1 != null) q = q.gte('created_at', '${d1}T00:00:00+05:30');
    if (d2 != null) q = q.lt('created_at', '${shiftDay(d2!, 1)}T00:00:00+05:30');
    return q;
  }
}

class _FiltVals {
  static List<String> loc = [], bhk = [];
  static DateTime? _at;
  static Future<void> load() async {
    if (_at != null && DateTime.now().difference(_at!).inMinutes < 5) return;
    final r = await sb.rpc('filt_values');
    loc = [for (final x in (r['loc'] as List? ?? [])) s(x)];
    bhk = [for (final x in (r['bhk'] as List? ?? [])) s(x)];
    _at = DateTime.now();
  }
}

class FilterSheet extends StatefulWidget {
  final LeadFilter f;
  final bool withStatus;
  const FilterSheet(this.f, {super.key, this.withStatus = true});
  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  late LeadFilter f = widget.f.copy();
  late final min = TextEditingController(text: f.pmin == null ? '' : nn(f.pmin!)), max = TextEditingController(text: f.pmax == null ? '' : nn(f.pmax!));
  bool loading = true;
  String locQ = '';
  @override
  void initState() {
    super.initState();
    _FiltVals.load().catchError((_) {}).then((_) {
      if (mounted) setState(() => loading = false);
    });
  }

  @override
  void dispose() {
    min.dispose();
    max.dispose();
    super.dispose();
  }

  String _plain(String x) => x.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  Widget _multi<T>(String title, List<(T, String)> items, Set<T> sel, {Iterable<T> Function(T)? same}) => items.isEmpty
      ? const SizedBox()
      : Fld(
          title,
          Wrap(spacing: 7, runSpacing: 0, children: [
            for (final x in items)
              FilterChip(
                  label: Text(x.$2),
                  selected: sel.contains(x.$1),
                  selectedColor: cPrSoft,
                  onSelected: (on) => setState(() {
                        final v = {x.$1, ...?same?.call(x.$1)};
                        on ? sel.addAll(v) : sel.removeAll(v);
                      }))
          ]));

  /// The same flat size is written in many ways; one choice stands for all of them.
  Widget _bhk() {
    final g = <String, List<String>>{};
    for (final x in _FiltVals.bhk) {
      (g[bhkName(x)] ??= []).add(x);
    }
    final names = g.keys.toList()..sort((a, b) => bhkRank(a).compareTo(bhkRank(b)));
    return names.isEmpty
        ? const SizedBox()
        : Fld(
            'BHK',
            Wrap(spacing: 7, children: [
              for (final n in names)
                FilterChip(
                    label: Text(n),
                    selected: g[n]!.any(f.bhk.contains),
                    selectedColor: cPrSoft,
                    onSelected: (on) => setState(() => on ? f.bhk.addAll(g[n]!) : f.bhk.removeAll(g[n]!)))
            ]));
  }

  @override
  Widget build(BuildContext context) {
    var locs = _FiltVals.loc;
    if (f.zn.isNotEmpty) locs = locs.where((x) => f.zn.contains(zones.areaOf(x)?['zone_id'])).toList();
    final all = locs.length;
    if (locQ.isNotEmpty) locs = locs.where((x) => x.toLowerCase().contains(locQ.toLowerCase())).toList();
    // "Karve Nagar" and "Karvenagar" are one choice.
    final once = <String>{};
    locs = [...f.loc, ...locs].where((x) => once.add(_plain(x))).take(24 + f.loc.length).toList();
    return SizedBox(
        height: MediaQuery.sizeOf(context).height * .85,
        child: Column(children: [
          const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Filters', style: tH)),
          Expanded(
              child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
            if (widget.withStatus) _multi('Status', [for (final e in st.entries) (e.key, e.value)], f.stt),
            if (zones.on) _multi('Zone', [for (final z in zones.zones.where((z) => z['active'] == true)) (z['id'] as int, s(z['name']))], f.zn),
            if (loading) const LinearProgressIndicator(),
            if (all > 24)
              Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(onChanged: (v) => setState(() => locQ = v.trim()), decoration: InputDecoration(hintText: 'Find an area ($all)', prefixIcon: const Icon(Icons.search)))),
            _multi('Area', [for (final x in locs) (x, x)], f.loc, same: (x) => _FiltVals.loc.where((y) => _plain(y) == _plain(x))),
            _bhk(),
            if (me.isAdmin) _multi('Telecaller', [for (final p in team('telecaller')) (s(p['id']), s(p['name']))], f.tc),
            if (me.isAdmin) _multi('Field executive', [for (final p in team('fe')) (s(p['id']), s(p['name']))], f.fe),
            Row(children: [
              Expanded(child: Txt('Price from (lakh)', min, type: const TextInputType.numberWithOptions(decimal: true), hint: '50')),
              const SizedBox(width: 10),
              Expanded(child: Txt('Price to (1 Cr = 100)', max, type: const TextInputType.numberWithOptions(decimal: true), hint: '120')),
            ]),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Only leads without a price'), value: f.noPrice, onChanged: (v) => setState(() => f.noPrice = v)),
            Row(children: [
              Expanded(
                  child: PickBox('Added from', f.d1 == null ? '' : dShort(f.d1), Icons.event, () async {
                final d = await pickDate(context, f.d1);
                if (d != null) setState(() => f.d1 = d);
              }, onClear: () => setState(() => f.d1 = null))),
              const SizedBox(width: 10),
              Expanded(
                  child: PickBox('Added up to', f.d2 == null ? '' : dShort(f.d2), Icons.event, () async {
                final d = await pickDate(context, f.d2);
                if (d != null) setState(() => f.d2 = d);
              }, onClear: () => setState(() => f.d2 = null))),
            ]),
          ])),
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context, LeadFilter()), child: const Text('Clear all'))),
                const SizedBox(width: 10),
                Expanded(
                    child: FilledButton(
                        onPressed: () {
                          f.pmin = double.tryParse(min.text.trim());
                          f.pmax = double.tryParse(max.text.trim());
                          Navigator.pop(context, f);
                        },
                        child: const Text('Show leads'))),
              ])),
        ]));
  }
}

// ---------- list ----------
class LeadList extends StatefulWidget {
  /// Leads of this list. [q] = search text, [f] = filters (already applied by the list itself).
  final LeadQ Function(String q, LeadFilter f) base;
  final List<(String, bool)> order;
  final Widget? header;
  final String empty;
  final bool search, withStatus, canAdd, autofocus;
  final Object? dep;
  const LeadList(
      {super.key,
      required this.base,
      this.order = const [('created_at', false)],
      this.header,
      this.empty = 'No leads here.',
      this.search = true,
      this.withStatus = false,
      this.canAdd = false,
      this.autofocus = false,
      this.dep});
  @override
  State<LeadList> createState() => _LeadListState();
}

class _LeadListState extends State<LeadList> with WidgetsBindingObserver {
  static const page = 40;
  List<Rec>? rows;
  int total = 0, _n = 0;
  Object? error;
  bool more = false;
  String q = '';
  LeadFilter f = LeadFilter();
  final sc = ScrollController();
  DateTime _at = DateTime.now();
  @override
  void initState() {
    super.initState();
    dataVersion.addListener(reload);
    WidgetsBinding.instance.addObserver(this);
    sc.addListener(() {
      if (sc.position.extentAfter < 700) _more();
    });
    reload();
  }

  @override
  void didUpdateWidget(LeadList o) {
    super.didUpdateWidget(o);
    if (o.dep != widget.dep) _fresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState x) {
    if (x == AppLifecycleState.resumed && DateTime.now().difference(_at).inSeconds > 60) reload();
  }

  @override
  void dispose() {
    dataVersion.removeListener(reload);
    WidgetsBinding.instance.removeObserver(this);
    sc.dispose();
    super.dispose();
  }

  void _fresh() {
    setState(() => rows = null);
    reload();
  }

  Future<PostgrestResponse<List<Rec>>> _get(int from, int to) {
    var x = f.apply(widget.base(q, f));
    final c = cleanQ(q);
    if (c.isNotEmpty) x = x.or(searchOr(c));
    PostgrestTransformBuilder<List<Rec>> y = x;
    for (final (col, asc) in widget.order) {
      y = y.order(col, ascending: asc, nullsFirst: false);
    }
    // id last, so that no lead is shown twice or missed between pages
    return y.order('id', ascending: false).range(from, to).count(CountOption.exact);
  }

  Future<void> reload() async {
    final n = ++_n, want = (rows?.length ?? 0) < page ? page : rows!.length;
    _at = DateTime.now();
    if (error != null) setState(() => error = null);
    try {
      final r = await _get(0, want - 1);
      if (!mounted || n != _n) return;
      setState(() {
        rows = r.data;
        total = r.count;
        more = false;
      });
    } catch (e) {
      if (!mounted || n != _n) return;
      if (rows != null) {
        toast(errText(e), err: true);
      } else {
        setState(() => error = e);
      }
    }
  }

  Future<void> _more() async {
    final a = rows;
    if (a == null || more || a.length >= total) return;
    final n = _n;
    setState(() => more = true);
    try {
      final r = await _get(a.length, a.length + page - 1);
      if (!mounted || n != _n) return;
      final seen = {for (final x in a) x['id']};
      setState(() {
        rows = [...a, ...r.data.where((x) => !seen.contains(x['id']))];
        total = r.data.isEmpty ? a.length : r.count;
      });
    } catch (e) {
      toast(errText(e), err: true);
    }
    if (mounted && n == _n) setState(() => more = false);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        if (widget.search)
          SearchBox('Name, number, society, area', autofocus: widget.autofocus, (v) {
            if (v == q) return;
            q = v;
            _fresh();
          },
              trailing: Badge(
                  isLabelVisible: f.count > 0,
                  label: Text('${f.count}'),
                  child: IconButton.outlined(
                      tooltip: 'Filters',
                      style: IconButton.styleFrom(
                          minimumSize: const Size(48, 48), backgroundColor: Colors.white, side: const BorderSide(color: cBd), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      icon: const Icon(Icons.tune),
                      onPressed: () async {
                        final r = await sheet<LeadFilter>(context, FilterSheet(f, withStatus: widget.withStatus));
                        if (r != null && mounted) {
                          f = r;
                          _fresh();
                        }
                      }))),
        if (widget.header != null) widget.header!,
        Expanded(
            child: RefreshIndicator(
                onRefresh: reload,
                child: rows == null
                    ? ListView(padding: const EdgeInsets.all(14), children: [error != null ? ErrBox(error!, reload) : const Loading()])
                    : ListView.builder(
                        controller: sc,
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 90),
                        itemCount: rows!.length + 2,
                        itemBuilder: (c, i) {
                          if (i == 0) {
                            return Padding(
                                padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
                                child: Row(children: [
                                  Expanded(child: Text('$total lead${total == 1 ? '' : 's'}', style: tMu)),
                                  if (f.count > 0)
                                    GestureDetector(
                                        onTap: () {
                                          f = LeadFilter();
                                          _fresh();
                                        },
                                        child: const Text('Clear filters', style: TextStyle(color: cPr, fontWeight: FontWeight.w600)))
                                ]));
                          }
                          if (i == rows!.length + 1) {
                            if (rows!.isEmpty) return Empty(q.isNotEmpty || f.count > 0 ? 'Nothing found.' : widget.empty);
                            return more ? const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())) : const SizedBox();
                          }
                          return LeadCard(rows![i - 1], key: ValueKey(rows![i - 1]['id']));
                        }))),
      ]);
}

// ---------- card ----------
/// Follow-up or meeting line: (text, is late, is today)
(String, bool, bool)? whenLine(Rec l) {
  final n = DateTime.now(), td = iso(n), now = '${p2(n.hour)}:${p2(n.minute)}', x = l['status'];
  (String, bool, bool) mk(String lab, String d, dynamic time, bool pend) {
    final t = s(time).length >= 5 ? s(time).substring(0, 5) : '';
    final late = pend && (d.compareTo(td) < 0 || (d == td && t.isNotEmpty && t.compareTo(now) < 0));
    return ('$lab: ${dayWord(d)}${t.isEmpty ? '' : ', ${fmtT(t)}'}${late ? ' · overdue' : ''}', late, pend && d == td);
  }

  if (has(l['follow_date']) && (x == 'followup' || x == 'callback')) return mk(x == 'callback' ? 'Call back' : 'Follow up', s(l['follow_date']), l['follow_time'], true);
  if (has(l['meeting_date'])) return mk('Meeting', s(l['meeting_date']), l['meeting_time'], x == 'meeting_assigned');
  return null;
}

class LeadCard extends StatelessWidget {
  final Rec l;
  final bool full;
  const LeadCard(this.l, {super.key, this.full = false});
  @override
  Widget build(BuildContext context) {
    final w = whenLine(l), dup = deals.closedFor(l);
    final facts = joinDot([l['bhk'], if (has(l['sqft'])) '${l['sqft']} sqft', leadPrice(l)]);
    final where = [l['property'], l['locality']].where(has).join(', ');
    final who = joinDot([if (pName(l['tc_id']).isNotEmpty) 'TC: ${pName(l['tc_id'])}', if (pName(l['fe_id']).isNotEmpty) 'FE: ${pName(l['fe_id'])}']);
    final done = l['status'] == 'deal_closed';
    return Box(
        onTap: full ? null : () => pushCard(context, LeadPage(l)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(has(l['name']) ? s(l['name']) : 'No name', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            const SizedBox(width: 8),
            statusPill(l['status']),
          ]),
          const SizedBox(height: 3),
          if (where.isNotEmpty) Text(where, style: const TextStyle(fontSize: 14.5)),
          if (facts.isNotEmpty) Text(facts, style: tMu),
          Text(joinDot([l['phone'], l['phone2']]), style: tMu),
          if (who.isNotEmpty && (me.isAdmin || full)) Text(who, style: tMu),
          if (l['dup_of'] != null) Padding(padding: const EdgeInsets.only(top: 6), child: Pill('DUPLICATE of #${l['dup_of']}${has(l['dup_reason']) ? ' · ${l['dup_reason']}' : ''}', fg: cEr, bg: cErSoft)),
          if (w != null)
            Padding(
                padding: const EdgeInsets.only(top: 5), child: Text(w.$1, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: w.$2 ? cEr : w.$3 ? cWr : cPr))),
          if (dup != null) _closedBox(dup),
          if (done && deals.propOf[s(l['id'])] != null)
            Padding(padding: const EdgeInsets.only(top: 6), child: Text('Property details filled · ${deals.propOf[s(l['id'])]}', style: const TextStyle(color: cOk, fontWeight: FontWeight.w600))),
          if (done && deals.propOf[s(l['id'])] == null)
            Padding(
                padding: const EdgeInsets.only(top: 10),
                child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                        onPressed: () => openWeb(context, 'onboard.html?lead=${Uri.encodeComponent(s(l['id']))}', 'Property details'),
                        icon: const Icon(Icons.assignment_outlined, size: 19),
                        label: const Text('Fill property details')))),
          if (has(l['remarks']))
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(s(l['remarks']), maxLines: full ? null : 2, overflow: full ? null : TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.35))),
          if (full && has(l['status_by']) && has(l['status_at']))
            Padding(padding: const EdgeInsets.only(top: 6), child: Text('Status updated by ${pName(l['status_by'])} · ${dTime(l['status_at'])}', style: tMu)),
          const SizedBox(height: 12),
          ActionRow(
              onCall: has(l['phone']) ? () => callLead(context, l) : null,
              onWa: ph10(l['phone']).length == 10 ? () => waLead(context, l) : null,
              onUpdate: () => sheet(context, UpdateSheet(l))),
        ]));
  }

  Widget _closedBox((Rec, bool) d) {
    final x = d.$1, same = d.$2, by = [pName(x['fe_id']), pName(x['tc_id'])].where(has).firstOrNull;
    final nm = joinDot([deals.propOf[s(x['id'])], [x['property'], x['locality']].where(has).join(', '), x['bhk']]);
    return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: same ? cOkSoft : cWrSoft, borderRadius: BorderRadius.circular(9), border: Border.all(color: same ? cOk : const Color(0xFFE0A100))),
        child: Text(
            same
                ? 'ALREADY DEAL CLOSED\n$nm${by == null ? '' : '\nClosed by $by'}\nSame property, do not call again'
                : 'This number has a closed deal (different property)\n$nm\nCheck first, then call',
            style: TextStyle(color: same ? cOk : cWr, fontWeight: FontWeight.w600, fontSize: 13.5, height: 1.4)));
  }
}

class ActionRow extends StatelessWidget {
  final VoidCallback? onCall, onWa, onUpdate;
  const ActionRow({super.key, this.onCall, this.onWa, this.onUpdate});
  @override
  Widget build(BuildContext context) {
    Widget lab(IconData i, String t) => FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 19), const SizedBox(width: 6), Text(t)]));
    const pad = EdgeInsets.symmetric(horizontal: 6);
    return Row(children: [
      Expanded(child: FilledButton(style: FilledButton.styleFrom(padding: pad), onPressed: onCall, child: lab(Icons.call_outlined, 'Call'))),
      const SizedBox(width: 8),
      Expanded(
          child: OutlinedButton(
              style: OutlinedButton.styleFrom(padding: pad, foregroundColor: cWa, side: const BorderSide(color: cWa)), onPressed: onWa, child: lab(Icons.chat_outlined, 'WhatsApp'))),
      const SizedBox(width: 8),
      Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(padding: pad), onPressed: onUpdate, child: lab(Icons.edit_outlined, 'Update'))),
    ]);
  }
}

/// Opens the phone's dialer and, behind it, the form that saves the call.
Future<void> callLead(BuildContext c, Rec l) async {
  String? ph = s(l['phone']);
  if (has(l['phone2'])) {
    ph = await sheet<String>(
        c,
        SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Which number?', style: tH),
          for (final p in [l['phone'], l['phone2']]) ListTile(leading: const Icon(Icons.call_outlined), title: Text(s(p)), onTap: () => Navigator.pop(c, s(p))),
          const SizedBox(height: 12),
        ])));
  }
  if (ph == null || !c.mounted) return;
  dial(ph);
  sheet(c, UpdateSheet(l, call: true));
}

// ---------- one lead with full history ----------
class LeadPage extends StatelessWidget {
  final Rec lead;
  const LeadPage(this.lead, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Lead')),
      body: Loader<(Rec?, List<Event>)>(
          load: () async {
            final r = await Future.wait<dynamic>([sb.from('leads').select('*').eq('id', lead['id']).maybeSingle(), history(s(lead['phone']))]);
            return (r[0] as Rec?, r[1] as List<Event>);
          },
          builder: (c, d) {
            final l = d.$1;
            if (l == null) return ListView(children: const [Empty('This lead is not in your list any more.')]);
            final mine = l['tc_id'] == me.id || l['fe_id'] == me.id;
            return ListView(padding: const EdgeInsets.all(14), children: [
              LeadCard(l, full: true),
              Group([
                NumRow(Icons.note_add_outlined, 'Add a note', onTap: () => sheet(c, NoteSheet(l))),
                NumRow(Icons.edit_note, 'Edit details', onTap: () => push(c, LeadForm(lead: l))),
                if (mine && !me.isAdmin) NumRow(Icons.swap_horiz, 'Transfer or tag', sub: 'Give this lead to someone else', onTap: () => sheet(c, ShareSheet(l))),
              ]),
              Sec('History', right: '${d.$2.length}'),
              HistoryBox(d.$2),
            ]);
          }));
}

// ---------- calls and messages of one number ----------
class Event {
  final DateTime at;
  final String title, sub;
  final String? body;
  final IconData icon;
  final Color color;
  const Event(this.at, this.title, this.sub, this.icon, this.color, [this.body]);
}

Future<List<Event>> history(String phone) async {
  final ph = ph10(phone);
  if (ph.length < 10) return [];
  Future<List<Rec>> q(PostgrestTransformBuilder<List<Rec>> x) => x.then((v) => v, onError: (_) => <Rec>[]);
  final r = await Future.wait([
    q(sb.from('device_calls').select('by_id,direction,duration_sec,started_at,lead_id').ilike('phone', '%$ph').order('started_at', ascending: false).limit(60)),
    q(sb.from('calls').select('by_id,duration_sec,created_at,outcome').ilike('phone', '%$ph').order('created_at', ascending: false).limit(60)),
    q(sb.from('call_events').select('user_id,at,missed').eq('phone', ph).order('at', ascending: false).limit(60)),
    q(sb.from('message_log').select('by_id,channel,direction,body,at').eq('phone', ph).order('at', ascending: false).limit(80)),
  ]);
  final out = <Event>[];
  (String, IconData, Color) call(dynamic dir) => switch (dir) {
        'out' => ('Outgoing call', Icons.call_made, cPr),
        'in' => ('Incoming call', Icons.call_received, cOk),
        'missed' => ('Missed call', Icons.call_missed, cEr),
        'rejected' => ('Rejected call', Icons.call_end, cWr),
        _ => ('Call', Icons.call, cMu),
      };
  // The same phone call is stored once per lead with that number: show it once.
  final seen = <String>{}, phoneTimes = <DateTime>[];
  for (final c in r[0]) {
    if (!seen.add('${c['started_at']}${c['by_id']}')) continue;
    final k = call(c['direction']), at = dt(c['started_at'])!, sec = intOf(c['duration_sec']);
    phoneTimes.add(at);
    out.add(Event(at, k.$1, joinDot([dTime(at), pName(c['by_id']), sec > 0 ? 'talked ${fmtDur(sec)}' : 'not connected']), k.$2, k.$3));
  }
  for (final c in r[1]) {
    final at = dt(c['created_at'])!;
    out.add(Event(at, 'Call saved: ${s(c['outcome'])}', joinDot([dTime(at), pName(c['by_id']), if (intOf(c['duration_sec']) > 0) fmtDur(c['duration_sec'])]), Icons.task_alt, cPr));
  }
  for (final e in r[2]) {
    final at = dt(e['at'])!;
    if (phoneTimes.any((x) => x.difference(at).inSeconds.abs() < 120)) continue;
    final k = call(e['missed'] == true ? 'missed' : 'in');
    out.add(Event(at, k.$1, joinDot([dTime(at), pName(e['user_id'])]), k.$2, k.$3));
  }
  for (final m in r[3]) {
    final at = dt(m['at'])!, wa = m['channel'] == 'wa';
    out.add(Event(at, '${wa ? 'WhatsApp' : 'Text'} ${m['direction'] == 'in' ? 'received' : 'opened to send'}', joinDot([dTime(at), pName(m['by_id'])]), wa ? Icons.chat_outlined : Icons.sms_outlined, cWa, has(m['body']) ? s(m['body']) : null));
  }
  out.sort((a, b) => b.at.compareTo(a.at));
  return out;
}

class HistoryBox extends StatelessWidget {
  final List<Event> items;
  const HistoryBox(this.items, {super.key});
  @override
  Widget build(BuildContext context) => items.isEmpty
      ? const Empty('No calls or messages yet.', icon: Icons.history)
      : Group([
          for (final e in items)
            Padding(
                padding: const EdgeInsets.all(12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(e.icon, color: e.color, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(e.sub, style: tMu),
                    if (e.body != null) Text(e.body!, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5)),
                  ])),
                ])),
        ]);
}
