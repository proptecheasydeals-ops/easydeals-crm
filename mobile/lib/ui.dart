import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'core.dart';
import 'fx.dart';

const cPr = Color(0xFF14609C), cPrSoft = Color(0xFFE8F1F9), cOrange = Color(0xFFFF6B00);
const cBg = Color(0xFFF5F7F9), cTx = Color(0xFF17212B), cMu = Color(0xFF566472), cBd = Color(0xFFDFE4EA), cLine = Color(0xFFEDF0F3);
const cOk = Color(0xFF14713A), cOkSoft = Color(0xFFE7F6EC), cWr = Color(0xFF96500A), cWrSoft = Color(0xFFFFF5E0);
const cEr = Color(0xFFB3261E), cErSoft = Color(0xFFFDEEED), cWa = Color(0xFF128048), cVi = Color(0xFF5B3AA8), cViSoft = Color(0xFFEDE7FB);

const tMu = TextStyle(color: cMu, fontSize: 13.5, height: 1.35);
const tH = TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: cTx);

ThemeData appTheme() {
  final cs = ColorScheme.fromSeed(seedColor: cPr, primary: cPr, surface: Colors.white, error: cEr);
  final r10 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: c, width: w),
  );
  return ThemeData(
    colorScheme: cs,
    scaffoldBackgroundColor: cBg,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.android: SlideIn()}),
    appBarTheme: const AppBarTheme(
      backgroundColor: cPr,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: cPrSoft,
      height: 66,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (x) => TextStyle(
          fontSize: 12,
          color: x.contains(WidgetState.selected) ? cPr : cMu,
          fontWeight: x.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith((x) => IconThemeData(size: 23, color: x.contains(WidgetState.selected) ? cPr : cMu)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(48, 46), shape: r10, padding: const EdgeInsets.symmetric(horizontal: 12)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 46),
        shape: r10,
        foregroundColor: cTx,
        backgroundColor: Colors.white,
        side: const BorderSide(color: cBd),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      hintStyle: const TextStyle(color: Color(0xFF8A95A1)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: b(const Color(0xFF8390A0)),
      enabledBorder: b(const Color(0xFFB4BDC8)),
      focusedBorder: b(cPr, 2),
    ),
    dividerTheme: const DividerThemeData(color: cLine, space: 1, thickness: 1),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent, showDragHandle: true),
  );
}

final navKey = GlobalKey<NavigatorState>();

OverlayEntry? _toast;
Timer? _toastT;
void _hideToast() {
  _toastT?.cancel();
  _toast?.remove();
  _toast = null;
}

/// Short message on top of everything, also above open forms (a normal snack bar would be hidden behind them).
void toast(String m, {bool err = false, String? action, VoidCallback? onAction}) {
  final o = navKey.currentState?.overlay;
  if (o == null) return;
  _hideToast();
  _toast = OverlayEntry(
    builder: (c) => Positioned(
      left: 12,
      right: 12,
      top: MediaQuery.viewPaddingOf(c).top + 64, // under the app bar: Back, menu and the Save button of a form stay free
      child: IgnorePointer(
        ignoring: action == null,
        child: Semantics(
          liveRegion: true,
          child: Material(
            color: err ? cEr : cTx,
            elevation: 6,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: _hideToast,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, action == null ? 14 : 4, action == null ? 16 : 6, action == null ? 14 : 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(m, style: const TextStyle(color: Colors.white, fontSize: 14.5)),
                    ),
                    if (action != null)
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: const Color(0xFF9CD0FF)),
                        onPressed: () {
                          _hideToast();
                          onAction?.call();
                        },
                        child: Text(action),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  o.insert(_toast!);
  _toastT = Timer(
    Duration(
      seconds: action != null
          ? 8
          : err
          ? 6
          : 3,
    ),
    _hideToast,
  );
}

Future<void> openUrl(String u) async {
  try {
    if (await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication)) return;
  } catch (_) {}
  toast('Could not open this on the phone', err: true);
}

Future<void> dial(dynamic phone) {
  final d = s(phone).replaceAll(RegExp(r'[^\d+]'), '');
  return openUrl('tel:$d');
}

Future<bool> ask(BuildContext c, String title, String body, String yes, {bool danger = false}) async =>
    await showDialog<bool>(
      context: c,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(
            style: danger ? FilledButton.styleFrom(backgroundColor: cEr) : null,
            onPressed: () => Navigator.pop(c, true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;

Future<T?> sheet<T>(BuildContext c, Widget child) => showModalBottomSheet<T>(
  context: c,
  isScrollControlled: true,
  useSafeArea: true,
  // Everything stays above the keyboard and above the phone's own Back, Home and Recent buttons.
  builder: (c) => Padding(
    padding: EdgeInsets.only(bottom: max(MediaQuery.viewInsetsOf(c).bottom, MediaQuery.viewPaddingOf(c).bottom)),
    child: MediaQuery.removePadding(context: c, removeBottom: true, child: child),
  ),
);

/// Keeps a page above the phone's own Back, Home and Recent buttons.
Widget _aboveNav(Widget w) => ColoredBox(
  color: cBg,
  child: SafeArea(top: false, left: false, right: false, child: w),
);

Future<T?> push<T>(BuildContext c, Widget w) => Navigator.of(c).push<T>(MaterialPageRoute(builder: (_) => _aboveNav(w)));

/// Like [push], but the page grows out of the card whose context is given.
Future<T?> pushCard<T>(BuildContext card, Widget w) => pushFrom<T>(card, _aboveNav(w));

/// White box with a thin border.
class Box extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color, border;
  const Box({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.onTap, this.color, this.border});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: color ?? Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: border ?? cBd),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    ),
  );
}

class Pill extends StatelessWidget {
  final String text;
  final Color fg, bg;
  const Pill(this.text, {super.key, this.fg = cMu, this.bg = cLine});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(7)),
    child: Text(
      text,
      style: TextStyle(color: fg, fontSize: 12.5, fontWeight: FontWeight.w600),
    ),
  );
}

