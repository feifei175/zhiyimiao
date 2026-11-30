// C:\Users\35655\my_android_app\lib\screens\friends\friend_profile.dart
import 'package:flutter/material.dart';
import 'friend_avatar.dart';
import 'models/friend_model.dart';
import 'private_chat_screen.dart';
import '../../services/friend_api_service.dart';
import '../../theme/app_theme.dart';

class FriendProfileScreen extends StatefulWidget {
  final Friend friend;
  // 点赞请求由本页负责发送；父级只通过此回调刷新本地展示，不再重复 POST。
  final VoidCallback? onLiked;
  final Future<void> Function() onRefresh;
  
  const FriendProfileScreen({
    Key? key,
    required this.friend,
    this.onLiked,
    required this.onRefresh,
  }) : super(key: key);

  @override
  State<FriendProfileScreen> createState() => _FriendProfileScreenState();
}

class _FriendProfileScreenState extends State<FriendProfileScreen> {
  late Friend _friend;
  final FriendApiService _apiService = FriendApiService();
  Map<String, dynamic>? _friendDetail;
  bool _isLoading = false;
  bool _hasError = false;
  String _errorMessage = '';
  
  @override
  void initState() {
    super.initState();
    _friend = widget.friend;
    _loadFriendDetail();
  }
  
  Future<void> _loadFriendDetail() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    
    try {
      final friendId = _friend.id;
      
      final response = await _apiService.getFriendDetail(friendId);
      
      if (mounted) {
        if (response['success'] == true) {
          setState(() {
            _friendDetail = response['data'];
            // 直接使用 fromJson 解析出的完整对象，避免逐字段重建时漏掉
            // friendshipPoints / createdAt / userId / note 等字段导致亲密度、好友天数恒为 0
            _friend = Friend.fromJson(response['data']);
            _isLoading = false;
          });
        } else {
          setState(() {
            _hasError = true;
            _errorMessage = response['message'];
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage = '加载失败: $e';
          _isLoading = false;
        });
      }
    }
  }
  
  Future<void> _sendLike() async {
    _apiService.showLoading('点赞中...');
    
    try {
      final friendId = _friend.id;
      
      final response = await _apiService.sendLike(
        friendId: friendId,
        type: 'normal',
      );
      
      _apiService.hideLoading();
      
      if (response['success'] == true) {
        // 只通知父级刷新本地展示，避免父级再次 POST 导致重复加分和重复提示
        widget.onLiked?.call();

        // 更新本地数据
        if (mounted) {
          setState(() {
            _friend.likesReceived++;
            if (_friendDetail != null) {
              _friendDetail!['likes_received'] = _friend.likesReceived;
            }
          });
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.favorite, color: Colors.white),
                SizedBox(width: 8),
                Text('已给${_friend.name}点赞 ❤️'),
              ],
            ),
            backgroundColor: AppColors.accent,
            duration: Duration(seconds: 2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['message']),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } catch (e) {
      _apiService.hideLoading();
      
      // 显示更具体的错误信息
      String errorMessage = '点赞失败';
      if (e.toString().contains('422')) {
        errorMessage = '请求参数错误，请检查网络连接';
      } else if (e.toString().contains('network')) {
        errorMessage = '网络连接失败，请检查网络';
      } else {
        errorMessage = '点赞失败: $e';
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }
  
  Future<void> _sendCatInteraction() async {
    _apiService.showLoading('互动中...');
    
    try {
      final friendId = _friend.id;
      
      final response = await _apiService.catInteraction(
        friendId: friendId,
        interactionType: 'play',
      );
      
      _apiService.hideLoading();
      
      if (response['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.pets, color: Colors.white),
                SizedBox(width: 8),
                Text('猫咪互动成功！'),
              ],
            ),
            backgroundColor: AppColors.primary,
            duration: Duration(seconds: 2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
        
        // 刷新详情
        await _loadFriendDetail();
        widget.onRefresh();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['message']),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } catch (e) {
      _apiService.hideLoading();
      
      // 显示错误信息
      String errorMessage = '猫咪互动失败';
      if (e.toString().contains('422')) {
        errorMessage = '请求参数错误';
      } else if (e.toString().contains('network')) {
        errorMessage = '网络连接失败';
      } else {
        errorMessage = '猫咪互动失败: $e';
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('好友资料'),
        backgroundColor: Color.fromARGB(255, 149, 245, 153),
        actions: [
          if (_isLoading)
            Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          IconButton(
            icon: Icon(Icons.refresh),
            onPressed: _loadFriendDetail,
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : _hasError
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline, size: 60, color: AppColors.textSecondary),
                      SizedBox(height: 20),
                      Text('加载失败', style: TextStyle(fontSize: 16, color: AppColors.textSecondary)),
                      SizedBox(height: 10),
                      Text(_errorMessage, style: TextStyle(color: AppColors.textSecondary)),
                      SizedBox(height: 30),
                      ElevatedButton(
                        onPressed: _loadFriendDetail,
                        child: Text('重试'),
                      ),
                    ],
                  ),
                )
              : _buildProfileContent(),
    );
  }
  
