import 'package:dio/dio.dart';
import 'dart:convert';
import '../screens/intimate/models/diary_entry.dart';
import '../screens/intimate/models/mood_record.dart';
import './auth_service.dart';
import '../utils/constants.dart';

class IntimateApiService {
  late final Dio _dio;

  IntimateApiService() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConstants.baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
    ));
    // 统一从请求头注入 token，不再放 URL query
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await AuthService.getToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
          options.headers['X-Auth-Token'] = token;
        }
        handler.next(options);
      },
    ));
  }

  // ============== 用户和猫咪相关 ==============

  Future<Map<String, dynamic>> getCurrentUser() async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.get(
        '/api/intimate/me',
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': response.data,
        };
      }
      return {
        'success': false,
        'message': '获取用户信息失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '获取用户信息失败: $e',
      };
    }
  }

  Future<Map<String, dynamic>> updateCatInfo(String name, String nickname) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.put(
        '/api/intimate/cat/info',
        data: {
          'name': name,
          'nickname': nickname,
        },
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': response.data,
        };
      }
      return {
        'success': false,
        'message': '更新猫咪信息失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '更新猫咪信息失败: $e',
      };
    }
  }

  // ============== 亲密度相关 ==============

  Future<Map<String, dynamic>> getIntimacyLevel() async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.get(
        '/api/intimate/intimacy',
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': response.data,
        };
      }
      return {
        'success': false,
        'message': '获取亲密度失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '获取亲密度失败: $e',
      };
    }
  }

  Future<Map<String, dynamic>> adjustIntimacy(int points, String reason) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.post(
        '/api/intimate/intimacy/adjust',
        queryParameters: {
          'points': points,
          'reason': reason,
        },
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': response.data,
        };
      }
      return {
        'success': false,
        'message': '调整亲密度失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '调整亲密度失败: $e',
      };
    }
  }

  // ============== 日记相关 ==============

  Future<Map<String, dynamic>> getDiaryEntries({int page = 1, int pageSize = 20}) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.get(
        '/api/intimate/diary',
        queryParameters: {
          'page': page,
          'page_size': pageSize,
        },
      );

      if (response.statusCode == 200) {
        final data = response.data;
        final items = (data['items'] as List)
            .map((e) => DiaryEntry.fromApiJson(e))
            .toList();
        return {
          'success': true,
          'data': {
            'items': items,
            'total': data['total'],
            'page': data['page'],
            'pageSize': data['page_size'],
            'totalPages': data['total_pages'],
          },
        };
      }
      return {
        'success': false,
        'message': '获取日记列表失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '获取日记列表失败: $e',
      };
    }
  }

  Future<Map<String, dynamic>> getDiaryEntry(String entryId) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.get(
        '/api/intimate/diary/$entryId',
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': DiaryEntry.fromApiJson(response.data),
        };
      }
      return {
        'success': false,
        'message': '获取日记详情失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '获取日记详情失败: $e',
      };
    }
  }

  Future<Map<String, dynamic>> createDiaryEntry({
  required String title,
  required String content,
  required String mood,
  List<String>? images,
}) async {
  try {
    final token = await AuthService.getToken();
    if (token == null) throw Exception('未登录');

    // 调试信息：只打印非敏感字段，token 绝不写入日志
    print('准备创建日记：标题=$title，内容长度=${content.length}，心情=$mood，图片数=${images?.length ?? 0}');

    final response = await _dio.post(
      '/api/intimate/diary',
      data: {
        'title': title,
        'content': content,
        'mood': mood,
        'images': images ?? [],
      },
      options: Options(
        contentType: 'application/json',
      ),
    );

    if (response.statusCode == 200) {
      print('日记创建成功：${response.data}');
      return {
        'success': true,
        'data': DiaryEntry.fromApiJson(response.data),
        'message': '日记已保存！亲密度+10',
      };
    } else {
      print('日记创建失败，状态码：${response.statusCode}');
      print('响应数据：${response.data}');
      return {
        'success': false,
        'message': '创建日记失败：${response.data}',
      };
    }
  } on DioException catch (e) {
    // 详细错误处理
    print('Dio错误：${e.type}');
    print('错误消息：${e.message}');
    print('响应数据：${e.response?.data}');
    print('状态码：${e.response?.statusCode}');
    
    // 格式化错误信息
    String errorMsg;
    if (e.response?.data != null && e.response!.data is Map) {
      final data = e.response!.data as Map<String, dynamic>;
      if (data.containsKey('detail')) {
        errorMsg = data['detail'].toString();
      } else {
        errorMsg = data.toString();
      }
    } else {
      errorMsg = '网络错误: ${e.message}';
    }
    
    return {
      'success': false,
      'message': errorMsg,
    };
  } catch (e) {
    print('未知错误：$e');
    print('堆栈：${e.toString()}');
    return {
      'success': false,
      'message': '创建日记失败: $e',
    };
  }
}
  Future<Map<String, dynamic>> deleteDiaryEntry(String entryId) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.delete(
        '/api/intimate/diary/$entryId',
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': '日记删除成功',
        };
      }
      return {
        'success': false,
        'message': '删除日记失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '删除日记失败: $e',
      };
    }
  }

  // ============== 心情记录相关 ==============

  Future<Map<String, dynamic>> getMoodRecords({int page = 1, int pageSize = 50}) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.get(
        '/api/intimate/mood/records',
        queryParameters: {
          'page': page,
          'page_size': pageSize,
        },
      );

      if (response.statusCode == 200) {
        final data = response.data;
        final items = (data['items'] as List)
            .map((e) => MoodRecord.fromApiJson(e))
            .toList();
        return {
          'success': true,
          'data': {
            'items': items,
            'total': data['total'],
            'page': data['page'],
            'pageSize': data['page_size'],
            'totalPages': data['total_pages'],
          },
        };
      }
      return {
        'success': false,
        'message': '获取心情记录失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '获取心情记录失败: $e',
      };
    }
  }

  Future<Map<String, dynamic>> createMoodRecord({
    required String mood,
    required String note,
    required int score,
  }) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.post(
        '/api/intimate/mood/records',
        data: {
          'mood': mood,
          'note': note,
          'score': score,
        },
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': MoodRecord.fromApiJson(response.data),
          'message': '心情记录已保存',
        };
      }
      return {
        'success': false,
        'message': '创建心情记录失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '创建心情记录失败: $e',
      };
    }
  }

  Future<Map<String, dynamic>> getMoodStats() async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.get(
        '/api/intimate/mood/stats',
      );

      if (response.statusCode == 200) {
        final data = response.data;
        // 转换API响应到本地模型
        final recentRecords = (data['recent_records'] as List)
            .map((e) => MoodRecord.fromApiJson(e))
            .toList();
        
        return {
          'success': true,
          'data': MoodStats(
            averageScore: (data['average_score'] as num).toDouble(),
            moodDistribution: Map<String, int>.from(data['mood_distribution'] ?? {}),
            recentRecords: recentRecords,
          ),
        };
      }
      return {
        'success': false,
        'message': '获取心情统计失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '获取心情统计失败: $e',
      };
    }
  }

  // ============== 资源相关 ==============

  Future<Map<String, dynamic>> getWarmMessages() async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.get(
        '/api/intimate/resources/warm-messages',
      );

      if (response.statusCode == 200) {
        final messages = (response.data['messages'] as List)
            .map((e) => e.toString())
            .toList();
        return {
          'success': true,
          'data': messages,
        };
      }
      return {
        'success': false,
        'message': '获取暖心文案失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '获取暖心文案失败: $e',
      };
    }
  }

  Future<Map<String, dynamic>> getMoodTags() async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.get(
        '/api/intimate/resources/mood-tags',
      );

      if (response.statusCode == 200) {
        final tags = (response.data['tags'] as List)
            .map((e) => e.toString())
            .toList();
        return {
          'success': true,
          'data': tags,
        };
      }
      return {
        'success': false,
        'message': '获取心情标签失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '获取心情标签失败: $e',
      };
    }
  }

  Future<Map<String, dynamic>> getCatReaction(String? mood) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.get(
        '/api/intimate/resources/cat-reactions',
        queryParameters: {
          if (mood != null) 'mood': mood,
        },
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': response.data['data']['reaction'],
        };
      }
      return {
        'success': false,
        'message': '获取猫咪反应失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '获取猫咪反应失败: $e',
      };
    }
  }

  // ============== 文件上传 ==============

  Future<Map<String, dynamic>> uploadImage(String imagePath) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      FormData formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(imagePath),
      });

      final response = await _dio.post(
        '/api/intimate/upload/image',
        data: formData,
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': response.data,
        };
      }
      return {
        'success': false,
        'message': '上传图片失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '上传图片失败: $e',
      };
    }
  }

  // ============== 统计信息 ==============

  Future<Map<String, dynamic>> getStatsSummary() async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.get(
        '/api/intimate/stats/summary',
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': response.data,
        };
      }
      return {
        'success': false,
        'message': '获取统计摘要失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '获取统计摘要失败: $e',
      };
    }
  }

  // ============== 批量同步 ==============

  Future<Map<String, dynamic>> batchSyncData({
    List<Map<String, dynamic>>? diaries,
    List<Map<String, dynamic>>? moodRecords,
  }) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('未登录');

      final response = await _dio.post(
        '/api/intimate/batch/sync',
        data: {
          'diaries': diaries ?? [],
          'mood_records': moodRecords ?? [],
        },
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': response.data,
        };
      }
      return {
        'success': false,
        'message': '批量同步失败',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['detail'] ?? '网络错误: ${e.message}',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '批量同步失败: $e',
      };
    }
  }

  // ============== 错误处理工具函数 ==============

  String getErrorMessage(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return '网络连接超时，请检查网络';
    } else if (e.type == DioExceptionType.connectionError) {
      return '无法连接到服务器，请检查网络设置';
    } else if (e.response?.statusCode == 401) {
      return '认证失败，请重新登录';
    } else if (e.response?.statusCode == 404) {
      return '资源不存在';
    } else if (e.response?.statusCode == 500) {
      return '服务器内部错误';
    }
    return e.message ?? '网络请求失败';
  }
}