import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Same database and login as the web CRM. The publishable key is public by design; access is
/// decided by the database rules, exactly as in the web CRM.
const sbUrl = String.fromEnvironment('SB_URL', defaultValue: 'https://sfvpslsexobukgerkixi.supabase.co');
const sbKey = String.fromEnvironment('SB_KEY', defaultValue: 'sb_publishable_YckWE6w7_PM9Q8ysBM-XFg_KBQwYDEa');

/// Web CRM, opened inside the app for the big admin jobs (import, zones, invoices, reports).
const webCrm = String.fromEnvironment('WEB_CRM', defaultValue: 'https://rentdocp-glitch.github.io/easydeals-crm/');

SupabaseClient get sb => Supabase.instance.client;
typedef Rec = Map<String, dynamic>;

/// Goes up after every save, so that open lists load again.
final dataVersion = ValueNotifier<int>(0);
void dataChanged() => dataVersion.value++;

// ---------- small helpers ----------
String s(dynamic v) => v == null ? '' : '$v';
bool has(dynamic v) => s(v).trim().isNotEmpty;
num? numOf(dynamic v) => v is num ? v : num.tryParse(s(v));
int intOf(dynamic v) => (numOf(v) ?? 0).round();
String joinDot(Iterable<dynamic> a) => a.where(has).map(s).join(' · ');
String firstWord(dynamic v) => s(v).trim().split(RegExp(r'\s+')).first;

/// Shows a number without a needless ".0".
String nn(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();
String trimZeros(String t) => t.contains('.') ? t.replaceFirst(RegExp(r'\.?0+$'), '') : t;

String ph10(dynamic v) {
  final d = s(v).replaceAll(RegExp(r'\D'), '');
  return d.length > 10 ? d.substring(d.length - 10) : d;
}

/// Characters that have a meaning in a database filter are taken out of the search text.
String cleanQ(String v) => v.replaceAll(RegExp(r'[,()%*"\\]'), ' ').trim();
String searchOr(String q) => 'name.ilike.%$q%,phone.ilike.%$q%,phone2.ilike.%$q%,property.ilike.%$q%,locality.ilike.%$q%';

String fmtDur(dynamic sec) {
  final v = intOf(sec), m = v ~/ 60, r = v % 60;
  return m > 0 ? '$m min $r sec' : '$r sec';
}

String talkShort(dynamic sec) {
  final m = intOf(sec) ~/ 60;
  return m >= 60 ? '${m ~/ 60}h ${m % 60}m' : '${m}m';
}

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sept', 'Oct', 'Nov', 'Dec'];
const _month = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _wd = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
String p2(int n) => n.toString().padLeft(2, '0');
DateTime? dt(dynamic v) => v is DateTime ? v : DateTime.tryParse(s(v))?.toLocal();
String iso(DateTime d) => '${d.year}-${p2(d.month)}-${p2(d.day)}';
String today() => iso(DateTime.now());
String shiftDay(String d, int n) {
  final x = DateTime.parse(d);
  return iso(DateTime(x.year, x.month, x.day + n));
}

String dShort(dynamic v) {
  final d = dt(v);
  return d == null ? '' : '${p2(d.day)} ${_mon[d.month - 1]}';
}

String dWeek(dynamic v) {
  final d = dt(v);
  return d == null ? '' : '${_wd[d.weekday - 1].substring(0, 3)}, ${d.day} ${_mon[d.month - 1]}';
}

String dLong(DateTime d) => '${_wd[d.weekday - 1]}, ${d.day} ${_month[d.month - 1]}';
String dayName(DateTime d) => '${_wd[d.weekday - 1]}, ${d.day} ${_mon[d.month - 1]}';
String tm(dynamic v, {bool upper = false}) {
  final d = dt(v);
  if (d == null) return '';
  return '${d.hour % 12 == 0 ? 12 : d.hour % 12}:${p2(d.minute)} ${d.hour >= 12 ? (upper ? 'PM' : 'pm') : (upper ? 'AM' : 'am')}';
}

String dTime(dynamic v) => dt(v) == null ? '' : '${dShort(v)}, ${tm(v)}';

/// "14:30:00" -> "2:30 PM"
String fmtT(dynamic v) {
  final t = s(v);
  if (t.length < 4 || !t.contains(':')) return '';
  final h = int.tryParse(t.split(':')[0]) ?? 0;
  return '${h % 12 == 0 ? 12 : h % 12}:${t.split(':')[1]} ${h >= 12 ? 'PM' : 'AM'}';
}

String dayWord(String d) {
  final t = today();
  if (d == t) return 'Today';
  if (d == shiftDay(t, 1)) return 'Tomorrow';
  if (d == shiftDay(t, -1)) return 'Yesterday';
  return dWeek(d);
}

/// Lead price (kept in lakh) -> "85 L" / "1.2 Cr"
String leadPrice(Rec l) {
  final v = numOf(l['price_l']);
  if (v == null) return s(l['price']);
  return v >= 100 ? '${nn(num.parse((v / 100).toStringAsFixed(2)))} Cr' : '${nn(num.parse(v.toStringAsFixed(2)))} L';
}

double? parsePrice(String t) {
  final m = RegExp(r'([\d.]+)\s*(crores|crore|cr|lakhs|lakh|lacs|lac|l)?\b', caseSensitive: false).firstMatch(t.replaceAll(',', ''));
  if (m == null) return null;
  final v = double.tryParse(m[1]!);
  if (v == null) return null;
  final u = (m[2] ?? '').toLowerCase();
  if (u.startsWith('c')) return (v * 100 * 100).round() / 100;
  if (u.isNotEmpty) return v;
  return v >= 100000 ? (v / 1000).round() / 100 : null;
}

/// Property price (kept in rupees) -> "₹89 L"
String rs(dynamic v) {
  final n = numOf(v) ?? 0;
  if (n == 0) return '';
  return n >= 1e7 ? '₹${trimZeros((n / 1e7).toStringAsFixed(2))} Cr' : '₹${trimZeros((n / 1e5).toStringAsFixed(2))} L';
}

/// Indian grouping: 1234567 -> 12,34,567
String inr(dynamic v) {
  final n = numOf(v) ?? 0, t = n.round().toString();
  if (t.length <= 3) return t;
  final head = t.substring(0, t.length - 3), tail = t.substring(t.length - 3);
  return '${head.replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+$)'), (m) => '${m[1]},')},$tail';
}

