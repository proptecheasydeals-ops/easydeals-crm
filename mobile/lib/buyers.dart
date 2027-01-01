import 'package:material_ui/material_ui.dart';

import 'core.dart';
import 'fx.dart';
import 'forms.dart';
import 'leads.dart';
import 'msgs.dart';
import 'props.dart';
import 'store.dart';
import 'ui.dart';
import 'wa.dart';
import 'web.dart';

class BuyersPage extends StatefulWidget {
  final String tab;
  final String? property;
  const BuyersPage({super.key, this.tab = 'all', this.property});
  @override
  State<BuyersPage> createState() => _BuyersPageState();
}

class _BuyersPageState extends State<BuyersPage> {
  late String tab = widget.tab;
  late String? prop = widget.property;
  String? src, kind;
  String q = '';

  bool _tab(Rec b) => switch (tab) {
        'today' => bNew(b) || bDue(b) || bVisitToday(b),
        'new' => bNew(b),
        'due' => bDue(b),
        'visit' => bVisit(b),
        'won' => b['status'] == 'Deal Closed',
        'norm' => (b['assignees'] as List? ?? []).isEmpty,
        'noprop' => !has(b['property_id']),
        _ => true,
      };
  bool _other(Rec b) {
    if (prop != null && b['property_id'] != prop) return false;
    if (src != null && b['source'] != src) return false;
    if (kind != null && isMatched(b) != (kind == 'matched')) return false;
    if (q.isEmpty) return true;
    final d = q.replaceAll(RegExp(r'\D'), ''), t = q.toLowerCase();
    return [b['buyer_name'], b['code'], b['requirement'], b['remarks']].join(' ').toLowerCase().contains(t) ||
        (d.length >= 4 && (ph10(b['buyer_phone']).contains(d) || ph10(b['buyer_phone2']).contains(d)));
  }

  @override
  Widget build(BuildContext context) => Loader<List<Rec>>(
      load: loadBuyers,
      builder: (c, all) {
        final base = all.where(_other).toList();
        final keep = tab;
        int n(String k) {
          tab = k;
          final v = base.where(_tab).length;
          tab = keep;
          return v;
        }

        final l = base.where(_tab).toList();
        if (tab == 'due') l.sort((a, b) => s(a['next_fu']).compareTo(s(b['next_fu'])));
        if (tab == 'visit') l.sort((a, b) => s(a['visit_at']).compareTo(s(b['visit_at'])));
        if (tab == 'today') {
          int rank(Rec b) => bVisitToday(b) ? 0 : (bDue(b) ? 1 : 2);
          l.sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : intOf(b['id']) - intOf(a['id']));
        }
        final f = [prop, src, kind].where((x) => x != null).length;
        return Column(children: [
          SearchBox('Name, number or L-ID', (v) => setState(() => q = v),
              trailing: Badge(
                  isLabelVisible: f > 0,
                  label: Text('$f'),
                  child: IconButton.outlined(
                      tooltip: 'Filters',
                      style: IconButton.styleFrom(minimumSize: const Size(48, 48), backgroundColor: Colors.white, side: const BorderSide(color: cBd), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      icon: const Icon(Icons.tune),
                      onPressed: () => _filters(all)))),
          Chips<String>(tab, [
            ('all', 'All ${n('all')}'),
            ('today', 'Today ${n('today')}'),
            ('new', 'New ${n('new')}'),
            ('due', 'Due ${n('due')}'),
            ('visit', 'Visits ${n('visit')}'),
            if (me.isAdmin) ('norm', 'No RM ${n('norm')}'),
            if (me.isAdmin) ('noprop', 'No property ${n('noprop')}'),
            ('won', 'Deals ${n('won')}'),
          ], (v) => setState(() => tab = v)),
          const SizedBox(height: 8),
          Expanded(
              child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 90),
                  itemCount: l.length + 1,
                  itemBuilder: (c, i) {
                    if (i == 0) {
                      if (l.isEmpty) return Empty(all.isEmpty && !me.isAdmin ? 'No buyers yet. Buyers given to you by the admin come here.' : 'No buyers here.');
                      return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text('${l.length} buyer${l.length == 1 ? '' : 's'}${prop == null ? '' : ' · $prop'}${me.isAdmin && tab == 'norm' ? ' · assign them from Menu > Assign buyers' : ''}', style: tMu));
                    }
                    return BuyerCard(l[i - 1], key: ValueKey(l[i - 1]['id']));
                  })),
        ]);
      });

  Future<void> _filters(List<Rec> all) async {
    final ids = {for (final b in all) if (has(b['property_id'])) s(b['property_id'])}.toList()..sort();
    final srcs = {for (final b in all) if (has(b['source'])) s(b['source'])}.toList()..sort();
    await sheet(
        context,
        StatefulBuilder(
            builder: (c, set) => SheetBody('Filters', [
                  Pick<String>('Property', prop ?? '', [('', 'All properties'), for (final id in ids) (id, joinDot([id, props.byId(id)?['project']]))], (v) => set(() => prop = v == '' ? null : v)),
                  Pick<String>('Portal', src ?? '', [('', 'All portals'), for (final x in srcs) (x, x)], (v) => set(() => src = v == '' ? null : v)),
                  Pick<String>('Type', kind ?? '', const [('', 'Direct and matched'), ('direct', 'Direct enquiries only'), ('matched', 'Matched buyers only')], (v) => set(() => kind = v == '' ? null : v)),
                  Row(children: [
                    Expanded(child: OutlinedButton(onPressed: () => set(() => prop = src = kind = null), child: const Text('Clear all'))),
                    const SizedBox(width: 10),
                    Expanded(child: FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Show buyers'))),
                  ]),
                ])));
    if (mounted) setState(() {});
  }
}

