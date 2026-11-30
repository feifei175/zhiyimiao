import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 首页花团锦簇背景：梦幻玫瑰花海插画 + 轻微飘落花瓣动画。
/// 作为 Stack 的最底层铺满内容区，不影响上层猫咪与按钮的点击。
class FlowerGarden extends StatefulWidget {
  const FlowerGarden({Key? key}) : super(key: key);

  @override
  State<FlowerGarden> createState() => _FlowerGardenState();
}

class _FlowerGardenState extends State<FlowerGarden>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // 生成的梦幻花海插画，裁切填充整个内容区
        const Positioned.fill(
          child: Image(
            image: AssetImage('assets/images/cat/flower_sea.png'),
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
          ),
        ),
        // 上层再叠几片缓慢飘落的花瓣，增加灵动感
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) =>
              CustomPaint(painter: _PetalPainter(_controller.value)),
        ),
      ],
    );
  }
}

class _Petal {
  final double x;
  final double size;
  final double speed;
  final double phase;
  final Color color;

  const _Petal(this.x, this.size, this.speed, this.phase, this.color);
}

const List<_Petal> _kPetals = [
  _Petal(0.16, 4.2, 0.8, 0.10, Color(0xFFFFD6E0)),
  _Petal(0.36, 3.6, 1.1, 0.55, Color(0xFFFFE9B8)),
  _Petal(0.60, 4.0, 0.9, 0.28, Color(0xFFF7B7C8)),
  _Petal(0.82, 3.4, 1.2, 0.72, Color(0xFFFFFFFF)),
  _Petal(0.26, 3.0, 1.3, 0.40, Color(0xFFFFCC80)),
  _Petal(0.74, 3.2, 0.7, 0.85, Color(0xFFFFD6E0)),
];

class _PetalPainter extends CustomPainter {
  final double progress;

  const _PetalPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final unit = math.min(w, h) / 360;

    for (final petal in _kPetals) {
      final t = (progress * petal.speed + petal.phase) % 1.0;
      final dx =
          petal.x * w + math.sin(t * math.pi * 2 + petal.phase * 10) * 12 * unit;
      final dy = h * (0.08 + t * 0.92);
      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(t * 4 + petal.phase * 6);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: petal.size * unit * 2,
          height: petal.size * unit * 1.1,
        ),
        Paint()..color = petal.color.withOpacity(0.75),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _PetalPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
