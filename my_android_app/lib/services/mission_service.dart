// 任务模块服务：对接 /api/mission/*
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';
import 'auth_service.dart';

class MissionService {
  static final MissionService _instance = MissionService._internal();
  factory MissionService() => _instance;
  MissionService._internal();

  final String _base = '${AppConstants.baseUrl}/api/mission';

  Future<dynamic> _request(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    final token = await AuthService.getToken();
    if (token == null || token.isEmpty) {
      throw Exception('请先登录');
    }

    final uri = Uri.parse('$_base$path');
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
      'X-Auth-Token': token,
    };
    final http.Response response;
    if (method == 'POST') {
      response = await http.post(
        uri,
        headers: headers,
        body: body != null ? json.encode(body) : null,
      ).timeout(const Duration(seconds: 15));
    } else {
      response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 15));
    }

    if (response.statusCode == 200) {
      return json.decode(utf8.decode(response.bodyBytes));
    }
    throw Exception('请求失败（${response.statusCode}）：${utf8.decode(response.bodyBytes)}');
  }

  Future<Map<String, dynamic>> _requestMap(String path, {String method = 'GET', Map<String, dynamic>? body}) async {
    final result = await _request(path, method: method, body: body);
    if (result is Map<String, dynamic>) return result;
    throw Exception('接口返回格式异常：$path');
  }

  /// 钱包余额
  Future<Map<String, dynamic>> getWallet() => _requestMap('/wallet');

  /// 每日任务列表
  Future<List<dynamic>> getDailyTasks() async {
    final result = await _request('/tasks/daily');
    return result is List ? result : (result['data'] as List? ?? []);
  }

  /// 今日任务汇总
  Future<Map<String, dynamic>> getDailySummary() => _requestMap('/tasks/daily/summary');

  /// 领取任务奖励
  /// 后端 task_type 与路径名不完全一致：daily_login→login、square_visit→square
  Future<Map<String, dynamic>> completeTask(String taskType) {
    const pathMap = {
      'daily_login': 'login',
      'login': 'login',
      'companion': 'companion',
      'chat': 'chat',
      'square_visit': 'square',
      'square': 'square',
    };
    final path = pathMap[taskType] ?? taskType;
    return _requestMap('/tasks/daily/$path', method: 'POST');
  }

  /// 上报陪伴任务进度（后端参数为 Query）
  Future<Map<String, dynamic>> reportCompanion({int minutes = 1}) =>
      _requestMap('/tasks/daily/companion?duration_minutes=$minutes', method: 'POST');

  /// 上报聊天任务进度
  Future<Map<String, dynamic>> reportChat({int count = 1}) =>
      _requestMap('/tasks/daily/chat?message_count=$count', method: 'POST');

  /// 上报逛广场任务进度
  Future<Map<String, dynamic>> reportSquare({int count = 1}) =>
      _requestMap('/tasks/daily/square?visit_count=$count', method: 'POST');

  /// 交易流水
  Future<Map<String, dynamic>> getTransactions({int page = 1, int pageSize = 20}) =>
      _requestMap('/transactions?page=$page&page_size=$pageSize');

  /// 统计汇总
  Future<Map<String, dynamic>> getStats() => _requestMap('/stats/summary');

  /// 商城商品列表
  Future<List<dynamic>> getShopItems() async {
    final result = await _requestMap('/shop/items');
    return (result['items'] as List?) ?? [];
  }

  /// 兑换商品
  Future<Map<String, dynamic>> exchangeItem(String itemId) =>
      _requestMap('/shop/exchange', method: 'POST', body: {'item_id': itemId});
}
