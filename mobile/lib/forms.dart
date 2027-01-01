import 'package:material_ui/material_ui.dart';

import 'core.dart';
import 'fx.dart';
import 'native.dart';
import 'ui.dart';

class SheetBody extends StatelessWidget {
  final String title;
  final String? sub;
  final List<Widget> children;
  const SheetBody(this.title, this.children, {super.key, this.sub});
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        if (sub != null) Text(sub!, style: tMu),
        const SizedBox(height: 14),
        ...children,
      ]));
}

class OldNotes extends StatelessWidget {
  final Rec l;
  const OldNotes(this.l, {super.key});
  @override
  Widget build(BuildContext context) => !has(l['remarks'])
      ? const SizedBox()
      : Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(10),
          constraints: const BoxConstraints(maxHeight: 130),
          decoration: BoxDecoration(color: cBg, borderRadius: BorderRadius.circular(9)),
          child: SingleChildScrollView(child: Text('Earlier notes (kept)\n${l['remarks']}', style: tMu)));
}

/// Changes the status of a lead. With [call] it also saves the call and its talk time.
class UpdateSheet extends StatefulWidget {
  final Rec l;
  final bool call;
  const UpdateSheet(this.l, {super.key, this.call = false});
  @override
  State<UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<UpdateSheet> with WidgetsBindingObserver {
  String? stt, fe, md, mt, fd, ft;
  final note = TextEditingController(), mi = TextEditingController(text: '0'), se = TextEditingController(text: '0');
  final start = DateTime.now();
  bool left = false, typed = false;
  String timeMsg = 'Fills in by itself when you come back from the call.';
  bool _saved = false;
  Rec get l => widget.l;
  @override
  void initState() {
    super.initState();
    fe = team('fe').any((p) => p['id'] == l['fe_id']) ? s(l['fe_id']) : (team('fe').length == 1 ? s(team('fe').first['id']) : null);
    // A date that has already passed is not offered again: the new call back would be overdue at once.
    final keep = has(l['follow_date']) && s(l['follow_date']).compareTo(today()) >= 0;
    fd = keep ? s(l['follow_date']) : shiftDay(today(), 1);
    ft = keep && has(l['follow_time']) ? s(l['follow_time']).substring(0, 5) : null;
    if (widget.call) WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    note.dispose();
    mi.dispose();
    se.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState x) {
    if (x == AppLifecycleState.paused || x == AppLifecycleState.hidden) left = true;
    if (x == AppLifecycleState.resumed && left) {
      left = false;
      _talkTime();
    }
  }

  void _setTime(int sec, String msg) {
    if (!mounted || typed) return;
    setState(() {
      mi.text = '${sec ~/ 60}';
      se.text = '${sec % 60}';
      timeMsg = msg;
    });
  }

  /// Exact talk time from the phone's call log when allowed, else the time spent away from the app.
  Future<void> _talkTime() async {
    final away = DateTime.now().difference(start).inSeconds;
    if (Native.available && Native.ready.value) {
      setState(() => timeMsg = 'Reading the talk time...');
      for (var i = 0; i < 3; i++) {
        await Future.delayed(const Duration(seconds: 2)); // the phone writes the call log a moment after the call
        await Native.sync(force: true);
        try {
          final r = await sb
              .from('device_calls')
              .select('duration_sec')
              .eq('lead_id', l['id'])
              .eq('by_id', me.id)
              .gte('started_at', start.subtract(const Duration(seconds: 20)).toUtc().toIso8601String())
              .order('started_at', ascending: false)
              .limit(1);
          if (r.isNotEmpty) return _setTime(intOf(r.first['duration_sec']), 'From the phone call log.');
        } catch (_) {}
        if (!mounted) return;
      }
    }
    _setTime(away, 'Estimate (includes ringing time). Correct it if needed.');
  }

  Future<void> _save() async {
    if (_saved) return;
    final k = stt;
    if (k == null) return toast('Select a status', err: true);
    final closed = k == 'deal_closed' && l['status'] != k;
    final u = <String, dynamic>{'status': k};
    if (k == 'meeting_assigned') {
      if (fe == null || md == null || mt == null) return toast('Select the field executive, meeting date and time', err: true);
      u.addAll({'fe_id': fe, 'meeting_date': md, 'meeting_time': mt});
      if (me.isTc && (l['tc_id'] == null || l['tc_id'] == me.id)) u['tc_id'] = me.id;
    } else if (me.isTc && l['tc_id'] == null) {
      u['tc_id'] = me.id;
    }
    final later = k == 'followup' || k == 'callback';
    if (later && fd == null) return toast('Select the call-back date', err: true);
    u['follow_date'] = later ? fd : null;
    u['follow_time'] = later ? ft : null;
    final n = await withNote(l['id'], note.text);
    if (n != null) u['remarks'] = n;
    // Status first: if it is refused, no call entry is left behind.
    await updateLead(l['id'], u);
    if (widget.call) {
      final sec = (int.tryParse(mi.text) ?? 0) * 60 + (int.tryParse(se.text) ?? 0);
      try {
        await sb.from('calls').insert({'lead_id': l['id'], 'phone': l['phone'], 'by_id': me.id, 'duration_sec': sec, 'outcome': st[k]});
      } catch (e) {
        toast('Status saved, but the call was not saved: ${errText(e)}', err: true);
        _close();
        return;
      }
    }
    toast('Saved');
    if (closed) celebrate(navKey.currentState?.overlay, 'Deal closed');
    _close();
  }

  void _close() {
    _saved = true;
    if (mounted) Navigator.pop(context);
    dataChanged();
  }

  @override
  Widget build(BuildContext context) => SheetBody(widget.call ? 'Save this call' : 'Update lead', sub: joinDot([l['name'], l['property']]), [
        if (widget.call) ...[
          Row(children: [
            Expanded(child: Txt('Talk time: minutes', mi, type: TextInputType.number, onChanged: (_) => typed = true)),
            const SizedBox(width: 10),
            Expanded(child: Txt('Seconds', se, type: TextInputType.number, onChanged: (_) => typed = true)),
          ]),
          Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(timeMsg, style: tMu)),
        ],
        Fld(
            'Status',
            Wrap(spacing: 8, runSpacing: 2, children: [
              for (final k in myStatuses())
                ChoiceChip(
                    label: Text(st[k]!),
                    showCheckmark: false,
                    selected: stt == k,
                    selectedColor: cPr,
                    labelStyle: TextStyle(color: stt == k ? Colors.white : cTx, fontWeight: FontWeight.w600),
                    onSelected: (_) => setState(() => stt = k))
            ])),
        if (stt == 'meeting_assigned') ...[
          Pick<String>('Field executive', fe, [for (final p in team('fe')) (s(p['id']), s(p['name']))], (v) => setState(() => fe = v)),
          _dates('Meeting date', md, (v) => md = v, 'Meeting time', mt, (v) => mt = v),
        ],
        if (stt == 'followup' || stt == 'callback') _dates('Call back on', fd, (v) => fd = v, 'Time (optional)', ft, (v) => ft = v, clear: true),
        Txt('Add a note (optional)', note, lines: 2, hint: 'Earlier notes stay saved'),
        OldNotes(l),
        SaveBtn('Save', _save, icon: Icons.check),
      ]);