  Widget _buildProfileContent() {
    return ListView(
      children: [
        // 头像和基本信息
        Container(
          padding: EdgeInsets.all(20),
          color: Colors.white,
          child: Column(
            children: [
              Hero(
                tag: 'friend_avatar_${_friend.id}',
                child: FriendAvatar(
                  avatar: _friend.avatar,
                  name: _friend.name,
                  radius: 50,
                  backgroundColor: AppColors.primaryLight,
                  textStyle: const TextStyle(fontSize: 40),
                ),
              ),
              SizedBox(height: 16),
              Hero(
                tag: 'friend_name_${_friend.id}',
                child: Material(
                  type: MaterialType.transparency,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 260),
                    child: Text(
                      _friend.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(height: 8),
              Chip(
                label: Text(
                  _friend.isOnline ? '在线' : '离线',
                  style: TextStyle(color: Colors.white),
                ),
                backgroundColor: _friend.isOnline ? AppColors.success : AppColors.textSecondary,
              ),
              SizedBox(height: 8),
              Text(
                _friend.status,
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton.icon(
                    icon: Icon(Icons.chat, size: 16),
                    label: Text('发消息'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.info,
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => PrivateChatScreen(friend: _friend),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: 8),
        // 亲密度等级
        Card(
          margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '亲密度等级',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.goldLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Lv.${_friend.friendshipLevel}',
                        style: TextStyle(
                          color: AppColors.gold,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                LinearProgressIndicator(
                  value: _friend.friendshipPoints != null 
                      ? (_friend.friendshipPoints! % 100) / 100
                      : (_friend.friendshipLevel % 10) / 10,
                  backgroundColor: AppColors.divider,
                  color: AppColors.gold,
                ),
                SizedBox(height: 8),
                if (_friendDetail?['friendship_detail'] != null)
                  Text(
                    '再${(_friend.friendshipPoints != null ? 100 - (_friend.friendshipPoints! % 100) : 100 - ((_friend.friendshipLevel % 10) * 10))}点亲密度可升级',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
              ],
            ),
          ),
        ),
        // 互动统计
        Card(
          margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '互动统计',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatCard('❤️', '收到点赞', '${_friend.likesReceived}'),
                    _buildStatCard('🤝', '成为好友', '${_daysSince(_friend.createdAt ?? DateTime.now())}天'),
                  ],
                ),
              ],
            ),
          ),
        ),
        // 互动按钮
        Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: Icon(Icons.favorite_border),
                  label: Text('点赞'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentLight,
                    foregroundColor: AppColors.accent,
                    padding: EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: _sendLike,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  icon: Icon(Icons.pets),
                  label: Text('猫咪互动'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: _sendCatInteraction,
                ),
              ),
            ],
          ),
        ),
        // 亲密度详情
        if (_friendDetail?['friendship_detail'] != null)
          Card(
            margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '亲密度详情',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 12),
                  ..._buildFriendshipDetail(),
                ],
              ),
            ),
          ),
        // 最近互动记录
        if (_friendDetail?['recent_interactions'] != null && 
            (_friendDetail!['recent_interactions'] as List).isNotEmpty)
          Card(
            margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '最近互动',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 12),
                  ...(_friendDetail!['recent_interactions'] as List<dynamic>).take(3).map((interaction) {
                    return ListTile(
                      leading: Icon(
                        _getInteractionIcon(interaction['type']),
                        color: _getInteractionColor(interaction['type']),
                      ),
                      title: Text(interaction['description'] ?? ''),
                      trailing: Text(
                        _formatTimeAgo(DateTime.parse(interaction['created_at'])),
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    );
                  }).toList(),
                ],
              ),
            ),
          ),
        // 无互动记录时显示真实空态，不再伪造假数据
        if (_friendDetail?['recent_interactions'] == null ||
            (_friendDetail!['recent_interactions'] as List).isEmpty)
          Card(
            margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(Icons.favorite_border, size: 40, color: const Color(0xFF90A0A5)),
                  SizedBox(height: 12),
                  Text(
                    '还没有互动记录',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  SizedBox(height: 6),
                  Text(
                    '点个赞或和猫咪互动，开启你们的故事吧',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF90A0A5)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStatCard(String icon, String label, String value) {
    return Column(
      children: [
        Text(icon, style: TextStyle(fontSize: 24)),
        SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  List<Widget> _buildFriendshipDetail() {
    final detail = _friendDetail?['friendship_detail'];
    if (detail == null) return [];
    
    return [
      ListTile(
        leading: Icon(Icons.emoji_events, color: AppColors.gold),
        title: Text('等级'),
        trailing: Text('${detail['level'] ?? _friend.friendshipLevel}'),
      ),
      ListTile(
        leading: Icon(Icons.star, color: AppColors.gold),
        title: Text('亲密度点数'),
        trailing: Text('${detail['points'] ?? _friend.friendshipPoints ?? (_friend.friendshipLevel * 100)}'),
      ),
      ListTile(
        leading: Icon(Icons.trending_up, color: AppColors.success),
        title: Text('升级所需'),
        trailing: Text('${detail['points_to_next_level'] ?? (100 - ((_friend.friendshipPoints ?? (_friend.friendshipLevel * 100)) % 100))}点'),
      ),
    ];
  }

  String _formatTimeAgo(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);
    
    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}分钟前';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}小时前';
    } else {
      return '${difference.inDays}天前';
    }
  }

  int _daysSince(DateTime date) {
    return DateTime.now().difference(date).inDays;
  }

  IconData _getInteractionIcon(String type) {
    switch (type) {
      case 'like':
        return Icons.favorite;
      case 'cat_interaction':
        return Icons.pets;
      case 'message':
        return Icons.chat;
      default:
        return Icons.thumb_up;
    }
  }

  Color _getInteractionColor(String type) {
    switch (type) {
      case 'like':
        return AppColors.accent;
      case 'cat_interaction':
        return AppColors.success;
      case 'message':
        return AppColors.info;
      default:
        return AppColors.gold;
    }
  }
}