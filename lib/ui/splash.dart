import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'brand.dart';
import 'theme.dart';

/// Opening screen: the white frame draws itself, the mark rises, the eye opens,
/// looks around and blinks, the dots of the ق drop in, a sheen passes over and
/// the tagline appears. Then it hands over to [next] (the logo flies to its
/// corner through a Hero). A tap skips it.
class SplashScreen extends StatefulWidget {
  final Widget Function() next;
  const SplashScreen({super.key, required this.next});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400));
  bool _left = false;

  @override
  void initState() {
    super.initState();
    _a.forward().whenComplete(_go);
    Future.delayed(const Duration(milliseconds: 1250), () => HapticFeedback.lightImpact());
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  void _go() {
    if (_left || !mounted) return;
    _left = true;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 900),
      pageBuilder: (_, __, ___) => widget.next(),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: const Interval(0.25, 1, curve: Curves.easeOut)),
        child: child,
      ),
    ));
  }

  /// Progress of [t] inside [a..b], eased.
  double _seg(double t, double a, double b, [Curve c = Curves.easeOutCubic]) =>
      c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final logoW = (w * 0.74).clamp(220.0, 420.0);
    return Scaffold(
      backgroundColor: HC.bg,
      body: Semantics(
        label: 'حدق. رفيقك الذكي يرى معك',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _go,
          child: Stack(children: [
            const Positioned.fill(child: Aurora(energy: 0.4)),
            Center(
              child: AnimatedBuilder(
                animation: _a,
                builder: (context, _) {
                  final t = _a.value;
                  final frame = _seg(t, 0.02, 0.36, Curves.linear);
                  final body = _seg(t, 0.16, 0.42);
                  final rise = _seg(t, 0.16, 0.48, Curves.easeOutBack);
                  final iris = _seg(t, 0.34, 0.52, Curves.elasticOut);
                  final dots = _seg(t, 0.42, 0.6, Curves.bounceOut);
                  // Look right, then left, then back to the centre.
                  final lk = t < 0.56
                      ? 0.0
                      : t < 0.64
                          ? _seg(t, 0.56, 0.64, Curves.easeInOut)
                          : t < 0.74
                              ? 1 - 2 * _seg(t, 0.64, 0.74, Curves.easeInOut)
                              : -1 + _seg(t, 0.74, 0.8, Curves.easeInOut);
                  final blink = t > 0.81 && t < 0.87 ? 1 - ((t - 0.84).abs() / 0.03).clamp(0.0, 1.0) : 0.0;
                  final shine = t < 0.5 ? -1.0 : -0.3 + 1.6 * _seg(t, 0.5, 0.78, Curves.easeInOut);
                  final tag = _seg(t, 0.58, 0.82);
                  final glow = _seg(t, 0.3, 0.6);
                  final mark = HadaqMark(
                    width: logoW * 0.78,
                    body: body,
                    iris: iris,
                    look: lk,
                    blink: blink,
                    dots: dots,
                    shine: shine,
                  );
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.scale(
                        scale: 0.86 + 0.14 * rise,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(logoW * 0.16),
                            boxShadow: [
                              BoxShadow(color: const Color(0xFF9B6BFF).withValues(alpha: 0.45 * glow), blurRadius: 60, spreadRadius: 4),
                            ],
                          ),
                          child: Hero(
                            tag: 'hadaq-logo',
                            child: FramedLogo(width: logoW, frame: frame, mark: mark, stroke: 3),
                          ),
                        ),
                      ),
                      SizedBox(height: logoW * 0.12),
                      Tagline(size: (logoW * 0.075).clamp(18.0, 28.0), reveal: tag),
                    ],
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
