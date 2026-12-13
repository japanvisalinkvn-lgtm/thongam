import 'package:flutter/material.dart';

import '../theme/thongam_tokens.dart';

/// Biểu tượng thương hiệu Thông Âm vẽ bằng vector hình học (2 dải sóng âm tạo hình cầu chữ T).
class ThongAmLogoMark extends StatelessWidget {
  const ThongAmLogoMark({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: ThongAmTokens.accent,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: CustomPaint(painter: _ThongAmWavePainter()),
    );
  }
}

class _ThongAmWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = ThongAmTokens.onAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.105
      ..strokeCap = StrokeCap.round;

    // Nhịp cầu sóng ngang trên cùng (chữ T)
    final bridge = Path()
      ..moveTo(size.width * 0.22, size.height * 0.34)
      ..quadraticBezierTo(
        size.width * 0.50,
        size.height * 0.20,
        size.width * 0.78,
        size.height * 0.34,
      );
    canvas.drawPath(bridge, stroke);

    // Trục sóng âm đi xuống giữa
    canvas.drawLine(
      Offset(size.width * 0.50, size.height * 0.30),
      Offset(size.width * 0.50, size.height * 0.76),
      stroke,
    );

    // Hai chấm sóng hai bên thể hiện dịch song ngữ 2 chiều
    final dot = Paint()..color = ThongAmTokens.overlayAccent;
    canvas.drawCircle(Offset(size.width * 0.28, size.height * 0.62), size.width * 0.075, dot);
    canvas.drawCircle(Offset(size.width * 0.72, size.height * 0.62), size.width * 0.075, dot);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
