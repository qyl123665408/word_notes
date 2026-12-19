import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 首页的书页与日出标记。
class BookMark extends StatelessWidget {
  const BookMark({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CustomPaint(
      size: const Size.square(32),
      painter: _BookPainter(colors.primary, colors.brightness),
    );
  }
}

class _BookPainter extends CustomPainter {
  final Color ink;
  final Brightness brightness;
  const _BookPainter(this.ink, this.brightness);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32, size.height / 32);
    final paint = Paint();
    canvas.drawCircle(
        const Offset(16, 9),
        5.2,
        paint
          ..color = brightness == Brightness.dark
              ? const Color(0xFFFFCC86)
              : const Color(0xFFF29B4C));
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(16, 0);
      canvas.scale(side, 1);
      canvas.drawPath(
        Path()
          ..moveTo(1, 16)
          ..quadraticBezierTo(5, 10, 12, 9)
          ..lineTo(12, 21)
          ..quadraticBezierTo(5, 22, 1, 27)
          ..close(),
        paint..color = ink,
      );
      canvas.drawPath(
        Path()
          ..moveTo(15, 13)
          ..lineTo(15, 24)
          ..quadraticBezierTo(8, 24, 2, 28),
        paint
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.8,
      );
      paint.style = PaintingStyle.fill;
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BookPainter old) =>
      old.ink != ink || old.brightness != brightness;
}

/// 插画与具体词条、学习进度无关，独立缓存；左侧给文字留出安静的底色。
class LakeScene extends StatelessWidget {
  final Widget child;
  // 卡片根据持久化的 ID 选择封面，排序或重命名不改变封面。
  final int? coverIndex;
  final double textWidth;
  const LakeScene(
      {super.key, required this.child, this.coverIndex, this.textWidth = 0});

