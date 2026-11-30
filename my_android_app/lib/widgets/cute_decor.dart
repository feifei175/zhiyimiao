// lib/widgets/cute_decor.dart
// 清新可爱风格共享组件：猫耳卡片、猫爪、小猫头像、猫爪按钮、可爱空状态。
// 纯 Flutter 绘制，无新依赖，可在商城/订阅/聊天等页面复用。
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 一对小猫耳朵装饰（可放在卡片/头像/横幅顶部）。
class CatEars extends StatelessWidget {
  final Color color;
  final double size;
  final double spacing;

  const CatEars({
    super.key,
    this.color = AppColors.accent,
    this.size = 18,
    this.spacing = 30,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ear(true),
        SizedBox(width: spacing),
        _ear(false),
      ],
    );
  }

  Widget _ear(bool left) {
    return Transform.rotate(
      angle: left ? -0.5 : 0.5,
      child: CustomPaint(
        size: Size(size, size),
        painter: _TrianglePainter(color: color),
      ),
    );
  }
}

class _TrianglePainter extends CustomPainter {
  final Color color;
  _TrianglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TrianglePainter old) => old.color != color;
}

/// 一张带猫耳的柔和卡片：替代普通 Container，给卡片加"猫耳朵"记忆点。
class CatCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color color;
  final Color? earColor;
  final bool showEars;
  final double radius;
  final VoidCallback? onTap;
  final List<BoxShadow>? shadow;

  const CatCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.color = AppColors.surface,
    this.earColor,
    this.showEars = true,
    this.radius = 20,
    this.onTap,
    this.shadow,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (showEars)
            Positioned(
              top: -6,
              left: 0,
              right: 0,
              child: Center(
                child: CatEars(color: earColor ?? color.withValues(alpha: 0.55), size: 16, spacing: 34),
              ),
            ),
          Container(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(radius),
              boxShadow: shadow ?? const [
                BoxShadow(
                  color: Color(0x0A000000),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(radius),
                child: Padding(padding: padding, child: child),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 一枚猫爪印（可缩放、着色）。
class PawPrint extends StatelessWidget {
  final double size;
  final Color color;
  final double opacity;

  const PawPrint({
    super.key,
    this.size = 16,
    this.color = AppColors.accent,
    this.opacity = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: CustomPaint(
        size: Size.square(size),
        painter: _PawPainter(color: color),
      ),
    );
  }
}

class _PawPainter extends CustomPainter {
  final Color color;
  _PawPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final double s = size.width;
    // 肉垫
    canvas.drawOval(
      Rect.fromCenter(center: Offset(s * 0.5, s * 0.66), width: s * 0.52, height: s * 0.40),
      paint,
    );
    // 四趾
    final toes = [
      Offset(s * 0.20, s * 0.34),
      Offset(s * 0.40, s * 0.18),
      Offset(s * 0.62, s * 0.18),
      Offset(s * 0.82, s * 0.34),
    ];
    for (final t in toes) {
      canvas.drawOval(
        Rect.fromCenter(center: t, width: s * 0.22, height: s * 0.26),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PawPainter old) => old.color != color;
}

/// 一排猫爪轨迹（装饰性分隔线）。
class PawTrail extends StatelessWidget {
  final Color color;
  final int count;
  final double size;

  const PawTrail({
    super.key,
    this.color = AppColors.accent,
    this.count = 3,
    this.size = 12,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(count, (i) {
        return Transform.rotate(
          angle: i.isEven ? -0.2 : 0.2,
          child: PawPrint(size: size, color: color, opacity: 0.5 + 0.15 * (count - i)),
        );
      }),
    );
  }
}

/// 简笔小猫头像（圆形脸 + 尖耳 + 眼睛 + 腮红），比 Icons.pets 更有温度。
class KittenFace extends StatelessWidget {
  final double size;
  final Color furColor;
  final Color? background;
  final bool blush;
  final String? mood; // happy / sleepy / playful / cuddly

  const KittenFace({
    super.key,
    this.size = 48,
    this.furColor = const Color(0xFFFFC08A),
    this.background,
    this.blush = true,
    this.mood,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? AppColors.accentSoft,
        shape: BoxShape.circle,
      ),
      child: CustomPaint(
        painter: _KittenPainter(fur: furColor, blush: blush, mood: mood),
      ),
    );
  }
}

class _KittenPainter extends CustomPainter {
  final Color fur;
  final bool blush;
  final String? mood;

  _KittenPainter({required this.fur, required this.blush, this.mood});

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.width;
    final double c = s / 2;
    final furPaint = Paint()..color = fur;

    // 耳朵
    final ear = Path()
      ..moveTo(s * 0.22, s * 0.38)
      ..lineTo(s * 0.30, s * 0.12)
      ..lineTo(s * 0.46, s * 0.30)
      ..close();
    final ear2 = Path()
      ..moveTo(s * 0.78, s * 0.38)
      ..lineTo(s * 0.70, s * 0.12)
      ..lineTo(s * 0.54, s * 0.30)
      ..close();
    canvas.drawPath(ear, furPaint);
    canvas.drawPath(ear2, furPaint);

    // 脸
    canvas.drawCircle(Offset(c, s * 0.57), s * 0.33, furPaint);

    // 眼睛
    final eyePaint = Paint()..color = const Color(0xFF4A3B33);
    final bool sleepy = mood == 'sleepy';
    if (sleepy) {
      canvas.drawLine(
        Offset(s * 0.36, s * 0.56),
        Offset(s * 0.46, s * 0.56),
        eyePaint..strokeWidth = 2..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        Offset(s * 0.54, s * 0.56),
        Offset(s * 0.64, s * 0.56),
        eyePaint,
      );
    } else {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(s * 0.40, s * 0.55), width: s * 0.06, height: s * 0.09),
        eyePaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(s * 0.60, s * 0.55), width: s * 0.06, height: s * 0.09),
        eyePaint,
      );
    }

    // 腮红
    if (blush) {
      final blushPaint = Paint()..color = Colors.pink.withValues(alpha: 0.28);
      canvas.drawCircle(Offset(s * 0.33, s * 0.65), s * 0.06, blushPaint);
      canvas.drawCircle(Offset(s * 0.67, s * 0.65), s * 0.06, blushPaint);
    }

    // 鼻子 + 嘴
    final nosePaint = Paint()..color = const Color(0xFFFF8FA8);
    canvas.drawCircle(Offset(c, s * 0.63), s * 0.035, nosePaint);

    final mouthPaint = Paint()
      ..color = const Color(0xFF8B6F65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final mouth = Path()
      ..moveTo(c - s * 0.07, s * 0.70)
      ..quadraticBezierTo(c - s * 0.035, s * 0.75, c, s * 0.70)
      ..quadraticBezierTo(c + s * 0.035, s * 0.75, c + s * 0.07, s * 0.70);
    canvas.drawPath(mouth, mouthPaint);
  }

  @override
  bool shouldRepaint(covariant _KittenPainter old) =>
      old.fur != fur || old.blush != blush || old.mood != mood;
}

/// 猫爪形状圆形按钮（用于发送、主要操作）。
class PawButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Color color;
  final double size;
  final IconData icon;

  const PawButton({
    super.key,
    required this.onPressed,
    this.color = AppColors.primary,
    this.size = 48,
    this.icon = Icons.pets,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: const CircleBorder(),
          elevation: 2,
          padding: EdgeInsets.zero,
        ),
        child: Icon(icon, size: size * 0.42),
      ),
    );
  }
}

/// 可爱空状态：小猫 + 文案 + 可选操作按钮。
class CuteEmptyState extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String emoji;
  final VoidCallback? onAction;
  final String? actionLabel;

  const CuteEmptyState({
    super.key,
    required this.title,
    this.subtitle,
    this.emoji = '🐱',
    this.onAction,
    this.actionLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.accentSoft.withValues(alpha: 0.6),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(emoji, style: const TextStyle(fontSize: 46)),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
            const SizedBox(height: 10),
            const PawTrail(count: 3, size: 10),
            if (onAction != null) ...[
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: onAction,
                icon: const PawPrint(size: 15, color: AppColors.primary),
                label: Text(actionLabel ?? '再试一次'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
