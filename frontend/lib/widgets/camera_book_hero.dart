import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/pinjamin_colors.dart';

class CameraBookHero extends StatefulWidget {
  const CameraBookHero({super.key, this.height = 176});

  final double height;

  @override
  State<CameraBookHero> createState() => _CameraBookHeroState();
}

class _CameraBookHeroState extends State<CameraBookHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  bool _reduceMotion = false;
  bool _motionConfigured = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    if (_motionConfigured && reduceMotion == _reduceMotion) return;
    _reduceMotion = reduceMotion;
    _motionConfigured = true;
    if (_reduceMotion) {
      _controller.stop();
    } else {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final phase = _reduceMotion ? 0.0 : _controller.value;
          final floatOffset = math.sin(phase * math.pi * 2) * 3;
          final glow = 18 + (math.sin(phase * math.pi * 2) + 1) * 4;

          return Transform.translate(
            offset: Offset(0, floatOffset),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 220,
                  height: 130,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: PinjaminColors.powderBlue.withValues(alpha: 0.28),
                    boxShadow: [
                      BoxShadow(
                        color: PinjaminColors.warmSunsetPeach.withValues(
                          alpha: 0.38,
                        ),
                        blurRadius: glow,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
                child!,
              ],
            ),
          );
        },
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Positioned(
              bottom: 17,
              child: Transform.rotate(
                angle: -0.035,
                child: Container(
                  width: 212,
                  height: 61,
                  decoration: BoxDecoration(
                    color: PinjaminColors.warmSunsetPeach,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: PinjaminColors.deepInk.withValues(alpha: 0.16),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: PinjaminColors.deepInk.withValues(alpha: 0.15),
                        blurRadius: 18,
                        offset: const Offset(0, 9),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: Row(
                      children: [
                        Expanded(child: _BookPage(curvedSide: true)),
                        Container(
                          width: 2,
                          margin: const EdgeInsets.symmetric(vertical: 3),
                          color: PinjaminColors.warmSunsetPeach,
                        ),
                        Expanded(child: _BookPage(curvedSide: false)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 20,
              child: Container(
                width: 111,
                height: 78,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFD9E9FC), PinjaminColors.powderBlue],
                  ),
                  borderRadius: BorderRadius.circular(19),
                  border: Border.all(
                    color: PinjaminColors.deepInk.withValues(alpha: 0.74),
                    width: 2.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: PinjaminColors.powderBlue.withValues(alpha: 0.62),
                      blurRadius: 22,
                      spreadRadius: 1,
                      offset: const Offset(0, 5),
                    ),
                    BoxShadow(
                      color: PinjaminColors.deepInk.withValues(alpha: 0.17),
                      blurRadius: 10,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      top: -7,
                      left: 24,
                      child: Container(
                        width: 34,
                        height: 10,
                        decoration: BoxDecoration(
                          color: PinjaminColors.deepInk,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                    Container(
                      width: 43,
                      height: 43,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: PinjaminColors.deepInk,
                        border: Border.all(
                          color: PinjaminColors.softLavenderWhite,
                          width: 3,
                        ),
                      ),
                      child: Center(
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                PinjaminColors.warmSunsetPeach.withValues(
                                  alpha: 0.85,
                                ),
                                const Color(0xFF263B62),
                                PinjaminColors.deepInk,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 12,
                      top: 13,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: PinjaminColors.warmSunsetPeach,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Positioned(
              top: 21,
              left: 41,
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: Colors.white,
              ),
            ),
            const Positioned(
              right: 38,
              bottom: 48,
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 14,
                color: PinjaminColors.warmSunsetPeach,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookPage extends StatelessWidget {
  const _BookPage({required this.curvedSide});

  final bool curvedSide;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF7),
        borderRadius: BorderRadius.horizontal(
          left: curvedSide ? const Radius.circular(9) : Radius.zero,
          right: curvedSide ? Radius.zero : const Radius.circular(9),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 2,
              width: 35,
              decoration: BoxDecoration(
                color: PinjaminColors.powderBlue.withValues(alpha: 0.62),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 5),
            Container(
              height: 2,
              width: 49,
              decoration: BoxDecoration(
                color: PinjaminColors.warmSunsetPeach.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
