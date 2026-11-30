// 测试目标：配置常量与应用启动的冒烟验证
// 运行：flutter test test/app_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_base/main.dart';
import 'package:flutter_base/utils/constants.dart';

void main() {
  group('AppConstants 配置', () {
    test('后端地址使用 http 协议且非空', () {
      expect(AppConstants.baseUrl, isNotEmpty);
      expect(AppConstants.baseUrl.startsWith('http'), isTrue);
    });

    test('本地存储键命名统一且互不冲突', () {
      final keys = <String>[
        AppConstants.tokenKey,
        AppConstants.isLoggedInKey,
        AppConstants.userPhoneKey,
        AppConstants.usernameKey,
      ];
      expect(keys.toSet().length, keys.length);
      expect(AppConstants.tokenKey, 'auth_token');
    });

    test('模块 API 前缀由 baseUrl 派生', () {
      expect(AppConstants.squareBaseUrl, '${AppConstants.baseUrl}/api/square');
      expect(AppConstants.friendBaseUrl, '${AppConstants.baseUrl}/api/friend');
      expect(AppConstants.intimateBaseUrl, '${AppConstants.baseUrl}/api/intimate');
    });
  });

  testWidgets('应用可正常启动并显示登录页', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.byType(MaterialApp), findsOneWidget);
    // 登录页应包含手机号与密码输入框
    expect(find.byType(TextFormField), findsWidgets);

    // 登录页会启动服务器连通性轮询定时器，测试结束时需排空，
    // 否则 Flutter 测试框架会报 "A Timer is still pending"。
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
  });
}