  @override
  Widget build(BuildContext context) {
    final variation = (coverIndex ?? 0) % 3;
    final night =
        Theme.of(context).brightness == Brightness.dark || variation == 2;
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _LakePainter(
                  night, coverIndex != null, variation == 1, textWidth),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _LakePainter extends CustomPainter {
  final bool night;
  final bool panoramic;
  final bool autumn;
  final double textWidth;
  const _LakePainter(this.night, this.panoramic, this.autumn, this.textWidth);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    Color tone(int day, int dusk, int dark) => Color(night
        ? dark
        : autumn
            ? dusk
            : day);
    final paper = tone(0xFFE1EFE3, 0xFFFFECD9, 0xFF193632);
    final sky = tone(0xFFB9DCD7, 0xFFFFC89E, autumn ? 0xFF403C64 : 0xFF233D59);
    final mist = tone(0xFFFFEDC9, 0xFFFFE6B9, autumn ? 0xFFCA9296 : 0xFF719B9D);
    final far = tone(0xFF9EC4B9, 0xFFE6A77D, 0xFF4D7681);
    final mid = tone(0xFF659E95, 0xFFBD7360, 0xFF305867);
    final near = tone(0xFF347971, 0xFF854B43, 0xFF1A4048);
    final pine = tone(0xFF164F49, 0xFF592F34, 0xFF0C252E);
    const ivory = Color(0xFFFFF8DF);
    final light = tone(0xFFFFAA59, 0xFFFFF5CD, 0xFFFFE6AC);
    final brush = Paint();
    void fill(Path path, Color color) =>
        canvas.drawPath(path, brush..color = color);
    void strip(Rect bounds, Color top, Color bottom) {
      canvas.drawRect(
          bounds,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [top, bottom],
            ).createShader(bounds));
    }

    void line(double x, double y, double width, double height, Color color) =>
        canvas.drawOval(
            Rect.fromLTWH(x, y, width, height), brush..color = color);

    // 近景固定在右下方。横屏增加留白，不把太阳和船拉长。
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (autumn) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.drawColor(paper, BlendMode.srcOver);
    final w = panoramic
        ? size.width
        : math.min((size.width - textWidth) * 1.6,
            math.min(size.width * .88, size.height * 4.9));
    if (w < 80) {
      canvas.restore();
      return;
    }
    final unit = size.height / 120;
    final aspect = w / 320 / unit;
    canvas.translate(size.width - w, 0);
    canvas.scale(w / 320, unit);
    strip(const Rect.fromLTWH(0, 0, 320, 82), sky, mist);
    const sun = Offset(184, 37);
    canvas.save();
    canvas.translate(sun.dx, sun.dy);
    canvas.scale(1 / aspect, 1);
    canvas.drawCircle(Offset.zero, 45, brush..color = light.withOpacity(.09));
    canvas.drawCircle(Offset.zero, 27, brush..color = light.withOpacity(.14));
    canvas.drawCircle(Offset.zero, 17, brush..color = light);
    if (night) {
      canvas.drawCircle(
          const Offset(-6, -5), 15, brush..color = Color.lerp(sky, mist, .38)!);
    }
    canvas.restore();
    if (night) {
      for (final (x, y) in [
        (86, 26),
        (117, 12),
        (132, 32),
        (149, 17),
        (218, 10),
        (236, 26),
        (275, 14),
        (296, 22)
      ]) {
        canvas.drawCircle(
            Offset(x.toDouble(), y.toDouble()), .8, brush..color = ivory);
      }
    } else {
      line(90, 23, 62, 1.6, ivory.withOpacity(.7));
      line(110, 19, 24, 1.1, ivory.withOpacity(.65));
      line(159, 41, 40, 1.5, ivory.withOpacity(.55));
      line(203, 29, 53, 1.7, ivory.withOpacity(.6));
      for (final (x, y, k) in [(129, 36, 1.0), (141, 30, .7), (150, 35, .5)]) {
        canvas.save();
        canvas.translate(x.toDouble(), y.toDouble());
        canvas.scale(k / aspect, k);
        fill(
            Path()
              ..moveTo(-6, -2)
              ..quadraticBezierTo(-2, -2, 0, 0)
              ..quadraticBezierTo(3, -4, 7, -4)
              ..quadraticBezierTo(3, -3, 0, 2)
              ..quadraticBezierTo(-2, -1, -6, -2),
            pine);
        canvas.restore();
      }
    }

    // 山的远近由坡面、留白和两条错开的林线区分。
    fill(
        Path()
          ..moveTo(0, 40)
          ..lineTo(60, 27)
          ..lineTo(91, 47)
          ..lineTo(117, 42)
          ..lineTo(145, 54)
          ..lineTo(161, 48)
          ..lineTo(181, 56)
          ..lineTo(201, 48)
          ..lineTo(218, 44)
          ..lineTo(241, 31)
          ..lineTo(250, 34)
          ..lineTo(264, 25)
          ..lineTo(278, 32)
          ..lineTo(303, 20)
          ..lineTo(320, 26)
          ..lineTo(320, 82)
          ..lineTo(0, 82),
        far);
    fill(
        Path()
          ..moveTo(149, 75)
          ..lineTo(191, 62)
          ..lineTo(212, 59)
          ..lineTo(244, 47)
          ..lineTo(260, 46)
          ..lineTo(295, 32)
          ..lineTo(320, 34)
          ..lineTo(320, 82)
          ..lineTo(149, 82),
        mid);
    fill(
        Path()
          ..moveTo(0, 41)
          ..lineTo(51, 33)
          ..lineTo(82, 44)
          ..lineTo(96, 43)
          ..lineTo(134, 59)
          ..lineTo(155, 61)
          ..lineTo(188, 76)
          ..lineTo(0, 81),
        mid);
    strip(const Rect.fromLTWH(0, 64, 320, 17), mist.withOpacity(0),
        mist.withOpacity(.55));
    strip(const Rect.fromLTWH(0, 76, 320, 44), mist, mid);

    void pineTree(double x, double y, double h, Color color) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(h / 40 / aspect, h / 40);
      fill(
          Path()
            ..moveTo(0, -40)
            ..lineTo(4, -27)
            ..lineTo(2, -28)
            ..lineTo(6, -18)
            ..lineTo(3, -19)
            ..lineTo(8, -10)
            ..lineTo(5, -11)
            ..lineTo(10, -3)
            ..lineTo(1, -5)
            ..lineTo(1, 0)
            ..lineTo(-1, 0)
            ..lineTo(-1, -5)
            ..lineTo(-10, -3)
            ..lineTo(-5, -11)
            ..lineTo(-8, -10)
            ..lineTo(-3, -19)
            ..lineTo(-6, -18)
            ..lineTo(-2, -28)
            ..lineTo(-4, -27)
            ..close(),
          color);
      canvas.restore();
    }

