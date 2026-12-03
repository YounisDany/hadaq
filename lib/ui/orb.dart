import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../app/controller.dart';
import 'theme.dart';

/// The «كرة التحدث» — a living, liquid orb at the centre of the main screen.
/// Calm breathing when idle, lively waves while listening, a swirl of light
/// while thinking, ripples during an emergency. Colours follow the phase.
class VoiceOrb extends StatefulWidget {
  final Phase phase;
  final int sosCount;
  final CameraController? camera;
  final double size;
  const VoiceOrb({super.key, required this.phase, this.sosCount = 0, this.camera, this.size = 190});

  @override
  State<VoiceOrb> createState() => _VoiceOrbState();
}

class _VoiceOrbState extends State<VoiceOrb> with TickerProviderStateMixin {
  // One loop of 12 s; every motion uses whole-number frequencies so it loops seamlessly.
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();
  // Smoothly moves the "energy" between phases instead of jumping.
  late final AnimationController _e = AnimationController(vsync: this, duration: const Duration(milliseconds: 600), value: 0);

  @override
  void didUpdateWidget(VoiceOrb old) {
    super.didUpdateWidget(old);
    if (old.phase != widget.phase) _e.animateTo(_energyFor(widget.phase), curve: Curves.easeOutCubic);
  }

  @override
  void initState() {
    super.initState();
    _e.value = _energyFor(widget.phase);
  }

  double _energyFor(Phase p) => switch (p) {
        Phase.listening => 1.0,
        Phase.sos => 0.9,
        Phase.thinking => 0.6,
        Phase.answer || Phase.setup => 0.45,
        _ => 0.15,
      };

  @override
  void dispose() {
    _a.dispose();
    _e.dispose();
    super.dispose();
  }

  List<Color> get _palette => switch (widget.phase) {
        Phase.saved => const [Color(0xFFB8FFD9), Color(0xFF2ECC71), Color(0xFF0E7A55)],
        Phase.clarify => const [Color(0xFFFFF0C2), Color(0xFFFFB627), Color(0xFFB86A00)],
        Phase.sos => const [Color(0xFFFFC2CB), Color(0xFFFF2E4C), Color(0xFF8A0B22)],
        _ => const [Color(0xFFE9DEFF), Color(0xFF9B6BFF), Color(0xFF4A1FB8)],
      };

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final cam = widget.camera;
    final showCam = widget.phase == Phase.camera && cam != null && cam.value.isInitialized;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_a, _e]),
        builder: (context, _) {
          final t = _a.value;
          return SizedBox(
            width: s * 1.5,
            height: s * 1.5,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: Size(s * 1.5, s * 1.5),
                  painter: _OrbPainter(
                    t: t,
                    energy: _e.value,
                    palette: _palette,
                    phase: widget.phase,
                    ripples: widget.phase == Phase.listening || widget.phase == Phase.sos,
                    swirl: widget.phase == Phase.thinking,
                  ),
                ),
                if (showCam)
                  ClipOval(
                    child: SizedBox(
                      width: s * 0.92,
                      height: s * 0.92,
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(width: s, height: s * cam.value.aspectRatio, child: CameraPreview(cam)),
                      ),
                    ),
                  )
                else
                  _icon(s, t),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _icon(double s, double t) {
    final shadow = [Shadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 12)];
    switch (widget.phase) {
      case Phase.idle:
        return Icon(Icons.mic_rounded, size: s * 0.34, color: Colors.white, shadows: shadow);
      case Phase.saved:
        return Icon(Icons.check_rounded, size: s * 0.42, color: Colors.white, shadows: shadow);
      case Phase.clarify:
        return Text('؟', style: TextStyle(fontSize: s * 0.42, fontWeight: FontWeight.w800, color: Colors.white, shadows: shadow));
      case Phase.sos:
        return Text(widget.sosCount > 0 ? '${widget.sosCount}' : 'طوارئ',
            style: TextStyle(
                fontSize: s * (widget.sosCount > 0 ? 0.42 : 0.2), fontWeight: FontWeight.w800, color: Colors.white, shadows: shadow));
      case Phase.update:
        return Icon(Icons.system_update_rounded, size: s * 0.36, color: Colors.white, shadows: shadow);
      case Phase.memory:
        return Icon(Icons.psychology_alt_rounded, size: s * 0.38, color: Colors.white, shadows: shadow);
      case Phase.camera:
        return Icon(Icons.photo_camera_rounded, size: s * 0.34, color: Colors.white, shadows: shadow);
      case Phase.thinking:
        return const SizedBox.shrink();
      case Phase.setup:
      case Phase.listening:
      case Phase.answer:
        return _bars(s, t, live: widget.phase != Phase.answer);
    }
  }

  Widget _bars(double s, double t, {required bool live}) {
    const base = [0.35, 0.6, 0.85, 0.55, 1.0, 0.7, 0.45, 0.8, 0.4];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < base.length; i++)
          Container(
            margin: EdgeInsets.symmetric(horizontal: s * 0.011),
            width: s * 0.03,
            height: s *
                0.3 *
                (live ? (0.3 + 0.7 * (0.5 + 0.5 * math.sin(t * 2 * math.pi * 18 + i * 0.9))) * base[i] + 0.1 : base[i] * 0.75),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
          ),
      ],
    );
  }
}

