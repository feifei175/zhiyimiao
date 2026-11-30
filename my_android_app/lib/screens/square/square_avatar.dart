import 'package:flutter/material.dart';

/// 广场通用头像：avatar 为 http(s) 链接时用 Image.network 渲染（失败回退首字母），
/// 否则按 emoji 文本渲染，避免把头像 URL 当成 emoji 显示在圆圈里。
class SquareAvatar extends StatelessWidget {
  final String? avatar;
  final String? name;
  final double radius;
  final Color backgroundColor;

  const SquareAvatar({
    Key? key,
    this.avatar,
    this.name,
    this.radius = 20,
    this.backgroundColor = const Color(0xFFE8F5F0),
  }) : super(key: key);

  static bool _isUrl(String v) =>
      v.startsWith('http://') || v.startsWith('https://');

  String get _fallback {
    if (name != null && name!.isNotEmpty) return name!.substring(0, 1).toUpperCase();
    return '👤';
  }

  @override
  Widget build(BuildContext context) {
    final value = avatar ?? '';
    final style = TextStyle(fontSize: radius * 0.9);
    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      child: _isUrl(value)
          ? ClipOval(
              child: Image.network(
                value,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return Center(
                    child: SizedBox(
                      width: radius * 0.7,
                      height: radius * 0.7,
                      child: CircularProgressIndicator(strokeWidth: 1.5),
                    ),
                  );
                },
                errorBuilder: (_, __, ___) => Text(_fallback, style: style),
              ),
            )
          : Text(value.isEmpty ? '👤' : value, style: style),
    );
  }
}