class BuyerCard extends StatelessWidget {
  final Rec b;
  final bool full;
  const BuyerCard(this.b, {super.key, this.full = false});
  @override
  Widget build(BuildContext context) {
    final p = props.byId(b['property_id']), ph = ph10(b['buyer_phone']);
    final fu = s(b['next_fu']), late = bDue(b) && fu.compareTo(today()) < 0;
    final rm = (b['assignees'] as List? ?? []).map(pName).where(has).join(', ');
    return Box(
        onTap: full ? null : () => pushCard(context, BuyerPage(b)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(has(b['buyer_name']) ? s(b['buyer_name']) : 'Buyer', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            const SizedBox(width: 8),
            statusPill(has(b['status']) ? b['status'] : 'New'),
          ]),
          const SizedBox(height: 3),
          Text(has(b['property_id']) ? joinDot([b['property_id'], [p?['project'], p?['locality']].where(has).join(', ')]) : 'No property linked',
              style: TextStyle(fontSize: 14.5, color: has(b['property_id']) ? cTx : cEr)),
          Text(joinDot([b['source'], dShort(b['lead_date']), b['code'], if (isMatched(b)) 'Matched']), style: tMu),
          if (full) Text(joinDot([b['buyer_phone'], b['buyer_phone2']]), style: tMu),
          if (me.isAdmin) Text(rm.isEmpty ? 'No RM yet' : 'RM: $rm', style: tMu.copyWith(color: rm.isEmpty ? cEr : cMu, fontWeight: rm.isEmpty ? FontWeight.w600 : null)),
          if (has(b['visit_at'])) _line('Visit: ${dayWord(bVisitDay(b))}, ${tm(b['visit_at'], upper: true)}', cVi),
          if (fu.isNotEmpty) _line('Follow-up: ${dayWord(fu)}${late ? ' · overdue' : ''}', late ? cEr : fu == today() ? cWr : cPr),
          if (has(b['requirement'])) Padding(padding: const EdgeInsets.only(top: 5), child: Text(s(b['requirement']), maxLines: full ? null : 2, overflow: full ? null : TextOverflow.ellipsis)),
          if (full && has(b['remarks'])) Padding(padding: const EdgeInsets.only(top: 5), child: Text(s(b['remarks']), style: tMu)),
          Text(has(b['last_fu']) ? 'Last worked ${dShort(b['last_fu'])}' : 'Not worked yet', style: tMu.copyWith(color: has(b['last_fu']) ? cMu : cWr)),
          const SizedBox(height: 12),
          ActionRow(
              onCall: ph.length >= 8 ? () => dial(has(b['buyer_phone']) && ph.length == 10 ? ph : b['buyer_phone']) : null,
              onWa: ph.length == 10 ? () => waBuyer(context, b) : null,
              onUpdate: () => sheet(context, BuyerSheet(b))),
        ]));
  }

  Widget _line(String t, Color c) => Padding(padding: const EdgeInsets.only(top: 4), child: Text(t, style: TextStyle(color: c, fontSize: 14, fontWeight: FontWeight.w600)));
}

class BuyerSheet extends StatefulWidget {
  final Rec b;
  const BuyerSheet(this.b, {super.key});
  @override
  State<BuyerSheet> createState() => _BuyerSheetState();
}

