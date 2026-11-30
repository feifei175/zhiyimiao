// lib/utils/currency.dart
import 'package:flutter/material.dart';

/// App 内唯一货币：小鱼干 🐟
///
/// 商城、任务、广场送礼、礼物打赏等所有模块统一使用这里的命名和图标。
/// 后端已把 mission_wallets.balance 与 square_users.fish_coins 打通为同一余额。
class AppCurrency {
  AppCurrency._();

  static const String name = '小鱼干';
  static const String icon = '🐟';
  static const String unit = '枚';

  /// 紧凑展示：'🐟 1,234'（超过一万显示 '🐟 1.2万'）
  static String format(num amount) => '$icon ${plain(amount)}';

  /// 文案展示：'1234 小鱼干'
  static String withName(num amount) => '${plain(amount)} $name';

  /// 纯数字，超过一万缩写为 '1.2万'
  static String plain(num amount) {
    final int value = amount.round();
    if (value >= 10000) {
      return '${(value / 10000).toStringAsFixed(1)}万';
    }
    return value.toString();
  }
}

/// 统一的货币胶囊标签，用于余额、价格、奖励等场景。
class CurrencyPill extends StatelessWidget {
  final num amount;
  final Color color;
  final TextStyle? textStyle;
  final EdgeInsetsGeometry padding;
  final String? prefix;

  const CurrencyPill({
    super.key,
    required this.amount,
    this.color = Colors.amber,
    this.textStyle,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    this.prefix,
  });

  @override
  Widget build(BuildContext context) {
    final Color border = color.withValues(alpha: 0.45);
    final Color background = color.withValues(alpha: 0.14);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Text(
        '${prefix ?? ''}${AppCurrency.format(amount)}',
        style: textStyle ??
            TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
      ),
    );
  }
}