String errText(Object e) {
  if (e is PostgrestException) return e.message;
  if (e is AuthException) return e.message;
  final t = '$e';
  if (RegExp('SocketException|ClientException|Failed host|XMLHttp|timed? ?out|Timeout', caseSensitive: false).hasMatch(t)) {
    return 'No internet. Please try again.';
  }
  return t.replaceFirst('Exception: ', '');
}

// ---------- statuses ----------
const st = <String, String>{
  'new': 'New',
  'callback': 'Call Back',
  'ringing': 'Ringing',
  'followup': 'Follow Up',
  'prospect': 'Prospect',
  'meeting_assigned': 'Meeting Assigned',
  'meeting_done': 'Meeting Done',
  'online_meet_done': 'Online Meet Done',
  'not_interested': 'Not Interested',
  'deal_closed': 'Deal Closed',
  'not_available': 'Not Available',
};
const _tcs = ['meeting_assigned', 'prospect', 'followup', 'callback', 'ringing', 'meeting_done', 'deal_closed', 'not_interested'];
const _fes = ['meeting_done', 'prospect', 'followup', 'not_interested', 'not_available', 'deal_closed', 'callback', 'ringing', 'online_meet_done'];
List<String> myStatuses() => me.isFe
    ? _fes
    : me.isTc
        ? _tcs
        : st.keys.where((k) => k != 'new').toList();
const buyerSt = ['New', 'Contacted', 'Follow-up', 'Site Visit Scheduled', 'Site Visit Done', 'Not Interested', 'Deal Closed'];

// ---------- who is logged in ----------
class Me {
  final String id, name, role, email;
  final bool canBuyers, allProps;
  const Me(this.id, this.name, this.role, this.email, this.canBuyers, this.allProps);
  bool get isAdmin => role == 'admin';
  bool get isTc => role == 'telecaller';
  bool get isFe => role == 'fe';
  String get roleName => roleNames[role] ?? role;

  /// Lead column that says "this lead is mine".
  String get ownCol => isFe ? 'fe_id' : 'tc_id';
}

const roleNames = {'admin': 'Admin', 'telecaller': 'Telecaller', 'fe': 'Field Executive'};
Me me = const Me('', '', '', '', false, false);
Map<String, Rec> people = {};
String pName(dynamic id) => s(people[s(id)]?['name']);
List<Rec> team([String? role]) => people.values.where((p) => role == null ? p['role'] != 'admin' : p['role'] == role).toList();

