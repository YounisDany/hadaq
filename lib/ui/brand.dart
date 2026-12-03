import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'theme.dart';

/// The Hadaq mark (white version for the purple background), drawn from three
/// layers so the eye can come alive: the body, the iris (it looks around and
/// blinks) and the two dots of the ق (they drop in).
class HadaqMark extends StatelessWidget {
  static const aspect = 1624 / 648;
  static const irisCenter = Offset(0.7766, 0.5669); // fraction of the mark's size
  static const irisRadius = 0.0637; // fraction of the mark's width

  final double width;
  final double body; // 0..1 appearance of the body
  final double iris; // 0..1 scale of the iris
  final double blink; // 0 = open, 1 = closed
  final double look; // -1 left … 1 right
  final double dots; // 0 = above, 1 = in place
  final double shine; // -0.3..1.3 sheen position, <-0.3 = none

  const HadaqMark({
    super.key,
    required this.width,
    this.body = 1,
    this.iris = 1,
    this.blink = 0,
    this.look = 0,
    this.dots = 1,
    this.shine = -1,
  });

  @override
  Widget build(BuildContext context) {
    final h = width / aspect;
    final c = Offset(irisCenter.dx * width, irisCenter.dy * h);
    final r = irisRadius * width;
    Widget layer(String name) => Image.asset('assets/brand/$name', width: width, height: h, fit: BoxFit.fill, filterQuality: FilterQuality.medium);

    Widget mark = SizedBox(
      width: width,
      height: h,
      child: Stack(children: [
        Opacity(opacity: body.clamp(0, 1).toDouble(), child: layer('mark_body.png')),
        // The iris: scaled about its own centre, squashed to blink, nudged to look around.
        Transform(
          transform: Matrix4.identity()
            ..translateByDouble(c.dx + look * r * 0.32, c.dy, 0, 1)
            ..scaleByDouble(iris, iris * (1 - 0.88 * blink), 1, 1)
            ..translateByDouble(-c.dx, -c.dy, 0, 1),
          child: layer('mark_iris.png'),
        ),
        Transform.translate(
          offset: Offset(0, (1 - dots) * -h * 0.55),
          child: Opacity(opacity: dots.clamp(0, 1).toDouble(), child: layer('mark_dots.png')),
        ),
      ]),
    );
    if (shine > -0.3 && shine < 1.3) {
      mark = ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (rect) => LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white.withValues(alpha: 0), const Color(0xFFD9C8FF), Colors.white.withValues(alpha: 0)],
          stops: [shine - 0.18, shine, shine + 0.18].map((s) => s.clamp(0.0, 1.0)).toList(),
        ).createShader(rect),
        child: mark,
      );
    }
    return mark;
  }
}

/// The mark inside its thin white frame — the same look on every screen.
/// [frame] 0..1 draws the frame around (splash animation).
class FramedLogo extends StatelessWidget {
  final double width;
  final double frame;
  final Widget? mark;
  final double stroke;
  const FramedLogo({super.key, required this.width, this.frame = 1, this.mark, this.stroke = 2.5});

  @override
  Widget build(BuildContext context) {
    final pad = width * 0.11;
    final inner = width - pad * 2;
    return CustomPaint(
      foregroundPainter: _FramePainter(frame, stroke, width * 0.16),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: pad, vertical: pad * 0.8),
        child: mark ?? HadaqMark(width: inner),
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  final double p;
  final double stroke;
  final double radius;
  _FramePainter(this.p, this.stroke, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    if (p <= 0) return;
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    if (p >= 1) {
      canvas.drawPath(path, paint);
      return;
    }
    // Draw from the top centre both ways, meeting at the bottom.
    final m = path.computeMetrics().first;
    final len = m.length;
    final start = len * 0.0;
    final half = len / 2 * Curves.easeInOutCubic.transform(p);
    canvas.drawPath(m.extractPath(start, start + half), paint);
    canvas.drawPath(m.extractPath(len - half, len), paint);
    // A glowing pen tip.
    final tip = m.getTangentForOffset(start + half)?.position;
    if (tip != null) {
      canvas.drawCircle(tip, stroke * 2.4, Paint()..color = Colors.white.withValues(alpha: 0.9)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    }
  }

  @override
  bool shouldRepaint(_FramePainter o) => o.p != p;
}

/// «رفيقك الذكي .. يرى معك» with the two purple lines either side.
class Tagline extends StatelessWidget {
  final double size;
  final double reveal; // 0..1
  const Tagline({super.key, this.size = 22, this.reveal = 1});

  @override
  Widget build(BuildContext context) {
    final r = reveal.clamp(0.0, 1.0);
    Widget line() => Container(
          width: size * 2.2 * r,
          height: 2,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            gradient: const LinearGradient(colors: [Color(0x00FFFFFF), Colors.white, Color(0x00FFFFFF)]),
          ),
        );
    return Opacity(
      opacity: r,
      child: Transform.translate(
        offset: Offset(0, (1 - r) * 14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            line(),
            SizedBox(width: size * 0.6),
            Text('رفيقك الذكي .. يرى معك',
                style: TextStyle(color: Colors.white, fontSize: size, fontWeight: FontWeight.w700, letterSpacing: 0.2)),
            SizedBox(width: size * 0.6),
            line(),
          ],
        ),
      ),
    );
  }
}

