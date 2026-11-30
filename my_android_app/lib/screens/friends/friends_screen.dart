// C:\Users\35655\my_android_app\lib\screens\friends\friends_screen.dart
import 'package:flutter/material.dart';
import 'friend_avatar.dart';
import 'friend_request.dart';
import 'friend_profile.dart';
import 'private_chat_screen.dart';
import 'models/friend_model.dart';
import '../../services/friend_api_service.dart';
import '../../theme/app_theme.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({Key? key}) : super(key: key);

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  int _selectedIndex = 0;
  
  final FriendApiService _apiService = FriendApiService();
  
  final Color _macaronMint = AppColors.primary;
  final Color _macaronPink = AppColors.accentLight;
  final Color _macaronYellow = AppColors.goldLight;
  final Color _macaronBlue = AppColors.infoLight;
  final Color _macaronLavender = AppColors.accentSoft;
  final Color _macaronCoral = AppColors.accent;
  final Color _macaronGreen = AppColors.primaryLight;
  final Color _macaronPurple = AppColors.primaryPale;
  
  final Color _primaryColor = AppColors.primary;
  
  List<Friend> _friends = [];
  List<FriendRequest> _friendRequests = [];
  List<FriendInteraction> _recentInteractions = [];
  TodayStats? _todayStats;
  
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';
  // 好友申请接口的局部错误，不影响好友列表
  String? _requestError;
  // 已发起的好友申请（用户 id），供搜索结果显示"已申请"
  final Set<int> _sentRequestIds = <int>{};

  // 好友列表分页状态
  final ScrollController _friendScrollController = ScrollController();
  int _friendPage = 1;
  int _friendTotalPages = 1;
  int _friendTotal = 0;
  bool _isLoadingMore = false;
  bool get _hasMoreFriends => _friendPage < _friendTotalPages;

  @override
  void initState() {
    super.initState();
    _friendScrollController.addListener(_onFriendScroll);
    _loadData();
  }

  @override
  void dispose() {
    _friendScrollController.removeListener(_onFriendScroll);
    _friendScrollController.dispose();
    super.dispose();
  }

  void _onFriendScroll() {
    if (!_friendScrollController.hasClients) return;
    if (_friendScrollController.position.pixels >=
            _friendScrollController.position.maxScrollExtent - 80 &&
        !_isLoadingMore &&
        _hasMoreFriends) {
      _loadMoreFriends();
    }
  }

  Future<void> _loadMoreFriends() async {
    if (_isLoadingMore || !_hasMoreFriends) return;
    setState(() => _isLoadingMore = true);
    await _loadFriends(page: _friendPage + 1, append: true);
    if (mounted) setState(() => _isLoadingMore = false);
  }
  
  Future<void> _loadData() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    
    try {
      await Future.wait([
        _loadFriends(),
        _loadFriendRequests(),
        _loadTodayStats(),
      ]);
      // 好友列表就绪后再拉取最近互动
      await _loadRecentInteractions();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _errorMessage = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  Future<void> _loadFriends({int page = 1, bool append = false}) async {
    try {
      final response = await _apiService.getFriendsList(page: page, pageSize: 20);
      if (response['success'] == true && mounted) {
        final data = response['data'];
        final items = (data is Map ? data['items'] : data) as List<dynamic>? ?? [];

        setState(() {
          final parsed = items
              .map((item) => Friend.fromJson(Map<String, dynamic>.from(item as Map)))
              .toList();
          if (append) {
            // 按 id 去重，避免重复加载
            final existing = _friends.map((f) => f.id).toSet();
            _friends.addAll(parsed.where((f) => !existing.contains(f.id)));
          } else {
            _friends = parsed;
          }
          if (data is Map) {
            _friendPage = data['page'] ?? page;
            _friendTotalPages = data['total_pages'] ?? 1;
            _friendTotal = data['total'] ?? _friends.length;
          }
        });
      } else {
        throw Exception(response['message'] ?? '加载好友列表失败');
      }
    } catch (e) {
      print('加载好友失败: $e');
      // 不伪造数据：保持空列表并记录错误，由错误视图提示重试
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage = '加载好友列表失败: $e';
        });
      }
    }
  }
  
  Future<void> _loadFriendRequests() async {
    try {
      final response = await _apiService.getFriendRequests(
        status: 'pending',
        page: 1,
        pageSize: 50,
      );
      if (response['success'] == true && mounted) {
        final data = response['data'];
        final items = (data is Map ? data['items'] : data) as List<dynamic>? ?? [];

        setState(() {
          _friendRequests = items
              .map((item) => FriendRequest.fromJson(Map<String, dynamic>.from(item as Map)))
              .toList();
          _requestError = null;
        });
      } else {
        throw Exception(response['message'] ?? '加载好友申请失败');
      }
    } catch (e) {
      print('加载好友申请失败: $e');
      // 仅记录申请模块的局部错误，不让整页好友列表变成错误页
      if (mounted) {
        setState(() {
          _requestError = '加载好友申请失败: $e';
        });
      }
    }
  }
  
  Future<void> _loadTodayStats() async {
    try {
      final response = await _apiService.getTodayStats();
      if (response['success'] == true && mounted) {
        final data = response['data'];
        
        setState(() {
          _todayStats = TodayStats.fromJson(data);
        });
      }
    } catch (e) {
      print('加载今日统计失败: $e');
    }
    // 失败时保留上次成功值；若从未成功则显示全 0，不伪造统计数据
    if (mounted && _todayStats == null) {
      setState(() {
        _todayStats = TodayStats(date: DateTime.now().toIso8601String());
      });
    }
  }
  
  Future<void> _loadRecentInteractions() async {
    if (_friends.isEmpty) {
      if (mounted) {
        setState(() {
          _recentInteractions = [];
        });
      }
      return;
    }

    final List<FriendInteraction> allInteractions = <FriendInteraction>[];

    for (final friend in _friends) {
      final friendId = friend.id;

      try {
        final response = await _apiService.getInteractionHistory(friendId, limit: 20);
        if (response['success'] == true) {
          final data = response['data'] as List<dynamic>;
          for (final item in data) {
            final interaction = FriendInteraction.fromJson(
              Map<String, dynamic>.from(item as Map),
            );
            // 互动记录可能未包含展示信息，用好友列表中的数据补齐
            interaction.friendName ??= friend.name;
            interaction.friendAvatar ??= friend.avatar;
            allInteractions.add(interaction);
          }
        }
      } catch (e) {
        print('加载好友 ${friend.name} 的互动记录失败: $e');
      }
    }

    allInteractions.sort((a, b) => b.time.compareTo(a.time));
    
    if (mounted) {
      setState(() {
        _recentInteractions = allInteractions.take(10).toList();
      });
    }
  }
  
  
  
  
  Color _getAvatarColor(int id) {
    final colors = [
      _macaronPink,
      _macaronMint,
      _macaronYellow,
      _macaronBlue,
      _macaronLavender,
      _macaronCoral,
      _macaronGreen,
      _macaronPurple,
    ];
    final index = id % colors.length;
    return colors[index];
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '好友',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: _primaryColor,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(20),
          ),
        ),
        actions: [
          Stack(
            children: [
              Container(
                margin: EdgeInsets.only(right: 8, top: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: Icon(Icons.person_add, color: Colors.white),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => FriendRequestScreen(
                          requests: _friendRequests,
                          onAccept: _acceptFriendRequest,
                          onReject: _rejectFriendRequest,
                          onRefresh: () async {
                            await _loadFriendRequests();
                          },
                          loadError: _requestError,
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (_friendRequests.isNotEmpty)
                Positioned(
                  right: 4,
                  top: 4,
                  child: Container(
                    padding: EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: _macaronCoral,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    constraints: BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    child: Text(
                      '${_friendRequests.length}',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          Container(
            margin: EdgeInsets.only(right: 12, top: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.3),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: Icon(Icons.search, color: Colors.white),
              onPressed: _searchFriends,
            ),
          ),
        ],
      ),
      body: _isLoading
          ? _buildLoadingView()
          : _hasError
              ? _buildErrorView()
              : Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white,
                        _macaronBlue.withOpacity(0.1),
                      ],
                    ),
                  ),
                  child: IndexedStack(
                    index: _selectedIndex,
                    children: [
                      _buildFriendList(),
                      _buildInteractionHistory(),
                    ],
                  ),
                ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: [
            BoxShadow(
              color: AppColors.divider,
              blurRadius: 10,
              offset: Offset(0, -5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          child: BottomNavigationBar(
            currentIndex: _selectedIndex,
            onTap: (index) {
              setState(() {
                _selectedIndex = index;
              });
            },
            items: [
              BottomNavigationBarItem(
                icon: Icon(Icons.group),
                label: '好友',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.favorite),
                label: '互动',
              ),
            ],
            selectedItemColor: _primaryColor,
            unselectedItemColor: AppColors.textSecondary,
            backgroundColor: Colors.white,
            showUnselectedLabels: true,
            type: BottomNavigationBarType.fixed,
            elevation: 0,
          ),
        ),
      ),
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton(
              onPressed: _addFriend,
              backgroundColor: _primaryColor,
              child: Icon(Icons.person_add, color: Colors.white),
            )
          : null,
    );
  }
  
  Widget _buildLoadingView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: _primaryColor),
          SizedBox(height: 20),
          Text('加载中...', style: TextStyle(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
  
  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 80, color: AppColors.textSecondary),
          SizedBox(height: 20),
          Text('加载失败', style: TextStyle(fontSize: 18, color: AppColors.textSecondary)),
          SizedBox(height: 10),
          Text(_errorMessage, style: TextStyle(color: AppColors.textSecondary)),
          SizedBox(height: 30),
          ElevatedButton(
            onPressed: _loadData,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
            ),
            child: Text('重试'),
          ),
        ],
      ),
    );
  }
  
  Widget _buildFriendList() {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.all(16),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(25),
              boxShadow: [
                BoxShadow(
                  color: _primaryColor.withOpacity(0.1),
                  blurRadius: 10,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    readOnly: true,
                    onTap: _searchFriends,
                    decoration: InputDecoration(
                      hintText: '搜索用户...',
                      hintStyle: TextStyle(color: AppColors.textSecondary),
                      prefixIcon: Icon(Icons.search, color: _primaryColor),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Container(
          margin: EdgeInsets.symmetric(horizontal: 16),
          padding: EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: _primaryColor.withOpacity(0.1),
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem('好友', '$_friendTotal', _macaronPink),
              _buildStatItem('在线(本页)', '${_friends.where((f) => f.isOnline).length}', _macaronMint),
              _buildStatItem('亲密度', '最高${_friends.isEmpty ? 0 : _friends.fold(0, (prev, f) => f.friendshipLevel > prev ? f.friendshipLevel : prev)}级', _macaronYellow),
            ],
          ),
        ),
        SizedBox(height: 16),
        Expanded(
          child: _friends.isEmpty
              ? _buildEmptyView()
              : RefreshIndicator(
                  onRefresh: () => _loadFriends(page: 1),
                  color: _primaryColor,
                  child: ListView.builder(
                    controller: _friendScrollController,
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _friends.length + (_hasMoreFriends ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _friends.length) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: _isLoadingMore
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: _primaryColor,
                                    ),
                                  )
                                : Text('上拉加载更多',
                                    style: TextStyle(
                                        color: AppColors.textSecondary, fontSize: 12)),
                          ),
                        );
                      }
                      return _buildFriendItem(_friends[index]);
                    },
                  ),
                ),
        ),
      ],
    );
  }
  
  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: _macaronPink.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.group,
              size: 60,
              color: _macaronPink,
            ),
          ),
          SizedBox(height: 24),
          Text(
            '暂无好友',
            style: TextStyle(
              fontSize: 18,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 12),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              '还没有好友，去搜索添加吧',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: const Color(0xFF90A0A5),
                fontSize: 14,
              ),
            ),
          ),
          SizedBox(height: 24),
          ElevatedButton(
            onPressed: _addFriend,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: Text('添加好友'),
          ),
        ],
      ),
    );
  }
  
  Widget _buildFriendItem(Friend friend) {
    return Container(
      margin: EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: _getAvatarColor(friend.id).withOpacity(0.1),
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        leading: Stack(
          children: [
            Hero(
              tag: 'friend_avatar_${friend.id}',
              child: FriendAvatar(
                avatar: friend.avatar,
                name: friend.name,
                radius: 24,
                backgroundColor: _getAvatarColor(friend.id),
                textStyle: const TextStyle(fontSize: 24),
              ),
            ),
            if (friend.isOnline)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: _macaronMint,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.divider,
                        blurRadius: 2,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            Expanded(
              child: Hero(
                tag: 'friend_name_${friend.id}',
                child: Material(
                  type: MaterialType.transparency,
                  child: Text(
                    friend.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: 8),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [_macaronYellow, _macaronCoral],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Lv.${friend.friendshipLevel}',
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 4),
            Text(
              friend.status,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            SizedBox(height: 6),
            Row(
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: _macaronPink.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.favorite, size: 12, color: _macaronCoral),
                      SizedBox(width: 2),
                      Text(
                        '${friend.likesReceived}',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              decoration: BoxDecoration(
                color: _macaronPink.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: Icon(Icons.favorite_border, size: 18),
                color: _macaronCoral,
                onPressed: () => _sendLike(friend),
              ),
            ),
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert, color: _primaryColor),
              onSelected: (value) => _handleFriendAction(value, friend),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'profile',
                  child: Row(
                    children: [
                      Icon(Icons.person, size: 18, color: _macaronMint),
                      SizedBox(width: 8),
                      Text('查看资料'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'chat',
                  child: Row(
                    children: [
                      Icon(Icons.chat, size: 18, color: _macaronLavender),
                      SizedBox(width: 8),
                      Text('发送消息'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete, size: 18, color: AppColors.danger),
                      SizedBox(width: 8),
                      Text('删除好友'),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        onTap: () => _viewFriendProfile(friend),
      ),
    );
  }
  
  Widget _buildInteractionHistory() {
    return RefreshIndicator(
      onRefresh: () async {
        await _loadRecentInteractions();
        await _loadTodayStats();
      },
      color: _primaryColor,
      child: ListView(
        padding: EdgeInsets.all(16),
        children: [
          if (_todayStats != null)
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [_macaronPink, _macaronYellow.withOpacity(0.8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: _macaronPink.withOpacity(0.3),
                    blurRadius: 10,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '今日互动统计',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildTodayStat('点赞', '${_todayStats?.likesSent ?? 0}', _macaronCoral),
                        _buildTodayStat('猫咪互动', '${_todayStats?.catInteractionsSent ?? 0}', _macaronBlue),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          SizedBox(height: 24),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '最近互动',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          SizedBox(height: 16),
          if (_recentInteractions.isEmpty)
            _buildEmptyInteractionsView()
          else
            ..._recentInteractions.asMap().entries.map((entry) {
              final index = entry.key;
              final interaction = entry.value;
              final colors = [_macaronPink, _macaronMint, _macaronYellow, _macaronBlue, _macaronLavender];
              final colorIndex = index % colors.length;
              
              return Container(
                margin: EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: colors[colorIndex].withOpacity(0.1),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: colors[colorIndex].withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: ListTile(
                  leading: FriendAvatar(
                    avatar: interaction.friendAvatar ?? '👤',
                    name: interaction.friendName,
                    radius: 22,
                    backgroundColor: colors[colorIndex],
                    textStyle: const TextStyle(fontSize: 20),
                  ),
                  title: Text(
                    interaction.friendName ?? '好友',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    interaction.description ?? interaction.defaultDescription,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  trailing: Container(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors[colorIndex].withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _formatTimeAgo(interaction.time),
                      style: TextStyle(
                        fontSize: 11,
                        color: colors[colorIndex],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
  
  Widget _buildEmptyInteractionsView() {
    return Container(
      padding: EdgeInsets.all(40),
      child: Column(
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: _macaronBlue.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.favorite_border,
              size: 50,
              color: _macaronBlue,
            ),
          ),
          SizedBox(height: 24),
          Text(
            '暂无互动记录',
            style: TextStyle(
              fontSize: 16,
              color: AppColors.textSecondary,
            ),
          ),
          SizedBox(height: 12),
          Text(
            '和好友互动一下吧！',
            style: TextStyle(
              color: const Color(0xFF90A0A5),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Container(
          padding: EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            shape: BoxShape.circle,
          ),
          child: Icon(
            _getStatIcon(label),
            color: color,
            size: 20,
          ),
        ),
        SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  IconData _getStatIcon(String label) {
    switch (label) {
      case '好友':
        return Icons.group;
      case '在线':
      case '在线(本页)':
        return Icons.circle;
      case '亲密度':
        return Icons.favorite;
      default:
        return Icons.thumb_up;
    }
  }

  Widget _buildTodayStat(String label, String value, Color color) {
    return Column(
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.3),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Icon(
              label == '点赞' ? Icons.favorite : Icons.pets,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
        SizedBox(height: 12),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: Colors.white.withOpacity(0.9),
          ),
        ),
      ],
    );
  }

  void _searchFriends() {
    showSearch(
      context: context,
      delegate: FriendSearchDelegate(
        friends: _friends,
        onSelectFriend: _viewFriendProfile,
        getAvatarColor: _getAvatarColor,
        onAddFriend: _submitAddFriend,
        sentRequestIds: _sentRequestIds,
      ),
    );
  }

  /// 从搜索结果直接向用户发起好友申请
  Future<void> _submitAddFriend(int toUserId, String name) async {
    _apiService.showLoading('发送中...');
    try {
      final response = await _apiService.sendFriendRequest(toUserId: toUserId);
      _apiService.hideLoading();
      if (response['success'] == true) {
        _sentRequestIds.add(toUserId);
        await _loadFriendRequests();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('已向 $name 发送好友申请'),
              backgroundColor: _primaryColor,
            ),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              response['message'] ?? '发送失败',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } catch (e) {
      _apiService.hideLoading();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('发送失败: $e'), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  void _addFriend() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (context) {
        return AddFriendDialog(onFriendAdded: _handleFriendAdded);
      },
    );
  }

  void _viewFriendProfile(Friend friend) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FriendProfileScreen(
          friend: friend,
          // 点赞请求由资料页发出，这里只刷新本地展示，避免重复 POST
          onLiked: () {
            if (mounted) setState(() {});
          },
          onRefresh: () async {
            await _loadData();
          },
        ),
      ),
    );
  }

  Future<void> _sendLike(Friend friend) async {
    _apiService.showLoading('点赞中...');
    
    try {
      final response = await _apiService.sendLike(
        friendId: friend.id,
        type: 'normal',
      );
      
      _apiService.hideLoading();
      
      if (response['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.favorite, color: Colors.white),
                SizedBox(width: 8),
                Text('已给${friend.name}点赞 ❤️'),
              ],
            ),
            backgroundColor: _macaronCoral,
            duration: Duration(seconds: 2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
        
        // 更新本地数据
        if (mounted) {
          setState(() {
            friend.likesReceived++;
          });
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              response['message'],
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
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

  Future<void> _handleFriendAction(String action, Friend friend) async {
    switch (action) {
      case 'profile':
        _viewFriendProfile(friend);
        break;
      case 'chat':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PrivateChatScreen(friend: friend),
          ),
        );
        break;
      case 'delete':
        await _showDeleteFriendDialog(friend);
        break;
    }
  }

  Future<void> _showDeleteFriendDialog(Friend friend) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('确认删除'),
        content: Text('确定要删除好友 ${friend.name} 吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('删除', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    
    if (result == true) {
      _apiService.showLoading('删除中...');
      
      try {
        final response = await _apiService.deleteFriend(friend.id);
        _apiService.hideLoading();
        
        if (response['success'] == true) {
          if (mounted) {
            setState(() {
              _friends.removeWhere((f) => f.id == friend.id);
            });
          }
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('已删除好友 ${friend.name}'),
              backgroundColor: _macaronCoral,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
              response['message'],
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
              backgroundColor: AppColors.danger,
            ),
          );
        }
      } catch (e) {
        _apiService.hideLoading();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('删除好友失败: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Future<bool> _acceptFriendRequest(FriendRequest request) async {
    _apiService.showLoading('处理中...');
    
    try {
      final response = await _apiService.acceptFriendRequest(request.id);
      _apiService.hideLoading();
      
      if (response['success'] == true) {
        if (mounted) {
          setState(() {
            _friendRequests.removeWhere((req) => req.id == request.id);
          });
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 8),
                Text('已接受${request.fromUserName}的好友申请'),
              ],
        ),
            backgroundColor: _macaronMint,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
        
        // 刷新好友列表
        await _loadFriends();
        return true;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              response['message'],
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } catch (e) {
      _apiService.hideLoading();
      // 失败时不修改本地数据，仅提示真实错误
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('接受好友申请失败: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
    return false;
  }

  Future<bool> _rejectFriendRequest(FriendRequest request) async {
    _apiService.showLoading('处理中...');
    
    try {
      final response = await _apiService.rejectFriendRequest(request.id);
      _apiService.hideLoading();
      
      if (response['success'] == true) {
        if (mounted) {
          setState(() {
            _friendRequests.removeWhere((req) => req.id == request.id);
          });
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.cancel, color: Colors.white),
                SizedBox(width: 8),
                Text('已拒绝${request.fromUserName}的好友申请'),
              ],
            ),
            backgroundColor: AppColors.divider,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
        return true;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              response['message'],
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } catch (e) {
      _apiService.hideLoading();
      // 失败时不修改本地数据，仅提示真实错误
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('拒绝好友申请失败: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
    return false;
  }

  Future<void> _handleFriendAdded() async {
    // 刷新数据
    await _loadFriendRequests();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('好友申请已发送'),
        backgroundColor: _primaryColor,
      ),
    );
  }

  String _formatTimeAgo(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);
    
    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}分钟前';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}小时前';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}天前';
    } else {
      return '${difference.inDays ~/ 7}周前';
    }
  }
}

/// 搜索结果及失败信息：用 error 区分"搜索失败"与"真实空结果"
class _SearchResult {
  final List<SearchUser> users;
  final String? error;

  const _SearchResult(this.users, this.error);
}

class FriendSearchDelegate extends SearchDelegate<String> {
  final List<Friend> friends;
  final Function(Friend) onSelectFriend;
  final Color Function(int) getAvatarColor;
  final Future<void> Function(int toUserId, String name) onAddFriend;
  final Set<int> sentRequestIds;

  final FriendApiService _apiService = FriendApiService();
  String _lastQuery = '';
  Future<_SearchResult>? _searchFuture;

  FriendSearchDelegate({
    required this.friends,
    required this.onSelectFriend,
    required this.getAvatarColor,
    required this.onAddFriend,
    required this.sentRequestIds,
  });

  /// 调用后端按用户名/状态搜索全站用户（仅当关键词变化时发起新请求）
  Future<_SearchResult> _doSearch(String keyword) async {
    try {
      final response = await _apiService.searchUsers(keyword: keyword.trim());
      if (response['success'] == true) {
        final data = response['data'];
        final list = (data is Map ? data['users'] : data) as List<dynamic>? ?? [];
        return _SearchResult(
          list
              .map((item) => SearchUser.fromJson(Map<String, dynamic>.from(item as Map)))
              .toList(),
          null,
        );
      }
      return _SearchResult(<SearchUser>[], response['message'] ?? '搜索失败');
    } catch (e) {
      return _SearchResult(<SearchUser>[], '搜索失败: $e');
    }
  }

  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      Container(
        margin: EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.2),
          shape: BoxShape.circle,
        ),
        child: IconButton(
          icon: Icon(Icons.clear, color: AppColors.primary),
          onPressed: () {
            query = '';
          },
        ),
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return Container(
      margin: EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.2),
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: Icon(Icons.arrow_back, color: AppColors.primary),
        onPressed: () {
          close(context, '');
        },
      ),
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    final keyword = query.trim();
    // 先展示本地好友命中，再展示后端全站搜索结果
    final localResults = friends.where((friend) =>
        friend.name.toLowerCase().contains(query.toLowerCase()) ||
        friend.status.toLowerCase().contains(query.toLowerCase())).toList();

    if (keyword.isEmpty) {
      return _buildResultList(context, localResults, const <SearchUser>[]);
    }

    // 关键词变化时创建新的搜索 Future，避免重复请求
    if (_lastQuery != keyword) {
      _lastQuery = keyword;
      _searchFuture = _doSearch(keyword);
    }

    // SearchDelegate 无 notifyListeners，用 StatefulBuilder 驱动重试后的重建
    return StatefulBuilder(
      builder: (context, refreshState) {
        return FutureBuilder<_SearchResult>(
          future: _searchFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: AppColors.primary));
            }
            final result = snapshot.data;
            if (snapshot.hasError || result == null || result.error != null) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline, size: 48,
                        color: AppColors.textSecondary.withOpacity(0.6)),
                    const SizedBox(height: 12),
                    const Text('搜索失败，请重试',
                        style: TextStyle(color: AppColors.textSecondary)),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        refreshState(() {
                          _searchFuture = _doSearch(keyword);
                        });
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                      child: const Text('重试'),
                    ),
                  ],
                ),
              );
            }
            return _buildResultList(context, localResults, result.users,
                refreshState: refreshState);
          },
        );
      },
    );
  }

  Widget _buildResultList(
    BuildContext context,
    List<Friend> localResults,
    List<SearchUser> remoteResults, {
    StateSetter? refreshState,
  }) {
    final merged = <Widget>[];
    final remoteIds = remoteResults.map((u) => u.id).toSet();
    for (final friend in localResults) {
      if (remoteIds.contains(friend.id)) continue;
      merged.add(_buildLocalResultTile(context, friend));
    }
    for (final user in remoteResults) {
      merged.add(_buildRemoteResultTile(context, user, refreshState));
    }

    if (merged.isEmpty) {
      return const Center(child: Text('没有找到相关用户', style: TextStyle(color: AppColors.textSecondary)));
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, AppColors.infoLight.withOpacity(0.3)],
        ),
      ),
      child: ListView.builder(
        padding: EdgeInsets.all(16),
        itemCount: merged.length,
        itemBuilder: (context, index) => merged[index],
      ),
    );
  }

  Widget _buildLocalResultTile(BuildContext context, Friend friend) {
    return Container(
      margin: EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: AppColors.divider, blurRadius: 8, offset: Offset(0, 4))],
      ),
      child: ListTile(
        leading: FriendAvatar(
          avatar: friend.avatar,
          name: friend.name,
          backgroundColor: getAvatarColor(friend.id),
        ),
        title: Text(friend.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Text(friend.status, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Icon(Icons.chevron_right, color: AppColors.primary),
        onTap: () {
          onSelectFriend(friend);
          close(context, friend.name);
        },
      ),
    );
  }

  Widget _buildRemoteResultTile(
    BuildContext context,
    SearchUser user,
    StateSetter? refreshState,
  ) {
    return Container(
      margin: EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: AppColors.divider, blurRadius: 8, offset: Offset(0, 4))],
      ),
      child: ListTile(
        leading: FriendAvatar(
          avatar: user.avatar ?? '👤',
          name: user.username,
          backgroundColor: AppColors.infoLight,
          textStyle: const TextStyle(fontSize: 20),
        ),
        title: Text(user.username, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Text(user.status.isEmpty ? 'Lv.${user.level}' : user.status, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: user.isFriend
            ? const Icon(Icons.check_circle, color: AppColors.primary)
            : sentRequestIds.contains(user.id)
                ? OutlinedButton(
                    onPressed: null,
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: const Size(0, 32),
                    ),
                    child: const Text('已申请'),
                  )
                : ElevatedButton.icon(
                    icon: const Icon(Icons.person_add, size: 16),
                    label: const Text('添加'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: Size(0, 32),
                    ),
                    onPressed: () async {
                      await onAddFriend(user.id, user.username);
                      // Set 为共享引用，发送成功后刷新按钮状态
                      refreshState?.call(() {});
                    },
                  ),
        onTap: () {
          if (user.isFriend) onSelectFriend(user.toFriend());
          close(context, user.username);
        },
      ),
    );
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    // 输入时本地联想；点击键盘搜索按钮后 showResults 会走网络全站搜索
    final Iterable<Friend> suggestions = query.isEmpty
        ? friends.take(5)
        : friends.where((friend) =>
            friend.name.toLowerCase().contains(query.toLowerCase()));

    if (query.trim().isNotEmpty) {
      return Column(
        children: [
          ListTile(
            leading: Icon(Icons.search, color: AppColors.primary),
            title: Text(
              '搜索全站用户 "$query"',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Icon(Icons.chevron_right, color: AppColors.primary),
            onTap: () => showResults(context),
          ),
          Expanded(child: _buildSuggestionList(suggestions)),
        ],
      );
    }

    return _buildSuggestionList(suggestions);
  }

  Widget _buildSuggestionList(Iterable<Friend> suggestions) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white,
            AppColors.infoLight.withOpacity(0.3),
          ],
        ),
      ),
      child: ListView.builder(
        padding: EdgeInsets.all(16),
        itemCount: suggestions.length,
        itemBuilder: (context, index) {
          final friend = suggestions.elementAt(index);
          return Container(
            margin: EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: AppColors.divider,
                  blurRadius: 8,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: ListTile(
              leading: FriendAvatar(
                avatar: friend.avatar,
                name: friend.name,
                backgroundColor: getAvatarColor(friend.id),
              ),
              title: Text(
                friend.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              subtitle: Text(
                friend.status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () {
                query = friend.name;
                showResults(context);
              },
            ),
          );
        },
      ),
    );
  }
}

