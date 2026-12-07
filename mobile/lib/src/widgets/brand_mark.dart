import 'package:flutter/material.dart';

import '../theme.dart';

/// Goods.ng shield-tag mark, matching the web [Logo] SVG.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 28, this.light = false});

  final double size;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ShieldPainter(light: light),
    );
  }
}

class _ShieldPainter extends CustomPainter {
  _ShieldPainter({required this.light});
  final bool light;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final shield = Path()
      ..moveTo(s * 0.5, s * 0.0625)
      ..lineTo(s * 0.125, s * 0.203)
      ..lineTo(s * 0.125, s * 0.459)
      ..cubicTo(s * 0.125, s * 0.7, s * 0.2875, s * 0.894, s * 0.5, s * 0.9375)
      ..cubicTo(s * 0.7125, s * 0.894, s * 0.875, s * 0.7, s * 0.875, s * 0.459)
      ..lineTo(s * 0.875, s * 0.203)
      ..close();

    canvas.drawPath(
      shield,
      Paint()..color = light ? Colors.white : Brand.brand700,
    );

    final check = Path()
      ..moveTo(s * 0.328, s * 0.506)
      ..lineTo(s * 0.44, s * 0.619)
      ..lineTo(s * 0.678, s * 0.381);
    canvas.drawPath(
      check,
      Paint()
        ..color = light ? Brand.brand700 : Brand.accent500
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.094
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ShieldPainter oldDelegate) =>
      oldDelegate.light != light;
}

/// Web wordmark: `Goods` + accent `.ng`.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({
    super.key,
    this.onDark = false,
    this.size = 20,
    this.showMark = true,
  });

  final bool onDark;
  final double size;
  final bool showMark;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showMark) ...[
          BrandMark(size: size * 1.4, light: onDark),
          SizedBox(width: size * 0.3),
        ],
        RichText(
          text: TextSpan(
            style: TextStyle(
              fontSize: size,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: onDark ? Colors.white : Brand.ink,
              fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
            ),
            children: [
              const TextSpan(text: 'Goods'),
              TextSpan(
                text: '.ng',
                style: TextStyle(
                  color: onDark ? Brand.accent400 : Brand.brand700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