class _BuyerSheetState extends State<BuyerSheet> {
  Rec get b => widget.b;
  late String x = has(b['status']) ? s(b['status']) : 'New';
  late String? nf = has(b['next_fu']) ? s(b['next_fu']) : null;
  late String? vd = has(b['visit_at']) ? bVisitDay(b) : null, vt = has(b['visit_at']) ? '${p2(dt(b['visit_at'])!.hour)}:${p2(dt(b['visit_at'])!.minute)}' : null;
  late String? pid = has(b['property_id']) ? s(b['property_id']) : null;
  final note = TextEditingController();
  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (x == 'Site Visit Scheduled' && (vd == null || vt == null)) return toast('Select the visit date and time', err: true);
    if (vd != null && vt == null) return toast('Select the visit time too', err: true);
    final old = has(b['status']) ? s(b['status']) : 'New', n = note.text.trim();
    final was = has(b['property_id']) ? s(b['property_id']) : null, moved = was != null && pid != was;
    if (moved &&
        !await ask(context, 'Change the property?',
            'This buyer enquired about $was. Change it only to correct a wrong link, never to offer another property.', 'Change to ${pid ?? 'none'}')) {
      return;
    }
    final u = <String, dynamic>{
      'status': x,
      'next_fu': nf,
      'visit_at': vd == null ? null : DateTime.parse('${vd}T$vt:00').toUtc().toIso8601String(),
      if (me.isAdmin && pid != was) 'property_id': pid,
      if (n.isNotEmpty || x != old) 'last_fu': today(),
    };
    final r = await sb.from('buyer_leads').update(u).eq('id', b['id']).select('id');
    if (r.isEmpty) throw Exception('Could not save. You may not have access to this buyer now. Refresh and try again.');
    var msg = 'Saved', bad = false;
    if (n.isNotEmpty || x != old || moved) {
      try {
        await sb.from('buyer_history').insert({
          'buyer_id': b['id'],
          'status': x,
          'note': joinDot([n.isNotEmpty ? n : (x != old ? 'Status: $old → $x' : ''), if (moved) 'Property link corrected: $was → ${pid ?? 'none'}'])
        });
      } catch (e) {
        bad = true;
        msg = 'Status saved, but the note was not saved: ${errText(e)}';
      }
    }
    toast(msg, err: bad);
    if (x != old && x == 'Deal Closed') celebrate(navKey.currentState?.overlay, 'Deal closed');
    if (x != old && x == 'Site Visit Scheduled') celebrate(navKey.currentState?.overlay, 'Site visit booked');
    if (mounted) Navigator.pop(context);
    dataChanged();
  }

  @override
  Widget build(BuildContext context) => SheetBody('Update buyer', sub: joinDot([b['buyer_name'], b['property_id']]), [
        Fld(
            'Status',
            Wrap(spacing: 8, children: [
              for (final k in buyerSt)
                ChoiceChip(
                    label: Text(k),
                    showCheckmark: false,
                    selected: x == k,
                    selectedColor: cPr,
                    labelStyle: TextStyle(color: x == k ? Colors.white : cTx, fontWeight: FontWeight.w600),
                    onSelected: (_) => setState(() => x = k))
            ])),
        PickBox('Next follow-up', nf == null ? '' : dayWord(nf!), Icons.event, () async {
          final v = await pickDate(context, nf);
          if (v != null && mounted) setState(() => nf = v);
        }, onClear: () => setState(() => nf = null)),
        Row(children: [
          Expanded(
              child: PickBox('Site visit date', vd == null ? '' : dayWord(vd!), Icons.event, () async {
            final v = await pickDate(context, vd);
            if (v != null && mounted) setState(() => vd = v);
          }, onClear: () => setState(() => vd = vt = null))),
          const SizedBox(width: 10),
          Expanded(
              child: PickBox('Time', fmtT(vt), Icons.schedule, () async {
            final v = await pickTime(context, vt);
            if (v != null && mounted) setState(() => vt = v);
          })),
        ]),
        if (me.isAdmin)
          Pick<String>('Property', pid ?? '', [('', 'No property'), for (final p in props.all) (s(p['id']), joinDot([p['id'], p['project']]))], (v) => setState(() => pid = v == '' ? null : v)),
        Txt('Note: what was discussed', note, lines: 2),
        SaveBtn('Save', _save, icon: Icons.check),
      ]);
}

