import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';

/// The repeating diamond pattern under green headers (design tokens).
class DiamondStrip extends StatelessWidget {
  const DiamondStrip({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppDimens.diamondStripHeight,
      width: double.infinity,
      child: CustomPaint(painter: _DiamondPainter()),
    );
  }
}

class _DiamondPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AppColors.diamond;
    const diamondSize = 10.0;
    const gap = 18.0;
    var x = gap / 2;
    final y = size.height / 2;
    while (x < size.width) {
      final path = Path()
        ..moveTo(x, y - diamondSize / 2)
        ..lineTo(x + diamondSize / 2, y)
        ..lineTo(x, y + diamondSize / 2)
        ..lineTo(x - diamondSize / 2, y)
        ..close();
      canvas.drawPath(path, paint);
      x += gap;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
