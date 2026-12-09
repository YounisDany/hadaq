import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../app/controller.dart';
import 'brand.dart';
import 'orb.dart';
import 'theme.dart';

/// The main screen: framed logo in the corner, the greeting, the talking orb,
/// four big buttons (أرني، وصّلني، كلّمني، راسلني) and the red emergency button.
/// A tap anywhere else = talk; double tap = repeat.
class HomeScreen extends StatefulWidget {
  final HadaqController c;
  const HomeScreen({super.key, required this.c});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  HadaqController get c => widget.c;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c.init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from Settings, WhatsApp or Google Maps: carry on with the task.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) c.onResumed();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final idle = c.phase == Phase.idle;
        return Scaffold(
          backgroundColor: HC.bg,
          body: Stack(children: [
            Positioned.fill(
              child: Aurora(
                energy: c.phase == Phase.listening ? 1 : (c.phase == Phase.thinking ? 0.5 : 0),
                accent: c.phase == Phase.sos ? HC.red : null,
              ),
            ),
            SafeArea(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: c.onTap,
                onDoubleTap: c.onDoubleTap,
                child: Column(
                  children: [
                    _TopBar(guiding: c.guiding),
                    Expanded(
                      child: Semantics(
                        button: true,
                        label: _semanticLabel(),
                        hint: 'المس للتحدّث',
                        excludeSemantics: true,
                        onTap: c.onTap,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _body(),
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 420),
                      curve: Curves.easeOutCubic,
                      child: idle ? _Tiles(c: c) : const SizedBox(width: double.infinity),
                    ),
                    if (c.phase == Phase.sos) _SosButton(c: c) else if (!idle) _HomeButton(c: c),
                  ],
                ),
              ),
            ),
          ]),
        );
      },
    );
  }

  String _semanticLabel() => switch (c.phase) {
        Phase.listening => 'أستمع إليك',
        Phase.sos => 'طوارئ. المس للإلغاء',
        Phase.update => 'يلزم تحديث حدق. المس لفتح صفحة التحديث',
        Phase.setup => 'الإعداد. ${c.setupQuestion}',
        _ => c.answer.isNotEmpty ? c.answer : '${c.greeting}. كيف أساعدك؟ المس للتحدّث',
      };

  Widget _body() {
    final phase = c.phase;
    return LayoutBuilder(builder: (context, box) {
      final roomy = box.maxHeight;
      final orbSize = switch (phase) {
        Phase.idle || Phase.listening || Phase.sos || Phase.saved => (roomy * 0.42).clamp(110.0, 190.0),
        Phase.camera => (roomy * 0.42).clamp(110.0, 180.0),
        _ => (roomy * 0.26).clamp(90.0, 130.0),
      };
      return SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 380),
            reverseDuration: const Duration(milliseconds: 140),
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(anim),
                child: child,
              ),
            ),
            child: Column(
              key: ValueKey(phase),
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _StatusChip(phase: phase),
                const SizedBox(height: 10),
                ..._header(),
                VoiceOrb(phase: phase, sosCount: c.sosCount, camera: c.camera.controller, size: orbSize),
                ..._footer(),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      );
    });
  }

  /// Text above the orb.
  List<Widget> _header() {
    switch (c.phase) {
      case Phase.idle:
        return [
          Text(c.greeting, style: const TextStyle(color: HC.textDim, fontSize: 20, fontWeight: FontWeight.w500)),
          const SizedBox(height: 2),
          const Text('كيف أساعدك؟', style: TextStyle(color: HC.text, fontSize: 38, fontWeight: FontWeight.w800)),
        ];
      case Phase.listening:
      case Phase.setup:
        return const [];
      case Phase.sos:
        return [_quote('النجدة!')];
      default:
        return c.heard.isEmpty
            ? []
            : [
                Text(c.phase == Phase.saved ? 'طلبك' : 'سؤالك',
                    style: const TextStyle(color: HC.textDim, fontSize: 17, fontWeight: FontWeight.w500)),
                const SizedBox(height: 4),
                _quote(c.heard, size: 22),
              ];
    }
  }

  /// Text and cards below the orb.
  List<Widget> _footer() {
    switch (c.phase) {
      case Phase.idle:
        return const [];
      case Phase.listening:
        return [
          const Text('أستمع إليك…', style: TextStyle(color: HC.text, fontSize: 24, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (c.heard.isNotEmpty) _quote(c.heard, size: 28),
        ];
      case Phase.thinking:
        return [const Text('لحظة…', style: TextStyle(color: HC.text, fontSize: 24, fontWeight: FontWeight.w700))];
      case Phase.saved:
        return [
          if (c.savedRows.isNotEmpty) _savedCard(),
          const SizedBox(height: 12),
          _answerCard(),
        ];
      case Phase.memory:
        return [
          _savedCard(title: 'ذاكرتي · ${c.memoryCount} عناصر'),
          const SizedBox(height: 10),
          const Text('للحذف قل «انسَ اسمي» · وللمسح الكامل «امسح ذاكرتك»',
              textAlign: TextAlign.center, style: TextStyle(color: HC.textDim, fontSize: 17)),
        ];
      case Phase.clarify:
        return [
          const Text('هل تقصد:', style: TextStyle(color: HC.text, fontSize: 24, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (var i = 0; i < c.clarifyOptions.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _card(
                child: Row(children: [
                  CircleAvatar(
                      radius: 17,
                      backgroundColor: Colors.white,
                      child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w800, color: HC.bg, fontSize: 18))),
                  const SizedBox(width: 12),
                  Text(c.clarifyOptions[i], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          const Text('قل «الأول» أو «الثاني»', style: TextStyle(color: HC.textDim, fontSize: 17)),
        ];
      case Phase.sos:
        return [
          Text(c.sosCount > 0 ? 'سأرسل الاستغاثة إلى ${c.sosTargets}' : 'جارٍ الإرسال…',
              textAlign: TextAlign.center,
              style: const TextStyle(color: HC.text, fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('قل «لا» أو المس الشاشة للإلغاء', style: TextStyle(color: HC.text, fontSize: 19, fontWeight: FontWeight.w500)),
        ];
      case Phase.setup:
        final long = c.setupQuestion.length > 120;
        return [
          Text('الخطوة ${c.setupStep} من ${HadaqController.setupTotal}',
              style: const TextStyle(color: HC.textDim, fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Container(
            height: 10,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white, width: HC.edge),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: c.setupStep / HadaqController.setupTotal,
                minHeight: 6,
                backgroundColor: Colors.transparent,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (long)
            _card(
              child: Text(c.setupQuestion,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: HC.text, fontSize: 19, fontWeight: FontWeight.w500, height: 1.7)),
            )
          else
            Text(c.setupQuestion,
                textAlign: TextAlign.center,
                style: TextStyle(color: HC.text, fontSize: fitFont(c.setupQuestion, 26), fontWeight: FontWeight.w800, height: 1.5)),
          if (c.heard.isNotEmpty) ...[
            const SizedBox(height: 16),
            _quote(c.heard, size: 24),
          ],
          const SizedBox(height: 16),
          const Text('قل «تخطَّ» لتجاوز السؤال', style: TextStyle(color: HC.textDim, fontSize: 17)),
        ];
      case Phase.update:
        return [
          const Text('يلزم تحديث حَدَق', style: TextStyle(color: HC.text, fontSize: 30, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Text(c.answer, textAlign: TextAlign.center, style: const TextStyle(color: HC.textDim, fontSize: 19, height: 1.6)),
          const SizedBox(height: 18),
          _card(
            child: const Text('المس الشاشة لفتح صفحة التحديث',
                textAlign: TextAlign.center, style: TextStyle(color: HC.text, fontSize: 21, fontWeight: FontWeight.w800)),
          ),
        ];
      case Phase.answer:
      case Phase.camera:
        if (c.answer == '؟؟؟') {
          return const [
            Text('؟؟؟', style: TextStyle(color: HC.text, fontSize: 72, fontWeight: FontWeight.w800, height: 1.2)),
          ];
        }
        return [
          if (c.answer.isNotEmpty) _answerCard(),
          if (c.answer.isEmpty && c.phase == Phase.camera)
            const Text('أنظر الآن…', style: TextStyle(color: HC.text, fontSize: 24, fontWeight: FontWeight.w700)),
          if (c.suggestions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [for (final s in c.suggestions) _pill('«$s»')],
            ),
          ],
        ];
    }
  }

  Widget _answerCard() => _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.visibility_outlined, size: 18, color: HC.textDim),
              const SizedBox(width: 6),
              Text(c.objectLabel ?? 'حَدَق يجيب', style: const TextStyle(color: HC.textDim, fontSize: 16, fontWeight: FontWeight.w500)),
            ]),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.42),
              child: SingleChildScrollView(
                child: Text(c.answer,
                    style: TextStyle(color: HC.text, fontSize: fitFont(c.answer, 24), height: 1.55, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      );

  Widget _savedCard({String? title}) => Glass(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        radius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(title, style: const TextStyle(color: HC.text, fontSize: 19, fontWeight: FontWeight.w800)),
              ),
            for (final r in c.savedRows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  const Icon(Icons.check_circle, color: Colors.white, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.label, style: const TextStyle(color: HC.textDim, fontSize: 16)),
                      Text(r.value, style: TextStyle(color: HC.text, fontSize: fitFont(r.value, 20), fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ]),
              ),
          ],
        ),
      );

  Widget _quote(String s, {double size = 26}) => Text('«$s»',
      textAlign: TextAlign.center,
      style: TextStyle(color: HC.text, fontSize: fitFont(s, size), fontWeight: FontWeight.w800, height: 1.4));

  Widget _pill(String s) => Glass(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        radius: 30,
        child: Text(s, style: const TextStyle(color: HC.text, fontSize: 18, fontWeight: FontWeight.w700)),
      );

  Widget _card({required Widget child}) => Glass(width: double.infinity, child: child);
}

/// Framed logo in the top corner (it flies here from the splash).
class _TopBar extends StatelessWidget {
  final bool guiding;
  const _TopBar({required this.guiding});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 4),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Hero(
              tag: 'hadaq-logo',
              child: FramedLogo(width: 84, stroke: 2, mark: LivingMark(width: 84 - 84 * 0.22)),
            ),
          ),
          const Spacer(),
          if (guiding)
            Glass(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              radius: 20,
              child: const Row(children: [
                Icon(Icons.navigation_rounded, size: 18, color: Colors.white),
                SizedBox(width: 6),
                Text('إرشاد', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ]),
            ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final Phase phase;
  const _StatusChip({required this.phase});

  @override
  Widget build(BuildContext context) {
    final (String? label, Color color) = switch (phase) {
      Phase.idle => (null, HC.blue),
      Phase.listening => ('أستمع', HC.pink),
      Phase.thinking => ('أفكّر', HC.violet),
      Phase.answer => (null, HC.violet),
      Phase.saved => ('حُفظ في الذاكرة', HC.green),
      Phase.camera => ('الكاميرا', HC.blue),
      Phase.memory => ('ذاكرتي', HC.violet),
      Phase.clarify => ('لم أتأكد بعد', HC.amber),
      Phase.sos => ('الطوارئ', HC.red),
      Phase.update => ('تحديث مطلوب', HC.amber),
      Phase.setup => ('الإعداد', HC.violet),
    };
    if (label == null) return const SizedBox(height: 0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white, width: HC.edge),
      ),
      child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
    );
  }
}

/// The four big buttons, two by two.
class _Tiles extends StatelessWidget {
  final HadaqController c;
  const _Tiles({required this.c});

  @override
  Widget build(BuildContext context) {
    final h = (MediaQuery.sizeOf(context).height * 0.105).clamp(80.0, 112.0);
    Widget tile(String id, Widget icon, String label, String hint, {Color? tint, VoidCallback? onTap}) => Expanded(
          child: _Tile(height: h, icon: icon, label: label, hint: hint, tint: tint, onTap: onTap ?? () => c.onTile(id)),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(children: [
        Row(children: [
          tile('see', const Icon(Icons.photo_camera_rounded), 'أرني', 'أصف ما أمامك، وأقرأ النصوص والعملات والأدوية'),
          const SizedBox(width: 12),
          tile('go', const Icon(Icons.location_on_rounded), 'وصّلني', 'أرشدك إلى أي مكان بالموقع وخرائط جوجل'),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          tile('call', const Icon(Icons.phone_in_talk_rounded), 'كلّمني', 'أتصل بمن تريد'),
          const SizedBox(width: 12),
          tile('chat', const _WhatsAppGlyph(), 'راسلني', 'أرسل رسالة نصية أو واتساب'),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          tile('sos', const Icon(Icons.warning_amber_rounded), 'طوارئ', 'يرسل رسالة استغاثة وموقعك لجهة الطوارئ بعد عدّ تنازلي تستطيع إلغاءه',
              tint: HC.red, onTap: () {
            SemanticsService.sendAnnouncement(View.of(context), 'طوارئ', TextDirection.rtl);
            c.triggerSos();
          }),
          const SizedBox(width: 12),
          tile('exit', const Icon(Icons.logout_rounded), 'خروج', 'الخروج من تطبيق حدق'),
        ]),
      ]),
    );
  }
}

class _Tile extends StatefulWidget {
  final double height;
  final Widget icon;
  final String label;
  final String hint;
  final VoidCallback onTap;
  final Color? tint;
  const _Tile({required this.height, required this.icon, required this.label, required this.hint, required this.onTap, this.tint});

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      hint: widget.hint,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: () {
          HapticFeedback.mediumImpact();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _down ? 0.94 : 1,
          duration: const Duration(milliseconds: 120),
          child: Glass(
            radius: 24,
            padding: EdgeInsets.zero,
            tint: widget.tint,
            child: SizedBox(
              height: widget.height,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconTheme(
                    data: IconThemeData(color: Colors.white, size: widget.height * 0.4),
                    child: widget.icon,
                  ),
                  SizedBox(height: widget.height * 0.05),
                  Text(widget.label, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.1)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A chat bubble with a phone inside — the familiar WhatsApp shape, in white.
class _WhatsAppGlyph extends StatelessWidget {
  const _WhatsAppGlyph();

  @override
  Widget build(BuildContext context) {
    final s = IconTheme.of(context).size ?? 40;
    return SizedBox(
      width: s,
      height: s,
      child: CustomPaint(
        painter: _BubblePainter(),
        child: Center(child: Icon(Icons.phone_rounded, size: s * 0.46, color: Colors.white)),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s * 0.52, s * 0.47);
    final r = s * 0.40;
    final p = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.075
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..addArc(Rect.fromCircle(center: c, radius: r), 2.25, 5.6)
      ..lineTo(s * 0.08, s * 0.94)
      ..close();
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_BubblePainter old) => false;
}

/// «الرئيسية»: shown at the bottom during a task (and in setup, to skip it): back home.
class _HomeButton extends StatelessWidget {
  final HadaqController c;
  const _HomeButton({required this.c});

  @override
  Widget build(BuildContext context) {
    void press() {
      HapticFeedback.mediumImpact();
      c.homeButton();
    }

    return Semantics(
      button: true,
      label: 'الرئيسية',
      hint: c.phase == Phase.setup ? 'تخطي الإعداد والانتقال إلى الشاشة الرئيسية' : 'الرجوع إلى الشاشة الرئيسية',
      excludeSemantics: true,
      onTap: press,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: press,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Glass(
            radius: 22,
            padding: EdgeInsets.zero,
            child: const SizedBox(
              height: 70,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.home_rounded, color: Colors.white, size: 32),
                  SizedBox(width: 10),
                  Text('الرئيسية', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Red emergency button: tap = emergency (with a countdown that can be cancelled).
class _SosButton extends StatelessWidget {
  final HadaqController c;
  const _SosButton({required this.c});

  @override
  Widget build(BuildContext context) {
    final active = c.phase == Phase.sos;
    void press() {
      HapticFeedback.heavyImpact();
      if (active) {
        c.cancelSos();
      } else {
        SemanticsService.sendAnnouncement(View.of(context), 'طوارئ', TextDirection.rtl);
        c.triggerSos();
      }
    }

    return Semantics(
      button: true,
      label: active ? 'إلغاء الطوارئ' : 'طوارئ',
      hint: active ? null : 'يرسل رسالة استغاثة وموقعك لجهات الطوارئ بعد تأكيدك',
      excludeSemantics: true,
      onTap: press,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: press,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Container(
            height: 70,
            decoration: BoxDecoration(
              color: HC.red,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white, width: HC.edge),
              boxShadow: [BoxShadow(color: HC.red.withValues(alpha: 0.45), blurRadius: 24, offset: const Offset(0, 6))],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(active ? Icons.close_rounded : Icons.warning_amber_rounded, color: Colors.white, size: 32),
                const SizedBox(width: 10),
                Text(active ? 'إلغاء' : 'طوارئ',
                    style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
