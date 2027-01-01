import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'buyers.dart';
import 'core.dart';
import 'forms.dart';
import 'msgs.dart';
import 'store.dart';
import 'ui.dart';
import 'wa.dart';
import 'web.dart';

bool isMine(Rec p) => (p['assignees'] as List? ?? []).contains(me.id);

class PropsPage extends StatefulWidget {
  const PropsPage({super.key});
  @override
  State<PropsPage> createState() => _PropsPageState();
}

class _PropsPageState extends State<PropsPage> {
  String q = '', tab = me.isAdmin ? 'active' : 'mine';
  @override
  Widget build(BuildContext context) => Loader<List<Rec>>(
      load: () async {
        await props.load(force: true);
        return props.all;
      },
      builder: (c, all) {
        final d = q.replaceAll(RegExp(r'\D'), ''), t = q.toLowerCase();
        bool find(Rec p) =>
            q.isEmpty ||
            [p['id'], p['project'], p['locality'], p['owner_name'], p['bhk']].join(' ').toLowerCase().contains(t) ||
            (d.length >= 4 && (ph10(p['owner_phone']).contains(d) || ph10(p['owner_phone2']).contains(d)));
        bool inTab(Rec p, String k) => switch (k) { 'mine' => isMine(p) && !isSold(p), 'sold' => isSold(p), 'dc' => isDC(p) && !isSold(p), _ => !isSold(p) };
        final l = all.where((p) => inTab(p, tab) && find(p)).toList();
        final num = RegExp(r'\d+');
        int no(Rec p) => int.tryParse(num.firstMatch(s(p['id']))?[0] ?? '') ?? 0;
        l.sort((a, b) => no(b) - no(a));
        int n(String k) => all.where((p) => inTab(p, k)).length;
        return Column(children: [
          SearchBox('Owner, ED-ID, project, area, number', (v) => setState(() => q = v)),
          Chips<String>(
              tab,
              me.isAdmin
                  ? [('active', 'Active ${n('active')}'), ('dc', 'Direct Connect ${n('dc')}'), ('sold', 'Sold ${n('sold')}')]
                  : [('mine', 'My properties ${n('mine')}'), if (me.allProps) ('active', 'All properties')],
              (v) => setState(() => tab = v)),
          const SizedBox(height: 8),
          Expanded(
              child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 90),
                  itemCount: l.isEmpty ? 1 : l.length,
                  itemBuilder: (c, i) => l.isEmpty
                      ? Empty(q.isNotEmpty ? 'No property found.' : tab == 'mine' ? 'No property is assigned to you yet.' : 'No properties here.', icon: Icons.apartment)
                      : PropCard(l[i], key: ValueKey(l[i]['id'])))),
        ]);
      });
}

class PropCard extends StatelessWidget {
  final Rec p;
  final bool full;
  const PropCard(this.p, {super.key, this.full = false});
  @override
  Widget build(BuildContext context) {
    final ow = ph10(p['owner_phone']), ow2 = ph10(p['owner_phone2']), n = props.enq[p['id']] ?? 0, live = livePortals(p);
    return Box(
        onTap: full ? null : () => pushCard(context, PropPage(s(p['id']))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(has(p['project']) ? s(p['project']) : s(p['id']), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              Text(joinDot([p['id'], p['bhk'], p['locality']]), style: const TextStyle(fontSize: 14.5)),
              Text(joinDot([rs(p['price']), if (has(p['sqft'])) '${p['sqft']} sqft', p['status']]), style: tMu),
            ])),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('$n', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: cPr)), Text('buyer${n == 1 ? '' : 's'}', style: tMu)]),
          ]),
          const SizedBox(height: 6),
          Text('Owner: ${has(p['owner_name']) ? p['owner_name'] : 'name missing'}', style: const TextStyle(color: cOk, fontWeight: FontWeight.w600)),
          if (full) ...[
            Text(joinDot([p['owner_phone'], p['owner_phone2']]), style: tMu),
            if (has(p['address'])) Text(s(p['address']), style: tMu),
          ],
          if (isDC(p) || live.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  if (isDC(p)) const Pill('Direct Connect', fg: cPr, bg: cPrSoft),
                  for (final x in live) Pill('$x live', fg: cOk, bg: cOkSoft),
                ])),
          const SizedBox(height: 12),
          if (ow.length != 10) const Text('Owner mobile number is missing', style: TextStyle(color: cEr)),
          if (ow.length == 10)
            Row(children: [
              Expanded(child: FilledButton.icon(onPressed: () => dial(ow), icon: const Icon(Icons.call_outlined, size: 19), label: const Text('Owner'))),
              const SizedBox(width: 8),
              Expanded(
                  child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: cWa, side: const BorderSide(color: cWa)),
                      onPressed: () => waOwner(context, {'name': p['owner_name'], 'phone': p['owner_phone'], 'property': p['project']}, p),
                      icon: const Icon(Icons.chat_outlined, size: 19),
                      label: const Text('WhatsApp'))),
            ]),
          if (full && ow2.length == 10)
            Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () => dial(ow2), icon: const Icon(Icons.call_outlined, size: 19), label: Text('Second number ${p['owner_phone2']}')))),
        ]));
  }
}