class AddFriendDialog extends StatefulWidget {
  final VoidCallback onFriendAdded;
  
  const AddFriendDialog({Key? key, required this.onFriendAdded}) : super(key: key);
  
  @override
  _AddFriendDialogState createState() => _AddFriendDialogState();
}

class _AddFriendDialogState extends State<AddFriendDialog> {
  final FriendApiService _apiService = FriendApiService();
  final TextEditingController _userIdController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  
  @override
  void dispose() {
    _userIdController.dispose();
    _messageController.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                children: [
                  Center(
                    child: Container(
                      width: 50,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.divider,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  SizedBox(height: 20),
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.person_add, color: AppColors.primary),
                      ),
                      SizedBox(width: 12),
                      Text(
                        '添加好友',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: TextFormField(
                controller: _userIdController,
                decoration: InputDecoration(
                  labelText: '用户ID',
                  labelStyle: TextStyle(color: AppColors.textSecondary),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.primary.withOpacity(0.3)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.primary),
                  ),
                  prefixIcon: Icon(Icons.person, color: AppColors.primary),
                  filled: true,
                  fillColor: Colors.white,
                  hintText: '请输入用户ID',
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return '请输入用户ID';
                  }
                  if (int.tryParse(value) == null) {
                    return '请输入有效的数字ID';
                  }
                  return null;
                },
              ),
            ),
            SizedBox(height: 16),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: TextFormField(
                controller: _messageController,
                decoration: InputDecoration(
                  labelText: '验证信息（可选）',
                  labelStyle: TextStyle(color: AppColors.textSecondary),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.primary.withOpacity(0.3)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.primary),
                  ),
                  hintText: '我是...想和你交朋友',
                  filled: true,
                  fillColor: Colors.white,
                ),
                maxLines: 3,
              ),
            ),
            SizedBox(height: 25),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      '取消',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                  SizedBox(width: 12),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.primary, AppColors.primaryLight],
                      ),
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withOpacity(0.3),
                          blurRadius: 6,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      onPressed: _sendFriendRequest,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      ),
                      child: Text(
                        '发送申请',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
  
  Future<void> _sendFriendRequest() async {
    if (_formKey.currentState?.validate() == true) {
      final userId = int.tryParse(_userIdController.text);
      if (userId == null) return;
      
      _apiService.showLoading('发送中...');
      
      try {
        final response = await _apiService.sendFriendRequest(
          toUserId: userId,
          message: _messageController.text,
        );
        
        _apiService.hideLoading();
        
        if (response['success'] == true) {
          Navigator.pop(context);
          widget.onFriendAdded();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
              response['message'],
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
              backgroundColor: AppColors.danger,
            ),
          );
        }
      } catch (e) {
        _apiService.hideLoading();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('发送好友申请失败: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }
}