    fill(
        Path()
          ..moveTo(0, 46)
          ..cubicTo(70, 49, 108, 75, 151, 78)
          ..lineTo(166, 81)
          ..lineTo(0, 84),
        near);
    fill(
        Path()
          ..moveTo(203, 80)
          ..cubicTo(258, 73, 282, 48, 320, 49)
          ..lineTo(320, 85)
          ..lineTo(185, 82),
        near);
    for (var i = 0; i < 26; i++) {
      final h = 4.0 + (i * 13 % 9);
      pineTree(225 + i * 3.8, 78 - i * 1.08, h * (.4 + i / 30), near);
      pineTree(44 + i * 4, 55 + i * .98, h * (1.2 - i / 28), near);
    }
    for (var i = 0; i < 18; i++) {
      final tone = i.isEven ? ivory : light;
      line(163.0 + i * 17 % 29, 77 + i * 2.3, 5.0 + (i * 5 % 21), .9,
          tone.withOpacity(.74));
      line(32.0 + i * 71 % 250, 84.0 + i * 13 % 35, 8.0 + i * 11 % 36, .9,
          ivory.withOpacity(.43));
    }
    // 一叶帆船和水面的倒影。
    canvas.save();
    canvas.translate(212, 96);
    canvas.scale(1 / aspect, 1);
    fill(
        Path()
          ..moveTo(-11, 0)
          ..lineTo(10, 0)
          ..lineTo(6, 3)
          ..lineTo(-7, 3),
        pine);
    fill(
        Path()
          ..moveTo(-9, -1)
          ..lineTo(1, -22)
          ..lineTo(1, -1),
        ivory);
    fill(
        Path()
          ..moveTo(2, -18)
          ..lineTo(9, -1)
          ..lineTo(2, -1),
        const Color(0xFFE77940));
    line(-13, 4, 26, 1.6, pine.withOpacity(.42));
    line(-3, 7, 9, 1.3, ivory);
    canvas.restore();
    fill(
        Path()
          ..moveTo(236, 120)
          ..cubicTo(246, 101, 275, 106, 320, 75)
          ..lineTo(320, 120),
        pine);
    for (final (x, y, h) in [
      (252, 114, 16),
      (263, 112, 27),
      (271, 108, 22),
      (282, 106, 47),
      (291, 103, 30),
      (301, 98, 56),
      (313, 97, 72),
      (321, 91, 54)
    ]) {
      pineTree(x.toDouble(), y.toDouble(), h.toDouble(), pine);
    }
    if (!panoramic) {
      const bounds = Rect.fromLTWH(-2, -1, 166, 122);
      canvas.drawRect(
          bounds,
          Paint()
            ..shader = LinearGradient(
              colors: [paper, paper, paper.withOpacity(0)],
              stops: const [0, .25, 1],
            ).createShader(bounds));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LakePainter old) =>
      old.night != night ||
      old.panoramic != panoramic ||
      old.autumn != autumn ||
      old.textWidth != textWidth;
}
