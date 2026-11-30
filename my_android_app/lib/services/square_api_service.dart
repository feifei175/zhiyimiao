// lib/services/square_api_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import './auth_service.dart';
import '../utils/constants.dart';

class SquareApiService {
  // 使用AppConstants中的baseUrl
  static const String baseUrl = AppConstants.baseUrl;
  static const String squareBaseUrl = "$baseUrl/api/square";
  
  // 检查服务器连接
  static Future<bool> checkConnection() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/health'),
      ).timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('服务器连接检查失败: $e');
      return false;
    }
  }
  
  // 解码响应体：后端 FastAPI 保证返回 UTF-8，直接解码即可。
  // 仅在极端情况（非 UTF-8 字节）下回退 latin1；
  // 不再做启发式乱码猜测，避免把含 æ/å/ç 等合法字符的正常文本误判破坏。
  static String _decodeResponseBody(List<int> bodyBytes) {
    try {
      return utf8.decode(bodyBytes);
    } catch (_) {
      return latin1.decode(bodyBytes, allowInvalid: true);
    }
  }

  // 通用请求方法（认证 token 走请求头 Authorization / X-Auth-Token），返回dynamic类型
  static Future<dynamic> _request(
    String method,
    String endpoint,
    Map<String, dynamic>? data, {
    int maxRetries = 2,
  }) async {
    int retryCount = 0;
    
    while (retryCount < maxRetries) {
      try {
        // 获取token（使用您现有的AuthService）
        final token = await AuthService.getToken();
        
        if (token == null || token.isEmpty) {
          debugPrint('错误: Token为空，用户未登录');
          throw Exception('用户未登录，请重新登录');
        }
        
        // URL 不再拼接 token，统一走请求头
        final uri = Uri.parse('$squareBaseUrl$endpoint');

        debugPrint('广场API请求: $method $uri');

        // 构建请求头（含认证）
        final headers = {
          'Content-Type': 'application/json; charset=utf-8',
          'Accept': 'application/json; charset=utf-8',
          'Accept-Charset': 'utf-8',
          'Authorization': 'Bearer $token',
          'X-Auth-Token': token,
        };
        
        http.Response response;
        final startTime = DateTime.now();
        
        switch (method.toUpperCase()) {
          case 'GET':
            response = await http.get(
              uri,
              headers: headers,
            ).timeout(const Duration(seconds: 30));
            break;
          case 'POST':
            response = await http.post(
              uri,
              headers: headers,
              body: jsonEncode(data ?? {}),
            ).timeout(const Duration(seconds: 30));
            break;
          case 'PUT':
            response = await http.put(
              uri,
              headers: headers,
              body: jsonEncode(data ?? {}),
            ).timeout(const Duration(seconds: 30));
            break;
          case 'DELETE':
            response = await http.delete(
              uri,
              headers: headers,
            ).timeout(const Duration(seconds: 30));
            break;
          default:
            throw Exception('不支持的HTTP方法: $method');
        }
        
        final endTime = DateTime.now();
        final duration = endTime.difference(startTime);
        
        debugPrint('广场API响应 [${duration.inMilliseconds}ms]: ${response.statusCode}');
        
        // 使用辅助方法解码响应体
        final responseBody = _decodeResponseBody(response.bodyBytes);
        
        // 打印解码后的响应（限制长度）
        final previewLength = responseBody.length > 300 ? 300 : responseBody.length;
        debugPrint('响应体前$previewLength字符: ${responseBody.substring(0, previewLength)}${responseBody.length > 300 ? '...' : ''}');
        
        if (response.statusCode >= 200 && response.statusCode < 300) {
          if (responseBody.isNotEmpty && responseBody.trim().isNotEmpty) {
            try {
              final decoded = jsonDecode(responseBody);
              return decoded;
            } catch (e) {
              debugPrint('JSON解析失败: $e');
              debugPrint('原始响应字符串: $responseBody');
              
              debugPrint('JSON解析失败，返回默认结构');
              return _getDefaultResponseForEndpoint(endpoint);
            }
          } else {
            return _getDefaultResponseForEndpoint(endpoint);
          }
        } else if (response.statusCode == 401) {
          // 认证失败
          throw Exception('认证失效，请重新登录');
        } else if (response.statusCode == 404) {
          throw Exception('资源不存在: $endpoint');
        } else if (response.statusCode >= 500) {
          debugPrint('服务器500错误详情: $responseBody');
          throw Exception('服务器内部错误，请稍后重试');
        } else {
          // 尝试解析错误信息
          try {
            final errorData = jsonDecode(responseBody);
            final errorMessage = errorData['detail'] ?? 
                                errorData['message'] ?? 
                                errorData['error'] ??
                                '请求失败: ${response.statusCode}';
            throw Exception(errorMessage);
          } catch (e) {
            throw Exception('请求失败: ${response.statusCode} ${response.reasonPhrase}');
          }
        }
      } catch (e) {
        // 写操作（POST/PUT/DELETE）失败必须抛给调用方，
        // 绝不能返回默认空结构让 UI 误判为"成功"并修改本地数据。
        if (method.toUpperCase() != 'GET') {
          rethrow;
        }
        // 认证失效/未登录直接抛，由外层 UI 引导重新登录
        if (e.toString().contains('认证失效') || e.toString().contains('用户未登录')) {
          rethrow;
        }
        retryCount++;
        debugPrint('广场GET请求错误，第$retryCount次重试: $e');
        if (retryCount >= maxRetries) {
          debugPrint('GET重试耗尽，抛出网络异常（不再返回假数据）');
          throw Exception('网络异常，加载失败');
        }
        await Future.delayed(Duration(seconds: retryCount));
      }
    }

    // 理论上不可达（重试耗尽已在上面抛出），保留兜底以避免静默返回假数据。
    throw Exception('网络异常，加载失败');
  }
  
  // 根据端点返回默认响应结构
  static dynamic _getDefaultResponseForEndpoint(String endpoint) {
    debugPrint('为端点返回默认响应: $endpoint');
    
    // 对于返回列表的端点
    if (endpoint.contains('/notifications') || 
        endpoint.contains('/stories') ||
        endpoint.contains('/posts') ||
        endpoint.contains('/lessons') ||
        endpoint.contains('/series') ||
        endpoint.contains('/emotion-cards') ||
        endpoint.contains('/inspirations') ||
        endpoint.contains('/comments')) {
      return [];
    }
    
    // 对于返回分页对象的端点
    if (endpoint.contains('?page=') || endpoint.contains('page_size=')) {
      final uri = Uri.parse(endpoint);
      final page = int.tryParse(uri.queryParameters['page'] ?? '1') ?? 1;
      final pageSize = int.tryParse(uri.queryParameters['page_size'] ?? '20') ?? 20;
      
      return {
        'items': [],
        'total': 0,
        'page': page,
        'page_size': pageSize,
        'total_pages': 0,
      };
    }
    
    // 用户身份（/me）与统计（/stats）绝不能返回伪造数据。
    // 这两类端点只在成功响应的异常分支走到这里，返回空对象由调用方识别并报错。
    // 默认返回空对象
    return {};
  }
  
  // ============== 辅助函数 ==============
  
  // 解析响应为列表
  static List<dynamic> _parseResponseToList(dynamic response) {
    if (response == null) return [];
    
    if (response is List) {
      return response;
    } else if (response is Map<String, dynamic>) {
      if (response.containsKey('items')) {
        final items = response['items'];
        if (items is List) {
          return items;
        } else {
          return [];
        }
      }
      // 如果没有items字段，尝试其他常见字段
      if (response.containsKey('data')) {
        final data = response['data'];
        if (data is List) {
          return data;
        } else {
          return [];
        }
      }
      if (response.containsKey('list')) {
        final list = response['list'];
        if (list is List) {
          return list;
        } else {
          return [];
        }
      }
    } else if (response is String) {
      try {
        final parsed = jsonDecode(response);
        if (parsed is List) return parsed;
        if (parsed is Map<String, dynamic>) {
          return _parseResponseToList(parsed);
        }
      } catch (e) {
        debugPrint('解析字符串响应失败: $e');
        return [];
      }
    }
    return [];
  }
  
  // 解析响应为Map
  static Map<String, dynamic> _parseResponseToMap(dynamic response) {
    if (response == null) return {};
    
    if (response is Map<String, dynamic>) {
      return response;
    } else if (response is String) {
      try {
        final parsed = jsonDecode(response);
        if (parsed is Map<String, dynamic>) return parsed;
      } catch (e) {
        debugPrint('解析字符串响应失败: $e');
      }
    } else if (response is List && response.isNotEmpty) {
      // 如果是列表，返回第一个元素
      final firstItem = response.first;
      if (firstItem is Map<String, dynamic>) {
        return firstItem;
      }
    }
    return {};
  }
  
  static int min(int a, int b) => a < b ? a : b;
  
  // ============== 广场模块API ==============
  
  // 获取30秒课堂
  static Future<List<Map<String, dynamic>>> getQuickLessons({String? category}) async {
    try {
      String endpoint = '/capsule/lessons';
      if (category != null && category.isNotEmpty) {
        endpoint += '?category=$category';
      }
      final response = await _request('GET', endpoint, null);
      final List<dynamic> list = _parseResponseToList(response);
      
      // 安全转换为Map列表
      final List<Map<String, dynamic>> result = [];
      for (var item in list) {
        if (item is Map<String, dynamic>) {
          result.add(item);
        }
      }
      return result;
    } catch (e) {
      debugPrint('获取30秒课堂详细错误: $e');
      return []; // 返回空列表而不是抛出异常
    }
  }
  
  // 创建30秒课堂
  static Future<Map<String, dynamic>> createQuickLesson(Map<String, dynamic> data) async {
    try {
      final response = await _request('POST', '/capsule/lessons', data);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('创建30秒课堂详细错误: $e');
      throw Exception('创建30秒课堂失败: $e');
    }
  }
  
  // 完成学习（后端把 duration 定义为 Query 参数，不能放 body，否则被静默忽略为默认30）
  static Future<Map<String, dynamic>> completeLesson(int lessonId, int duration) async {
    try {
      final response = await _request(
        'POST', '/capsule/lessons/$lessonId/complete?duration=$duration', null);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('完成学习详细错误: $e');
      throw Exception('完成学习失败: $e');
    }
  }
  
  // 获取情绪词卡
  static Future<List<Map<String, dynamic>>> getEmotionCards() async {
    try {
      final response = await _request('GET', '/capsule/emotion-cards', null);
      final List<dynamic> list = _parseResponseToList(response);
      
      // 安全转换为Map列表
      final List<Map<String, dynamic>> result = [];
      for (var item in list) {
        if (item is Map<String, dynamic>) {
          result.add(item);
        }
      }
      return result;
    } catch (e) {
      debugPrint('获取情绪词卡详细错误: $e');
      return [];
    }
  }
  
  // 获取喵鸡汤
  static Future<List<Map<String, dynamic>>> getCatInspirations({String? category}) async {
    try {
      String endpoint = '/capsule/inspirations';
      if (category != null && category.isNotEmpty) {
        endpoint += '?category=$category';
      }
      final response = await _request('GET', endpoint, null);
      final List<dynamic> list = _parseResponseToList(response);
      
      // 安全转换为Map列表
      final List<Map<String, dynamic>> result = [];
      for (var item in list) {
        if (item is Map<String, dynamic>) {
          result.add(item);
        }
      }
      return result;
    } catch (e) {
      debugPrint('获取喵鸡汤详细错误: $e');
      return [];
    }
  }
  
  // ============== 成长花园相关API ==============
  
  // 获取课程系列
  static Future<List<Map<String, dynamic>>> getCourseSeries() async {
    try {
      final response = await _request('GET', '/garden/series', null);
      final List<dynamic> list = _parseResponseToList(response);
      
      // 安全转换为Map列表
      final List<Map<String, dynamic>> result = [];
      for (var item in list) {
        if (item is Map<String, dynamic>) {
          result.add(item);
        }
      }
      return result;
    } catch (e) {
      debugPrint('获取课程系列详细错误: $e');
      return []; // 返回空列表而不是抛出异常
    }
  }
  
  // 获取系列课程
  static Future<List<Map<String, dynamic>>> getCoursesBySeries(int seriesId) async {
    try {
      final response = await _request('GET', '/garden/series/$seriesId/courses', null);
      final List<dynamic> list = _parseResponseToList(response);
      
      // 安全转换为Map列表
      final List<Map<String, dynamic>> result = [];
      for (var item in list) {
        if (item is Map<String, dynamic>) {
          result.add(item);
        }
      }
      return result;
    } catch (e) {
      debugPrint('获取系列课程详细错误: $e');
      return [];
    }
  }
  
  // 课程学习写请求（token 走请求头，失败时抛出真实异常）
  static Future<Map<String, dynamic>> _gardenWriteRequest(
    String method,
    String endpoint,
    Map<String, dynamic> data,
  ) async {
    final token = await AuthService.getToken();
    if (token == null || token.isEmpty) {
      throw Exception('用户未登录，请重新登录');
    }

    final uri = Uri.parse('$squareBaseUrl$endpoint');
    final headers = {
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json; charset=utf-8',
      'Authorization': 'Bearer $token',
      'X-Auth-Token': token,
    };

    late final http.Response response;
    if (method.toUpperCase() == 'POST') {
      response = await http.post(
        uri,
        headers: headers,
        body: jsonEncode(data),
      ).timeout(const Duration(seconds: 30));
    } else {
      response = await http.put(
        uri,
        headers: headers,
        body: jsonEncode(data),
      ).timeout(const Duration(seconds: 30));
    }

    final responseBody = _decodeResponseBody(response.bodyBytes);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String message = '请求失败（${response.statusCode}）';
      try {
        final errorData = jsonDecode(responseBody);
        if (errorData is Map) {
          message = (errorData['detail'] ??
                  errorData['message'] ??
                  errorData['error'] ??
                  message)
              .toString();
        }
      } catch (_) {
        // 响应体不是 JSON 时保留默认错误信息
      }
      throw Exception(message);
    }

    if (responseBody.trim().isEmpty) return <String, dynamic>{};
    try {
      return _parseResponseToMap(jsonDecode(responseBody));
    } catch (_) {
      // 成功但响应不是合法 JSON 时按空数据处理，由调用方决定是否可继续
      return <String, dynamic>{};
    }
  }

  // 开始学习课程
  static Future<Map<String, dynamic>> startCourse(int courseId) async {
    try {
      final data = await _gardenWriteRequest(
        'POST',
        '/garden/courses/$courseId/start',
        {},
      );
      return {'success': true, 'data': data};
    } catch (e) {
      debugPrint('开始学习课程详细错误: $e');
      return {
        'success': false,
        'data': <String, dynamic>{},
        'message': e.toString().replaceFirst('Exception: ', ''),
      };
    }
  }

  // 更新课程学习进度
  static Future<Map<String, dynamic>> updateCourseProgress(
    int progressId,
    int progressPercentage, {
    int? quizScore,
  }) async {
    try {
      final data = <String, dynamic>{
        'progress_percentage': progressPercentage,
        if (quizScore != null) 'quiz_score': quizScore,
      };
      final result = await _gardenWriteRequest(
        'PUT',
        '/garden/progress/$progressId',
        data,
      );
      return {'success': true, 'data': result};
    } catch (e) {
      debugPrint('更新课程进度详细错误: $e');
      return {
        'success': false,
        'data': <String, dynamic>{},
        'message': e.toString().replaceFirst('Exception: ', ''),
      };
    }
  }

  // 获取用户统计
  static Future<Map<String, dynamic>> getUserStats() async {
    try {
      final response = await _request('GET', '/garden/stats', null);
      final stats = _parseResponseToMap(response);
      // 空响应视为加载失败，绝不返回全 0 的假统计。
      if (stats.isEmpty) {
        throw Exception('网络异常，加载失败');
      }

      // 后端没有 level/level_progress 等字段，用真实数据（已完成课程数）推导等级，
      // 不再硬编码"新手 0%"造成假数据。
      final completed = stats['courses_completed'] ?? 0;
      final completedInt = completed is num ? completed.toInt() : int.tryParse('$completed') ?? 0;
      final levelName = completedInt >= 30 ? '大师' : completedInt >= 15 ? '中级' : '新手';
      final nextName = completedInt >= 30 ? '大师' : completedInt >= 15 ? '大师' : '中级';
      final threshold = completedInt >= 30 ? 60 : completedInt >= 15 ? 30 : 15;
      final lowerBound = completedInt >= 30 ? 30 : completedInt >= 15 ? 15 : 0;
      final levelProgress = threshold > lowerBound
          ? ((completedInt - lowerBound) / (threshold - lowerBound)).clamp(0.0, 1.0)
          : 1.0;

      return {
        'total_study_time': stats['total_study_time'] ?? 0,
        'courses_completed': completedInt,
        'current_streak': stats['current_streak'] ?? 0,
        'total_rewards': stats['total_rewards'] ?? 0,
        'weekly_goal': stats['weekly_goal'] ?? 5,
        'weekly_progress': stats['weekly_progress'] ?? 0,
        'progress_percentage': stats['progress_percentage'] ?? 0.0,
        'level': levelName,
        'level_progress': levelProgress,
        'next_level': nextName,
        'next_level_threshold': threshold,
      };
    } catch (e) {
      debugPrint('获取用户统计详细错误: $e');
      // UI 调用方有 try-catch，抛异常让其展示错误态，不再返回全 0 假统计。
      rethrow;
    }
  }
  
  // ============== 装扮奖励相关API ==============

  // 获取奖励列表（后端 GET /garden/rewards 直接返回数组，会标记 is_unlocked）
  static Future<List<Map<String, dynamic>>> getRewards() async {
    try {
      final response = await _request('GET', '/garden/rewards', null);
      final List<dynamic> list = _parseResponseToList(response);

      final List<Map<String, dynamic>> result = [];
      for (var item in list) {
        if (item is Map<String, dynamic>) {
          result.add(item);
        }
      }
      return result;
    } catch (e) {
      debugPrint('获取奖励列表详细错误: $e');
      return [];
    }
  }

  // 解锁奖励（后端 POST /garden/rewards/{id}/unlock）
  static Future<Map<String, dynamic>> unlockReward(int rewardId) async {
    try {
      final response = await _request(
        'POST',
        '/garden/rewards/$rewardId/unlock',
        {},
      );
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('解锁奖励详细错误: $e');
      throw Exception('解锁奖励失败: $e');
    }
  }

  // ============== 共鸣广场相关API ==============

  // 获取帖子列表
  static Future<Map<String, dynamic>> getPosts({
    String? category,
    String? keyword,
    String? tags,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      String endpoint = '/posts?page=$page&page_size=$pageSize';
      if (category != null && category.isNotEmpty) endpoint += '&category=$category';
      if (keyword != null && keyword.isNotEmpty) endpoint += '&keyword=$keyword';
      if (tags != null && tags.isNotEmpty) endpoint += '&tags=$tags';
      
      final response = await _request('GET', endpoint, null);
      final data = _parseResponseToMap(response);
      
      // 确保返回格式一致
      final List<dynamic> items = data['items'] is List ? data['items']! : [];
      
      return {
        'items': items,
        'total': data['total'] ?? 0,
        'page': data['page'] ?? page,
        'page_size': data['page_size'] ?? pageSize,
        'total_pages': data['total_pages'] ?? 1,
      };
    } catch (e) {
      debugPrint('获取帖子列表详细错误: $e');
      return {
        'items': [],
        'total': 0,
        'page': page,
        'page_size': pageSize,
        'total_pages': 0,
      };
    }
  }
  
  // 创建帖子
  static Future<Map<String, dynamic>> createPost(Map<String, dynamic> data) async {
    try {
      final response = await _request('POST', '/posts', data);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('创建帖子详细错误: $e');
      throw Exception('创建帖子失败: $e');
    }
  }
  
  // 获取帖子详情
  static Future<Map<String, dynamic>> getPostDetail(int postId) async {
    try {
      final response = await _request('GET', '/posts/$postId', null);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('获取帖子详情详细错误: $e');
      throw Exception('获取帖子详情失败: $e');
    }
  }
  
  // 点赞/取消点赞
  static Future<Map<String, dynamic>> toggleLikePost(int postId) async {
    try {
      final response = await _request('POST', '/posts/$postId/like', null);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('点赞操作详细错误: $e');
      throw Exception('点赞操作失败: $e');
    }
  }
  
  // 收藏/取消收藏（胶囊课程、喵鸡汤灵感等）
  // 注意：不能用 toggleLikePost 代替——那是帖子点赞接口，会污染无关帖子的点赞数。
  static Future<Map<String, dynamic>> toggleFavorite(String itemType, int itemId) async {
    try {
      final response = await _request('POST', '/capsule/favorites/$itemType/$itemId', null);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('收藏操作详细错误: $e');
      throw Exception('收藏操作失败: $e');
    }
  }

  // ============== 评论相关API ==============
  
  // 获取帖子评论
  static Future<Map<String, dynamic>> getPostComments(
    int postId, {
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final endpoint = '/posts/$postId/comments?page=$page&page_size=$pageSize';
      final response = await _request('GET', endpoint, null);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('获取帖子评论详细错误: $e');
      return {
        'items': [],
        'total': 0,
        'page': page,
        'page_size': pageSize,
        'total_pages': 0,
      };
    }
  }
  
  // 添加帖子评论
  static Future<Map<String, dynamic>> addPostComment(
    int postId,
    String content,
  ) async {
    try {
      final data = {'content': content};
      final response = await _request('POST', '/posts/$postId/comments', data);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('添加帖子评论详细错误: $e');
      throw Exception('添加评论失败: $e');
    }
  }
  
  // ============== 礼物相关API ==============
  
  // 获取礼物列表
  static Future<List<Map<String, dynamic>>> getGifts({
    bool activeOnly = true,
  }) async {
    try {
      final endpoint = '/gifts?active_only=$activeOnly';
      final response = await _request('GET', endpoint, null);
      final List<dynamic> list = _parseResponseToList(response);
      
      final List<Map<String, dynamic>> result = [];
      for (var item in list) {
        if (item is Map<String, dynamic>) {
          result.add(item);
        }
      }
      return result;
    } catch (e) {
      debugPrint('获取礼物列表详细错误: $e');
      return [];
    }
  }
  
  // 赠送礼物
  static Future<Map<String, dynamic>> sendGift({
    required int giftId,
    int? postId,
    int? storyId,
    String? message,
  }) async {
    try {
      final data = {
        'gift_id': giftId,
        if (postId != null) 'post_id': postId,
        if (storyId != null) 'story_id': storyId,
        if (message != null && message.isNotEmpty) 'message': message,
      };
      
      final response = await _request('POST', '/gifts/send', data);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('赠送礼物详细错误: $e');
      throw Exception('赠送礼物失败: $e');
    }
  }
  
  // ============== 用户故事相关API ==============
  
  // 获取用户故事
  static Future<Map<String, dynamic>> getUserStories({
    bool approvedOnly = true,
    bool featuredOnly = false,
    String? keyword,
    String? tags,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      String endpoint = '/stories?approved_only=$approvedOnly&featured_only=$featuredOnly&page=$page&page_size=$pageSize';
      if (keyword != null && keyword.isNotEmpty) endpoint += '&keyword=$keyword';
      if (tags != null && tags.isNotEmpty) endpoint += '&tags=$tags';
      
      final response = await _request('GET', endpoint, null);
      final data = _parseResponseToMap(response);
      
      final List<dynamic> items = data['items'] is List ? data['items']! : [];
      
      return {
        'items': items,
        'total': data['total'] ?? 0,
        'page': data['page'] ?? page,
        'page_size': data['page_size'] ?? pageSize,
        'total_pages': data['total_pages'] ?? 1,
      };
    } catch (e) {
      debugPrint('获取用户故事详细错误: $e');
      return {
        'items': [],
        'total': 0,
        'page': page,
        'page_size': pageSize,
        'total_pages': 0,
      };
    }
  }
  
  // 获取故事详情
  static Future<Map<String, dynamic>> getStoryDetail(int storyId) async {
    try {
      final response = await _request('GET', '/stories/$storyId', null);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('获取故事详情详细错误: $e');
      throw Exception('获取故事详情失败: $e');
    }
  }
  
  // 更新故事（如点赞、阅读等）
  static Future<Map<String, dynamic>> updateStory(int storyId, Map<String, dynamic> data) async {
    try {
      final response = await _request('PUT', '/stories/$storyId', data);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('更新故事详细错误: $e');
      throw Exception('更新故事失败: $e');
    }
  }
  
  // 创建故事
  static Future<Map<String, dynamic>> createStory(Map<String, dynamic> data) async {
    try {
      final response = await _request('POST', '/stories', data);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('创建故事详细错误: $e');
      throw Exception('创建故事失败: $e');
    }
  }
  
  // 删除故事
  static Future<Map<String, dynamic>> deleteStory(int storyId) async {
    try {
      final response = await _request('DELETE', '/stories/$storyId', null);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('删除故事详细错误: $e');
      throw Exception('删除故事失败: $e');
    }
  }
  
  // 获取故事评论
  static Future<List<Map<String, dynamic>>> getStoryComments(int storyId, {int page = 1, int pageSize = 20}) async {
    try {
      final endpoint = '/stories/$storyId/comments?page=$page&page_size=$pageSize';
      final response = await _request('GET', endpoint, null);
      final List<dynamic> list = _parseResponseToList(response);
      
      // 安全转换为Map列表
      final List<Map<String, dynamic>> result = [];
      for (var item in list) {
        if (item is Map<String, dynamic>) {
          result.add(item);
        }
      }
      return result;
    } catch (e) {
      debugPrint('获取故事评论详细错误: $e');
      return [];
    }
  }
  
  // 添加故事评论
  static Future<Map<String, dynamic>> addStoryComment(int storyId, String content) async {
    try {
      final data = {'content': content};
      final response = await _request('POST', '/stories/$storyId/comments', data);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('添加评论详细错误: $e');
      throw Exception('添加评论失败: $e');
    }
  }
  
  // 给故事打赏
  // 后端没有 /stories/{id}/reward，只有 /gifts/send（按 gift_id 送礼，支持 story_id）。
  // 打赏金额按"礼物单价"动态匹配：不硬编码 gift id（数据库重建后 id 会变）。
  static Future<Map<String, dynamic>> rewardStory(int storyId, int amount) async {
    try {
      if (amount <= 0) {
        throw Exception('打赏金额必须大于0');
      }

      // 从服务端礼物列表按价格精确匹配金额，避免 id 漂移导致扣错金额。
      final gifts = await getGifts(activeOnly: true);
      Map<String, dynamic>? matched;
      for (final gift in gifts) {
        final price = gift['price'];
        final priceValue = price is num ? price.toInt() : int.tryParse('$price') ?? -1;
        if (priceValue == amount) {
          matched = gift;
          break;
        }
      }

      // 没有对应单价的礼物（如 200 小鱼干）时明确拒绝，绝不静默按 1 小鱼干扣款。
      if (matched == null) {
        throw Exception('当前不支持 $amount 小鱼干的打赏金额，请选择预设金额');
      }

      final giftId = matched['id'];
      final data = {
        'gift_id': giftId,
        'story_id': storyId,
        'message': '赞赏 $amount 小鱼干',
      };
      final response = await _request('POST', '/gifts/send', data);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('打赏详细错误: $e');
      throw Exception('打赏失败: $e');
    }
  }
  
  // ============== 用户相关API ==============
  
  // 获取当前用户信息（广场专用）
  static Future<Map<String, dynamic>> getSquareUserInfo() async {
    try {
      final response = await _request('GET', '/me', null);

      // 空响应/非 Map 一律视为加载失败，绝不伪造用户身份。
      if (response is! Map<String, dynamic> || response.isEmpty || response['id'] == null) {
        throw Exception('网络异常，加载失败');
      }
      final data = response;

      return {
        'id': data['id'],
        'username': data['username'] ?? '',
        'avatar': data['avatar'] ?? '',
        'bio': data['bio'] ?? '',
        'auth_user_id': data['auth_user_id'] ?? 0,
        'fish_coins': data['fish_coins'] ?? 0,
        'level': data['level'] ?? 1,
        'experience': data['experience'] ?? 0,
        'created_at': data['created_at'] ?? '',
      };
    } catch (e) {
      debugPrint('获取用户信息详细错误: $e');
      // UI 调用方均有 try-catch，抛异常让其展示错误态，不再返回假用户。
      rethrow;
    }
  }
  
  // 更新用户小鱼干数量（重新获取用户信息）
  static Future<void> updateUserFishCoins() async {
    try {
      await getSquareUserInfo(); // 这会重新加载用户信息，包括小鱼干
    } catch (e) {
      debugPrint('更新用户小鱼干失败: $e');
    }
  }
  
  // 获取通知
  static Future<Map<String, dynamic>> getNotifications({
    bool unreadOnly = false,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      String endpoint = '/notifications?unread_only=$unreadOnly&page=$page&page_size=$pageSize';
      final response = await _request('GET', endpoint, null);
      final data = _parseResponseToMap(response);
      
      final List<dynamic> items = data['items'] is List ? data['items']! : [];
      
      return {
        'items': items,
        'total': data['total'] ?? 0,
        'page': data['page'] ?? page,
        'page_size': data['page_size'] ?? pageSize,
        'total_pages': data['total_pages'] ?? 1,
      };
    } catch (e) {
      debugPrint('获取通知详细错误: $e');
      return {
        'items': [],
        'total': 0,
        'page': page,
        'page_size': pageSize,
        'total_pages': 0,
      };
    }
  }
  
  // 标记单条通知为已读（后端 POST /notifications/{id}/read）
  static Future<Map<String, dynamic>> markNotificationRead(int notificationId) async {
    try {
      final response = await _request(
        'POST',
        '/notifications/$notificationId/read',
        {},
      );
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('标记通知已读详细错误: $e');
      throw Exception('标记通知已读失败: $e');
    }
  }

  // 全部标为已读：后端没有批量接口，先收集所有未读 id 再逐条调用单条已读接口。
  // 返回成功标记的数量，便于页面按真实结果刷新角标。
  static Future<int> markAllNotificationsRead() async {
    final List<int> unreadIds = [];
    try {
      // 先收集，再统一提交，避免边标记边翻页导致遗漏。
      int page = 1;
      const int pageSize = 100;
      while (true) {
        final data = await getNotifications(
          unreadOnly: true,
          page: page,
          pageSize: pageSize,
        );
        final items = data['items'] ?? [];
        for (final item in items) {
          if (item is! Map<String, dynamic>) continue;
          if (item['is_read'] == true) continue;
          final rawId = item['id'];
          final id = rawId is int ? rawId : int.tryParse('$rawId');
          if (id != null && id > 0) unreadIds.add(id);
        }
        final totalPages = data['total_pages'] ?? 1;
        if (items.isEmpty || page >= totalPages) break;
        page++;
      }
    } catch (e) {
      debugPrint('收集未读通知失败: $e');
    }

    int marked = 0;
    for (final id in unreadIds) {
      try {
        await markNotificationRead(id);
        marked++;
      } catch (e) {
        debugPrint('标记通知 $id 已读失败: $e');
      }
    }
    return marked;
  }

  // 更新用户资料
  static Future<Map<String, dynamic>> updateUserProfile(Map<String, dynamic> data) async {
    try {
      final response = await _request('PUT', '/me/profile', data);
      return _parseResponseToMap(response);
    } catch (e) {
      debugPrint('更新用户资料详细错误: $e');
      throw Exception('更新用户资料失败: $e');
    }
  }
  
  // 获取用户创作的故事
  static Future<List<Map<String, dynamic>>> getUserAuthoredStories(int userId, {int page = 1, int pageSize = 20}) async {
    try {
      final endpoint = '/users/$userId/stories?page=$page&page_size=$pageSize';
      final response = await _request('GET', endpoint, null);
      final List<dynamic> list = _parseResponseToList(response);
      
      // 安全转换为Map列表
      final List<Map<String, dynamic>> result = [];
      for (var item in list) {
        if (item is Map<String, dynamic>) {
          result.add(item);
        }
      }
      return result;
    } catch (e) {
      debugPrint('获取用户创作的故事详细错误: $e');
      return [];
    }
  }
  
  // 测试API连接
  static Future<Map<String, dynamic>> testSquareApi() async {
    try {
      final response = await _request('GET', '/me', null);
      return {
        'success': true,
        'data': response,
        'message': '广场API连接成功'
      };
    } catch (e) {
      return {
        'success': false,
        'message': '广场API连接失败: $e'
      };
    }
  }
}