// lib/screens/square/square_theme.dart
// 广场模块统一视觉规范：清新暖心系，和商城/任务页共用薄荷绿设计语言。
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class SquareStyle {
  SquareStyle._();

  // 与全局主题一致的主色板
  static const Color primary = AppColors.primary;
  static const Color primaryDark = AppColors.primaryDark;
  static const Color accent = AppColors.accent;
  static const Color accentSoft = AppColors.accentSoft;
  static const Color gold = AppColors.gold;
  static const Color success = AppColors.success;
  static const Color background = AppColors.background;
  static const Color surface = AppColors.surface;
  static const Color text = AppColors.textPrimary;
  static const Color textSub = AppColors.textSecondary;

  // 低饱和 pastel 色板：用于情绪卡、课程分类、稀有度等分类场景，
  // 替代原本高饱和的蓝/紫/橙/红/黄混搭。
  static const List<Color> pastel = [
    Color(0xFF9CC9BA), // 薄荷绿
    Color(0xFFF2B8C6), // 暖粉
    Color(0xFFF6D08A), // 奶油金
    Color(0xFFAFC9E8), // 雾蓝
    Color(0xFFC9BAE0), // 淡紫
  ];

  static Color soft(int index) => pastel[index % pastel.length];

  // 柔和语义色（替代大红/大橙）
  static const Color warning = Color(0xFFFFB74D);
  static const Color danger = Color(0xFFE88B8B);

  static const double radius = 18;
  static const double gap = 12;

  static const List<BoxShadow> shadow = [
    BoxShadow(
      color: Color(0x0A000000), // black 4%
      blurRadius: 10,
      offset: Offset(0, 3),
    ),
  ];
}

/// 统一柔和卡片：替代 elevation 2/3/4 的生硬 Material Card。
class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Gradient? gradient;
  final VoidCallback? onTap;
  final double radius;
  final bool bordered;

  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.color,
    this.gradient,
    this.onTap,
    this.radius = SquareStyle.radius,
    this.bordered = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget card = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? SquareStyle.surface) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: SquareStyle.shadow,
        border: bordered
            ? Border.all(color: SquareStyle.primary.withValues(alpha: 0.12))
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    return card;
  }
}

/// 统一的页面头部：可选插画背景 + 大标题 + 副标题 + 可选徽章。
/// 传 [image] 时用中式窗棂花卉横幅铺底，左侧加深色遮罩保证白字可读；
/// 不传则保留原薄荷绿渐变，兼容其他调用。
class SquareHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget>? actions;
  final Widget? badge;
  final bool showBack;
  final String? image;

  const SquareHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.actions,
    this.badge,
    this.showBack = false,
    this.image,
  });

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
          Row(
            children: [
              if (showBack)
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new,
                      color: Colors.white, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              actions?.isNotEmpty == true
                  ? Row(children: actions!)
                  : const SizedBox.shrink(),
            ],
          ),
          if (badge != null) ...[
            const SizedBox(height: 8),
            badge!,
          ],
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
    );

    // 没有插画时保持原薄荷绿渐变
    if (image == null) {
      return Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        padding: EdgeInsets.fromLTRB(20, showBack ? 44 : 36, 20, 22),
        child: content,
      );
    }

    // 有插画：铺底 + 左侧深色遮罩，白字清晰
    return Container(
      width: double.infinity,
      height: 176,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.primaryDark),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(image!, fit: BoxFit.cover, alignment: Alignment.center),
          // 从左到右：左侧深、右侧透明，保证标题可读又不挡住花卉
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xD9152E29), // 深青绿 ~85%
                  Color(0x99152E29),
                  Color(0x33152E29),
                  Color(0x00152E29),
                ],
                stops: [0.0, 0.42, 0.72, 1.0],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, showBack ? 44 : 32, 20, 22),
            child: content,
          ),
        ],
      ),
    );
  }
}

/// 统一标签：低饱和底色 + 主色文字，替代各种 ChoiceChip/FilterChip 的杂乱样式。
class SquareTag extends StatelessWidget {
  final String label;
  final Color? color;
  final IconData? icon;
  final double fontSize;

  const SquareTag({
    super.key,
    required this.label,
    this.color,
    this.icon,
    this.fontSize = 12,
  });

  @override
  Widget build(BuildContext context) {
    final Color c = color ?? SquareStyle.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: c),
            const SizedBox(width: 4),
          ],
          Text(label,
              style: TextStyle(
                  color: c, fontSize: fontSize, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// 统一栏目标题
class SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const SectionTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: SquareStyle.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      color: SquareStyle.text,
                      fontSize: 16,
                      fontWeight: FontWeight.bold)),
              if (subtitle != null)
                Text(subtitle!,
                    style: const TextStyle(
                        color: SquareStyle.textSub, fontSize: 12)),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}
