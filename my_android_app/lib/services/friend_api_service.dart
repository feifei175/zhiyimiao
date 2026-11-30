// 好友模块 API 服务
// token 统一通过请求头传递（Authorization: Bearer / X-Auth-Token），不再拼接在 URL query 中。
import 'package:dio/dio.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import '../utils/constants.dart';
import './auth_service.dart';

class FriendApiService {
  late final Dio _dio;

  FriendApiService() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConstants.baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
    ));
    // 统一注入认证头，避免每个接口重复读取 token、避免 token 出现在 URL 中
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

  // ---------- 统一请求封装 ----------
  Future<Map<String, dynamic>> _request(
    Future<Response<dynamic>> Function() send, {
    String successMessage = '',
    String? notFoundMessage,
  }) async {
    try {
      final response = await send();
      if (response.statusCode == 200 || response.statusCode == 201) {
        // 后端可能用 HTTP 200 返回业务失败（如 {"success": false, "message": "好友删除失败"}），
        // 不能只看状态码就改写为成功，否则 UI 会误判操作已生效。
        final body = response.data;
        if (body is Map && body['success'] == false) {
          return {
            'success': false,
            'message': body['message'] ?? '操作失败',
            'data': body['data'],
          };
        }
        return {
          'success': true,
          'data': response.data,
          if (successMessage.isNotEmpty) 'message': successMessage,
        };
      }
      if (response.statusCode == 404 && notFoundMessage != null) {
        return {'success': false, 'message': notFoundMessage};
      }
      return {'success': false, 'message': '请求失败（${response.statusCode}）'};
    } on DioException catch (e) {
      return _handleDioError(e);
    } catch (e) {
      return {'success': false, 'message': '网络错误: $e'};
    }
  }

  // 获取好友列表（分页）
  Future<Map<String, dynamic>> getFriendsList({
    bool onlineOnly = false,
    String sortBy = 'friendship_level',
    String order = 'desc',
    int page = 1,
    int pageSize = 20,
  }) {
    return _request(() => _dio.get(
          '/api/friend/list',
          queryParameters: {
            'online_only': onlineOnly,
            'sort_by': sortBy,
            'order': order,
            'page': page,
            'page_size': pageSize,
          },
        ));
  }

  // 获取好友详情
  Future<Map<String, dynamic>> getFriendDetail(int friendId) {
    return _request(
      () => _dio.get('/api/friend/$friendId/detail'),
      notFoundMessage: '好友不存在',
    );
  }

  // 发送好友申请
  Future<Map<String, dynamic>> sendFriendRequest({
    required int toUserId,
    String? message,
  }) {
    return _request(
      () => _dio.post('/api/friend/requests', data: {
            'to_user_id': toUserId,
            'message': message ?? '',
          }),
      successMessage: '好友申请已发送',
    );
  }

  // 获取好友申请列表（分页）
  Future<Map<String, dynamic>> getFriendRequests({
    String? status,
    int page = 1,
    int pageSize = 20,
  }) {
    return _request(() => _dio.get(
          '/api/friend/requests',
          queryParameters: {
            'page': page,
            'page_size': pageSize,
            if (status != null) 'status': status,
          },
        ));
  }

  // 接受好友申请
  Future<Map<String, dynamic>> acceptFriendRequest(int requestId) {
    return _request(
      () => _dio.post('/api/friend/requests/$requestId/accept'),
      successMessage: '好友申请已接受',
    );
  }

  // 拒绝好友申请
  Future<Map<String, dynamic>> rejectFriendRequest(int requestId) {
    return _request(
      () => _dio.post('/api/friend/requests/$requestId/reject'),
      successMessage: '好友申请已拒绝',
    );
  }

  // 搜索用户（分页）
  Future<Map<String, dynamic>> searchUsers({
    required String keyword,
    int page = 1,
    int pageSize = 10,
  }) {
    return _request(() => _dio.get(
          '/api/friend/search',
          queryParameters: {
            'q': keyword,
            'page': page,
            'page_size': pageSize,
          },
        ));
  }

  // 给好友点赞
  Future<Map<String, dynamic>> sendLike({
    required int friendId,
    String type = 'normal',
  }) {
    return _request(
      () => _dio.post('/api/friend/$friendId/like', data: {
            'friend_id': friendId,
            'type': type,
          }),
      successMessage: '点赞成功',
    );
  }

  // 猫咪互动
  Future<Map<String, dynamic>> catInteraction({
    required int friendId,
    required String interactionType,
    String catMood = 'happy',
    int duration = 30,
  }) {
    return _request(
      () => _dio.post('/api/friend/$friendId/cat-interact', data: {
            'friend_id': friendId,
            'interaction_type': interactionType,
            'cat_mood': catMood,
            'duration': duration,
          }),
      successMessage: '猫咪互动成功',
    );
  }

  // 删除好友
  Future<Map<String, dynamic>> deleteFriend(int friendId) {
    return _request(
      () => _dio.delete('/api/friend/$friendId'),
      successMessage: '好友删除成功',
    );
  }

  // 获取今日统计
  Future<Map<String, dynamic>> getTodayStats() {
    return _request(() => _dio.get('/api/friend/stats/today'));
  }

  // 获取好友推荐
  Future<Map<String, dynamic>> getFriendRecommendations({int limit = 10}) {
    return _request(() => _dio.get(
          '/api/friend/recommendations',
          queryParameters: {'limit': limit},
        ));
  }

  // 获取指定好友的互动历史
  Future<Map<String, dynamic>> getInteractionHistory(
    int friendId, {
    int limit = 20,
  }) {
    return _request(() => _dio.get(
          '/api/friend/$friendId/interactions',
          queryParameters: {'limit': limit},
        ));
  }

  // ============ 好友私聊 ============

  // 发送私信
  Future<Map<String, dynamic>> sendDirectMessage({
    required int toUserId,
    required String content,
  }) {
    return _request(
      () => _dio.post('/api/friend/messages', data: {
            'to_user_id': toUserId,
            'content': content,
          }),
      successMessage: '消息已发送',
    );
  }

  // 获取与某好友的私信记录（分页）
  Future<Map<String, dynamic>> getDirectMessages(
    int friendId, {
    int page = 1,
    int pageSize = 30,
  }) {
    return _request(() => _dio.get(
          '/api/friend/messages/$friendId',
          queryParameters: {'page': page, 'page_size': pageSize},
        ));
  }

  // 获取私聊会话列表
  Future<Map<String, dynamic>> getConversations() {
    return _request(() => _dio.get('/api/friend/conversations'));
  }

  // 获取未读私信数
  Future<Map<String, dynamic>> getUnreadMessageCount() {
    return _request(() => _dio.get('/api/friend/messages/unread/count'));
  }

  // 错误处理
  Map<String, dynamic> _handleDioError(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return {'success': false, 'message': '网络连接超时'};
    } else if (e.type == DioExceptionType.connectionError) {
      return {'success': false, 'message': '无法连接到服务器'};
    } else if (e.type == DioExceptionType.badResponse) {
      final statusCode = e.response?.statusCode;
      final errorData = e.response?.data;
      if (statusCode == 401) {
        return {'success': false, 'message': '登录已过期，请重新登录'};
      } else if (statusCode == 400) {
        return {
          'success': false,
          'message': errorData?['detail'] ?? '请求参数错误',
        };
      } else if (statusCode == 422) {
        String detail = '请求数据格式错误';
        final raw = errorData?['detail'];
        if (raw is String) {
          detail = raw;
        } else if (raw is List && raw.isNotEmpty) {
          detail = raw.first['msg'] ?? detail;
        }
        return {'success': false, 'message': '数据验证失败: $detail'};
      } else if (statusCode == 404) {
        return {'success': false, 'message': '请求的资源不存在'};
      } else if (statusCode == 500) {
        return {'success': false, 'message': '服务器内部错误'};
      }
    }
    return {'success': false, 'message': '网络错误: ${e.message}'};
  }

  // 显示/隐藏加载动画
  void showLoading([String? message]) {
    if (EasyLoading.isShow) return;
    EasyLoading.show(
      status: message ?? '加载中...',
      maskType: EasyLoadingMaskType.black,
    );
  }

  void hideLoading() {
    if (EasyLoading.isShow) {
      EasyLoading.dismiss();
    }
  }
}
