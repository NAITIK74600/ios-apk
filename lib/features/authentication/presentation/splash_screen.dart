import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../shared/widgets/edufyi_motion.dart';
import '../domain/auth_state.dart';
import 'auth_controller.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  static const Duration _introDuration = Duration(milliseconds: 2000);

  late final AnimationController _introController;
  late final AnimationController _ambientController;
  bool _introCompleted = false;
  bool _reduceChecked = false;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: _introDuration,
    )..addStatusListener((AnimationStatus status) {
        if (status == AnimationStatus.completed) {
          _markIntroComplete();
        }
      });

    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reduceChecked) {
      return;
    }
    _reduceChecked = true;
    final reduce = EdufyiMotion.reduceMotion(context);
    if (reduce) {
      _introController.value = 1.0;
      Future<void>.microtask(_markIntroComplete);
    } else {
      _introController.forward();
      _ambientController.repeat(reverse: true);
    }
  }

  void _markIntroComplete() {
    if (_introCompleted || !mounted) {
      return;
    }
    _introCompleted = true;
    ref.read(splashIntroCompleteProvider.notifier).markComplete();
  }

  @override
  void dispose() {
    _introController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = EdufyiMotion.reduceMotion(context);
    final authState = ref.watch(authControllerProvider);
    final isAuthBusy = authState.status == AuthStatus.initializing;

    return Scaffold(
      backgroundColor: const Color(0xFF031417),
      body: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[
          _introController,
          _ambientController,
        ]),
        builder: (BuildContext context, Widget? _) {
          final t = reduce ? 1.0 : _introController.value;
          final ambient = reduce ? 0.5 : _ambientController.value;

          // Stage 1 (0 - 520 ms): Obsidian-Emerald Aurora Canvas Entrance
          final bgT =
              Curves.easeOutCubic.transform((t / 0.26).clamp(0.0, 1.0));

          // Stage 2 (140 - 940 ms): Orbital Halo + Official Circular Emblem Seal
          final crestT = Curves.easeOutBack
              .transform(((t - 0.07) / 0.36).clamp(0.0, 1.0));
          final haloT = Curves.easeInOutCubic
              .transform(((t - 0.08) / 0.44).clamp(0.0, 1.0));

          // Stage 3 (340 - 1220 ms): Frosted Glass Card + New Official EduFyi HR Logo Reveal
          final stageCardT = Curves.easeOutCubic
              .transform(((t - 0.17) / 0.38).clamp(0.0, 1.0));
          final logoWipeT = Curves.easeOutCubic
              .transform(((t - 0.24) / 0.36).clamp(0.0, 1.0));
          final shineT = Curves.easeInOutSine
              .transform(((t - 0.46) / 0.32).clamp(0.0, 1.0));

          // Stage 4 (1120 - 1720 ms): EDUFYI / HR ONE Enterprise Wordmark Fade-Up
          final brandT = Curves.easeOutCubic
              .transform(((t - 0.56) / 0.28).clamp(0.0, 1.0));

          // Stage 5 (1380 - 2000 ms): Minimal Cyan Progress Beam
          final loaderT = Curves.easeOutCubic
              .transform(((t - 0.68) / 0.24).clamp(0.0, 1.0));

          final driftX = -0.3 + (ambient * 0.6);
          final driftY = -0.22 + (math.sin(ambient * math.pi) * 0.28);

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // Deep obsidian-emerald canvas matching official Edufyi dark surface
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      Color(0xFF020D10),
                      Color(0xFF052427),
                      Color(0xFF04171A),
                    ],
                  ),
                ),
              ),
              // Moving radial teal/emerald ambient aura
              Opacity(
                opacity: bgT,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(driftX * 0.42, -0.18 + driftY * 0.15),
                      radius: 0.78 + (0.06 * bgT),
                      colors: <Color>[
                        const Color(0x520D9488).withValues(alpha: 0.32 * bgT),
                        const Color(0x3000B4D8).withValues(alpha: 0.16 * bgT),
                        Colors.transparent,
                      ],
                      stops: const <double>[0.0, 0.48, 1.0],
                    ),
                  ),
                ),
              ),
              // Diagonal subtle glass reflection sheen across canvas
              Opacity(
                opacity: bgT * 0.38,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(-1.0 + (ambient * 0.55), -1.0),
                      end: Alignment(1.0 - (ambient * 0.35), 1.0),
                      colors: const <Color>[
                        Colors.transparent,
                        Color(0x1A2DD4BF),
                        Colors.transparent,
                      ],
                      stops: const <double>[0.18, 0.50, 0.84],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        // Circular Official Crest Seal + Rotating Orbital Halo
                        SizedBox(
                          width: 112,
                          height: 112,
                          child: Stack(
                            alignment: Alignment.center,
                            children: <Widget>[
                              CustomPaint(
                                size: const Size.square(112),
                                painter: _OrbitalHaloPainter(
                                  progress: haloT,
                                  ambient: ambient,
                                ),
                              ),
                              Opacity(
                                opacity: crestT.clamp(0.0, 1.0),
                                child: Transform.scale(
                                  scale: 0.72 + (0.28 * crestT),
                                  child: Container(
                                    width: 66,
                                    height: 66,
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: const Color(0xFFF6FCFC),
                                      border: Border.all(
                                        color: const Color(0x662DD4BF),
                                        width: 1.5,
                                      ),
                                      boxShadow: <BoxShadow>[
                                        BoxShadow(
                                          color: const Color(0x590D9488)
                                              .withValues(
                                            alpha: (0.3 + (0.12 * ambient))
                                                .clamp(0.0, 0.6),
                                          ),
                                          blurRadius: 24,
                                          spreadRadius: 2,
                                        ),
                                      ],
                                    ),
                                    child: Image.asset(
                                      'assets/images/edufyi_icon.png',
                                      fit: BoxFit.contain,
                                      filterQuality: FilterQuality.high,
                                      errorBuilder: (_, __, ___) => const Icon(
                                        Icons.hub_rounded,
                                        color: AppColors.primary,
                                        size: 30,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        // Frosted Luminous Brand Pill Stage showcasing New Official EduFyi HR Logo
                        Opacity(
                          opacity: stageCardT.clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(0, (1.0 - stageCardT) * 18),
                            child: Transform.scale(
                              scale: 0.90 + (0.10 * stageCardT),
                              child: Container(
                                constraints: const BoxConstraints(
                                  maxWidth: 318,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                  vertical: 15,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFAFFFFFF),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: const Color(0x702DD4BF),
                                    width: 1.25,
                                  ),
                                  boxShadow: <BoxShadow>[
                                    BoxShadow(
                                      color: const Color(0x4D0D9488)
                                          .withValues(alpha: 0.28 * stageCardT),
                                      blurRadius: 34,
                                      offset: const Offset(0, 14),
                                    ),
                                    const BoxShadow(
                                      color: Color(0x33000000),
                                      blurRadius: 20,
                                      offset: Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: _HorizontalRevealMask(
                                  progress: logoWipeT,
                                  child: _MetallicShineSweep(
                                    progress: shineT,
                                    child: Image.asset(
                                      'assets/images/edufyi_hr_logo.png',
                                      height: 52,
                                      fit: BoxFit.contain,
                                      filterQuality: FilterQuality.high,
                                      errorBuilder: (_, __, ___) => const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Icon(
                                            Icons.verified_user_rounded,
                                            color: AppColors.primaryDeep,
                                            size: 28,
                                          ),
                                          SizedBox(width: 10),
                                          Text(
                                            'EduFyi HR',
                                            style: TextStyle(
                                              color: AppColors.primaryDeep,
                                              fontSize: 22,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Stage 4: EDUFYI / HR ONE Wordmark Reveal
                        Opacity(
                          opacity: brandT,
                          child: Transform.translate(
                            offset: Offset(0, (1.0 - brandT) * 14),
                            child: Column(
                              children: <Widget>[
                                const Text(
                                  'EDUFYI',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFFF3FAFC),
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 7.2,
                                    height: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  width: 38 * brandT,
                                  height: 1.6,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    gradient: const LinearGradient(
                                      colors: <Color>[
                                        Color(0x002DD4BF),
                                        Color(0xFF42DCEB),
                                        Color(0x002DD4BF),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'HR ONE',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFF42DCEB),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 5.4,
                                    height: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 30),
                        // Stage 5: Minimal Teal/Cyan Progress Line
                        Opacity(
                          opacity: loaderT,
                          child: Column(
                            children: <Widget>[
                              _MinimalTealLoadingLine(
                                width: 148,
                                progress: ambient,
                              ),
                              if (_introCompleted && isAuthBusy) ...<Widget>[
                                const SizedBox(height: 12),
                                const Text(
                                  'Securing your enterprise workspace...',
                                  style: TextStyle(
                                    color: Color(0xB8CBE9ED),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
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
}

class _OrbitalHaloPainter extends CustomPainter {
  const _OrbitalHaloPainter({
    required this.progress,
    required this.ambient,
  });

  final double progress;
  final double ambient;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final outerR = size.width * 0.45;
    final innerR = size.width * 0.38;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x2E2DD4BF).withValues(alpha: 0.25 * progress);
    canvas.drawCircle(center, outerR, trackPaint);

    if (progress <= 0.02) return;

    final rot = (progress * math.pi * 1.15) + (ambient * math.pi * 0.4);
    final arcSweep = (math.pi * 0.65) * progress.clamp(0.0, 1.0);

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.4
      ..color = AppColors.electricCyan.withValues(alpha: 0.78 * progress);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: outerR),
      rot,
      arcSweep,
      false,
      arcPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: outerR),
      rot + math.pi,
      arcSweep * 0.8,
      false,
      arcPaint,
    );

    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.4
      ..color = const Color(0x882DD4BF).withValues(alpha: 0.55 * progress);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: innerR),
      -rot * 0.85,
      math.pi * 0.5 * progress,
      false,
      innerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _OrbitalHaloPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.ambient != ambient;
}

class _HorizontalRevealMask extends StatelessWidget {
  const _HorizontalRevealMask({
    required this.progress,
    required this.child,
  });

  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (progress >= 0.995) {
      return child;
    }
    final rawHead = progress.clamp(0.0, 1.0) * 1.24;
    final head = rawHead.clamp(0.0, 1.0);
    final tail = (rawHead - 0.24).clamp(0.0, 1.0);
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) {
        return LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: const <Color>[
            Colors.white,
            Colors.white,
            Colors.transparent,
          ],
          stops: <double>[tail, head, 1.0],
        ).createShader(bounds);
      },
      child: child,
    );
  }
}

class _MetallicShineSweep extends StatelessWidget {
  const _MetallicShineSweep({
    required this.progress,
    required this.child,
  });

  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0.0 || progress >= 1.0) {
      return child;
    }
    final center = -0.5 + (progress * 2.0);
    final fadeOut = 1.0 - ((progress - 0.72) / 0.28).clamp(0.0, 1.0);
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (Rect bounds) {
        return LinearGradient(
          begin: const Alignment(-1.0, -0.35),
          end: const Alignment(1.0, 0.35),
          colors: <Color>[
            Colors.transparent,
            Color.fromRGBO(185, 248, 255, 0.22 * fadeOut),
            Color.fromRGBO(255, 255, 255, 0.45 * fadeOut),
            Color.fromRGBO(185, 248, 255, 0.20 * fadeOut),
            Colors.transparent,
          ],
          stops: <double>[
            (center - 0.22).clamp(0.0, 1.0),
            (center - 0.08).clamp(0.0, 1.0),
            center.clamp(0.0, 1.0),
            (center + 0.08).clamp(0.0, 1.0),
            (center + 0.22).clamp(0.0, 1.0),
          ],
        ).createShader(bounds);
      },
      child: child,
    );
  }
}

class _MinimalTealLoadingLine extends StatelessWidget {
  const _MinimalTealLoadingLine({
    required this.width,
    required this.progress,
  });

  final double width;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final slide = -1.2 + (progress * 2.4);
    return Container(
      width: width,
      height: 2.8,
      decoration: BoxDecoration(
        color: const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(999),
      ),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment(slide - 0.55, 0),
            end: Alignment(slide + 0.55, 0),
            colors: const <Color>[
              Color(0x00006E6F),
              Color(0xFF0D9488),
              Color(0xFF42DCEB),
              Color(0xFF0D9488),
              Color(0x00006E6F),
            ],
            stops: const <double>[0.0, 0.25, 0.5, 0.75, 1.0],
          ),
        ),
      ),
    );
  }
}