  Widget _dates(String a, String? d, ValueChanged<String> setD, String b, String? t, ValueChanged<String?> setT, {bool clear = false}) => Row(children: [
        Expanded(
            child: PickBox(a, d == null ? '' : dayWord(d), Icons.event, () async {
          final v = await pickDate(context, d);
          if (v != null && mounted) setState(() => setD(v));
        })),
        const SizedBox(width: 10),
        Expanded(
            child: PickBox(b, fmtT(t), Icons.schedule, () async {
          final v = await pickTime(context, t);
          if (v != null && mounted) setState(() => setT(v));
        }, onClear: clear ? () => setState(() => setT(null)) : null)),
      ]);
}

class NoteSheet extends StatefulWidget {
  final Rec l;
  const NoteSheet(this.l, {super.key});
  @override
  State<NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<NoteSheet> {
  final c = TextEditingController();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SheetBody('Add a note', [
        TextField(controller: c, autofocus: true, minLines: 3, maxLines: 7, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Write a new note')),
        const SizedBox(height: 12),
        OldNotes(widget.l),
        SaveBtn('Save note', () async {
          final n = await withNote(widget.l['id'], c.text);
          if (n == null) return toast('Write a note first', err: true);
          await updateLead(widget.l['id'], {'remarks': n});
          toast('Note saved');
          if (context.mounted) Navigator.pop(context);
          dataChanged();
        }),
      ]);
}

/// Give a lead to someone else, or let others see it too.
class ShareSheet extends StatefulWidget {
  final Rec l;
  const ShareSheet(this.l, {super.key});
  @override
  State<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<ShareSheet> {
  String? to;
  final note = TextEditingController();
  Set<String>? old, tags;
  Object? err;
  @override
  void initState() {
    super.initState();
    sb.from('lead_shares').select('user_id').eq('lead_id', widget.l['id']).then((r) {
      if (mounted) setState(() => tags = {...old = {for (final x in r) s(x['user_id'])}});
    }, onError: (Object e) {
      if (mounted) setState(() => err = e);
    });
  }

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ppl = team().where((p) => p['id'] != me.id).toList();
    return SheetBody('Transfer or tag', sub: joinDot([widget.l['name'], widget.l['property']]), [
      Pick<String>('Transfer this lead to', to, [for (final p in ppl) (s(p['id']), '${p['name']} · ${roleNames[p['role']] ?? ''}')], (v) => setState(() => to = v)),
      Txt('Note (optional)', note, hint: 'Why are you transferring?'),
      const Text('The lead leaves your list. Calls and history stay with it.', style: tMu),
      const SizedBox(height: 10),
      SaveBtn('Transfer', icon: Icons.swap_horiz, () async {
        if (to == null) return toast('Select a person', err: true);
        if (!await ask(context, 'Transfer this lead?', 'It will move from your list to ${pName(to)}.', 'Transfer')) return;
        await sb.rpc('transfer_lead', params: {'p_lead': widget.l['id'], 'p_to': to, 'p_note': note.text.trim().isEmpty ? null : note.text.trim()});
        toast('Transferred to ${pName(to)}');
        if (context.mounted) Navigator.pop(context);
        dataChanged();
      }),
      const Divider(height: 32),
      const Text('Tag people', style: tH),
      const Text('They can see and update this lead. It stays with you.', style: tMu),
      if (err != null) Text(errText(err!), style: const TextStyle(color: cEr)),
      if (tags == null && err == null) const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
      if (tags != null) ...[
        for (final p in ppl)
          CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s(p['name'])),
              subtitle: Text(roleNames[p['role']] ?? ''),
              value: tags!.contains(p['id']),
              onChanged: (v) => setState(() => v == true ? tags!.add(s(p['id'])) : tags!.remove(s(p['id'])))),
        SaveBtn('Save tags', color: cOk, () async {
          for (final u in tags!.difference(old!)) {
            await sb.rpc('share_lead', params: {'p_lead': widget.l['id'], 'p_user': u});
          }
          for (final u in old!.difference(tags!)) {
            await sb.rpc('unshare_lead', params: {'p_lead': widget.l['id'], 'p_user': u});
          }
          toast('Tags saved');
          if (context.mounted) Navigator.pop(context);
          dataChanged();
        }),
      ],
    ]);
  }
}