/// The living background of every screen: royal purple with slow aurora glows
/// and a few twinkling specks.
class Aurora extends StatefulWidget {
  final double energy; // 0 calm … 1 lively (listening)
  final Color? accent;
  const Aurora({super.key, this.energy = 0, this.accent});

  @override
  State<Aurora> createState() => _AuroraState();
}

class _AuroraState extends State<Aurora> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _a,
        builder: (context, _) => CustomPaint(
          painter: _AuroraPainter(_a.value, widget.energy, widget.accent),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _AuroraPainter extends CustomPainter {
  final double t;
  final double energy;
  final Color? accent;
  _AuroraPainter(this.t, this.energy, this.accent);

  static final _specks = List.generate(26, (i) {
    final r = math.Random(i * 7919);
    return (r.nextDouble(), r.nextDouble(), r.nextDouble(), 0.6 + r.nextDouble() * 1.6);
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = HC.bg);
    final a = 2 * math.pi * t;
    void glow(Offset c, double r, Color col, double alpha) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = ui.Gradient.radial(c, r, [col.withValues(alpha: alpha), col.withValues(alpha: 0)]),
      );
    }

    final e = 1 + energy * 0.35;
    glow(Offset(w * (0.85 + 0.08 * math.sin(a)), h * (0.08 + 0.05 * math.cos(a * 2))), w * 0.85 * e, const Color(0xFF6A3BFF), 0.42);
    glow(Offset(w * (0.05 + 0.1 * math.cos(a)), h * (0.48 + 0.06 * math.sin(a * 3))), w * 0.8 * e, accent ?? const Color(0xFFB040FF), 0.30);
    glow(Offset(w * (0.7 + 0.12 * math.sin(a * 2)), h * (0.98 + 0.04 * math.cos(a))), w * 0.9 * e, const Color(0xFF2F7BFF), 0.30);
    // Twinkling specks.
    for (final (x, y, ph, s) in _specks) {
      final tw = 0.5 + 0.5 * math.sin(a * 3 + ph * 6.28);
      canvas.drawCircle(
        Offset(x * w, (y * h - t * h * 0.04) % h),
        s,
        Paint()..color = Colors.white.withValues(alpha: 0.10 + 0.35 * tw),
      );
    }
  }

  @override
  bool shouldRepaint(_AuroraPainter o) => o.t != t || o.energy != energy || o.accent != accent;
}

/// The corner logo, alive: every few seconds the eye glances aside and blinks.
class LivingMark extends StatefulWidget {
  final double width;
  const LivingMark({super.key, required this.width});

  @override
  State<LivingMark> createState() => _LivingMarkState();
}

class _LivingMarkState extends State<LivingMark> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(seconds: 7))..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      builder: (context, _) {
        final t = _a.value;
        double bump(double a, double b) => t < a || t > b ? 0 : math.sin((t - a) / (b - a) * math.pi);
        final look = bump(0.30, 0.48) - bump(0.52, 0.70);
        final blink = bump(0.86, 0.91);
        return HadaqMark(width: widget.width, look: look, blink: blink);
      },
    );
  }
}
