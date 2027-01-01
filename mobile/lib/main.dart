import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'buyers.dart';
import 'core.dart';
import 'forms.dart';
import 'fx.dart';
import 'home.dart';
import 'kpi.dart';
import 'leads.dart';
import 'lists.dart';
import 'native.dart';
import 'props.dart';
import 'store.dart';
import 'team.dart';
import 'ui.dart';
import 'web.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics(); // the browser build is only for testing
  await Supabase.initialize(url: sbUrl, publishableKey: sbKey, debug: false);
  runApp(const EasyDealsApp());
}

class EasyDealsApp extends StatelessWidget {
  const EasyDealsApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
      title: 'EasyDeals',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      navigatorKey: navKey,
      // Very large phone text is limited so that buttons stay readable.
      builder: (c, w) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: Splash(w!)),
      home: const Gate());
}

/// Login page, or the app when somebody is logged in.
class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  late final StreamSubscription<AuthState> sub;
  String? uid;
  bool ready = false;
  Object? error;

  @override
  void initState() {
    super.initState();
    sub = sb.auth.onAuthStateChange.listen((x) => _user(x.session?.user), onError: (_) {});
    _user(sb.auth.currentUser);
  }

  @override
  void dispose() {
    sub.cancel();
    super.dispose();
  }

  Future<void> _user(User? u, {bool force = false}) async {
    if (u?.id == uid && !force) return;
    if (uid != null && u?.id != uid) {
      // Another person or nobody: nothing of the earlier login may stay.
      navKey.currentState?.popUntil((r) => r.isFirst);
      props.clear();
      me = const Me('', '', '', '', false, false);
      people = {};
      Native.logout();
    }
    uid = u?.id;
    if (mounted) {
      setState(() {
        ready = false;
        error = null;
      });
    }
    if (u == null) return;
    try {
      await loadMe(u);
      if (mounted && uid == u.id) setState(() => ready = true);
    } catch (e) {
      if (mounted && uid == u.id) setState(() => error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (uid == null) return const LoginPage();
    if (ready) return Shell(key: ValueKey(uid));
    // Same picture as the last frame of the opening animation, so nothing jumps.
    if (error == null) {
      return const Scaffold(
          backgroundColor: cNavy,
          body: Stack(children: [
            Center(child: Brand()),
            Align(alignment: Alignment(0, .4), child: CircularProgressIndicator(color: Colors.white)),
          ]));
    }
    return Scaffold(
        backgroundColor: cNavy,
        body: Center(
            child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Brand(),
                  const SizedBox(height: 26),
                  ...[
                    ErrBox(error!, () => _user(sb.auth.currentUser, force: true)),
                    TextButton(onPressed: () => sb.auth.signOut(scope: SignOutScope.local), child: const Text('Log out', style: TextStyle(color: Colors.white))),
                  ],
                ]))));
  }
}

class _Logo extends StatelessWidget {
  const _Logo();
  @override
  Widget build(BuildContext context) => Column(children: [
        ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.asset('assets/logo.png', width: 84, height: 84)),
        const SizedBox(height: 12),
        const Text('EasyDeals', style: TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w700)),
      ]);
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final em = TextEditingController(), pw = TextEditingController();
  bool hide = true, busy = false;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted && em.text.isEmpty) em.text = p.getString('email') ?? '';
    });
  }

  @override
  void dispose() {
    em.dispose();
    pw.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (busy) return;
    final e = em.text.trim();
    if (e.isEmpty || pw.text.isEmpty) return toast('Enter your email and password', err: true);
    setState(() => busy = true);
    try {
      await sb.auth.signInWithPassword(email: e, password: pw.text);
      TextInput.finishAutofillContext();
      (await SharedPreferences.getInstance()).setString('email', e);
    } catch (x) {
      toast(errText(x) == 'Invalid login credentials' ? 'Email or password is wrong' : errText(x), err: true);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: cPr,
      body: AnnotatedRegion(
          value: SystemUiOverlayStyle.light,
          child: SafeArea(
              child: Center(
                  child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Column(children: [
                            const _Logo(),
                            const SizedBox(height: 24),
                            Box(
                                padding: const EdgeInsets.all(18),
                                child: AutofillGroup(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                  const Text('Log in', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                                  const Text('Use the same email and password as the CRM.', style: tMu),
                                  const SizedBox(height: 16),
                                  Fld('Email', TextField(controller: em, keyboardType: TextInputType.emailAddress, autocorrect: false, autofillHints: const [AutofillHints.username], textInputAction: TextInputAction.next)),
                                  Fld(
                                      'Password',
                                      TextField(
                                          controller: pw,
                                          obscureText: hide,
                                          autofillHints: const [AutofillHints.password],
                                          onSubmitted: (_) => _go(),
                                          decoration: InputDecoration(
                                              suffixIcon: IconButton(
                                                  tooltip: hide ? 'Show password' : 'Hide password', icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => hide = !hide))))),
                                  FilledButton(
                                      onPressed: busy ? null : _go,
                                      child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4)) : const Text('Log in')),
                                ]))),
                          ])))))));
}

