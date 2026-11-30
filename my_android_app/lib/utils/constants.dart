// lib/utils/constants.dart
class AppConstants {
  static const String appName = '知意喵';

  // 后端地址：优先取编译期注入，未注入时回退到本地默认值。
  // 用法：flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
  // Android 模拟器访问宿主机用 10.0.2.2；真机用电脑局域网 IP。
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.1.7:8000',
  );
  
  // 认证相关API
  static const String loginEndpoint = '/api/login';
  static const String registerEndpoint = '/api/register';
  static const String verifyEndpoint = '/api/verify';
  static const String logoutEndpoint = '/api/logout';
  static const String healthEndpoint = '/api/health';
  
  // 用户相关API
  static const String usersEndpoint = '/api/users';
  
  // 广场模块API前缀
  static const String squareBaseUrl = '$baseUrl/api/square';
  // 在 AppConstants 类中添加
  static const String friendBaseUrl = '$baseUrl/api/friend';
  // 亲密模块API前缀
  static const String intimateBaseUrl = '$baseUrl/api/intimate';
  
  // 个人资料模块API
  static const String profileEndpoint = '/api/profile';
  static const String recentVisitorsEndpoint = '/api/visitors/recent';
  static const String todayStatsEndpoint = '/api/stats/today';
  static const String titlesEndpoint = '/api/titles';
  static const String addExperienceEndpoint = '/api/experience/add';
  static const String visitUserEndpoint = '/api/visit';
  
  // 本地存储键
  static const String tokenKey = 'auth_token';
  static const String isLoggedInKey = 'is_logged_in';
  static const String userPhoneKey = 'user_phone';
  static const String usernameKey = 'username';
  
  // 其他常量
  static const String serverStatusKey = 'server_status';
}