/// Loads the profile and the shared lists. Throws when the profile is missing.
Future<void> loadMe(User u) async {
  final r = await Future.wait<dynamic>([
    sb.from('profiles').select('*'),
    sb.from('team_access').select('props,buy').eq('user_id', u.id).maybeSingle().then<Rec?>((v) => v, onError: (_) => null),
    zones.load(force: true),
  ]);
  people = {for (final p in (r[0] as List).cast<Rec>()) s(p['id']): p};
  final p = people[u.id];
  if (p == null || !roleNames.containsKey(p['role'])) throw Exception('Profile not found. Please contact the admin.');
  final ta = r[1] as Rec?, admin = p['role'] == 'admin';
  me = Me(u.id, s(p['name']), s(p['role']), u.email ?? '', admin || ta?['buy'] != false, admin || ta?['props'] == true);
  deals.load(force: true);
}

/// Every row of a query, 1000 at a time (the database returns at most 1000 per call).
Future<List<Rec>> pageAll(PostgrestTransformBuilder<List<Rec>> Function() q) async {
  final out = <Rec>[];
  for (var f = 0;; f += 1000) {
    final a = await q().range(f, f + 999);
    out.addAll(a);
    if (a.length < 1000) return out;
  }
}

// ---------- zones and areas ----------
class Zones {
  List<Rec> zones = [], areas = [];
  final Map<String, Rec> _map = {};
  bool ok = false, team = false;
  DateTime? _at;

  static String norm(dynamic v) {
    final low = s(v).toLowerCase();
    final n = low
        .replaceAll(RegExp(r'\b(phase|ph)\s*[-.]?\s*\d+\b'), '')
        .replaceAll(RegExp(r'\b(budruk|bk)\b'), 'bk')
        .replaceAll(RegExp(r'\b(khurd|kh)\b'), 'kh')
        .replaceAll(RegExp(r'[^a-z0-9]'), '')
        .replaceAll('w', 'v')
        .replaceAll(RegExp(r'(ee|ii)'), 'i')
        .replaceAll('aa', 'a')
        .replaceAll(RegExp(r'(oo|uu)'), 'u');
    return n.isEmpty ? low.replaceAll(RegExp(r'\s+'), '') : n;
  }

  Future<void> load({bool force = false}) async {
    if (!force && ok && _at != null && DateTime.now().difference(_at!).inMinutes < 10) return;
    try {
      final r = await Future.wait<dynamic>([
        sb.from('zones').select('*').order('sort', ascending: true),
        sb.from('areas').select('*').order('name', ascending: true),
        sb.from('app_settings').select('*').eq('k', 'zone_ui_team'),
      ]);
      zones = (r[0] as List).cast<Rec>();
      areas = (r[1] as List).cast<Rec>();
      final a = (r[2] as List).cast<Rec>();
      team = a.isNotEmpty && a.first['v'] == true;
      _map.clear();
      final good = areas.where((x) => x['status'] == 'approved').toList();
      for (final x in good) {
        if (has(x['norm'])) _map[s(x['norm'])] = x;
      }
      for (final x in good) {
        for (final al in (x['aliases'] as List? ?? [])) {
          final k = norm(al);
          if (k.isNotEmpty) _map.putIfAbsent(k, () => x);
        }
      }
      ok = true;
      _at = DateTime.now();
    } catch (_) {
      ok = false;
    }
  }

  bool get on => ok && zones.isNotEmpty && (me.isAdmin || team);
  String name(dynamic id) => s(zones.where((z) => z['id'] == id).firstOrNull?['name']);
  List<Rec> inZone(dynamic zid) => areas.where((a) => a['status'] == 'approved' && a['zone_id'] == zid).toList();
  Rec? areaOf(dynamic loc) {
    final t = s(loc);
    if (t.trim().isEmpty) return null;
    return _map[norm(t)] ?? _map[norm(t.split('(')[0].split('/')[0].split(',')[0])];
  }

  /// Closest known area for a typed name (letter pairs in common, 0 to 1).
  (Rec, double)? best(String t) {
    (Rec, double)? b;
    for (final a in areas.where((a) => a['status'] == 'approved')) {
      for (final n in [a['name'], ...(a['aliases'] as List? ?? [])]) {
        final v = _sim(t, s(n));
        if (b == null || v > b.$2) b = (a, v);
      }
    }
    return b;
  }

