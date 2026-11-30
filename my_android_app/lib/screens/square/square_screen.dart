// lib/screens/square/square_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_base/utils/currency.dart';
import '../../services/square_api_service.dart';
import '../../services/mission_service.dart';
import 'resonance_square.dart';
import 'user_stories.dart';
import 'fragment_capsule.dart';
import 'growth_garden.dart';
import '../../services/auth_service.dart';
import 'square_theme.dart';

class SquareScreen extends StatefulWidget {
  const SquareScreen({Key? key}) : super(key: key);

  @override
  State<SquareScreen> createState() => _SquareScreenState();
}

class _SquareScreenState extends State<SquareScreen> {
  int _selectedIndex = 0;
  bool _isLoading = false;
  bool _isOnline = true;
  int _notificationCount = 0;
  int _fishCoins = 0;
  // 钱包弹窗的真实收支流水（与广场共用同一余额）
  List<Map<String, dynamic>> _transactions = [];
  bool _isLoadingTransactions = false;
  
  // 本地缓存数据
  final List<Map<String, dynamic>> _cachedNotifications = [];
  final Map<String, dynamic> _cachedUserData = {};

  // 持有共鸣广场的 GlobalKey，发帖成功后直接调用其 state 刷新列表
  final GlobalKey<ResonanceSquareState> _resonanceKey =
      GlobalKey<ResonanceSquareState>();
  
  // 定义广场模块 - 初始化为空，在initState中填充
  late List<SquareModule> _modules;

  @override
  void initState() {
    super.initState();
    
    // 初始化模块，传入回调函数
    _modules = [
      SquareModule(
        id: 0,
        name: '共鸣广场',
        icon: Icons.emoji_emotions,
        color: SquareStyle.soft(0),
        screen: ResonanceSquare(
          key: _resonanceKey,
          onFishCoinsUpdated: _updateFishCoins,
        ),
        description: '分享心情故事，传递正能量',
      ),
      SquareModule(
        id: 1,
        name: '用户故事库',
        icon: Icons.book,
        color: SquareStyle.soft(1),
        screen: const UserStoriesScreen(key: ValueKey('user_stories')),
        description: '真实故事投稿，温暖心灵',
      ),
      SquareModule(
        id: 2,
        name: '碎片胶囊',
        icon: Icons.medical_services,
        color: SquareStyle.soft(2),
        screen: FragmentCapsuleScreen(
          key: const ValueKey('fragment_capsule'),
          onFishCoinsUpdated: _updateFishCoins,
        ),
        description: '30秒小课堂，轻松陪伴',
      ),
      SquareModule(
        id: 3,
        name: '咪的成长花园',
        icon: Icons.spa,
        color: SquareStyle.soft(3),
        screen: const GrowthGardenScreen(key: ValueKey('growth_garden')),
        description: '系统课程，解锁专属装扮',
      ),
    ];
    
    _initializeApp();
  }

  @override
  void dispose() {
    // 清理资源
    super.dispose();
  }

  // 安全的setState包装器
  void safeSetState(VoidCallback fn) {
    if (mounted) {
      setState(fn);
    }
  }

  Future<void> _initializeApp() async {
    // 检查登录状态
    final isLoggedIn = await AuthService.isLoggedIn();
    if (!isLoggedIn) {
      // 如果未登录，直接返回，让用户从HomeScreen登录
      return;
    }
    
    await _loadData();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    
    safeSetState(() => _isLoading = true);
    
    // 检查网络连接
    _isOnline = await SquareApiService.checkConnection();
    
    if (_isOnline) {
      try {
        // 上报"逛广场"任务进度（失败不影响页面加载）
        MissionService().reportSquare(count: 1).catchError((_) => <String, dynamic>{});
        await _loadUserData();
        if (!mounted) return;
        await _loadNotificationCount();
      } catch (e) {
        print('加载数据失败: $e');
        if (!mounted) return;
        _loadLocalData();
      }
    } else {
      if (!mounted) return;
      _loadLocalData();
    }
    
    if (mounted) {
      safeSetState(() => _isLoading = false);
    }
  }

  Future<void> _loadUserData() async {
    try {
      final userData = await SquareApiService.getSquareUserInfo();
      if (!mounted) return;
      
      safeSetState(() {
        _fishCoins = userData['fish_coins'] ?? 0;
      });
      
      // 缓存用户数据
      _cachedUserData.addAll(userData);
    } catch (e) {
      print('加载用户数据失败: $e');
    }
  }