class _OrbPainter extends CustomPainter {
  final double t;
  final double energy;
  final List<Color> palette;
  final Phase phase;
  final bool ripples;
  final bool swirl;
  _OrbPainter({required this.t, required this.energy, required this.palette, required this.phase, required this.ripples, required this.swirl});

  static const _tau = 2 * math.pi;

  /// A soft liquid outline: radius wobbles with a few sine waves.
  Path _blob(Offset c, double r, double amp, double phase, List<int> waves) {
    final path = Path();
    const n = 96;
    for (var i = 0; i <= n; i++) {
      final th = _tau * i / n;
      var k = 0.0;
      for (var j = 0; j < waves.length; j++) {
        k += math.sin(th * waves[j] + _tau * t * (j + 2) + phase + j * 1.7) / (j + 1);
      }
      final rr = r * (1 + amp * k);
      final p = c + Offset(math.cos(th) * rr, math.sin(th) * rr);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 1.5 / 2; // orb radius
    final breathe = 1 + 0.025 * math.sin(_tau * t * 4) * (1 - energy) + 0.02 * energy * math.sin(_tau * t * 24);
    final (light, mid, deep) = (palette[0], palette[1], palette[2]);

    // 1) Ripples (listening / emergency).
    if (ripples) {
      for (var i = 0; i < 3; i++) {
        final p = (t * 8 + i / 3) % 1;
        canvas.drawCircle(
          c,
          r * (1.02 + 0.42 * p),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Colors.white.withValues(alpha: (1 - p) * 0.55),
        );
      }
    }

    // 2) Aura: a rotating ring of colour, blurred.
    final auraR = r * (1.12 + 0.1 * energy) * breathe;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(_tau * t * (swirl ? 3 : 1));
    final aura = Paint()
      ..shader = ui.Gradient.sweep(Offset.zero, [
        HC.cyan.withValues(alpha: 0.75),
        mid.withValues(alpha: 0.85),
        HC.pink.withValues(alpha: 0.75),
        mid.withValues(alpha: 0.85),
        HC.cyan.withValues(alpha: 0.75),
      ], [0, 0.25, 0.5, 0.75, 1])
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * (0.16 + 0.1 * energy));
    canvas.drawCircle(Offset.zero, auraR, aura);
    canvas.restore();

    // 3) Two liquid layers for depth.
    final amp = 0.018 + 0.06 * energy;
    final back = _blob(c, r * 1.0 * breathe, amp * 1.2, 1.3, const [3, 5]);
    canvas.drawPath(
      back,
      Paint()
        ..shader = ui.Gradient.radial(c + Offset(r * 0.2, r * 0.25), r * 1.1, [mid.withValues(alpha: 0.9), deep])
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    final front = _blob(c, r * 0.94 * breathe, amp, 0, const [2, 4, 6]);
    canvas.drawPath(
      front,
      Paint()
        ..shader = ui.Gradient.radial(
          c + Offset(-r * 0.3, -r * 0.35),
          r * 1.25,
          [light, mid, deep],
          [0, 0.5, 1],
        ),
    );

    // 4) Inner swirl of light (thinking) / soft caustic otherwise.
    canvas.save();
    canvas.clipPath(front);
    // Soft lights circling inside the liquid.
    for (var i = 0; i < 2; i++) {
      final a = _tau * (t * (swirl ? 6 : 2) + i / 2);
      final lc = c + Offset(math.cos(a), math.sin(a)) * r * 0.42;
      canvas.drawCircle(
        lc,
        r * 0.55,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(lc, r * 0.55, [
            (i == 0 ? HC.cyan : HC.pink).withValues(alpha: swirl ? 0.45 : 0.2),
            Colors.white.withValues(alpha: 0),
          ]),
      );
    }
    // Gloss highlight.
    canvas.drawOval(
      Rect.fromCenter(center: c + Offset(-r * 0.28, -r * 0.42), width: r * 0.9, height: r * 0.5),
      Paint()
        ..shader = ui.Gradient.radial(
          c + Offset(-r * 0.28, -r * 0.48),
          r * 0.5,
          [Colors.white.withValues(alpha: 0.55), Colors.white.withValues(alpha: 0)],
        ),
    );
    canvas.restore();

    // 5) White rim, like every Hadaq frame.
    canvas.drawPath(
      front,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.85),
    );

    // 6) Orbiting sparks while thinking.
    if (swirl) {
      for (var i = 0; i < 6; i++) {
        final a = _tau * (t * 5 + i / 6);
        final rr = r * (1.08 + 0.06 * math.sin(_tau * t * 10 + i));
        canvas.drawCircle(
          c + Offset(math.cos(a) * rr, math.sin(a) * rr),
          2.6,
          Paint()
            ..color = Colors.white
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_OrbPainter o) =>
      o.t != t || o.energy != energy || o.palette != palette || o.ripples != ripples || o.swirl != swirl;
}
