// AI 陪伴聊天服务：只调自己的后端，API Key 由后端持有
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';
import 'auth_service.dart';

class ChatService {
  static final ChatService _instance = ChatService._internal();
  factory ChatService() => _instance;
  ChatService._internal();

  final String _endpoint = '${AppConstants.baseUrl}/api/chat';

  /// 发送消息并获取 AI 回复。
  /// [history] 为最近对话（每条含 role/content）。
  Future<String> sendMessage({
    required String message,
    required List<Map<String, String>> history,
  }) async {
    final token = await AuthService.getToken();
    if (token == null || token.isEmpty) {
      throw Exception('请先登录后再聊天');
    }

    final http.Response response = await http.post(
      Uri.parse(_endpoint),
      headers: {
        'Content-Type': 'application/json; charset=utf-8',
        'Authorization': 'Bearer $token',
        'X-Auth-Token': token,
      },
      body: json.encode({'message': message, 'history': history}),
    ).timeout(const Duration(seconds: 70));

    final Map<String, dynamic> data;
    try {
      data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('服务返回异常，请稍后重试');
    }

    if (response.statusCode == 200) {
      return (data['reply'] as String?) ?? '……（没有收到回复）';
    }

    // 后端自定义 handler 返回 message/error；HTTPException 返回 detail
    final String detail = (data['detail'] as String?) ??
        (data['message'] as String?) ??
        (data['error'] as String?) ??
        '请求失败（$response.statusCode）';
    throw Exception(detail);
  }
}
