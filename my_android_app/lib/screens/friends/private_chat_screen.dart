// 好友私聊页：与指定好友的一对一文字对话
import 'package:flutter/material.dart';
import 'friend_avatar.dart';
import 'models/friend_model.dart';
import '../../services/friend_api_service.dart';
import '../../theme/app_theme.dart';

class PrivateChatScreen extends StatefulWidget {
  final Friend friend;
  const PrivateChatScreen({Key? key, required this.friend}) : super(key: key);

  @override
  State<PrivateChatScreen> createState() => _PrivateChatScreenState();
}

class _PrivateChatScreenState extends State<PrivateChatScreen> {
  final FriendApiService _api = FriendApiService();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;
  bool _hasError = false;
  bool _isSending = false;
  bool _isLoadingMore = false;
  int _page = 1;
  int _totalPages = 1;

  @override
  void initState() {
    super.initState();
    _loadMessages();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMessages({int page = 1, bool append = false}) async {
    try {
      final res = await _api.getDirectMessages(widget.friend.id, page: page, pageSize: 30);
      if (res['success'] == true && mounted) {
        final data = res['data'];
        final items = (data is Map ? data['items'] : data) as List<dynamic>? ?? [];
        final parsed = items
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList()
            // 后端按时间倒序，UI 需要正序（旧→新）
            .reversed
            .toList();
        setState(() {
          if (append) {
            _messages.insertAll(0, parsed);
          } else {
            _messages
              ..clear()
              ..addAll(parsed);
          }
          if (data is Map) {
            _page = data['page'] ?? page;
            _totalPages = data['total_pages'] ?? 1;
          }
          _hasError = false;
          _isLoading = false;
        });
        if (!append) _scrollToBottom();
      } else if (mounted) {
        setState(() {
          _isLoading = false;
          // 加载失败不能显示成"没有消息"
          if (!append) _hasError = true;
        });
        if (append) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('加载更早消息失败，请重试')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          if (!append) _hasError = true;
        });
        if (append) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('加载更早消息失败，请重试')),
          );
        }
      }
    }
  }

  /// 加载更早的消息：防止快速连点导致同一页被重复插入
  Future<void> _loadMoreMessages() async {
    if (_isLoadingMore || _page >= _totalPages) return;
    setState(() => _isLoadingMore = true);
    try {
      await _loadMessages(page: _page + 1, append: true);
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSending) return;

    setState(() => _isSending = true);
    _controller.clear();
    try {
      final res = await _api.sendDirectMessage(
        toUserId: widget.friend.id,
        content: text,
      );
      if (res['success'] == true && res['data'] != null) {
        // 立即把发送的消息插入本地列表
        if (!mounted) return;
        setState(() {
          _messages.add(Map<String, dynamic>.from(res['data'] as Map));
        });
        _scrollToBottom();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(res['message'] ?? '发送失败')),
          );
        }
        _controller.text = text; // 还原输入
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('发送失败，请重试')),
        );
      }
      _controller.text = text;
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  bool _isMine(Map<String, dynamic> msg) => msg['from_user_id'] == widget.friend.id ? false : true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Row(
          children: [
            FriendAvatar(
              avatar: widget.friend.avatar,
              name: widget.friend.name,
              radius: 20,
              backgroundColor: AppColors.accentSoft,
              textStyle: const TextStyle(fontSize: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.friend.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                : _hasError
                    ? Center(
                        child: GestureDetector(
                          onTap: () => _loadMessages(),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.error_outline,
                                  size: 56, color: AppColors.textSecondary.withOpacity(0.6)),
                              const SizedBox(height: 12),
                              const Text('加载失败，点击重试',
                                  style: TextStyle(color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                      )
                    : _messages.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.chat_bubble_outline, size: 64, color: AppColors.textSecondary.withOpacity(0.4)),
                                const SizedBox(height: 12),
                                Text('还没有消息，打个招呼吧~',
                                    style: TextStyle(color: AppColors.textSecondary)),
                              ],
                            ),
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                            itemCount: _messages.length + (_page < _totalPages ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index == 0 && _page < _totalPages) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  child: Center(
                                    child: _isLoadingMore
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(strokeWidth: 2),
                                          )
                                        : TextButton(
                                            onPressed: _loadMoreMessages,
                                            child: Text('加载更早的消息',
                                                style: TextStyle(color: AppColors.primary)),
                                          ),
                                  ),
                                );
                              }
                              final msgIndex = index - (_page < _totalPages ? 1 : 0);
                              return _buildBubble(_messages[msgIndex]);
                            },
                          ),
          ),
          _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildBubble(Map<String, dynamic> msg) {
    final mine = _isMine(msg);
    final content = msg['content'] ?? '';
    final time = msg['created_at'] != null
        ? _formatTime(DateTime.tryParse(msg['created_at']))
        : '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!mine)
            FriendAvatar(
              avatar: widget.friend.avatar,
              name: widget.friend.name,
              radius: 18,
              backgroundColor: AppColors.accentSoft,
              textStyle: const TextStyle(fontSize: 16),
            ),
          const SizedBox(width: 6),
          Flexible(
            child: Column(
              crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: mine ? AppColors.primary : Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(mine ? 16 : 4),
                      bottomRight: Radius.circular(mine ? 4 : 16),
                    ),
                    boxShadow: [
                      BoxShadow(color: AppColors.divider, blurRadius: 4, offset: const Offset(0, 2)),
                    ],
                  ),
                  child: Text(
                    content,
                    style: TextStyle(color: mine ? Colors.white : AppColors.textPrimary),
                  ),
                ),
                if (time.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3, left: 4, right: 4),
                    child: Text(time,
                        style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 8,
        bottom: MediaQuery.of(context).padding.bottom + 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: AppColors.divider, blurRadius: 6, offset: const Offset(0, -2))],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              maxLines: 1,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                hintText: '说点什么...',
                filled: true,
                fillColor: AppColors.background,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            backgroundColor: AppColors.primary,
            child: _isSending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : IconButton(
                    icon: const Icon(Icons.send, color: Colors.white, size: 20),
                    onPressed: _send,
                    tooltip: '发送',
                  ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime? time) {
    if (time == null) return '';
    final now = DateTime.now();
    if (time.day == now.day && time.month == now.month && time.year == now.year) {
      return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    }
    return '${time.month}/${time.day}';
  }
}
