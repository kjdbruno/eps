import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// The app's own two-tone icons: a rounded outline, with a soft fill behind it when [filled].
enum DuoGlyph {
  home,
  feedback,
  newFeedback,
  discussions,
  surveys,
  anonymous,
  write,
  place,
  camera,
  office,
  clock,
  done,
  cancelled,
  send,
  lock,
  info,
  locate,
}

class DuoIcon extends StatelessWidget {
  const DuoIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    this.filled = false,
    this.color,
    this.fill,
  });

  final DuoGlyph glyph;
  final double size;
  final bool filled;

  /// The outline; ePS blue when filled and grey when not, unless given.
  final Color? color;

  /// The fill, when the outline is not the ePS blue.
  final Color? fill;

  static const _quiet = Color(0xFF8792A8);

  /// The soft fill: a light shade of the ePS blue.
  static const soft = Color(0xFFBDCCEC);

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _DuoPainter(
        glyph,
        color ?? (filled ? AppTheme.primary : _quiet),
        filled,
        fill ?? soft,
      ),
    );
  }
}

/// Draws on a 24 x 24 grid, scaled to the size asked for.
class _DuoPainter extends CustomPainter {
  _DuoPainter(this.glyph, this.color, this.filled, this.fill);

  final DuoGlyph glyph;
  final Color color;
  final bool filled;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final soft = Paint()..color = fill;
    final white = Paint()..color = Colors.white;

    // a closed shape: the soft fill behind, then its outline
    void body(Path path, [Paint? with_]) {
      if (filled) canvas.drawPath(path, with_ ?? soft);
      canvas.drawPath(path, line);
    }

