import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 猫咪形象素材（透明 PNG，由插画裁切而来）。
class CatAssets {
  /// Q 版金渐层：抱着小星星、粉色肉垫的正面坐姿。
  static const String main = 'assets/images/cat/cat_main.png';
}

/// 一只 Q 版金渐层小猫（图片素材 + 情绪装饰），比手绘 Canvas 更精致。
///
/// [mood] 只影响整体姿态与飘浮装饰：开心 / 困倦 / 玩耍 / 撒娇。
/// [furColor] 为空时使用原图配色；传入颜色会用色相染色，用于展示换装效果。
class CuteCat extends StatelessWidget {
  final double size;
  final String mood;
  final Color? furColor;
  final double swing; // -1 ~ 1，轻微左右摇摆

  const CuteCat({
    Key? key,
    this.size = 140,
    this.mood = '开心',
    this.furColor,
    this.swing = 0,
  }) : super(key: key);

  double get _tilt {
    final base = mood == '困倦' ? -0.05 : (mood == '撒娇' ? 0.05 : 0.0);
    return base + swing * 0.02;
  }

  @override
  Widget build(BuildContext context) {
    Widget image = Image.asset(
      CatAssets.main,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
    if (furColor != null) {
      image = ColorFiltered(
        colorFilter: ColorFilter.mode(furColor!, BlendMode.color),
        child: image,
      );
    }

    final deco = _deco();
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Transform.rotate(angle: _tilt, child: image),
          if (deco != null) deco,
        ],
      ),
    );
  }

  Widget? _deco() {
    switch (mood) {
      case '困倦':
        return Positioned(
          right: -size * 0.02,
          top: size * 0.12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'z',
                style: TextStyle(
                  fontSize: size * 0.15,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF8FA8BF),
                  height: 0.9,
                ),
              ),
              Text(
                'z',
                style: TextStyle(
                  fontSize: size * 0.10,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFFB6C8D8),
                  height: 0.9,
                ),
              ),
            ],
          ),
        );
      case '撒娇':
        return Positioned(
          right: -size * 0.02,
          top: size * 0.10,
          child: Icon(
            Icons.favorite,
            size: size * 0.12,
            color: const Color(0xFFFF8FA8),
          ),
        );
      case '玩耍':
        return Positioned(
          left: -size * 0.02,
          top: size * 0.14,
          child: Icon(
            Icons.star_rounded,
            size: size * 0.11,
            color: const Color(0xFFFFD75E),
          ),
        );
      default:
        return null;
    }
  }
}

/// 自带动画的猫咪：呼吸、轻微摇摆、点击弹跳。
class CuteCatAvatar extends StatefulWidget {
  final double size;
  final String mood;
  final VoidCallback? onTap;
  final Color? furColor;

  const CuteCatAvatar({
    Key? key,
    this.size = 140,
    this.mood = '开心',
    this.onTap,
    this.furColor,
  }) : super(key: key);

  @override
  State<CuteCatAvatar> createState() => _CuteCatAvatarState();
}

class _CuteCatAvatarState extends State<CuteCatAvatar>
    with TickerProviderStateMixin {
  late final AnimationController _breath;
  late final AnimationController _sway;
  late final AnimationController _bounce;

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
    _sway = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
    _bounce = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _breath.dispose();
    _sway.dispose();
    _bounce.dispose();
    super.dispose();
  }

  void _handleTap() {
    _bounce.forward(from: 0);
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _handleTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: Listenable.merge([_breath, _sway, _bounce]),
        builder: (context, _) {
          final b = _bounce.value;
          final hop = b <= 0 || b >= 1 ? 0.0 : -10 * math.sin(math.pi * b);
          final bounceScale =
              b <= 0 || b >= 1 ? 1.0 : 1.0 + 0.07 * math.sin(math.pi * b);
          final breathScale = 1.0 + 0.014 * math.sin(_breath.value * math.pi);
          final swing = (_sway.value * 2 - 1) *
              (widget.mood == '玩耍' ? 1.0 : 0.45);
          return Transform.translate(
            offset: Offset(0, hop),
            child: Transform.scale(
              scale: bounceScale * breathScale,
              child: CuteCat(
                size: widget.size,
                mood: widget.mood,
                furColor: widget.furColor,
                swing: swing,
              ),
            ),
          );
        },
      ),
    );
  }
}
