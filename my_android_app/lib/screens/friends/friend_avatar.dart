import 'package:flutter/material.dart';

/// 通用好友头像。
/// avatar 为 http(s) 链接时用 Image.network 渲染，加载失败回退为姓名首字母；
/// 否则按 emoji / 文本渲染，避免把头像 URL 当成 emoji 显示。
class FriendAvatar extends StatelessWidget {
  final String avatar;
  final String? name;
  final double radius;
  final Color backgroundColor;
  final TextStyle? textStyle;

  const FriendAvatar({
    Key? key,
    required this.avatar,
    this.name,
    this.radius = 24,
    this.backgroundColor = Colors.grey,
    this.textStyle,
  }) : super(key: key);

  static bool _isNetworkUrl(String value) =>
      value.startsWith('http://') || value.startsWith('https://');

  String get _fallbackText {
    if (name != null && name!.isNotEmpty) {
      return name!.substring(0, 1).toUpperCase();
    }
    return '👤';
  }

  @override
  Widget build(BuildContext context) {
    final style = textStyle ?? TextStyle(fontSize: radius * 0.9);

    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      child: _isNetworkUrl(avatar)
          ? ClipOval(
              child: Image.network(
                avatar,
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
                errorBuilder: (_, __, ___) => Text(_fallbackText, style: style),
              ),
            )
          : Text(avatar.isEmpty ? '👤' : avatar, style: style),
    );
  }
}
