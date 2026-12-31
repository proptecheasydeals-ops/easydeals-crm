import 'core.dart';

/// Properties the person may see (the database decides which).
class Props {
  List<Rec> all = [];
  Map<String, int> enq = {};
  DateTime? _at;
  Rec? byId(dynamic id) => id == null ? null : all.where((p) => p['id'] == id).firstOrNull;
  Future<void> load({bool force = false}) async {
    if (!force && _at != null && DateTime.now().difference(_at!).inMinutes < 5) return;
    final r = await Future.wait<dynamic>([
      pageAll(() => sb.from('properties').select('*').order('id', ascending: true)),
      sb.rpc('enq_counts').then<dynamic>((v) => v, onError: (_) => const []),
    ]);
    all = r[0] as List<Rec>;
    enq = {for (final x in (r[1] as List).cast<Rec>()) s(x['property_id']): intOf(x['n'])};
    _at = DateTime.now();
  }

  void clear() {
    all = [];
    enq = {};
    _at = null;
  }
}

final props = Props();

/// All buyers for the admin, only the assigned ones for the team.
Future<List<Rec>> loadBuyers() async {
  final r = await Future.wait<dynamic>([
    pageAll(() {
      final q = sb.from('buyer_leads').select('*');
      return (me.isAdmin ? q : q.contains('assignees', [me.id])).order('id', ascending: false);
    }),
    props.load().catchError((_) {}),
  ]);
  return r[0] as List<Rec>;
}

bool bNew(Rec b) => !has(b['status']) || b['status'] == 'New';
bool bClosed(Rec b) => b['status'] == 'Not Interested' || b['status'] == 'Deal Closed';
bool bDue(Rec b) => has(b['next_fu']) && s(b['next_fu']).compareTo(today()) <= 0 && !bClosed(b);
String bVisitDay(Rec b) => dt(b['visit_at']) == null ? '' : iso(dt(b['visit_at'])!);
bool bVisitToday(Rec b) => bVisitDay(b) == today() && !bClosed(b);
bool bVisit(Rec b) => bVisitDay(b).compareTo(today()) >= 0 && !bClosed(b);
