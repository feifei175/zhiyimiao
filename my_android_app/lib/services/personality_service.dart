// lib/services/personality_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/constants.dart';

class PersonalityService {
  static const String _baseUrl = AppConstants.baseUrl;
  
  // 获取个人资料
  static Future<Map<String, dynamic>> getProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(AppConstants.tokenKey);
      
      if (token == null || token.isEmpty) {
        return {
          'success': false, 
          'message': '用户未登录',
          'shouldLogout': true
        };
      }
      
      // 构建URL
      final url = Uri.parse('$_baseUrl${AppConstants.profileEndpoint}');
      print('获取个人资料 URL: $url');
      
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
          'X-Auth-Token': token,
        },
      );
      
      print('个人资料响应状态码: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        final responseData = jsonDecode(utf8.decode(response.bodyBytes));
        print('个人资料数据: $responseData');
        
        // API返回的数据结构需要适配
        return {
          'success': true,
          'data': {
            'nickname': responseData['nickname'] ?? '用户',
            'title': responseData['title'] ?? '萌新',
            'cat_name': responseData['cat_name'] ?? '未设置',
            'cat_nickname': responseData['cat_nickname'] ?? '未设置',
            'level': responseData['level'] ?? 1,
            'experience': responseData['experience'] ?? 0,
            'theme_color': responseData['theme_color'] ?? '#FF69B4',
          }
        };
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'message': '登录已过期，请重新登录',
          'shouldLogout': true,
          'statusCode': 401
        };
      } else {
        final errorBody = utf8.decode(response.bodyBytes);
        print('获取个人资料失败: ${response.statusCode}, $errorBody');
        return {
          'success': false,
          'message': '获取个人资料失败: ${response.statusCode}',
          'error': errorBody,
          'statusCode': response.statusCode
        };
      }
    } catch (e) {
      print('获取个人资料异常: $e');
      return {
        'success': false,
        'message': '网络连接失败: $e'
      };
    }
  }
  
  // 更新个人资料
  static Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> profileData) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(AppConstants.tokenKey);
      
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': '用户未登录'};
      }
      
      final url = Uri.parse('$_baseUrl${AppConstants.profileEndpoint}');
      
      print('更新个人资料 URL: $url');
      print('更新数据: $profileData');
      
      final response = await http.put(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
          'X-Auth-Token': token,
        },
        body: jsonEncode(profileData),
      );
      
      print('更新个人资料响应状态码: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        final responseData = jsonDecode(utf8.decode(response.bodyBytes));
        return {
          'success': true,
          'data': responseData
        };
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'message': '登录已过期，请重新登录',
          'shouldLogout': true
        };
      } else {
        final errorBody = utf8.decode(response.bodyBytes);
        return {
          'success': false,
          'message': '更新个人资料失败',
          'error': errorBody
        };
      }
    } catch (e) {
      print('更新个人资料异常: $e');
      return {
        'success': false,
        'message': '网络连接失败: $e'
      };
    }
  }
  
  // 获取最近访客
  static Future<Map<String, dynamic>> getRecentVisitors(int limit) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(AppConstants.tokenKey);
      
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': '用户未登录'};
      }
      
      final url = Uri.parse('$_baseUrl${AppConstants.recentVisitorsEndpoint}?limit=$limit');
      print('获取最近访客 URL: $url');
      
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
          'X-Auth-Token': token,
        },
      );
      
      print('获取最近访客状态码: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        final responseData = jsonDecode(utf8.decode(response.bodyBytes));
        print('访客数据: $responseData');
        return {
          'success': true,
          'data': responseData
        };
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'message': '登录已过期，请重新登录',
          'shouldLogout': true
        };
      } else {
        final errorBody = utf8.decode(response.bodyBytes);
        print('获取访客列表失败: ${response.statusCode}, $errorBody');
        return {
          'success': false,
          'message': '获取访客列表失败',
          'error': errorBody
        };
      }
    } catch (e) {
      print('获取最近访客异常: $e');
      return {
        'success': false,
        'message': '网络连接失败: $e'
      };
    }
  }
  
  // 获取今日统计
  static Future<Map<String, dynamic>> getTodayStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(AppConstants.tokenKey);
      
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': '用户未登录'};
      }
      
      final url = Uri.parse('$_baseUrl${AppConstants.todayStatsEndpoint}');
      print('获取今日统计 URL: $url');
      
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
          'X-Auth-Token': token,
        },
      );
      
      print('今日统计状态码: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        final responseData = jsonDecode(utf8.decode(response.bodyBytes));
        print('今日统计数据: $responseData');
        
        // 适配API返回的数据结构
        return {
          'success': true,
          'data': {
            'total_visitors': responseData['total_visitors'] ?? 0,
            'new_visitors': responseData['new_visitors'] ?? 0,
            'level': responseData['level'] ?? 1,
            'experience': responseData['experience'] ?? 0,
            // 添加其他需要的统计字段
          }
        };
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'message': '登录已过期，请重新登录',
          'shouldLogout': true
        };
      } else {
        final errorBody = utf8.decode(response.bodyBytes);
        print('获取统计数据失败: ${response.statusCode}, $errorBody');
        return {
          'success': false,
          'message': '获取统计数据失败',
          'error': errorBody
        };
      }
    } catch (e) {
      print('获取今日统计异常: $e');
      return {
        'success': false,
        'message': '网络连接失败: $e'
      };
    }
  }
  
  // 获取称号列表
  static Future<Map<String, dynamic>> getTitles() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(AppConstants.tokenKey);
      
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': '用户未登录'};
      }
      
      final url = Uri.parse('$_baseUrl${AppConstants.titlesEndpoint}');
      print('获取称号列表 URL: $url');
      
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
          'X-Auth-Token': token,
        },
      );
      
      print('称号列表状态码: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        final responseData = jsonDecode(utf8.decode(response.bodyBytes));
        print('称号列表数据: $responseData');
        
        // 适配API返回的数据结构
        // 根据API文档，返回的应该是TitlesResponse对象
        return {
          'success': true,
          'data': {
            'titles': responseData['titles'] ?? ['萌新'],  // 称号列表
            'current_title': responseData['current_title'] ?? '萌新',  // 当前称号
            'unlock_conditions': responseData['unlock_conditions'] ?? {},  // 解锁条件
          }
        };
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'message': '登录已过期，请重新登录',
          'shouldLogout': true
        };
      } else {
        final errorBody = utf8.decode(response.bodyBytes);
        print('获取称号列表失败: ${response.statusCode}, $errorBody');
        
        // 如果API失败，返回默认值
        return {
          'success': false,
          'data': {
            'titles': ['萌新'],
            'current_title': '萌新',
            'unlock_conditions': {},
          },
          'message': '获取称号列表失败，使用默认值'
        };
      }
    } catch (e) {
      print('获取称号列表异常: $e');
      // 出错时返回默认值
      return {
        'success': false,
        'data': {
          'titles': ['萌新'],
          'current_title': '萌新',
          'unlock_conditions': {},
        },
        'message': '网络连接失败，使用默认称号'
      };
    }
  }
  
  // 增加经验值
  static Future<Map<String, dynamic>> addExperience(int amount) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(AppConstants.tokenKey);
      
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': '用户未登录'};
      }
      
      final url = Uri.parse('$_baseUrl${AppConstants.addExperienceEndpoint}?amount=$amount');
      
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
          'X-Auth-Token': token,
        },
      );
      
      if (response.statusCode == 200) {
        final responseData = jsonDecode(utf8.decode(response.bodyBytes));
        return {
          'success': true,
          'data': responseData
        };
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'message': '登录已过期，请重新登录',
          'shouldLogout': true
        };
      } else {
        return {
          'success': false,
          'message': '增加经验失败',
          'statusCode': response.statusCode
        };
      }
    } catch (e) {
      print('增加经验异常: $e');
      return {
        'success': false,
        'message': '网络连接失败: $e'
      };
    }
  }
  
  // 访问用户
  static Future<Map<String, dynamic>> visitUser(int userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(AppConstants.tokenKey);
      
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': '用户未登录'};
      }
      
      final url = Uri.parse('$_baseUrl${AppConstants.visitUserEndpoint}/$userId');
      
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
          'X-Auth-Token': token,
        },
      );
      
      if (response.statusCode == 200) {
        final responseData = jsonDecode(utf8.decode(response.bodyBytes));
        return {
          'success': true,
          'data': responseData
        };
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'message': '登录已过期，请重新登录',
          'shouldLogout': true
        };
      } else {
        return {
          'success': false,
          'message': '访问失败',
          'statusCode': response.statusCode
        };
      }
    } catch (e) {
      print('访问用户异常: $e');
      return {
        'success': false,
        'message': '网络连接失败: $e'
      };
    }
  }
}