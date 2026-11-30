import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/login_screen.dart';
import 'screens/mission_screen.dart';

/// 全局主题模式通知器：设置页切换深色模式时更新它，整个 App 立即重建。
final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier(ThemeMode.light);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final isDark = prefs.getBool('app_theme_mode') ?? prefs.getBool('pref_dark_mode') ?? false;
  themeModeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, mode, _) => MaterialApp(
        title: '知意喵',
        themeMode: mode,
        theme: ThemeData(
          primarySwatch: Colors.teal,
          primaryColor: const Color(0xFF6C9E8F),
          scaffoldBackgroundColor: const Color(0xFFF7F9F7),
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF6C9E8F),
            brightness: Brightness.light,
          ),
        ),
        darkTheme: ThemeData(
          primarySwatch: Colors.teal,
          scaffoldBackgroundColor: const Color(0xFF1E2422),
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF6C9E8F),
            brightness: Brightness.dark,
          ),
        ),
        home: const LoginScreen(),
        // 注册命名路由，供 pushReplacementNamed('/login') / pushNamed('/mission') 使用
        routes: {
          '/login': (_) => const LoginScreen(),
          '/mission': (_) => const MissionScreen(),
        },
        builder: EasyLoading.init(),
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