  static double _sim(String a, String b) {
    a = norm(a);
    b = norm(b);
    if (a.isEmpty || b.isEmpty) return 0;
    if (a == b) return 1;
    Map<String, int> bg(String x) {
      final m = <String, int>{};
      for (var i = 0; i < x.length - 1; i++) {
        m.update(x.substring(i, i + 2), (v) => v + 1, ifAbsent: () => 1);
      }
      return m;
    }

    final x = bg(a), y = bg(b);
    var n = 0, t = 0;
    x.forEach((k, v) {
      t += v;
      if (y[k] != null) n += v < y[k]! ? v : y[k]!;
    });
    y.forEach((_, v) => t += v);
    return t == 0 ? 0 : 2 * n / t;
  }
}

final zones = Zones();

// ---------- owners whose deal is already closed (so nobody calls them again by mistake) ----------
class Deals {
  Map<String, List<Rec>> byPhone = {};

  /// Lead id -> ED property id, for deals whose property form is filled.
  Map<String, String> propOf = {};
  DateTime? _at;
  Future<void> load({bool force = false}) async {
    if (!force && _at != null && DateTime.now().difference(_at!).inMinutes < 15) return;
    _at = DateTime.now();
    try {
      final r = await Future.wait([
        pageAll(() => sb.from('leads').select('id,phone,name,property,locality,bhk,tc_id,fe_id').eq('status', 'deal_closed').order('id', ascending: true)),
        pageAll(() => sb.from('properties').select('id,owner_lead_id').order('id', ascending: true)).catchError((_) => <Rec>[]),
      ]);
      propOf = {
        for (final p in r[1])
          if (has(p['owner_lead_id'])) s(p['owner_lead_id']): s(p['id'])
      };
      final m = <String, List<Rec>>{};
      for (final x in r[0]) {
        final k = ph10(x['phone']);
        if (k.length == 10) (m[k] ??= []).add(x);
      }
      byPhone = m;
    } catch (_) {
      _at = null;
    }
  }

  static String _nrm(dynamic v) => s(v).toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  /// (closed deal on the same number, true when it is the same property)
  (Rec, bool)? closedFor(Rec l) {
    if (l['status'] == 'deal_closed') return null;
    final a = (byPhone[ph10(l['phone'])] ?? []).where((x) => x['id'] != l['id']).toList();
    if (a.isEmpty) return null;
    final sp = _nrm(l['property']);
    final same = sp.isEmpty ? null : a.where((x) => _nrm(x['property']) == sp).firstOrNull;
    return (same ?? a.first, same != null);
  }
}

final deals = Deals();

// ---------- saving ----------
String noteStamp() {
  final n = DateTime.now();
  return '${n.day} ${_mon[n.month - 1]}, ${tm(n)} · ${me.name}';
}

/// New note on top with date and name; earlier notes are never replaced.
Future<String?> withNote(dynamic id, String txt) async {
  txt = txt.trim();
  if (txt.isEmpty) return null;
  // Read the notes again first. If that fails nothing is saved, so that a colleague's note is never lost.
  final r = await sb.from('leads').select('remarks').eq('id', id).single();
  final cur = s(r['remarks']);
  return '${noteStamp()}: $txt${cur.isEmpty ? '' : '\n$cur'}';
}

Future<void> updateLead(dynamic id, Rec upd) async {
  final r = await sb.from('leads').update(upd).eq('id', id).select('id');
  if (r.isEmpty) throw Exception('Could not save. You may not have access to this lead now. Refresh and try again.');
}

Future<void> waLog(String phone, String body) async {
  try {
    await sb.from('message_log').insert({'phone': ph10(phone), 'channel': 'wa', 'direction': 'out', 'body': body, 'by_id': me.id, 'source': 'template'});
  } catch (_) {}
}

/// Flat size in one clean form: "Its 2.5 bhk BHK" and "ITS 2.5 BHK" are both "2.5 BHK". Only for choices on screen, nothing is saved.
String bhkName(String raw) {
  final m = RegExp(r"^(?:it'?s\s+)?(\d+(?:\.\d+)?)\s*(\+?)\s*(bhk|rk)\b", caseSensitive: false).firstMatch(raw.trim().replaceAll('\u2019', "'"));
  return m == null ? 'Other' : '${m[1]}${m[2]} ${m[3]!.toUpperCase()}';
}

/// Order of the choices: 1 RK, 1 BHK, 1.5 BHK ... Other.
double bhkRank(String name) {
  final n = double.tryParse(name.split(' ').first.replaceAll('+', ''));
  return n == null ? 999 : n + (name.contains('+') ? .2 : 0) - (name.endsWith('RK') ? .1 : 0);
}
