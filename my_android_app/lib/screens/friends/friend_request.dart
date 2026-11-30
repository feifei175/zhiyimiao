// C:\Users\35655\my_android_app\lib\screens\friends\friend_request.dart
import 'package:flutter/material.dart';
import 'friend_avatar.dart';
import 'models/friend_model.dart';
import '../../services/friend_api_service.dart';
import '../../theme/app_theme.dart';

class FriendRequestScreen extends StatefulWidget {
  final List<FriendRequest> requests;
  final Future<bool> Function(FriendRequest) onAccept;
  final Future<bool> Function(FriendRequest) onReject;
  final Future<void> Function() onRefresh;
  // 申请列表自身的加载错误，只影响本页
  final String? loadError;

  const FriendRequestScreen({
    Key? key,
    required this.requests,
    required this.onAccept,
    required this.onReject,
    required this.onRefresh,
    this.loadError,
  }) : super(key: key);

  @override
  State<FriendRequestScreen> createState() => _FriendRequestScreenState();
}

class _FriendRequestScreenState extends State<FriendRequestScreen> {
  final FriendApiService _apiService = FriendApiService();
  late List<FriendRequest> _requests;
  String? _loadError;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    // 子页持有自己的副本：父级刷新时 toList() 换新列表不会让本页停在旧引用
    _requests = List<FriendRequest>.from(widget.requests);
    _loadError = widget.loadError;
  }

  @override
  void didUpdateWidget(covariant FriendRequestScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 父级列表确实变化且与本地不同步时，以父级为准（不覆盖正在操作的本地移除结果）
    if (!_isRefreshing && widget.requests.length != _requests.length) {
      _requests = List<FriendRequest>.from(widget.requests);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '好友申请',
          style: TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: AppColors.background,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.primary),
        actions: [
          if (_requests.isNotEmpty)
            IconButton(
              icon: Icon(Icons.refresh),
              onPressed: _handleRefresh,
            ),
        ],
      ),
      body: Container(
        color: AppColors.background,
        child: _isRefreshing
            ? Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            : _loadError != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline, size: 60, color: AppColors.textSecondary),
                        SizedBox(height: 20),
                        Text('好友申请加载失败',
                            style: TextStyle(fontSize: 16, color: AppColors.textSecondary)),
                        SizedBox(height: 10),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 40),
                          child: Text(
                            _loadError!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xFF90A0A5), fontSize: 13),
                          ),
                        ),
                        SizedBox(height: 24),
                        ElevatedButton(
                          onPressed: _handleRefresh,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          child: const Text('重试'),
                        ),
                      ],
                    ),
                  )
                : _requests.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 100,
                              height: 100,
                              decoration: BoxDecoration(
                                color: AppColors.accentLight,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.person_add_disabled,
                                size: 50,
                                color: AppColors.accent,
                              ),
                            ),
                            SizedBox(height: 24),
                            Text(
                              '暂无好友申请',
                              style: TextStyle(
                                fontSize: 18,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            SizedBox(height: 12),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 40),
                              child: Text(
                                '当你收到好友申请时，会在这里显示',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: const Color(0xFF90A0A5),
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            SizedBox(height: 24),
                            ElevatedButton(
                              onPressed: _handleRefresh,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              ),
                              child: Text('刷新'),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _handleRefresh,
                        color: AppColors.primary,
                        child: ListView.builder(
                          itemCount: _requests.length,
                          padding: EdgeInsets.all(12),
                          itemBuilder: (context, index) {
                            return _buildRequestItem(_requests[index]);
                          },
                        ),
                      ),
      ),
    );
  }

  Future<void> _handleRefresh() async {
    setState(() {
      _isRefreshing = true;
    });

    try {
      // 通知父级刷新徽标等状态
      await widget.onRefresh();
      // 子页自己重新拉取申请列表，不再依赖父级传入的旧引用
      final response = await _apiService.getFriendRequests(
        status: 'pending',
        page: 1,
        pageSize: 50,
      );
      if (response['success'] == true && mounted) {
        final data = response['data'];
        final items = (data is Map ? data['items'] : data) as List<dynamic>? ?? [];
        setState(() {
          _requests = items
              .map((item) => FriendRequest.fromJson(Map<String, dynamic>.from(item as Map)))
              .toList();
          _loadError = null;
        });
      }
    } catch (_) {
      // 错误文案由父级传入的 loadError 显示
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  Future<void> _handleAccept(FriendRequest request) async {
    final success = await widget.onAccept(request);
    if (success && mounted) {
      setState(() {
        _requests.removeWhere((r) => r.id == request.id);
      });
    }
  }

  Future<void> _handleReject(FriendRequest request) async {
    final success = await widget.onReject(request);
    if (success && mounted) {
      setState(() {
        _requests.removeWhere((r) => r.id == request.id);
      });
    }
  }

  Widget _buildRequestItem(FriendRequest request) {
    return Container(
      margin: EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.1),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                FriendAvatar(
                  avatar: request.fromUserAvatar,
                  name: request.fromUserName,
                  radius: 25,
                  backgroundColor: AppColors.accentSoft,
                  textStyle: const TextStyle(
                    fontSize: 24,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.fromUserName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '${_formatTime(request.requestTime)}前',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF90A0A5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),
            if (request.message.isNotEmpty)
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.primaryPale,
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.message,
                      color: Color.fromARGB(255, 213, 211, 252),
                      size: 16,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        request.message,
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.accentLight,
                        AppColors.accent,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [
                      BoxShadow(
                        color: Color.fromARGB(255, 240, 185, 187).withOpacity(0.3),
                        blurRadius: 8,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(15),
                      onTap: () => _handleReject(request),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 10,
                        ),
                        child: Text(
                          '拒绝',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 16),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.primaryLight,
                        Color.fromARGB(255, 199, 196, 254),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [
                      BoxShadow(
                        color: Color.fromARGB(255, 161, 156, 254).withOpacity(0.3),
                        blurRadius: 8,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(15),
                      onTap: () => _handleAccept(request),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 10,
                        ),
                        child: Text(
                          '接受',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}分钟';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}小时';
    } else {
      return '${difference.inDays}天';
    }
  }
}