Pill statusPill(dynamic k) {
  final (Color fg, Color bg) = switch (s(k)) {
    'new' || 'New' => (const Color(0xFF1F4E9C), const Color(0xFFE8EEFC)),
    'callback' || 'prospect' || 'Follow-up' || 'followup' => (cWr, cWrSoft),
    'meeting_assigned' || 'Site Visit Scheduled' => (cVi, cViSoft),
    'meeting_done' || 'online_meet_done' || 'deal_closed' || 'Site Visit Done' || 'Deal Closed' => (cOk, cOkSoft),
    'not_interested' || 'Not Interested' => (cEr, cErSoft),
    _ => (cMu, cLine),
  };
  return Pill(st[k] ?? s(k), fg: fg, bg: bg);
}

class Sec extends StatelessWidget {
  final String title;
  final String? right;
  const Sec(this.title, {super.key, this.right});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 12, 2, 8),
    child: Row(
      children: [
        Expanded(child: Text(title, style: tH)),
        if (right != null) Text(right!, style: tMu),
      ],
    ),
  );
}

/// One line of a list with an icon, a number and an arrow.
class NumRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? sub, value;
  final Color fg, bg;
  final VoidCallback? onTap;
  const NumRow(this.icon, this.title, {super.key, this.sub, this.value, this.fg = cPr, this.bg = cPrSoft, this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, color: fg, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                if (sub != null) Text(sub!, style: tMu),
              ],
            ),
          ),
          if (value != null) CountText(value!, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          if (onTap != null) const Icon(Icons.chevron_right, color: cMu),
        ],
      ),
    ),
  );
}

class Group extends StatelessWidget {
  final List<Widget> children;
  const Group(this.children, {super.key});
  @override
  Widget build(BuildContext context) => Box(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const Divider(), children[i]],
      ],
    ),
  );
}

class Empty extends StatelessWidget {
  final String text;
  final IconData icon;
  const Empty(this.text, {super.key, this.icon = Icons.inbox_outlined});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 24),
    child: Column(
      children: [
        Icon(icon, size: 40, color: const Color(0xFFA9B4C0)),
        const SizedBox(height: 10),
        Text(text, textAlign: TextAlign.center, style: tMu.copyWith(fontSize: 15)),
      ],
    ),
  );
}