class PropPage extends StatelessWidget {
  final String id;
  const PropPage(this.id, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(id)),
      body: Loader<(Rec?, List<Rec>)>(
          load: () async {
            await props.load();
            final q = sb.from('buyer_leads').select('*').eq('property_id', id);
            final b = await (me.isAdmin ? q : q.contains('assignees', [me.id])).order('id', ascending: false).limit(1000);
            return (props.byId(id), b);
          },
          builder: (c, d) {
            final p = d.$1, b = d.$2;
            if (p == null) return ListView(children: const [Empty('This property is not in your list.')]);
            final links = [
              for (final x in const [('reel_url', 'Reel', Icons.movie_outlined), ('tour_url', 'Virtual tour', Icons.view_in_ar_outlined), ('video_url', 'YouTube video', Icons.play_circle_outline), ('photos_url', 'Photos', Icons.photo_library_outlined)])
                if (has(p[x.$1])) NumRow(x.$3, x.$2, onTap: () => openUrl(s(p[x.$1])))
            ];
            return ListView(padding: const EdgeInsets.all(14), children: [
              PropCard(p, full: true),
              Group([
                if (!isDC(p)) NumRow(Icons.send_outlined, 'Send buyer list to owner', sub: 'Opens in WhatsApp, you press send', onTap: () => _sendLeads(c, p)),
                ...links,
                if (links.isEmpty) const NumRow(Icons.link_off, 'No Reel, tour or video link yet', fg: cMu, bg: cLine),
                if (me.isAdmin)
                  NumRow(Icons.edit_outlined, 'Edit, owner report, invoice', sub: 'Opens the full property page',
                      onTap: () => openWeb(c, 'buyers.html#props', id, js: "openP=${_js(id)};render()")),
              ]),
              StatRow([
                Stat(me.isAdmin ? 'Buyers' : 'My buyers', '${b.length}'),
                Stat('New', '${b.where(bNew).length}'),
                Stat('Due', '${b.where(bDue).length}', color: b.any(bDue) ? cEr : null),
                Stat('Visits', '${b.where((x) => s(x['status']).startsWith('Site Visit')).length}'),
              ]),
              Sec(me.isAdmin ? 'Buyers' : 'My buyers'),
              if (b.isEmpty) const Empty('No buyers yet.'),
              for (final x in b) BuyerCard(x, key: ValueKey(x['id'])),
            ]);
          }));

  static String _js(String v) => "'${v.replaceAll(RegExp(r"[^A-Za-z0-9 _.\-]"), '')}'";

  Future<void> _sendLeads(BuildContext c, Rec p) async {
    try {
      final l = (await sb.rpc('prop_leads', params: {'pid': p['id']}) as List).cast<Rec>();
      if (c.mounted) await sheet(c, OwnerLeadsSheet(p, ownerLeadMsgs(p, l), l.length));
    } catch (e) {
      toast(errText(e), err: true);
    }
  }
}

/// Buyer list for the owner, cut into parts that fit in one WhatsApp message.
List<String> ownerLeadMsgs(Rec p, List<Rec> ls) {
  final nm = firstWord(p['owner_name']), loc = [p['bhk'], p['locality']].where(has).join(', ');
  final head =
      'Hello ${nm.isEmpty ? 'Sir/Madam' : nm},\n\nHere are the buyer enquiries received so far for your property *${has(p['project']) ? p['project'] : p['id']}*${loc.isEmpty ? '' : ' ($loc)'} through Easy Deals marketing:\n\n';
  final foot = '\nTotal enquiries: ${ls.length}. Our team is following up with every buyer and will update you on site visits and feedback.\n\n- Team Easy Deals';
  final parts = <String>[];
  var cur = '';
  for (var i = 0; i < ls.length; i++) {
    final b = ls[i];
    final x = '${i + 1}. ${has(b['buyer_name']) ? b['buyer_name'] : 'Buyer'} - ${ph10(b['buyer_phone'])} - ${dShort(b['lead_date'])}${has(b['status']) && b['status'] != 'New' ? ' (${b['status']})' : ''}\n';
    if ((cur + x).length > 1300) {
      parts.add(cur);
      cur = '';
    }
    cur += x;
  }
  if (cur.isNotEmpty || parts.isEmpty) parts.add(cur);
  return [for (var i = 0; i < parts.length; i++) '${i == 0 ? head : '(Part ${i + 1}/${parts.length})\n\n'}${parts[i]}${i == parts.length - 1 ? foot : ''}'];
}

class OwnerLeadsSheet extends StatefulWidget {
  final Rec p;
  final List<String> msgs;
  final int n;
  const OwnerLeadsSheet(this.p, this.msgs, this.n, {super.key});
  @override
  State<OwnerLeadsSheet> createState() => _OwnerLeadsSheetState();
}

class _OwnerLeadsSheetState extends State<OwnerLeadsSheet> {
  late final cs = [for (final m in widget.msgs) TextEditingController(text: m)];
  @override
  void dispose() {
    for (final c in cs) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ow = ph10(widget.p['owner_phone']);
    return SheetBody('Buyer list for owner', sub: joinDot([widget.p['id'], '${widget.n} buyer${widget.n == 1 ? '' : 's'}', widget.p['owner_name']]), [
      if (widget.n == 0) const Empty('No buyer enquiries to send yet.'),
      if (widget.n > 0)
        for (var i = 0; i < cs.length; i++) ...[
          TextField(controller: cs[i], minLines: 6, maxLines: 10, style: const TextStyle(fontSize: 13.5)),
          const SizedBox(height: 8),
          Row(children: [
            OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: cs[i].text));
                  toast('Copied');
                },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copy')),
            const SizedBox(width: 10),
            Expanded(
                child: ow.length != 10
                    ? const Text('Owner number missing', style: TextStyle(color: cEr))
                    : FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: cWa),
                        onPressed: () {
                          openUrl('https://wa.me/91$ow?text=${Uri.encodeComponent(cs[i].text)}');
                          waLog(ow, cs[i].text);
                        },
                        icon: const Icon(Icons.chat_outlined, size: 19),
                        label: Text(cs.length > 1 ? 'Open part ${i + 1}' : 'Open WhatsApp'))),
          ]),
          const SizedBox(height: 14),
        ],
    ]);
  }
}