// ---------- add / edit ----------
class LeadForm extends StatefulWidget {
  final Rec? lead;
  const LeadForm({super.key, this.lead});
  @override
  State<LeadForm> createState() => _LeadFormState();
}

class _LeadFormState extends State<LeadForm> {
  late final Map<String, TextEditingController> c = {
    for (final k in ['name', 'phone', 'phone2', 'property', 'address', 'bhk', 'sqft', 'remarks']) k: TextEditingController(text: s(widget.lead?[k])),
    'price': TextEditingController(text: widget.lead == null ? '' : leadPrice(widget.lead!)),
    'loc': TextEditingController(text: s(widget.lead?['locality'])),
    'reason': TextEditingController(),
  };
  String t(String k) => c[k]!.text.trim();
  int? zone, area;
  bool other = false, touched = false;
  String? give;
  List<Rec> dup = [];
  bool get edit => widget.lead != null;
  @override
  void initState() {
    super.initState();
    final a = zones.areaOf(widget.lead?['locality']);
    zone = a?['zone_id'] as int?;
    area = a?['id'] as int?;
    other = a == null && has(widget.lead?['locality']);
  }

  @override
  void dispose() {
    for (final x in c.values) {
      x.dispose();
    }
    super.dispose();
  }

  Future<List<Rec>> _lookup(String ph) async => ((await sb.rpc('lookup_number', params: {'n': ph})) as List? ?? []).cast<Rec>();