    void dot(double x, double y, double r, [Paint? fill]) => body(
        Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r)),
        fill);

    void stroke(double x1, double y1, double x2, double y2) =>
        canvas.drawLine(Offset(x1, y1), Offset(x2, y2), line);

    switch (glyph) {
      case DuoGlyph.home:
        body(
          Path()
            ..moveTo(3.5, 10.5)
            ..lineTo(12, 3.5)
            ..lineTo(20.5, 10.5)
            ..lineTo(20.5, 18.5)
            ..quadraticBezierTo(20.5, 20.5, 18.5, 20.5)
            ..lineTo(5.5, 20.5)
            ..quadraticBezierTo(3.5, 20.5, 3.5, 18.5)
            ..close(),
        );
        body(
          Path()
            ..moveTo(9.5, 20.5)
            ..lineTo(9.5, 15.5)
            ..quadraticBezierTo(9.5, 13.5, 12, 13.5)
            ..quadraticBezierTo(14.5, 13.5, 14.5, 15.5)
            ..lineTo(14.5, 20.5),
          white,
        );
      case DuoGlyph.feedback:
        body(
          Path()
            ..moveTo(7, 4)
            ..lineTo(17, 4)
            ..arcToPoint(const Offset(21, 8), radius: const Radius.circular(4))
            ..lineTo(21, 13)
            ..arcToPoint(const Offset(17, 17), radius: const Radius.circular(4))
            ..lineTo(11.5, 17)
            ..lineTo(7, 20.5)
            ..lineTo(7, 17)
            ..arcToPoint(const Offset(3, 13), radius: const Radius.circular(4))
            ..lineTo(3, 8)
            ..arcToPoint(const Offset(7, 4), radius: const Radius.circular(4))
            ..close(),
        );
        stroke(8, 9, 16, 9);
        stroke(8, 12.5, 13, 12.5);
      case DuoGlyph.newFeedback:
        body(
          Path()
            ..moveTo(7, 3)
            ..lineTo(14.5, 3)
            ..lineTo(19.5, 8)
            ..lineTo(19.5, 19)
            ..quadraticBezierTo(19.5, 21, 17.5, 21)
            ..lineTo(6.5, 21)
            ..quadraticBezierTo(4.5, 21, 4.5, 19)
            ..lineTo(4.5, 5.5)
            ..quadraticBezierTo(4.5, 3, 7, 3)
            ..close(),
        );
        canvas.drawPath(
          Path()
            ..moveTo(14.5, 3.5)
            ..lineTo(14.5, 8)
            ..lineTo(19, 8),
          line,
        );
        stroke(12, 11, 12, 17);
        stroke(9, 14, 15, 14);
      case DuoGlyph.discussions:
        dot(9, 8.5, 3.6);
        body(
          Path()
            ..moveTo(2.8, 20)
            ..cubicTo(2.8, 12.8, 15.2, 12.8, 15.2, 20)
            ..close(),
        );
        canvas.drawPath(
          Path()
            ..moveTo(15.5, 5.6)
            ..cubicTo(19.5, 5.4, 19.5, 11.6, 15.5, 11.4)
            ..moveTo(17.8, 14.4)
            ..quadraticBezierTo(21.3, 15.6, 21.4, 19.4),
          line,
        );
      case DuoGlyph.surveys:
        body(
          Path()
            ..addRRect(
              RRect.fromLTRBR(3.5, 3.5, 20.5, 20.5, const Radius.circular(5)),
            ),
        );
        stroke(8, 16.5, 8, 12.5);
        stroke(12, 16.5, 12, 7.5);
        stroke(16, 16.5, 16, 10.5);
      case DuoGlyph.anonymous:
        body(
          Path()
            ..moveTo(2.5, 12)
            ..cubicTo(7.5, 3.8, 16.5, 3.8, 21.5, 12)
            ..cubicTo(16.5, 20.2, 7.5, 20.2, 2.5, 12)
            ..close(),
        );
        dot(12, 12, 3, white);
        stroke(4.5, 20, 19.5, 4);
      case DuoGlyph.write:
        body(
          Path()
            ..moveTo(4, 20)
            ..lineTo(5, 15.5)
            ..lineTo(15.6, 4.9)
            ..quadraticBezierTo(17, 3.5, 18.4, 4.9)
            ..lineTo(19.1, 5.6)
            ..quadraticBezierTo(20.5, 7, 19.1, 8.4)
            ..lineTo(8.5, 19)
            ..close(),
        );
        stroke(13.8, 6.8, 17.2, 10.2);
      case DuoGlyph.place:
        body(
          Path()
            ..moveTo(12, 21.5)
            ..cubicTo(7.5, 17, 5, 13.8, 5, 10)
            ..arcToPoint(const Offset(19, 10), radius: const Radius.circular(7))
            ..cubicTo(19, 13.8, 16.5, 17, 12, 21.5)
            ..close(),
        );
        dot(12, 10, 2.6, white);
      case DuoGlyph.camera:
        body(
          Path()
            ..moveTo(8.5, 6.5)
            ..lineTo(10, 4)
            ..lineTo(14, 4)
            ..lineTo(15.5, 6.5)
            ..lineTo(18.5, 6.5)
            ..quadraticBezierTo(21, 6.5, 21, 9)
            ..lineTo(21, 17.5)
            ..quadraticBezierTo(21, 20, 18.5, 20)
            ..lineTo(5.5, 20)
            ..quadraticBezierTo(3, 20, 3, 17.5)
            ..lineTo(3, 9)
            ..quadraticBezierTo(3, 6.5, 5.5, 6.5)
            ..close(),
        );
        dot(12, 13, 3.6, white);
      case DuoGlyph.office:
        body(
          Path()
            ..addRRect(
              RRect.fromLTRBR(4.5, 3, 15, 21, const Radius.circular(2)),
            ),
        );
        canvas.drawPath(
          Path()
            ..moveTo(15, 9.5)
            ..lineTo(17.5, 9.5)
            ..quadraticBezierTo(19.5, 9.5, 19.5, 11.5)
            ..lineTo(19.5, 21),
          line,
        );
        stroke(8, 7.5, 11.5, 7.5);
        stroke(8, 11.5, 11.5, 11.5);
        stroke(8, 15.5, 11.5, 15.5);
        stroke(3, 21, 21, 21);
      case DuoGlyph.clock:
        dot(12, 12, 8.8);
        stroke(12, 7.5, 12, 12);
        stroke(12, 12, 15.2, 14);
      case DuoGlyph.done:
        dot(12, 12, 8.8);
        stroke(8, 12.2, 11, 15.2);
        stroke(11, 15.2, 16.2, 9.4);
      case DuoGlyph.cancelled:
        dot(12, 12, 8.8);
        stroke(9, 9, 15, 15);
        stroke(15, 9, 9, 15);
      case DuoGlyph.send:
        body(
          Path()
            ..moveTo(3.5, 10.8)
            ..lineTo(20.5, 3.5)
            ..lineTo(13.5, 20.5)
            ..lineTo(10.8, 13.4)
            ..close(),
        );
        stroke(10.8, 13.4, 20.5, 3.5);
      case DuoGlyph.lock:
        canvas.drawPath(
          Path()
            ..moveTo(8, 10.5)
            ..lineTo(8, 8)
            ..arcToPoint(const Offset(16, 8), radius: const Radius.circular(4))
            ..lineTo(16, 10.5),
          line,
        );
        body(
          Path()
            ..addRRect(
              RRect.fromLTRBR(5, 10.5, 19, 20.5, const Radius.circular(3)),
            ),
        );
        stroke(12, 14.5, 12, 16.5);
      case DuoGlyph.info:
        dot(12, 12, 8.8);
        stroke(12, 11.5, 12, 16);
        stroke(12, 8, 12, 8.1);
      case DuoGlyph.locate:
        dot(12, 12, 6.8);
        dot(12, 12, 2.4, white);
        stroke(12, 2.5, 12, 5.2);
        stroke(12, 18.8, 12, 21.5);
        stroke(2.5, 12, 5.2, 12);
        stroke(18.8, 12, 21.5, 12);
    }
  }

  @override
  bool shouldRepaint(_DuoPainter old) =>
      old.glyph != glyph ||
      old.color != color ||
      old.filled != filled ||
      old.fill != fill;
}