class ErrBox extends StatelessWidget {
  final Object error;
  final VoidCallback retry;
  const ErrBox(this.error, this.retry, {super.key});
  @override
  Widget build(BuildContext context) => Box(
    color: cErSoft,
    border: const Color(0xFFF3C6C2),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          errText(error),
          style: const TextStyle(color: cEr, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: retry, icon: const Icon(Icons.refresh), label: const Text('Try again')),
      ],
    ),
  );
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => Shimmer(
    Column(
      children: [
        for (var i = 0; i < 4; i++)
          Box(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final w in [.45, .8, .6])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: FractionallySizedBox(
                      widthFactor: w,
                      child: Container(
                        height: 12,
                        decoration: BoxDecoration(color: const Color(0xFFDDE3EA), borderRadius: BorderRadius.circular(6)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Loads [load], shows the last result while loading again, reloads after every save and on pull-down.
class Loader<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext, T) builder;

  /// Changing this value loads again.
  final Object? dep;
  const Loader({super.key, required this.load, required this.builder, this.dep});
  @override
  State<Loader<T>> createState() => LoaderState<T>();
}

class LoaderState<T> extends State<Loader<T>> with WidgetsBindingObserver {
  T? data;
  Object? error;
  int _n = 0;
  DateTime _at = DateTime.now();
  @override
  void initState() {
    super.initState();
    dataVersion.addListener(reload);
    WidgetsBinding.instance.addObserver(this);
    reload();
  }

  @override
  void didUpdateWidget(Loader<T> old) {
    super.didUpdateWidget(old);
    if (old.dep != widget.dep) {
      data = null;
      reload();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState x) {
    if (x == AppLifecycleState.resumed && DateTime.now().difference(_at).inSeconds > 60) reload();
  }

  @override
  void dispose() {
    dataVersion.removeListener(reload);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> reload() async {
    final n = ++_n;
    _at = DateTime.now();
    if (error != null) setState(() => error = null);
    try {
      final d = await widget.load();
      if (mounted && n == _n) setState(() => data = d);
    } catch (e) {
      if (!mounted || n != _n) return;
      if (data != null) {
        toast(errText(e), err: true);
      } else {
        setState(() => error = e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: reload,
    child: data != null
        ? widget.builder(context, data as T)
        : ListView(padding: const EdgeInsets.all(14), children: [error != null ? ErrBox(error!, reload) : const Loading()]),
  );
}

/// Button that cannot be pressed twice while it is saving, and shows the error if saving fails.
class SaveBtn extends StatefulWidget {
  final String label;
  final IconData? icon;
  final Future<void> Function() onSave;
  final Color? color;
  const SaveBtn(this.label, this.onSave, {super.key, this.icon, this.color});
  @override
  State<SaveBtn> createState() => _SaveBtnState();
}

class _SaveBtnState extends State<SaveBtn> {
  bool busy = false;
  Future<void> _go() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.onSave();
    } catch (e) {
      toast(errText(e), err: true);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => FilledButton(
    style: widget.color == null ? null : FilledButton.styleFrom(backgroundColor: widget.color),
    onPressed: busy ? null : _go,
    child: busy
        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4))
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[Icon(widget.icon, size: 19), const SizedBox(width: 7)],
              Flexible(child: Text(widget.label, overflow: TextOverflow.ellipsis)),
            ],
          ),
  );
}

class Fld extends StatelessWidget {
  final String label;
  final Widget child;
  const Fld(this.label, this.child, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Text(
            label,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: cMu),
          ),
        ),
        child,
      ],
    ),
  );
}

class Txt extends StatelessWidget {
  final String label;
  final TextEditingController c;
  final String? hint;
  final int lines;
  final TextInputType? type;
  final ValueChanged<String>? onChanged;
  const Txt(this.label, this.c, {super.key, this.hint, this.lines = 1, this.type, this.onChanged});
  @override
  Widget build(BuildContext context) => Fld(
    label,
    TextField(
      controller: c,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 4,
      keyboardType: type ?? (lines > 1 ? TextInputType.multiline : null),
      textCapitalization: type == null ? TextCapitalization.sentences : TextCapitalization.none,
      onChanged: onChanged,
      decoration: InputDecoration(hintText: hint),
    ),
  );
}

class Pick<T> extends StatelessWidget {
  final String label;
  final T? value;
  final List<(T, String)> items;
  final ValueChanged<T?> onChanged;
  final String hint;
  const Pick(this.label, this.value, this.items, this.onChanged, {super.key, this.hint = 'Select'});
  @override
  Widget build(BuildContext context) => Fld(
    label,
    DropdownButtonFormField<T>(
      key: ValueKey(value),
      initialValue: items.any((x) => x.$1 == value) ? value : null,
      isExpanded: true,
      hint: Text(hint),
      items: [
        for (final x in items)
          DropdownMenuItem(
            value: x.$1,
            child: Text(x.$2, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    ),
  );
}

/// Box that shows a date or time and opens the phone's picker.
class PickBox extends StatelessWidget {
  final String label, text;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  const PickBox(this.label, this.text, this.icon, this.onTap, {super.key, this.onClear});
  @override
  Widget build(BuildContext context) => Fld(
    label,
    InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: const InputDecoration(),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text.isEmpty ? 'Select' : text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15.5, color: text.isEmpty ? cMu : cTx),
              ),
            ),
            if (onClear != null && text.isNotEmpty)
              GestureDetector(
                onTap: onClear,
                child: const Icon(Icons.close, size: 19, color: cMu, semanticLabel: 'Clear'),
              )
            else
              Icon(icon, size: 19, color: cMu),
          ],
        ),
      ),
    ),
  );
}

Future<String?> pickDate(BuildContext c, String? cur) async {
  final d = await showDatePicker(
    context: c,
    initialDate: DateTime.tryParse(s(cur)) ?? DateTime.now(),
    firstDate: DateTime(2024),
    lastDate: DateTime(DateTime.now().year + 3),
  );
  return d == null ? null : iso(d);
}