  Future<void> _phone(String v) async {
    if (edit) return;
    final ph = ph10(v);
    if (ph.length != 10) {
      if (dup.isNotEmpty) setState(() => dup = []);
      return;
    }
    try {
      final d = await _lookup(ph);
      if (mounted && ph10(c['phone']!.text) == ph) setState(() => dup = d);
    } catch (_) {}
  }

  /// Area fields to save; null when something is missing (the message is shown).
  Future<Rec?> _where() async {
    if (!zones.on) {
      final a = zones.areaOf(t('loc'));
      return {'locality': a == null ? t('loc') : a['name']};
    }
    if (!touched && edit) return {};
    if (zone == null) {
      if (edit) return {};
      toast('Select the zone', err: true);
      return null;
    }
    if (!other) {
      if (area == null) {
        toast('Select the area, or "Other"', err: true);
        return null;
      }
      return {'locality': zones.areas.firstWhere((a) => a['id'] == area)['name'], 'area_id': area};
    }
    if (t('loc').length < 3) {
      toast('Enter the area name', err: true);
      return null;
    }
    final known = zones.areaOf(t('loc'));
    if (known != null) return {'locality': known['name'], 'area_id': known['id']};
    final r = await sb.rpc('area_request', params: {'t': t('loc'), 'z': zone}) as Map;
    zones.load(force: true);
    return {'locality': r['name'], 'area_id': r['status'] == 'approved' ? r['id'] : null};
  }

  Future<Rec?> _row() async {
    final ph = ph10(t('phone')), p2 = ph10(t('phone2'));
    if (ph.length != 10) {
      toast('Enter a 10-digit mobile number', err: true);
      return null;
    }
    if (p2.isNotEmpty && p2.length != 10) {
      toast('Enter a 10-digit second number, or leave it empty', err: true);
      return null;
    }
    // A price nobody touched is left exactly as it is.
    final newPrice = !edit || t('price') != leadPrice(widget.lead!).trim();
    if (newPrice && t('price').isNotEmpty && parsePrice(t('price')) == null) {
      toast('Write the price like 85 L or 1.2 Cr', err: true);
      return null;
    }
    final w = await _where();
    if (w == null) return null;
    return {
      'name': t('name'),
      'phone': ph,
      if (edit || p2.isNotEmpty) 'phone2': p2.isEmpty ? null : p2,
      'property': t('property'),
      ...w,
      if (edit || t('address').isNotEmpty) 'address': t('address').isEmpty ? null : t('address'),
      'bhk': t('bhk'),
      'sqft': int.tryParse(t('sqft').replaceAll(RegExp(r'[^\d]'), '')),
      if (newPrice) 'price': t('price'),
      if (newPrice) 'price_l': parsePrice(t('price')),
      if (!edit) 'remarks': t('remarks'),
      if (edit && c['remarks']!.text.trim() != s(widget.lead!['remarks']).trim()) 'remarks': t('remarks'),
    };
  }

  Future<void> _save() async {
    final row = await _row();
    if (row == null) return;
    String msg;
    if (edit) {
      final id = widget.lead!['id'], g = give, hand = me.isFe && g != null && g != me.id;
      if (g != null && !hand) row[people[g]?['role'] == 'fe' ? 'fe_id' : 'tc_id'] = g;
      await updateLead(id, row);
      msg = 'Lead updated';
      if (hand) {
        try {
          await sb.rpc('lead_handover', params: {'lid': id, 'to_id': g});
          msg = 'Saved and given to ${pName(g)}';
        } catch (e) {
          toast('Details saved, but the lead was not given to ${pName(g)}: ${errText(e)}', err: true);
          if (mounted) Navigator.pop(context);
          return dataChanged();
        }
      }
    } else {
      final d = await _lookup(s(row['phone']));
      if (d.isNotEmpty) {
        if (mounted) setState(() => dup = d);
        return toast('This number is already in the CRM', err: true);
      }
      if (me.isFe) row['fe_id'] = me.id;
      if (me.isTc) row['tc_id'] = me.id;
      await sb.from('leads').insert(row);
      msg = 'Lead added';
    }
    toast(msg);
    if (mounted) Navigator.pop(context);
    dataChanged();
  }