class BuyerPage extends StatelessWidget {
  final Rec buyer;
  const BuyerPage(this.buyer, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Buyer')),
      body: Loader<(Rec?, List<Rec>, List<Event>)>(
          load: () async {
            final r = await Future.wait<dynamic>([
              sb.from('buyer_leads').select('*').eq('id', buyer['id']).maybeSingle(),
              sb.from('buyer_history').select('*').eq('buyer_id', buyer['id']).order('at', ascending: false),
              history(s(buyer['buyer_phone'])),
            ]);
            return (r[0] as Rec?, (r[1] as List).cast<Rec>(), r[2] as List<Event>);
          },
          builder: (c, d) {
            final b = d.$1;
            if (b == null) return ListView(children: const [Empty('This buyer is not in your list any more.')]);
            final p = props.byId(b['property_id']);
            return ListView(padding: const EdgeInsets.all(14), children: [
              BuyerCard(b, full: true),
              if (p != null) Group([NumRow(Icons.apartment, joinDot([p['id'], p['project']]), sub: joinDot([p['bhk'], p['locality'], rs(p['price'])]), onTap: () => push(c, PropPage(s(p['id']))))]),
              Sec('Work done', right: '${d.$2.length}'),
              if (d.$2.isEmpty) const Empty('No notes yet.', icon: Icons.history),
              if (d.$2.isNotEmpty)
                Group([
                  for (final h in d.$2)
                    Padding(
                        padding: const EdgeInsets.all(12),
                        child: SizedBox(
                            width: double.infinity,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(s(h['note'])),
                              Text(joinDot([dTime(h['at']), pName(h['by_id']), h['status']]), style: tMu),
                            ])))
                ]),
              if (d.$3.isNotEmpty) ...[Sec('Calls and messages', right: '${d.$3.length}'), HistoryBox(d.$3)],
            ]);
          }));
}

/// New buyer lead (admin).
class BuyerForm extends StatefulWidget {
  const BuyerForm({super.key});
  @override
  State<BuyerForm> createState() => _BuyerFormState();
}

class _BuyerFormState extends State<BuyerForm> {
  final name = TextEditingController(), phone = TextEditingController(), req = TextEditingController(), rem = TextEditingController();
  String? pid, src = '99acres';
  String day = today();
  bool sure = false;
  @override
  void initState() {
    super.initState();
    props.load().catchError((_) {}).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    for (final x in [name, phone, req, rem]) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final ph = ph10(phone.text);
    if (ph.length != 10) return toast('Enter a 10-digit mobile number', err: true);
    final ex = (await sb.from('buyer_leads').select('code,property_id,status').ilike('buyer_phone', '%$ph'));
    final same = ex.where((b) => b['property_id'] == pid).firstOrNull;
    if (same != null && !sure) {
      sure = true;
      return toast('This buyer is already there for this property (${s(same['code'])}, ${s(same['status'])}). Tap Save again to add anyway.', err: true);
    }
    // Next L- number, from the highest one now in the CRM.
    final codes = await pageAll(() => sb.from('buyer_leads').select('id,code').order('id', ascending: true));
    var top = 0;
    for (final c in codes) {
      final n = int.tryParse(s(c['code']).replaceAll(RegExp(r'\D'), '')) ?? 0;
      if (n > top) top = n;
    }
    String? v(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    await sb.from('buyer_leads').insert({
      'code': 'L-${(top + 1).toString().padLeft(4, '0')}',
      'lead_date': day,
      'property_id': pid,
      'source': src,
      'buyer_name': v(name),
      'buyer_phone': ph,
      'requirement': v(req),
      'remarks': v(rem),
      'status': 'New',
    });
    toast('Buyer added');
    if (mounted) Navigator.pop(context);
    dataChanged();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Add buyer')),
      body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
        Txt('Buyer name', name),
        Txt('Mobile number', phone, type: TextInputType.phone, onChanged: (_) => sure = false),
        Pick<String>('Property', pid, [for (final p in props.all.where((p) => !isSold(p))) (s(p['id']), joinDot([p['id'], p['project']]))], (v) => setState(() {
              pid = v;
              sure = false;
            })),
        Pick<String>('Portal', src, const [('99acres', '99acres'), ('Magicbricks', 'Magicbricks'), ('Housing.com', 'Housing.com'), ('Website', 'Website'), ('WhatsApp', 'WhatsApp'), ('Other', 'Other')],
            (v) => setState(() => src = v)),
        PickBox('Enquiry date', dayWord(day), Icons.event, () async {
          final d = await pickDate(context, day);
          if (d != null && mounted) setState(() => day = d);
        }),
        Txt('What the buyer wants', req, lines: 2),
        Txt('Remarks', rem, lines: 2),
        SaveBtn('Save', _save, icon: Icons.check),
        const SizedBox(height: 10),
        OutlinedButton.icon(
            onPressed: () => openWeb(context, 'buyers.html#mb', 'Bulk upload'), icon: const Icon(Icons.upload_file), label: const Text('Many buyers? Upload a portal file')),
      ])));
}
