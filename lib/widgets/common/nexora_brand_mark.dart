import 'package:flutter/material.dart';

/// Nexora's geometric N monogram.
class NexoraBrandMark extends StatelessWidget {
  const NexoraBrandMark({super.key, this.size = 64, this.backgroundColor});

  final double size;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .2),
      decoration: BoxDecoration(
        color: backgroundColor ?? colors.primaryContainer,
        borderRadius: BorderRadius.circular(size * .28),
      ),
      child: const CustomPaint(painter: _NexoraMarkPainter()),
    );
  }
}

class _NexoraMarkPainter extends CustomPainter {
  const _NexoraMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final markWidth = size.width * .82;
    final markHeight = size.height * .82;
    final left = (size.width - markWidth) / 2;
    final top = (size.height - markHeight) / 2;
    final points = <Offset>[
      const Offset(0, 1),
      const Offset(0, 0),
      const Offset(.235, 0),
      const Offset(.71, .69),
      const Offset(.71, 0),
      const Offset(1, 0),
      const Offset(1, 1),
      const Offset(.76, 1),
      const Offset(.29, .31),
      const Offset(.29, 1),
    ];
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final point = Offset(
        left + points[i].dx * markWidth,
        top + points[i].dy * markHeight,
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    final paint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF36CDBC), Color(0xFF577AF7)],
      ).createShader(Rect.fromLTWH(left, top, markWidth, markHeight));
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _NexoraMarkPainter oldDelegate) => false;
}
