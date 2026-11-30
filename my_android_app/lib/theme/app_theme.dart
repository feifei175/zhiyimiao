// 全局设计系统：统一配色、渐变、卡片与文字风格
import 'package:flutter/material.dart';

class AppColors {
  // 主色：暖心薄荷绿 + 暖粉
  static const Color primary = Color(0xFF6C9E8F);
  static const Color primaryDark = Color(0xFF4A7A6B);
  static const Color accent = Color(0xFFF49FB1);
  static const Color accentSoft = Color(0xFFFFD6E0);

  static const Color background = Color(0xFFF7F9F7);
  static const Color surface = Colors.white;
  static const Color textPrimary = Color(0xFF2D3A35);
  static const Color textSecondary = Color(0xFF88958F);

  static const Color gold = Color(0xFFFFB74D);
  static const Color success = Color(0xFF66BB6A);

  // 语义扩展色：供好友等模块统一使用，避免各页自定义紫色/薄荷色
  static const Color primaryLight = Color(0xFFDCEFE8);
  static const Color primaryPale = Color(0xFFF0F7F4);
  static const Color accentLight = Color(0xFFFFE4EA);
  static const Color goldLight = Color(0xFFFFF3D0);
  static const Color info = Color(0xFF6FA8C7);
  static const Color infoLight = Color(0xFFE6F2F8);
  static const Color danger = Color(0xFFE57373);
  static const Color divider = Color(0xFFE8EDEA);

  // 马卡龙紫 / 淡紫主题：家园邀请模块
  static const Color macaronPurple = Color(0xFF6C63FF);
  static const Color lavenderPale = Color(0xFFF8F7FF);
  static const Color lavenderMist = Color(0xFFFFF1FF);
  static const Color lavenderText = Color(0xFF9D9BFF);

  // 粉色系：个人资料模块
  static const Color pinkAccent = Color(0xFFFF69B4);
  static const Color pinkCoral = Color(0xFFFF9A9E);
  static const Color pinkSoft = Color(0xFFFFB6C1);

  // 橙金系
  static const Color orangeAccent = Color(0xFFFF9800);
  static const Color orangePale = Color(0xFFFFF3E0);
  static const Color goldBright = Color(0xFFFFD700);

  // 蓝系
  static const Color royalBlue = Color(0xFF4169E1);
  static const Color skyBlue = Color(0xFF87CEEB);

  // 灰系：表单、占位与描边
  static const Color grayText = Color(0xFF5D5D5D);
  static const Color grayMedium = Color(0xFF888888);
  static const Color grayHint = Color(0xFFBBBBBB);
  static const Color grayOnline = Color(0xFF9E9E9E);
  static const Color grayLight = Color(0xFFCCCCCC);
  static const Color grayDark = Color(0xFF999999);
  static const Color surfaceMuted = Color(0xFFF8F8F8);
  static const Color borderMuted = Color(0xFFE8E8E8);

  // 绿系：家园模块
  static const Color greenAccent = Color(0xFF4CAF50);
  static const Color greenPale = Color(0xFFE8F5E9);
  static const Color greenSoft = Color(0xFF98FB98);
  static const Color forestDeep = Color(0xFF33584A);
  static const Color forest = Color(0xFF4E7A5E);
  static const Color sage = Color(0xFF6B8A7C);
  static const Color sagePale = Color(0xFFB9C9BE);
  static const Color greenMist = Color(0xFFE8F3E9);

  // 常用渐变
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF7CB6A4), Color(0xFF5A8F7E)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const LinearGradient warmGradient = LinearGradient(
    colors: [Color(0xFFFFD6E0), Color(0xFFFFE9C8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const LinearGradient goldGradient = LinearGradient(
    colors: [Color(0xFFFFD54F), Color(0xFFFFB74D)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// 带渐变的圆角卡片容器，供各模块复用
class GradientCard extends StatelessWidget {
  final Widget child;
  final LinearGradient gradient;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final VoidCallback? onTap;

  const GradientCard({
    Key? key,
    required this.child,
    this.gradient = AppColors.primaryGradient,
    this.padding,
    this.borderRadius = 20,
    this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(borderRadius),
          child: Padding(
            padding: padding ?? const EdgeInsets.all(20),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 模块通用 AppBar
class AppBarHelper {
  static AppBar build(String title, BuildContext context, {List<Widget>? actions}) {
    return AppBar(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      centerTitle: true,
      elevation: 0,
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      actions: actions,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
    );
  }
}