/// Returns "HH:mm".
Future<String?> pickTime(BuildContext c, String? cur) async {
  final x = s(cur).split(':');
  final t = await showTimePicker(
    context: c,
    initialTime: x.length >= 2 ? TimeOfDay(hour: int.tryParse(x[0]) ?? 11, minute: int.tryParse(x[1]) ?? 0) : const TimeOfDay(hour: 11, minute: 0),
  );
  return t == null ? null : '${p2(t.hour)}:${p2(t.minute)}';
}

/// Rec of choices that scrolls sideways.
class Chips<T> extends StatelessWidget {
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onTap;
  const Chips(this.value, this.items, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 42,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      children: [
        for (final x in items)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(x.$2),
              selected: x.$1 == value,
              showCheckmark: false,
              selectedColor: cPr,
              backgroundColor: Colors.white,
              side: BorderSide(color: x.$1 == value ? cPr : cBd),
              shape: const StadiumBorder(),
              labelStyle: TextStyle(color: x.$1 == value ? Colors.white : cTx, fontWeight: FontWeight.w600, fontSize: 13.5),
              onSelected: (_) => onTap(x.$1),
            ),
          ),
      ],
    ),
  );
}

/// Today / 7 days / 30 days / All
class RangeBar extends StatelessWidget {
  final String value;
  final ValueChanged<String> onTap;
  const RangeBar(this.value, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: SizedBox(
      width: double.infinity,
      child: SegmentedButton<String>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: cPrSoft,
          selectedForegroundColor: cPr,
          backgroundColor: Colors.white,
          side: const BorderSide(color: cBd),
          textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
        segments: const [
          ButtonSegment(value: 'today', label: Text('Today')),
          ButtonSegment(value: '7', label: Text('7 days')),
          ButtonSegment(value: '30', label: Text('30 days')),
          ButtonSegment(value: 'all', label: Text('All')),
        ],
        selected: {value},
        onSelectionChanged: (x) => onTap(x.first),
      ),
    ),
  );
}

String? sinceIso(String range) {
  if (range == 'all') return null;
  final n = DateTime.now();
  return (range == 'today' ? DateTime(n.year, n.month, n.day) : n.subtract(Duration(days: range == '30' ? 30 : 7))).toUtc().toIso8601String();
}

/// Search box that waits until typing stops.
class SearchBox extends StatefulWidget {
  final String hint;
  final ValueChanged<String> onSearch;
  final Widget? trailing;
  final bool autofocus;
  const SearchBox(this.hint, this.onSearch, {super.key, this.trailing, this.autofocus = false});
  @override
  State<SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<SearchBox> {
  final c = TextEditingController();
  Timer? t;
  @override
  void dispose() {
    t?.cancel();
    c.dispose();
    super.dispose();
  }

  void _change(String v) {
    setState(() {});
    t?.cancel();
    t = Timer(const Duration(milliseconds: 450), () => widget.onSearch(v.trim()));
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: c,
            autofocus: widget.autofocus,
            textInputAction: TextInputAction.search,
            onChanged: _change,
            onSubmitted: (v) {
              t?.cancel();
              widget.onSearch(v.trim());
            },
            decoration: InputDecoration(
              hintText: widget.hint,
              prefixIcon: const Icon(Icons.search, color: cMu),
              suffixIcon: c.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        c.clear();
                        t?.cancel();
                        setState(() {});
                        widget.onSearch('');
                      },
                    ),
            ),
          ),
        ),
        if (widget.trailing != null) ...[const SizedBox(width: 8), widget.trailing!],
      ],
    ),
  );
}

class Stat extends StatelessWidget {
  final String label, value;
  final Color? color;
  const Stat(this.label, this.value, {super.key, this.color});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: color ?? cTx),
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: tMu.copyWith(fontSize: 13)),
      ],
    ),
  );
}

class StatRow extends StatelessWidget {
  final List<Widget> items;
  const StatRow(this.items, {super.key});
  @override
  Widget build(BuildContext context) => Box(
    padding: EdgeInsets.zero,
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[if (i > 0) const VerticalDivider(width: 1), Expanded(child: items[i])],
        ],
      ),
    ),
  );
}

class KV extends StatelessWidget {
  final String k, v;
  final Color? color;
  const KV(this.k, this.v, {super.key, this.color});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 5, child: Text(k, style: tMu)),
        const SizedBox(width: 10),
        Expanded(
          flex: 4,
          child: Text(
            v,
            textAlign: TextAlign.right,
            style: TextStyle(fontWeight: FontWeight.w600, color: color),
          ),
        ),
      ],
    ),
  );
}