  Future<void> _loadNotificationCount() async {
    try {
      final notificationsData = await SquareApiService.getNotifications(unreadOnly: true);
      final notifications = notificationsData['items'] ?? [];
      if (!mounted) return;
      
      safeSetState(() {
        _notificationCount = notifications.length;
      });
      
      // 缓存通知数据
      _cachedNotifications.clear();
      for (var item in notifications) {
        if (item is Map<String, dynamic>) {
          _cachedNotifications.add(item);
        }
      }
    } catch (e) {
      print('加载通知失败: $e');
    }
  }

  /// 真实"全部已读"：通过 SquareApiService 逐条调用后端已读接口。
  Future<void> _markAllNotificationsRead() async {
    if (!_isOnline) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('离线状态无法标记已读，请联网后重试'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    final marked = await SquareApiService.markAllNotificationsRead();
    if (!mounted) return;
    await _loadNotificationCount();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(marked > 0 ? '已将 $marked 条通知标为已读' : '暂无未读通知'),
        backgroundColor: marked > 0 ? Colors.green : Colors.orange,
      ),
    );
  }

  // 添加的_loadLocalData方法
  void _loadLocalData() {
    print('加载本地缓存数据');
    
    // 加载缓存的用户数据
    if (_cachedUserData.isNotEmpty) {
      safeSetState(() {
        _fishCoins = _cachedUserData['fish_coins'] ?? 0;
      });
    } else {
      // 如果没有缓存数据，使用默认值
      safeSetState(() {
        _fishCoins = 0;
        _notificationCount = 0;
      });
    }
    
    // 显示离线提示
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('离线模式，使用缓存数据'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
      }
    });
  }

  Future<void> _refreshData() async {
    await _loadData();
  }

  void _showNetworkStatus() {
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              _isOnline ? Icons.wifi : Icons.wifi_off,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              _isOnline ? '已连接到服务器' : '离线模式，使用本地数据',
              style: const TextStyle(fontSize: 14),
            ),
          ],
        ),
        backgroundColor: _isOnline ? Colors.green : Colors.orange,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _showFishCoinsDialog(BuildContext context) async {
    if (!mounted) return;

    // 流水来自后端任务钱包，不再使用硬编码假数据
    if (_isOnline) {
      await _loadTransactions();
    }
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Text(AppCurrency.icon, style: TextStyle(fontSize: 22)),
            const SizedBox(width: 8),
            const Text('小鱼干钱包',
                style: TextStyle(
                    color: SquareStyle.text, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
              child: Column(
                children: [
                  Text(
                    AppCurrency.format(_fishCoins),
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: SquareStyle.gold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '当前小鱼干数量',
                    style: TextStyle(fontSize: 13, color: SquareStyle.textSub),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Divider(color: SquareStyle.textSub.withOpacity(0.18), height: 1),
            const SizedBox(height: 8),
            if (_isOnline) ...[
              if (_isLoadingTransactions)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_transactions.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    '暂无收支记录',
                    style: TextStyle(color: SquareStyle.textSub),
                  ),
                )
              else
                ..._transactions.map(_buildMissionTransactionItem).toList(),
            ] else ...[
              const Text(
                '离线模式，数据未同步',
                style: TextStyle(color: SquareStyle.textSub),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (!mounted) return;
              Navigator.pop(context);
            },
            child: const Text('关闭'),
          ),
          if (_isOnline)
            ElevatedButton.icon(
              icon: const Icon(Icons.sync),
              label: const Text('刷新'),
              onPressed: () async {
                await _loadUserData();
                await _loadTransactions();
                if (!mounted) return;
                Navigator.pop(context);
                _showFishCoinsDialog(context);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildTransactionItem(String title, String amount, Color color, IconData icon) {
    return ListTile(
      leading: Icon(icon, size: 24, color: color),
      title: Text(title,
          style: const TextStyle(fontSize: 14, color: SquareStyle.text)),
      trailing: Text(
        amount,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  /// 加载后端任务钱包的真实收支流水（失败时展示空态，不造假数据）
  Future<void> _loadTransactions() async {
    if (!mounted) return;
    safeSetState(() => _isLoadingTransactions = true);
    try {
      final result = await MissionService().getTransactions(page: 1, pageSize: 20);
      // 后端直接返回 {items: [...]}，这里兼容外层 data 包装
      final dynamic payload = result['data'] is Map ? result['data'] : result;
      final dynamic rawItems = payload is Map ? (payload['items'] ?? payload['data']) : null;
      final List<Map<String, dynamic>> items = [];
      if (rawItems is List) {
        for (final item in rawItems) {
          if (item is Map<String, dynamic>) items.add(item);
        }
      }
      if (!mounted) return;
      safeSetState(() {
        _transactions = items;
        _isLoadingTransactions = false;
      });
    } catch (e) {
      print('加载收支流水失败: $e');
      safeSetState(() {
        _transactions = [];
        _isLoadingTransactions = false;
      });
    }
  }

  /// 按后端流水结构（amount/type/description）渲染统一货币格式
  Widget _buildMissionTransactionItem(Map<String, dynamic> trans) {
    final bool isIncome = (trans['type'] ?? 'income').toString() == 'income';
    final dynamic rawAmount = trans['amount'];
    final num amount = rawAmount is num ? rawAmount : 0;
    final String description = (trans['description'] ?? '').toString();
    final String title = description.isNotEmpty
        ? description
        : (isIncome ? '收入' : '支出');
    final String value = '${isIncome ? '+' : '-'}${AppCurrency.format(amount)}';
    return _buildTransactionItem(
      title,
      value,
      isIncome ? SquareStyle.success : SquareStyle.danger,
      Icons.receipt_long,
    );
  }

  void _showNotificationsDialog() {
    if (!mounted) return;
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return NotificationSheet(
          isOnline: _isOnline,
          onRefresh: _refreshData,
          onMarkAllRead: () {
            Navigator.pop(context);
            _markAllNotificationsRead();
          },
          onNotificationRead: _loadNotificationCount,
          cachedNotifications: _cachedNotifications,
        );
      },
    );
  }

  // 公共方法：更新小鱼干余额（从子组件调用）
  void _updateFishCoins(int coins) {
    safeSetState(() {
      _fishCoins = coins;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.location_city, color: Colors.white),
            SizedBox(width: 8),
            Text(
              '共鸣广场',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        backgroundColor: SquareStyle.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          // 网络状态指示器
          IconButton(
            icon: Stack(
              children: [
                Icon(_isOnline ? Icons.wifi : Icons.wifi_off),
                if (_isLoading)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: SquareStyle.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            onPressed: () {
              _showNetworkStatus();
            },
            tooltip: _isOnline ? '在线' : '离线',
          ),
          // 小鱼干钱包
          IconButton(
            icon: Stack(
              children: [
                const Icon(Icons.account_balance_wallet),
                if (_fishCoins > 0)
                  Positioned(
                    right: 0,
                    top: -2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: SquareStyle.danger,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        AppCurrency.format(_fishCoins),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            onPressed: () {
              _showFishCoinsDialog(context);
            },
            tooltip: '小鱼干钱包',
          ),
          // 通知
          IconButton(
            icon: Stack(
              children: [
                const Icon(Icons.notifications),
                if (_notificationCount > 0)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: SquareStyle.danger,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Text(
                        _notificationCount > 99 ? '99+' : _notificationCount.toString(),
                        style: const TextStyle(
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
            onPressed: _showNotificationsDialog,
            tooltip: '通知',
          ),
        ],
      ),
      body: _isLoading
          ? _buildLoadingScreen()
          : IndexedStack(
              index: _selectedIndex,
              children: _modules.map((module) => module.screen).toList(),
            ),
      bottomNavigationBar: _buildBottomNavBar(),
      // 为FloatingActionButton添加唯一heroTag避免冲突
      floatingActionButton: _selectedIndex == 0 && _isOnline
          ? FloatingActionButton.extended(
              onPressed: () {
                // 跳转到发布帖子页面
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => PostCreateScreen(
                      onPostCreated: () {
                        // 真正刷新共鸣广场列表，确保新帖立即可见
                        _resonanceKey.currentState?.refreshPosts();
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('帖子发布成功！'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.add),
              label: const Text('发布帖子'),
              backgroundColor: SquareStyle.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              heroTag: 'square-screen-fab-${DateTime.now().millisecondsSinceEpoch}', // 唯一标签
            )
          : null,
    );
  }

  Widget _buildLoadingScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 20),
          const Text('正在连接到共鸣广场...'),
          const SizedBox(height: 10),
          Text(
            _isOnline ? '网络状态：在线' : '网络状态：离线',
            style: TextStyle(
              color: _isOnline ? Colors.green : Colors.orange,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavBar() {
    return BottomNavigationBar(
      currentIndex: _selectedIndex,
      onTap: (index) {
        safeSetState(() {
          _selectedIndex = index;
        });
      },
      type: BottomNavigationBarType.fixed,
      selectedItemColor: SquareStyle.primary,
      unselectedItemColor: SquareStyle.textSub,
      selectedLabelStyle: const TextStyle(fontSize: 14),
      unselectedLabelStyle: const TextStyle(fontSize: 12),
      items: _modules.map((module) {
        return BottomNavigationBarItem(
          icon: Icon(module.icon),
          label: module.name,
        );
      }).toList(),
    );
  }
}

class SquareModule {
  final int id;
  final String name;
  final IconData icon;
  final Color color;
  final Widget screen;
  final String description;

  SquareModule({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.screen,
    required this.description,
  });
}

// 通知页面组件
class NotificationSheet extends StatefulWidget {
  final bool isOnline;
  final VoidCallback onRefresh;
  final VoidCallback onMarkAllRead;
  final VoidCallback? onNotificationRead;
  final List<Map<String, dynamic>> cachedNotifications;

  const NotificationSheet({
    Key? key,
    required this.isOnline,
    required this.onRefresh,
    required this.onMarkAllRead,
    this.onNotificationRead,
    required this.cachedNotifications,
  }) : super(key: key);

  @override
  State<NotificationSheet> createState() => _NotificationSheetState();
}

class _NotificationSheetState extends State<NotificationSheet> {
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _loadNotifications() async {
    if (!mounted) return;
    
    if (!widget.isOnline) {
      // 离线时使用缓存数据
      if (mounted) {
        setState(() {
          _notifications = widget.cachedNotifications;
        });
      }
      return;
    }
    
    if (mounted) {
      setState(() => _isLoading = true);
    }
    
    try {
      final notificationsData = await SquareApiService.getNotifications();
      final items = notificationsData['items'] ?? [];
      
      // 安全转换为Map列表
      final List<Map<String, dynamic>> notifications = [];
      for (var item in items) {
        if (item is Map<String, dynamic>) {
          notifications.add(item);
        }
      }
      
      if (mounted) {
        setState(() {
          _notifications = notifications;
        });
      }
    } catch (e) {
      print('加载通知失败: $e');
      // 如果API调用失败，使用缓存数据
      if (mounted) {
        setState(() {
          _notifications = widget.cachedNotifications;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '通知',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: SquareStyle.text,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.refresh),
                      onPressed: () {
                        _loadNotifications();
                        widget.onRefresh();
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.done_all),
                      onPressed: widget.onMarkAllRead,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!widget.isOnline)
            Container(
              padding: const EdgeInsets.all(16),
              color: SquareStyle.warning.withOpacity(0.10),
              child: Row(
                children: [
                  const Icon(Icons.wifi_off, color: SquareStyle.warning),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      '离线模式，使用缓存数据',
                      style: TextStyle(color: SquareStyle.text),
                    ),
                  ),
                ],
              ),
            ),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_notifications.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 64),
              child: Column(
                children: [
                  Icon(Icons.notifications_none,
                      size: 64, color: SquareStyle.primary.withOpacity(0.35)),
                  const SizedBox(height: 16),
                  const Text(
                    '暂无通知',
                    style: TextStyle(color: SquareStyle.textSub),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '有新的互动时会通知你哦',
                    style: TextStyle(fontSize: 12, color: SquareStyle.textSub),
                  ),
                ],
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: _notifications.length,
                itemBuilder: (context, index) {
                  final notification = _notifications[index];
                  return NotificationItem(
                    notification: notification,
                    onTap: () async {
                      if (!widget.isOnline ||
                          notification['is_read'] == true) return;
                      final rawId = notification['id'];
                      final id = rawId is int ? rawId : int.tryParse('$rawId');
                      if (id == null || id <= 0) return;
                      try {
                        await SquareApiService.markNotificationRead(id);
                        if (!mounted) return;
                        setState(() {
                          notification['is_read'] = true;
                        });
                        // 只同步未读角标，不触发整页重载
                        widget.onNotificationRead?.call();
                      } catch (e) {
                        print('标记通知已读失败: $e');
                      }
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class NotificationItem extends StatelessWidget {
  final Map<String, dynamic> notification;
  final VoidCallback onTap;

  const NotificationItem({
    Key? key,
    required this.notification,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isRead = notification['is_read'] ?? false;
    final type = notification['type'] ?? 'system';
    final title = notification['title'] ?? '';
    final content = notification['content'] ?? '';
    final time = notification['created_at'] ?? DateTime.now().toIso8601String();

    IconData icon;
    Color color;
    
    switch (type) {
      case 'like':
        icon = Icons.favorite;
        color = SquareStyle.accent;
        break;
      case 'comment':
        icon = Icons.comment;
        color = SquareStyle.primary;
        break;
      case 'gift':
        icon = Icons.card_giftcard;
        color = SquareStyle.gold;
        break;
      case 'level_up':
        icon = Icons.star;
        color = SquareStyle.success;
        break;
      default:
        icon = Icons.notifications;
        color = SquareStyle.textSub;
    }

    return SoftCard(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Icon(icon, color: color, size: 20),
          ),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: SquareStyle.text,
            fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(content,
                style: const TextStyle(
                    fontSize: 13, color: SquareStyle.textSub)),
            const SizedBox(height: 4),
            Text(
              _formatTime(DateTime.parse(time)),
              style: const TextStyle(fontSize: 11, color: SquareStyle.textSub),
            ),
          ],
        ),
        trailing: !isRead
            ? Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: SquareStyle.danger,
                  shape: BoxShape.circle,
                ),
              )
            : null,
        onTap: onTap,
      ),
    );
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);
    
    if (difference.inSeconds < 60) {
      return '刚刚';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}分钟前';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}小时前';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}天前';
    } else {
      return '${time.year}-${time.month}-${time.day}';
    }
  }
}

// 发布帖子页面（简化版）
// 将 StatelessWidget 改为 StatefulWidget
class PostCreateScreen extends StatefulWidget {
  final VoidCallback onPostCreated;

  const PostCreateScreen({
    Key? key,
    required this.onPostCreated,
  }) : super(key: key);

  @override
  State<PostCreateScreen> createState() => _PostCreateScreenState();
}

class _PostCreateScreenState extends State<PostCreateScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();

  // 默认给一个后端认可的具体分类，避免帖子只躺在"全部"里不可见
  String _selectedCategory = '成长故事';
  static const List<String> _postCategories = [
    '焦虑陪伴',
    '抑郁陪伴',
    '成长故事',
    '感恩日记',
    '冥想分享',
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('发布帖子',
            style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5)),
        backgroundColor: SquareStyle.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: () async {
              // 发布帖子逻辑
              try {
                if (_titleController.text.isEmpty || 
                    _contentController.text.isEmpty) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('请填写标题和内容'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                  return;
                }

                await SquareApiService.createPost({
                  'title': _titleController.text,
                  'content': _contentController.text,
                  'category': _selectedCategory,
                });
                
                widget.onPostCreated();
                if (mounted) {
                  Navigator.pop(context);
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('发布失败: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: SquareStyle.primaryDark,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(SquareStyle.radius),
              ),
            ),
            child: const Text('发布', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: '标题',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide:
                      BorderSide(color: SquareStyle.primary.withOpacity(0.3)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide:
                      const BorderSide(color: SquareStyle.primary, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedCategory,
              decoration: InputDecoration(
                labelText: '帖子分类',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide:
                      BorderSide(color: SquareStyle.primary.withOpacity(0.3)),
                ),
              ),
              items: _postCategories
                  .map((category) => DropdownMenuItem<String>(
                        value: category,
                        child: Text(category),
                      ))
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedCategory = value);
                }
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _contentController,
              maxLines: 10,
              decoration: InputDecoration(
                labelText: '分享你的故事...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide:
                      BorderSide(color: SquareStyle.primary.withOpacity(0.3)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide:
                      const BorderSide(color: SquareStyle.primary, width: 1.5),
                ),
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}