import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core.dart';
import 'forms.dart';
import 'msgs.dart';
import 'store.dart';
import 'ui.dart';

/// Shows ready messages, lets the person edit one, and opens WhatsApp. Nothing is sent by itself.
class WaSheet extends StatefulWidget {
  final String name, phone, kind, first;
  final List<(String, String)> tpl;
  final String Function(String k) text;
  final List<String> Function(String k) warn;
  final Future<void> Function(String k, String label, String body) log;
  const WaSheet({super.key, required this.name, required this.phone, required this.kind, required this.first, required this.tpl, required this.text, required this.warn, required this.log});
  @override
  State<WaSheet> createState() => _WaSheetState();
}

class _WaSheetState extends State<WaSheet> {
  late String k = widget.first;
  late final c = TextEditingController(text: widget.text(k));
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ph = ph10(widget.phone);
    return SheetBody('WhatsApp · ${widget.name}', sub: '${widget.kind} · pick a message, edit it if needed', [
      Wrap(spacing: 8, children: [
        for (final t in widget.tpl)
          ChoiceChip(
              label: Text(t.$2),
              showCheckmark: false,
              selected: k == t.$1,
              selectedColor: cPr,
              labelStyle: TextStyle(color: k == t.$1 ? Colors.white : cTx, fontWeight: FontWeight.w600),
              onSelected: (_) => setState(() {
                    k = t.$1;
                    c.text = widget.text(k);
                  }))
      ]),
      const SizedBox(height: 10),
      for (final w in widget.warn(k)) Box(color: cWrSoft, border: const Color(0xFFF2D08A), padding: const EdgeInsets.all(10), child: Text(w, style: const TextStyle(color: cWr))),
      TextField(controller: c, minLines: 8, maxLines: 13, style: const TextStyle(fontSize: 14, height: 1.4)),
      const SizedBox(height: 12),
      Row(children: [
        OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: c.text));
              toast('Copied');
            },
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Copy')),
        const SizedBox(width: 10),
        Expanded(
            child: ph.length == 10
                ? SaveBtn('Open WhatsApp', icon: Icons.chat_outlined, color: cWa, () async {
                    await openUrl('https://wa.me/91$ph?text=${Uri.encodeComponent(c.text)}');
                    await widget.log(k, widget.tpl.firstWhere((t) => t.$1 == k).$2, c.text);
                    if (context.mounted) Navigator.pop(context);
                  })
                : const Text('No mobile number', style: TextStyle(color: cEr))),
      ]),
    ]);
  }
}

Future<void> waLead(BuildContext c, Rec l) async {
  try {
    await props.load();
  } catch (_) {} // the message still works without property details
  if (!c.mounted) return;
  if (l['status'] == 'deal_closed') {
    final ph = ph10(l['phone']);
    final p = props.all.where((x) => has(x['owner_lead_id']) && s(x['owner_lead_id']) == s(l['id'])).firstOrNull ??
        props.all.where((x) => ph10(x['owner_phone']) == ph || (has(x['owner_phone2']) && ph10(x['owner_phone2']) == ph)).firstOrNull;
    return waOwner(c, l, p);
  }
  await sheet(
      c,
      WaSheet(
          name: s(l['name']),
          phone: s(l['phone']),
          kind: 'Owner lead',
          first: ownerDefault(l),
          tpl: ownerTpl,
          text: (k) => ownerText(k, l, null),
          warn: (k) => [if ((k == 'meetc' || k == 'meetr') && !has(l['meeting_date'])) 'No meeting is fixed for this lead yet.'],
          log: (k, lab, body) => waLog(s(l['phone']), body)));
}

/// Owner of a closed deal, or of a property.
Future<void> waOwner(BuildContext c, Rec l, Rec? p) => sheet(
    c,
    WaSheet(
        name: s(p?['owner_name'] ?? l['name']),
        phone: s(l['phone']),
        kind: 'Property owner',
        first: 'wk',
        tpl: dealTpl(p),
        text: (k) => dealText(k, l, p, p == null ? 0 : props.enq[p['id']] ?? 0),
        warn: (k) => [if (p == null) 'Could not match this owner to a property, so some details are general.'],
        log: (k, lab, body) => waLog(s(l['phone']), body)));

Future<void> waBuyer(BuildContext c, Rec b) async {
  try {
    await props.load();
  } catch (e) {
    return toast('Property details did not load: ${errText(e)}', err: true);
  }
  if (!c.mounted) return;
  final p = props.byId(b['property_id']), dc = dcLead(b, p);
  await sheet(
      c,
      WaSheet(
          name: has(b['buyer_name']) ? s(b['buyer_name']) : 'Buyer',
          phone: s(b['buyer_phone']),
          kind: 'Buyer',
          first: buyerDefault(b, p),
          tpl: dc ? buyerDcTpl : buyerTpl,
          text: (k) => buyerText(k, b, p, admin: me.isAdmin),
          warn: (k) => buyerWarn(k, b, p),
          log: (k, lab, body) async {
            try {
              await sb.from('buyer_history').insert({'buyer_id': b['id'], 'status': b['status'], 'note': '💬 WhatsApp sent: $lab${dc && k == 'details' ? ' (Direct Connect)' : ''}'});
            } catch (_) {}
          }));
}
