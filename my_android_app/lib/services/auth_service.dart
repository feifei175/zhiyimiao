import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/constants.dart';

class AuthService {
  final Dio _dio = Dio(BaseOptions(
    baseUrl: AppConstants.baseUrl,
    connectTimeout: const Duration(seconds: 30),
    receiveTimeout: const Duration(seconds: 30),
  ));

  // 检查服务器连接
  Future<bool> checkConnection() async {
    try {
      final response = await _dio.get(
        AppConstants.healthEndpoint,
        options: Options(receiveTimeout: const Duration(seconds: 5)),
      );
      return response.statusCode == 200;
    } catch (e) {
      print('服务器连接检查失败: $e');
      return false;
    }
  }

  // 登录方法
  Future<Map<String, dynamic>> login(String phone, String password) async {
    try {
      final response = await _dio.post(
        AppConstants.loginEndpoint,
        data: {
          'phone': phone,
          'password': password,
        },
      );

      if (response.statusCode == 200) {
        final data = response.data;
        // 保存登录状态
        await _saveLoginData(data, phone);
        
        return {
          'success': true,
          'message': '登录成功',
          'token': data['access_token'],
          'phone': data['phone'],
          'username': data['username'] ?? phone,
        };
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'message': '手机号或密码错误',
        };
      } else {
        return {
          'success': false,
          'message': '登录失败: ${response.statusCode}',
        };
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        return {
          'success': false,
          'message': '网络连接超时，请检查网络',
        };
      } else if (e.type == DioExceptionType.connectionError) {
        return {
          'success': false,
          'message': '无法连接到服务器，请检查网络设置',
        };
      }
      // Dio 对非 2xx 抛异常，后端自定义 handler 返回 message/error（非 detail）
      final serverMsg = e.response?.data is Map
          ? (e.response?.data['message'] ?? e.response?.data['error'] ?? e.response?.data['detail'])
          : null;
      return {
        'success': false,
        'message': serverMsg?.toString() ?? '登录失败，请检查手机号和密码',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '网络错误: $e',
      };
    }
  }

  // 注册方法
  Future<Map<String, dynamic>> register(String phone, String password, String username) async {
    try {
      final data = {
        'phone': phone,
        'password': password,
      };
      
      if (username.isNotEmpty) {
        data['username'] = username;
      }

      final response = await _dio.post(
        AppConstants.registerEndpoint,
        data: data,
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': '注册成功',
        };
      } else if (response.statusCode == 400) {
        String errorMessage = '注册失败';
        if (response.data != null && response.data['detail'] != null) {
          if (response.data['detail'] is String) {
            errorMessage = response.data['detail'];
          }
        }
        return {
          'success': false,
          'message': errorMessage,
        };
      } else {
        return {
          'success': false,
          'message': '注册失败: ${response.statusCode}',
        };
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 400) {
        final data = e.response?.data;
        final serverMsg = data is Map
            ? (data['message'] ?? data['error'] ?? data['detail'])
            : null;
        return {
          'success': false,
          'message': serverMsg?.toString() ?? '手机号已存在或格式错误',
        };
      }
      return {
        'success': false,
        'message': '注册失败: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '网络错误: $e',
      };
    }
  }

  // 验证Token
  Future<bool> verifyToken(String token) async {
    try {
      final response = await _dio.get(
        AppConstants.verifyEndpoint,
        options: Options(headers: {'Authorization': 'Bearer $token', 'X-Auth-Token': token}),
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  // 退出登录
  Future<bool> logout(String token) async {
    try {
      final response = await _dio.post(
        AppConstants.logoutEndpoint,
        options: Options(headers: {'Authorization': 'Bearer $token', 'X-Auth-Token': token}),
      );
      
      if (response.statusCode == 200) {
        await _clearLoginData();
        return true;
      }
      return false;
    } catch (e) {
      // 即使网络失败，也清除本地数据
      await _clearLoginData();
      return false;
    }
  }

  // 保存登录数据
  Future<void> _saveLoginData(Map<String, dynamic> data, String phone) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.isLoggedInKey, true);
    await prefs.setString(AppConstants.tokenKey, data['access_token'] ?? '');
    await prefs.setString(AppConstants.userPhoneKey, phone);
    await prefs.setString(
      AppConstants.usernameKey, 
      data['username'] ?? phone
    );
  }

  // 清除登录数据
  Future<void> _clearLoginData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.isLoggedInKey);
    await prefs.remove(AppConstants.tokenKey);
    await prefs.remove(AppConstants.userPhoneKey);
    await prefs.remove(AppConstants.usernameKey);
  }

  // 检查登录状态
  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.isLoggedInKey) ?? false;
  }

  // 获取存储的手机号
  static Future<String?> getStoredPhone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(AppConstants.userPhoneKey);
  }

  // 获取存储的用户名
  static Future<String?> getStoredUsername() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(AppConstants.usernameKey);
  }

  // 获取token
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(AppConstants.tokenKey);
  }

  // 清除所有数据
  static Future<void> clearAllData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }
}