class _Tab {
  final String k, label, title;
  final IconData icon, on;
  final Widget Function() page;
  final void Function(BuildContext)? add;
  const _Tab(this.k, this.label, this.title, this.icon, this.on, this.page, [this.add]);
}

void _addLead(BuildContext c) => push(c, const LeadForm());

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int i = 0;
  final seen = <int>{0};
  Timer? t;
  Set<int>? known;
  Set<String>? waKnown;
  int waN = 0;
  bool busy = false, sound = true;

  late final tabs = <_Tab>[
    _Tab('home', 'Home', 'EasyDeals', Icons.home_outlined, Icons.home, () => HomePage(_go)),
    if (me.isAdmin) ...[
      _Tab('leads', 'Leads', 'Leads', Icons.call_outlined, Icons.call, () => LeadList(base: (q, f) => leadsQ(), withStatus: true), _addLead),
      _Tab('buyers', 'Buyers', 'Buyers', Icons.groups_outlined, Icons.groups, () => const BuyersPage(),
          (c) => push(c, const BuyerForm())),
      _Tab('props', 'Properties', 'Properties', Icons.apartment_outlined, Icons.apartment, () => const PropsPage()),
      _Tab('team', 'Team', 'Team', Icons.badge_outlined, Icons.badge, () => const TeamPage()),
    ],
    if (me.isTc) ...[
      _Tab('call', 'Calling', 'Calling', Icons.call_outlined, Icons.call, () => const CallingPage(), _addLead),
      _Tab('fu', 'Follow-up', 'Follow-up', Icons.event_repeat_outlined, Icons.event_repeat, () => const FollowPage()),
      _Tab('meet', 'Meetings', 'Meetings', Icons.calendar_month_outlined, Icons.calendar_month, () => const MeetingsPage()),
    ],
    if (me.isFe) ...[
      _Tab('today', 'Today', 'Meetings', Icons.today_outlined, Icons.today, () => const FeTodayPage(), _addLead),
      _Tab('fu', 'Follow-up', 'Follow-up', Icons.event_repeat_outlined, Icons.event_repeat, () => const FollowPage()),
      _Tab('calls', 'Calls', 'My calls', Icons.call_outlined, Icons.call, () => const MyCallsPage()),
    ],
    if (!me.isAdmin && me.canBuyers) _Tab('buyers', 'Buyers', 'My buyers', Icons.groups_outlined, Icons.groups, () => const BuyersPage()),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SharedPreferences.getInstance().then((p) => sound = p.getBool('sound') ?? true);
    Native.check().then((_) => Native.sync()).catchError((_) {});
    _start();
  }

  @override
  void dispose() {
    t?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState x) {
    if (x == AppLifecycleState.resumed) {
      Native.check().then((_) => Native.sync()).catchError((_) {});
      zones.load();
      deals.load();
      _start();
    } else if (x == AppLifecycleState.paused) {
      t?.cancel();
    }
  }

  void _start() {
    t?.cancel();
    _poll();
    t = Timer.periodic(const Duration(seconds: 30), (_) => _poll());
  }

  /// New buyer given to this person (admin: new buyer without an RM), and for the admin new WhatsApp messages.
  Future<void> _poll() async {
    if (busy) return;
    busy = true;
    try {
      if (me.canBuyers) {
        final q = sb.from('buyer_leads').select('id,buyer_name,code');
        final r = await (me.isAdmin ? q.eq('assignees', '{}') : q.contains('assignees', [me.id])).order('id', ascending: false).limit(300);
        final fresh = known == null ? <Rec>[] : r.where((x) => !known!.contains(x['id'])).toList();
        known = {for (final x in r) intOf(x['id'])};
        if (fresh.isNotEmpty) {
          _alert('New buyer: ${fresh.take(2).map((x) => has(x['buyer_name']) ? x['buyer_name'] : s(x['code'])).join(', ')}${fresh.length > 2 ? ' and ${fresh.length - 2} more' : ''}', () => _go('buyers'));
          dataChanged();
        }
      }
      if (me.isAdmin) {
        final r = await sb.from('dc_help').select('id,created_at,note').eq('reason', 'message').isFilter('done_at', null).order('created_at', ascending: false).limit(100);
        final keys = {for (final x in r) '${x['id']}${x['created_at']}'};
        final fresh = waKnown == null ? 0 : keys.difference(waKnown!).length;
        waKnown = keys;
        if (mounted && waN != r.length) setState(() => waN = r.length);
        if (fresh > 0) _alert('WhatsApp: ${s(r.first['note']).split('\n').last}', () => openWeb(navKey.currentContext!, 'buyers.html#chats', 'WhatsApp chats'));
      }
    } catch (_) {
      // no internet right now: try again on the next round
    } finally {
      busy = false;
    }
  }

  void _alert(String m, VoidCallback open) {
    if (!mounted) return;
    if (sound) {
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.vibrate();
    }
    toast(m.length > 110 ? '${m.substring(0, 110)}…' : m,
        action: 'Open', onAction: () {
      navKey.currentState?.popUntil((r) => r.isFirst);
      open();
    });
  }

  void _go(String key) {
    final n = tabs.indexWhere((x) => x.k == key);
    if (n >= 0) {
      setState(() {
        i = n;
        seen.add(n);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final x = tabs[i];
    return PopScope(
        canPop: i == 0,
        onPopInvokedWithResult: (did, _) {
          if (!did) _go('home');
        },
        child: Scaffold(
            appBar: AppBar(title: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(x.title)), actions: [
              if (x.add != null)
                TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    onPressed: () => x.add!(context),
                    icon: const Icon(Icons.add),
                    label: Text(x.k == 'buyers' ? 'Add buyer' : 'Add lead')),
              if (me.isAdmin)
                IconButton(
                    tooltip: 'WhatsApp chats',
                    icon: Badge(isLabelVisible: waN > 0, label: Text(waN > 99 ? '99+' : '$waN'), child: const Icon(Icons.chat_outlined)),
                    onPressed: () => openWeb(context, 'buyers.html#chats', 'WhatsApp chats')),
              if (!me.isAdmin) IconButton(tooltip: 'Search my leads', icon: const Icon(Icons.search), onPressed: () => push(context, const SearchPage())),
              if (me.isAdmin) IconButton(tooltip: 'Number lookup', icon: const Icon(Icons.person_search), onPressed: () => push(context, const LookupPage())),
              const SizedBox(width: 4),
            ]),
            drawer: _drawer(),
            // Pages stay open in the background, so that a list keeps its place.
            body: IndexedStack(index: i, children: [for (var n = 0; n < tabs.length; n++) seen.contains(n) ? tabs[n].page() : const SizedBox()]),
            bottomNavigationBar: DecoratedBox(
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: cBd))),
                // Large phone text would break the labels into two lines.
                child: MediaQuery.withNoTextScaling(
                    child: NavigationBar(selectedIndex: i, onDestinationSelected: (n) => _go(tabs[n].k), destinations: [
                  for (final x in tabs) NavigationDestination(icon: Icon(x.icon), selectedIcon: Icon(x.on), label: x.label),
                ])))));
  }

  Widget _drawer() {
    Widget h(String t) => Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 4), child: Text(t, style: tMu.copyWith(fontWeight: FontWeight.w700)));
    Widget it(IconData ic, String t, VoidCallback go) => ListTile(
        dense: true,
        leading: Icon(ic, color: cPr, size: 22),
        title: Text(t, style: const TextStyle(fontSize: 15)),
        onTap: () {
          Navigator.pop(context);
          go();
        });
    Widget page(IconData ic, String t, Widget w) => it(ic, t, () => push(context, w));
    Widget web(IconData ic, String t, String p, [String? js]) => it(ic, t, () => openWeb(context, p, t, js: js));
    Widget stat(String k, IconData ic) => page(ic, st[k]!, StatusPage(k));
    final own = me.isFe || me.isTc;
    return Drawer(
        backgroundColor: Colors.white,
        child: ListView(padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(context).bottom), children: [
          Container(
              color: cPr,
              padding: EdgeInsets.fromLTRB(18, MediaQuery.paddingOf(context).top + 18, 18, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(me.name, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
                Text(me.roleName, style: const TextStyle(color: Color(0xFFDCE9F4))),
                Text(me.email, style: const TextStyle(color: Color(0xFFDCE9F4), fontSize: 13)),
              ])),
          if (own) ...[
            h('My leads'),
            if (me.isFe) page(Icons.calendar_month_outlined, 'All meetings', const PageOf('Meetings', MeetingsPage())),
            page(Icons.star_outline, 'Prospects', PageOf('Prospects', LeadList(base: (q, f) => myLeads().eq('status', 'prospect')))),
            page(Icons.sell_outlined, 'Tagged leads', const TaggedPage()),
            page(Icons.handshake_outlined, 'Deals', PageOf('Deals', LeadList(base: (q, f) => myLeads().eq('status', 'deal_closed'), order: const [('deal_at', false)]))),
            page(Icons.thumb_down_outlined, 'Not Interested', PageOf('Not Interested', LeadList(base: (q, f) => myLeads().eq('status', 'not_interested')))),
            if (me.isFe) page(Icons.phone_disabled_outlined, 'Not Available', PageOf('Not Available', LeadList(base: (q, f) => myLeads().eq('status', 'not_available')))),
            h('Tools'),
            page(Icons.apartment, 'Properties', const PageOf('Properties', PropsPage())),
            page(Icons.person_search, 'Number lookup', const LookupPage()),
            if (me.isTc) page(Icons.history, 'My calls', const PageOf('My calls', MyCallsPage())),
          ],
          if (me.isAdmin) ...[
            h('Owner leads'),
            page(Icons.bar_chart, 'Team KPI', const KpiPage()),
            page(Icons.history, 'Call log', const CallLogPage()),
            stat('meeting_assigned', Icons.calendar_month_outlined),
            stat('prospect', Icons.star_outline),
            stat('deal_closed', Icons.handshake_outlined),
            web(Icons.upload_file, 'Import leads (Excel)', 'index.html', "go('leads')"),
            web(Icons.map_outlined, 'Zones and areas', 'index.html', "go('zones')"),
            h('Buyers and properties'),
            web(Icons.assignment_ind_outlined, 'Assign buyers', 'buyers.html#team'),
            web(Icons.link, 'Buyers without property', 'buyers.html#un'),
            web(Icons.cloud_upload_outlined, 'Upload portal leads', 'buyers.html#mb'),
            web(Icons.connect_without_contact, 'Direct Connect', 'buyers.html', 'dcOpen()'),
            web(Icons.verified_outlined, 'Deal closed owners', 'buyers.html#deal'),
            web(Icons.insights, 'Property report', 'buyers.html#rep'),
            web(Icons.key_outlined, 'Team access', 'buyers.html#access'),
          ],
          const Divider(height: 20),
          SwitchListTile(
              dense: true,
              secondary: const Icon(Icons.notifications_active_outlined, color: cPr, size: 22),
              title: const Text('New lead sound', style: TextStyle(fontSize: 15)),
              subtitle: const Text('While the app is open', style: tMu),
              value: sound,
              onChanged: (v) async {
                setState(() => sound = v);
                (await SharedPreferences.getInstance()).setBool('sound', v);
              }),
          web(Icons.open_in_browser, 'Open full CRM', me.isAdmin ? 'buyers.html' : 'index.html'),
          ListTile(
              dense: true,
              leading: const Icon(Icons.logout, color: cEr, size: 22),
              title: const Text('Log out', style: TextStyle(fontSize: 15, color: cEr)),
              onTap: () async {
                Navigator.pop(context);
                if (await ask(context, 'Log out?', 'You will need your email and password to log in again.', 'Log out')) await sb.auth.signOut(scope: SignOutScope.local);
              }),
          const SizedBox(height: 20),
        ]));
  }
}
