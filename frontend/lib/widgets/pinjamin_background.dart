import 'package:material_ui/material_ui.dart';

import '../theme/pinjamin_colors.dart';

class PinjaminBackground extends StatelessWidget {
  const PinjaminBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            PinjaminColors.softLavenderWhite,
            Color(0xFFF0F1FC),
            Color(0xFFD7E7FA),
            PinjaminColors.powderBlue,
          ],
          stops: [0, 0.42, 0.76, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -90,
            right: -100,
            child: _Glow(
              color: PinjaminColors.warmSunsetPeach.withValues(alpha: 0.38),
              size: 260,
            ),
          ),
          Positioned(
            bottom: 30,
            left: -120,
            child: _Glow(
              color: Colors.white.withValues(alpha: 0.46),
              size: 300,
            ),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          BoxShadow(
            color: color,
            blurRadius: size * 0.28,
            spreadRadius: size * 0.06,
          ),
        ],
      ),
    );
  }
}
