// The moving parts of the app. All of them are short, never block a tap and stay off
// when "Remove animations" is on in the phone's settings.
import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core.dart';

const cNavy = Color(0xFF0B2547);
const _amber = Color(0xFFFFB84D), _orange = Color(0xFFFF5F00);

bool get fxOff => WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;

/// [t] moved to the part of the animation from [a] to [b], 0 before and 1 after.
double _part(double t, double a, double b, [Curve c = Curves.easeOutCubic]) => c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

/// The roof and the name from the app icon. [t] 0 to 1 draws it.
class Brand extends StatelessWidget {
  final double t;
  const Brand({super.key, this.t = 1});

  Widget _word(String s, double a, List<Color> colors) {
    final p = _part(t, a, a + .32);
    return Opacity(
      opacity: p,
      child: Transform.translate(
        offset: Offset(0, 14 * (1 - p)),
        child: ShaderMask(
          shaderCallback: (r) => LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors).createShader(r),
          child: Text(
            s,
            style: const TextStyle(fontFamily: 'Brand', color: Colors.white, fontSize: 40, height: 1.1),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'EasyDeals',
    excludeSemantics: true,
    child: MediaQuery.withNoTextScaling(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomPaint(size: const Size(210, 54), painter: _Roof(_part(t, 0, .55, Curves.easeInOutCubic))),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _word('Easy', .38, const [Colors.white, Colors.white]),
              _word('Deals', .52, const [_amber, _orange]),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Roof extends CustomPainter {
  final double t;
  const _Roof(this.t);
  @override
  void paint(Canvas canvas, Size z) {
    if (t <= 0) return;
    final path = Path()
      ..moveTo(6, z.height - 6)
      ..lineTo(z.width / 2, 6)
      ..lineTo(z.width - 6, z.height - 6);
    final m = path.computeMetrics().first;
    canvas.drawPath(
      m.extractPath(0, m.length * t),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = ui.Gradient.linear(Offset.zero, Offset(z.width, z.height), const [_amber, _orange]),
    );
  }

  @override
  bool shouldRepaint(_Roof o) => o.t != t;
}

/// Opening animation. It lies over the app, which already loads underneath, so it costs no time.
class Splash extends StatefulWidget {
  final Widget child;
  const Splash(this.child, {super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1150));
  bool done = fxOff;
  @override
  void initState() {
    super.initState();
    if (!done) {
      c.addListener(() {
        if (c.value >= .84) _open.value = true;
      });
      c.forward().whenComplete(() {
        if (mounted) setState(() => done = true);
      });
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    textDirection: TextDirection.ltr,
    fit: StackFit.expand,
    children: [
      widget.child,
      if (!done)
        ExcludeSemantics(
          child: AnimatedBuilder(
            animation: c,
            builder: (_, _) => Opacity(
              opacity: 1 - _part(c.value, .84, 1, Curves.easeIn),
              child: ColoredBox(
                color: cNavy,
                child: Center(
                  child: DefaultTextStyle(
                    style: const TextStyle(decoration: TextDecoration.none),
                    child: Brand(t: (c.value / .8).clamp(0, 1)),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// New pages come in from the right with a short slide.
class SlideIn extends PageTransitionsBuilder {
  const SlideIn();
  @override
  Duration get transitionDuration => const Duration(milliseconds: 240);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 200);
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> a, Animation<double> b, Widget child) {
    final x = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: x,
      child: SlideTransition(
        position: Tween(begin: const Offset(.18, 0), end: Offset.zero).animate(x),
        child: child,
      ),
    );
  }
}

/// Opens [page] out of the card that [card] belongs to, and closes back into it.
Future<T?> pushFrom<T>(BuildContext card, Widget page) {
  final nav = Navigator.of(card), box = card.findRenderObject(), on = nav.context.findRenderObject();
  if (box is! RenderBox || !box.hasSize || on == null || fxOff) return nav.push<T>(MaterialPageRoute(builder: (_) => page));
  final r = box.localToGlobal(Offset.zero, ancestor: on) & box.size;
  return nav.push<T>(_CardRoute(Rect.fromLTRB(r.left, r.top, r.right, r.bottom - 10), page)); // 10 is the gap under a card
}

class _CardRoute<T> extends MaterialPageRoute<T> {
  final Rect from;
  _CardRoute(this.from, Widget page) : super(builder: (_) => page);
  @override
  Duration get transitionDuration => const Duration(milliseconds: 280);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 220);
  @override
  Widget buildTransitions(BuildContext context, Animation<double> a, Animation<double> b, Widget child) => LayoutBuilder(
    builder: (_, k) => AnimatedBuilder(
      animation: a,
      child: child,
      builder: (_, child) {
        final t = Curves.easeInOutCubic.transform(a.value), size = k.biggest;
        // The page is laid out once at full size and only its window grows.
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(child: ColoredBox(color: Color.fromRGBO(0, 0, 0, .25 * t))),
            ),
            Positioned.fromRect(
              rect: Rect.lerp(from, Offset.zero & size, t)!,
              child: Opacity(
                opacity: (a.value / .3).clamp(0, 1),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12 * (1 - t)),
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minWidth: size.width,
                    maxWidth: size.width,
                    minHeight: size.height,
                    maxHeight: size.height,
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// A light band that runs over the grey lines of a list that is still loading.
class Shimmer extends StatefulWidget {
  final Widget child;
  const Shimmer(this.child, {super.key});
  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
  @override
  void initState() {
    super.initState();
    if (!fxOff) c.repeat();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: c,
      child: widget.child,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) {
          final x = r.width * (c.value * 2 - .7);
          return ui.Gradient.linear(
            Offset(x, 0),
            Offset(x + r.width * .5, r.width * .12),
            const [Color(0x00FFFFFF), Color(0xD9FFFFFF), Color(0x00FFFFFF)],
            const [0, .5, 1],
          );
        },
        child: child,
      ),
    ),
  );
}

DateTime _countTill = DateTime(2000);

/// False while the opening animation still covers the app; numbers wait for it.
final _open = ValueNotifier(fxOff);

/// Call this when the numbers of a page have just loaded: only then do they count up, not while scrolling back to them.
void countUpNow() => _countTill = DateTime.now().add(const Duration(milliseconds: 700));

/// A number that counts up from 0. Any other text ("?", "2h 30m") is shown as it is.
class CountText extends StatefulWidget {
  final String value;
  final TextStyle? style;
  const CountText(this.value, {super.key, this.style});
  @override
  State<CountText> createState() => _CountTextState();
}

class _CountTextState extends State<CountText> {
  final bool fresh = !fxOff && (!_open.value || DateTime.now().isBefore(_countTill));
  @override
  Widget build(BuildContext context) {
    final v = widget.value, n = RegExp(r'^[\d,]+$').hasMatch(v) ? int.tryParse(v.replaceAll(',', '')) : null;
    if (!fresh || n == null) return Text(v, style: widget.style);
    return Semantics(
      label: v,
      excludeSemantics: true,
      child: ValueListenableBuilder(
        valueListenable: _open,
        builder: (_, open, _) => TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: open ? n.toDouble() : 0),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
          builder: (_, x, _) => Text(x == n ? v : (v.contains(',') ? inr(x) : '${x.round()}'), style: widget.style),
        ),
      ),
    );
  }
}

/// Tick, light confetti and a small vibration for a closed deal or a booked site visit. Taps go through it.
void celebrate(OverlayState? o, String text) {
  HapticFeedback.heavyImpact();
  if (o == null || fxOff) return;
  late final OverlayEntry e;
  e = OverlayEntry(
    builder: (_) => Positioned.fill(child: IgnorePointer(child: _Party(text, () => e.remove()))),
  );
  o.insert(e);
}

class _Party extends StatefulWidget {
  final String text;
  final VoidCallback done;
  const _Party(this.text, this.done);
  @override
  State<_Party> createState() => _PartyState();
}

class _PartyState extends State<_Party> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  @override
  void initState() {
    super.initState();
    c.forward().whenComplete(widget.done);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: c,
      builder: (_, _) {
        final t = c.value;
        return CustomPaint(
          painter: _Confetti(t),
          child: Center(
            child: Opacity(
              opacity: _part(t, 0, .1) * (1 - _part(t, .82, 1, Curves.easeIn)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.scale(
                    scale: .5 + .5 * _part(t, 0, .25, Curves.easeOutBack),
                    child: CustomPaint(size: const Size(92, 92), painter: _Tick(_part(t, .12, .36))),
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Material(
                      color: const Color(0xFF14713A),
                      borderRadius: BorderRadius.circular(22),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                        child: Text(
                          widget.text,
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _Tick extends CustomPainter {
  final double t;
  const _Tick(this.t);
  @override
  void paint(Canvas canvas, Size z) {
    final w = z.width;
    canvas.drawCircle(z.center(Offset.zero), w / 2, Paint()..color = Colors.white);
    canvas.drawCircle(z.center(Offset.zero), w / 2 - 4, Paint()..color = const Color(0xFF1B9A50));
    if (t <= 0) return;
    final m =
        (Path()
              ..moveTo(w * .29, w * .52)
              ..lineTo(w * .44, w * .67)
              ..lineTo(w * .72, w * .36))
            .computeMetrics()
            .first;
    canvas.drawPath(
      m.extractPath(0, m.length * t),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Tick o) => o.t != t;
}

class _Confetti extends CustomPainter {
  final double t;
  const _Confetti(this.t);
  static const _cols = [_orange, _amber, Color(0xFF1B9A50), Color(0xFF2F86D1), Color(0xFF7A57D1)];
  @override
  void paint(Canvas canvas, Size z) {
    final rnd = Random(7), at = Offset(z.width / 2, z.height / 2 - 30), far = z.width * .55, p = _part(t, .06, 1);
    final fade = 1 - _part(t, .65, 1, Curves.linear);
    if (p <= 0) return;
    for (var i = 0; i < 44; i++) {
      final a = rnd.nextDouble() * 2 * pi, d = far * (.35 + .65 * rnd.nextDouble()), spin = rnd.nextDouble() * 8 - 4, w = 5 + rnd.nextDouble() * 5;
      canvas
        ..save()
        ..translate(at.dx + cos(a) * d * p, at.dy + sin(a) * d * p + 170 * t * t)
        ..rotate(spin * t * 2 + a)
        ..drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: w * .6), const Radius.circular(1.5)),
          Paint()..color = _cols[i % _cols.length].withValues(alpha: fade),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_Confetti o) => o.t != t;
}