  Future<void> _askAdmin() async {
    if (t('reason').isEmpty) return toast('Write the reason first', err: true);
    final row = await _row();
    if (row == null) return;
    if (me.isFe) row['fe_id'] = me.id;
    if (me.isTc) row['tc_id'] = me.id;
    await sb.rpc('request_dup', params: {'p_row': row, 'p_reason': t('reason')});
    toast('Request sent to the admin');
    if (mounted) Navigator.pop(context);
  }

  Widget _area() {
    if (!zones.on) return Txt('Area', c['loc']!, hint: 'e.g. Baner');
    final b = other && t('loc').length >= 3 && zones.areaOf(t('loc')) == null ? zones.best(t('loc')) : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Pick<int>('Zone', zone, [for (final z in zones.zones.where((z) => z['active'] == true || z['id'] == zone)) (z['id'] as int, s(z['name']))], (v) {
        setState(() {
          touched = true;
          if (v != zone) area = null;
          zone = v;
        });
      }),
      if (zone != null)
        Pick<int>('Area', other ? -1 : area, [for (final a in zones.inZone(zone)) (a['id'] as int, s(a['name'])), (-1, 'Other (not in the list)')], (v) {
          setState(() {
            touched = true;
            other = v == -1;
            area = other ? null : v;
          });
        }),
      if (zone != null && other) ...[
        Txt('Area name', c['loc']!, hint: 'e.g. Pimple Gurav', onChanged: (_) => setState(() => touched = true)),
        if (b != null && b.$2 >= .6)
          Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton(
                  onPressed: () => setState(() {
                        touched = true;
                        zone = b.$1['zone_id'] as int?;
                        area = b.$1['id'] as int?;
                        other = false;
                      }),
                  child: Text('Did you mean ${b.$1['name']} (${zones.name(b.$1['zone_id'])})? Use it'))),
        const Padding(padding: EdgeInsets.only(bottom: 12), child: Text('A new area goes to the admin for approval. The lead is saved now.', style: tMu)),
      ] else if (zone == null && has(widget.lead?['locality']))
        Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('Now written: ${widget.lead!['locality']}', style: tMu)),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(edit ? 'Edit lead' : 'Add owner lead')),
      body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
        Txt('Owner name', c['name']!),
        Txt('Mobile number', c['phone']!, type: TextInputType.phone, onChanged: _phone),
        if (dup.isNotEmpty)
          Box(
              color: cErSoft,
              border: const Color(0xFFF3B4B4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('This number is already in the CRM', style: TextStyle(color: cEr, fontWeight: FontWeight.w700)),
                for (final d in dup)
                  Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                          '${s(d['name'])} · ${s(st[d['status']])}\n${joinDot([d['property'], d['bhk']])}\n${joinDot([if (has(d['tc_name'])) 'Telecaller: ${d['tc_name']}', if (has(d['fe_name'])) 'Field executive: ${d['fe_name']}'])}'.trim())),
                const SizedBox(height: 10),
                const Text('If this is really another owner or a second property, fill the form and ask the admin:', style: tMu),
                const SizedBox(height: 8),
                Txt('Reason', c['reason']!, hint: 'e.g. second flat of the same owner'),
                SaveBtn('Ask the admin', _askAdmin, icon: Icons.send),
              ])),
        Txt('Second number (optional)', c['phone2']!, type: TextInputType.phone),
        Txt('Society / property name', c['property']!),
        _area(),
        Txt('Address or landmark', c['address']!),
        Row(children: [
          Expanded(child: Txt('BHK', c['bhk']!, hint: '2 BHK')),
          const SizedBox(width: 10),
          Expanded(child: Txt('Area (sqft)', c['sqft']!, type: TextInputType.number)),
        ]),
        Txt('Price', c['price']!, hint: '85 L or 1.2 Cr'),
        Txt(edit ? 'All notes (change only to correct a mistake)' : 'Notes', c['remarks']!, lines: 3),
        if (edit)
          Pick<String>('Give this lead to', give, [
            for (final p in team()) (s(p['id']), '${p['name']} · ${roleNames[p['role']] ?? ''}${p['id'] == widget.lead!['tc_id'] || p['id'] == widget.lead!['fe_id'] ? ' (now)' : ''}')
          ], (v) => setState(() => give = v), hint: 'No change'),
        if (dup.isEmpty) SaveBtn('Save', _save, icon: Icons.check),
        const SizedBox(height: 24),
      ])));
}
