// lib/screens/square/resonance_square.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:flutter_base/utils/currency.dart';
import '../../services/square_api_service.dart';
import 'square_avatar.dart';
import 'square_theme.dart';

class ResonanceSquare extends StatefulWidget {
  final Function(int)? onFishCoinsUpdated; // 添加回调函数参数

  const ResonanceSquare({
    Key? key,
    this.onFishCoinsUpdated, // 添加可选参数
  }) : super(key: key);

  @override
  State<ResonanceSquare> createState() => ResonanceSquareState();
}

class ResonanceSquareState extends State<ResonanceSquare> {
  bool _isLoading = false;
  bool _isOnline = true;
  int _currentPage = 1;
  final int _pageSize = 20;
  bool _hasMore = true;
  
  String _selectedCategory = '全部';
  final List<String> _categories = [
    '全部',
    '焦虑陪伴',
    '抑郁陪伴',
    '成长故事',
    '感恩日记',
    '冥想分享'
  ];
  
  // 帖子数据
  List<Post> _posts = [];
  final ScrollController _scrollController = ScrollController();
  
  // 礼物数据
  List<Map<String, dynamic>> _gifts = [];
  
  // 当前用户信息
  Map<String, dynamic>? _currentUser;

  @override
  void initState() {
    super.initState();
    _checkConnectionAndLoadData();
    
    // 监听滚动到底部加载更多
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    // 清理控制器
    _scrollController.dispose();
    super.dispose();
  }

  // 安全的setState包装器
  void safeSetState(VoidCallback fn) {
    if (mounted) {
      setState(fn);
    }
  }

  void _onScroll() {
    if (!mounted || _isLoading || !_hasMore) return;
    
    if (_scrollController.position.pixels >= 
        _scrollController.position.maxScrollExtent - 100) {
      _loadMorePosts();
    }
  }

  Future<void> _checkConnectionAndLoadData() async {
    if (!mounted) return;
    
    safeSetState(() {
      _isLoading = true;
    });
    
    try {
      // 测试后端连接
      final response = await SquareApiService.getSquareUserInfo();
      if (!mounted) return;
      
      safeSetState(() {
        _isOnline = true;
        _currentUser = response;
      });
    } catch (e) {
      print('后端连接失败: $e');
      if (!mounted) return;
      
      safeSetState(() {
        _isOnline = false;
      });
    }
    
    if (!mounted) return;
    await _loadInitialData();
  }

  /// 供外部（如发布帖子成功后）调用：重置分页并重新拉取帖子列表
  Future<void> refreshPosts() async {
    await _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    
    safeSetState(() {
      _isLoading = true;
      _posts.clear();
      _currentPage = 1;
      _hasMore = true;
    });
    
    if (_isOnline) {
      try {
        await _loadPostsFromApi();
        if (!mounted) return;
        await _loadGiftsFromApi();
      } catch (e) {
        print('API加载失败: $e');
        if (!mounted) return;
        _loadLocalData();
      }
    } else {
      if (!mounted) return;
      _loadLocalData();
    }
    
    if (mounted) {
      safeSetState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadPostsFromApi() async {
    try {
      final response = await SquareApiService.getPosts(
        category: _selectedCategory == '全部' ? null : _selectedCategory,
        page: _currentPage,
        pageSize: _pageSize,
      );
      
      // 确保response是Map类型
      Map<String, dynamic> responseData;
      if (response is Map<String, dynamic>) {
        responseData = response;
      } else {
        responseData = {
          'items': response is List ? response : [],
          'total': 0,
          'page': _currentPage,
          'page_size': _pageSize,
          'total_pages': 0,
        };
      }
      
      final items = responseData['items'] ?? [];
      final total = responseData['total'] ?? 0;
      
      // 安全的类型转换
      final List<Post> newPosts = [];
      for (var item in items) {
        if (item is Map<String, dynamic>) {
          try {
            newPosts.add(Post.fromJson(item));
          } catch (e) {
            print('解析帖子数据失败: $e');
          }
        }
      }
      
      if (!mounted) return;
      
      safeSetState(() {
        _posts.addAll(newPosts);
        _hasMore = _posts.length < total;
      });
    } catch (e) {
      print('加载帖子失败: $e');
      if (mounted) {
        safeSetState(() {
          _hasMore = false;
        });
      }
    }
  }

  Future<void> _loadMorePosts() async {
    if (!_hasMore || _isLoading || !mounted) return;
    
    safeSetState(() {
      _isLoading = true;
      _currentPage++;
    });
    
    try {
      final response = await SquareApiService.getPosts(
        category: _selectedCategory == '全部' ? null : _selectedCategory,
        page: _currentPage,
        pageSize: _pageSize,
      );
      
      if (!mounted) return;
      
      // 确保response是Map类型
      Map<String, dynamic> responseData;
      if (response is Map<String, dynamic>) {
        responseData = response;
      } else {
        responseData = {
          'items': response is List ? response : [],
          'total': 0,
          'page': _currentPage,
          'page_size': _pageSize,
          'total_pages': 0,
        };
      }
      
      final items = responseData['items'] ?? [];
      final total = responseData['total'] ?? 0;
      
      // 安全的类型转换
      final List<Post> newPosts = [];
      for (var item in items) {
        if (item is Map<String, dynamic>) {
          try {
            newPosts.add(Post.fromJson(item));
          } catch (e) {
            print('解析更多帖子数据失败: $e');
          }
        }
      }
      
      if (!mounted) return;
      
      safeSetState(() {
        _posts.addAll(newPosts);
        _hasMore = _posts.length < total;
        _isLoading = false;
      });
    } catch (e) {
      print('加载更多帖子失败: $e');
      if (mounted) {
        safeSetState(() {
          _currentPage--;
          _isLoading = false;
        });
      }
    }
  }

Future<void> _loadGiftsFromApi() async {
  try {
    List<Map<String, dynamic>> gifts = await SquareApiService.getGifts(activeOnly: true);
    
    // 添加调试信息，查看API返回的数据
    print('API返回了 ${gifts.length} 个礼物');
    
    // 对礼物进行去重处理
    gifts = _deduplicateGifts(gifts);
    
    print('去重后剩余 ${gifts.length} 个礼物');
    
    safeSetState(() {
      _gifts = gifts;
    });
    
    // 如果去重后没有礼物，使用本地数据
    if (_gifts.isEmpty) {
      print('去重后礼物列表为空，使用本地数据');
      _loadLocalGifts();
    }
    
  } catch (e) {
    print('加载礼物失败: $e');
    _loadLocalGifts();
  }
}

  void _loadLocalGifts() {
    safeSetState(() {
      _gifts = [
        {'id': 1, 'name': '小鱼干', 'icon': '🐟', 'price': 1, 'description': '基础小鱼干'},
        {'id': 2, 'name': '温暖抱抱', 'icon': '🤗', 'price': 5, 'description': '温暖的拥抱'},
        {'id': 3, 'name': '暖心花朵', 'icon': '🌸', 'price': 10, 'description': '温暖心灵的鲜花'},
        {'id': 4, 'name': '感恩勋章', 'icon': '🏅', 'price': 50, 'description': '感恩的心'},
        {'id': 5, 'name': '爱心礼盒', 'icon': '🎁', 'price': 100, 'description': '装满爱心的礼盒'},
      ];
    });
  }

  void _loadLocalData() {
    // 本地后备数据
    safeSetState(() {
      _posts = [
        Post(
          id: 1,
          user_id: 1,
          username: '温暖的阳光',
          avatar: '😊',
          title: '战胜焦虑的30天',
          content: '通过每天冥想和写感恩日记，我逐渐走出了焦虑的阴影。每天清晨5分钟冥想，睡前写3件感恩的事，我发现生活其实很美好。',
          image_url: null,
          category: '焦虑陪伴',
          tags: ['焦虑', '冥想', '日记'],
          likes: 128,
          comments: 34,
          gifts: 15,
          rating: 4.5,
          is_featured: true,
          is_liked: false,
          view_count: 1200,
          created_at: DateTime.now().subtract(const Duration(hours: 2)),
        ),
        Post(
          id: 2,
          user_id: 2,
          username: '勇敢的小鱼',
          avatar: '🐠',
          title: '失恋后的自我重建',
          content: '分手后我开始学习新技能，认识新朋友，发现生活还有很多美好。我开始学习画画、瑜伽，也参加了读书会，认识了很多有趣的人。',
          image_url: null,
          category: '成长故事',
          tags: ['失恋', '成长', '自我提升'],
          likes: 256,
          comments: 78,
          gifts: 32,
          rating: 4.8,
          is_featured: true,
          is_liked: true,
          view_count: 2500,
          created_at: DateTime.now().subtract(const Duration(hours: 5)),
        ),
        Post(
          id: 3,
          user_id: 3,
          username: '安静的书虫',
          avatar: '📚',
          title: '读书温暖心灵',
          content: '推荐几本帮助我度过低谷期的心理学书籍：《也许你该找个人聊聊》、《蛤蟆先生去看心理医生》、《被讨厌的勇气》。',
          image_url: null,
          category: '抑郁陪伴',
          tags: ['读书', '心理学', '暖心'],
          likes: 89,
          comments: 42,
          gifts: 12,
          rating: 4.2,
          is_featured: false,
          is_liked: false,
          view_count: 1800,
          created_at: DateTime.now().subtract(const Duration(days: 1)),
        ),
        Post(
          id: 4,
          user_id: 4,
          username: '感恩的心',
          avatar: '🙏',
          title: '我的感恩日记第100天',
          content: '坚持写感恩日记100天了，心态发生了巨大变化。今天感恩：1.阳光明媚的天气 2.家人的关心 3.健康的身体。',
          image_url: null,
          category: '感恩日记',
          tags: ['感恩', '日记', '积极心态'],
          likes: 156,
          comments: 23,
          gifts: 18,
          rating: 4.7,
          is_featured: true,
          is_liked: false,
          view_count: 2100,
          created_at: DateTime.now().subtract(const Duration(days: 2)),
        ),
        Post(
          id: 5,
          user_id: 5,
          username: '冥想者',
          avatar: '🧘‍♂️',
          title: '正念冥想的奇迹',
          content: '坚持冥想3个月，焦虑减少了80%。推荐「正念呼吸法」：吸气4秒，屏气7秒，呼气8秒，每天5分钟。',
          image_url: null,
          category: '冥想分享',
          tags: ['冥想', '正念', '呼吸法'],
          likes: 320,
          comments: 89,
          gifts: 45,
          rating: 4.9,
          is_featured: true,
          is_liked: true,
          view_count: 3500,
          created_at: DateTime.now().subtract(const Duration(days: 3)),
        ),
      ];
      
      _loadLocalGifts();
    });
  }

  void _onCategoryChanged(String category) {
    if (!mounted) return;
    
    safeSetState(() {
      _selectedCategory = category;
    });
    _loadInitialData();
  }

  Future<void> _loadCurrentUserInfo() async {
    if (!mounted) return;
    
    try {
      final userData = await SquareApiService.getSquareUserInfo();
      if (!mounted) return;
      
      safeSetState(() {
        _currentUser = userData;
      });
      
      // 使用回调函数更新父组件的小鱼干余额
      if (widget.onFishCoinsUpdated != null && userData['fish_coins'] != null) {
        widget.onFishCoinsUpdated!(userData['fish_coins']);
      }
    } catch (e) {
      print('加载用户信息失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _buildTopBar(),
          if (!_isOnline) _buildOfflineWarning(),
          _buildCategoryFilter(),
          Expanded(
            child: _isLoading && _posts.isEmpty
                ? _buildLoading()
                : _buildPostsList(),
          ),
        ],
      ),
      // 为FloatingActionButton添加唯一heroTag避免冲突
      floatingActionButton: FloatingActionButton(
        onPressed: _showPostDialog,
        backgroundColor: SquareStyle.primary,
        child: const Icon(Icons.add, color: Colors.white),
        heroTag: 'resonance-square-fab-${DateTime.now().millisecondsSinceEpoch}', // 唯一标签
      ),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('正在加载帖子...'),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return SquareHeader(
      image: 'assets/images/square/banner_resonance.jpg',
      title: '共鸣广场',
      subtitle: '分享你的暖心故事，传递温暖与希望',
      badge: SquareTag(
        label: '${_posts.length} 篇分享',
        icon: Icons.group,
        color: Colors.white,
      ),
      showBack: false,
    );
  }

  Widget _buildOfflineWarning() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: SquareStyle.warning.withOpacity(0.12),
      child: Row(
        children: [
          Icon(Icons.wifi_off, size: 16, color: SquareStyle.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '离线模式，使用本地数据',
              style: const TextStyle(color: SquareStyle.textSub, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: _checkConnectionAndLoadData,
            child: const Text('重试连接',
                style: TextStyle(fontSize: 12, color: SquareStyle.primary)),
          ),
        ],
      )
    );
  }

  Widget _buildCategoryFilter() {
    return Container(
      height: 56,
      color: SquareStyle.surface,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final category = _categories[index];
          final isSelected = category == _selectedCategory;
          
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(category),
              selected: isSelected,
              selectedColor: SquareStyle.primary.withOpacity(0.12),
              backgroundColor: SquareStyle.surface,
              side: BorderSide(color: SquareStyle.primary.withOpacity(0.18)),
              showCheckmark: false,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(SquareStyle.radius),
              ),
              onSelected: (selected) => _onCategoryChanged(category),
              labelStyle: TextStyle(
                fontSize: 13,
                color: isSelected ? SquareStyle.primary : SquareStyle.text,
              ),
            ),
          );
        },
      )
    );
  }

  Widget _buildPostsList() {
    if (_posts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox,
                size: 64, color: SquareStyle.textSub.withOpacity(0.5)),
            const SizedBox(height: 16),
            const Text(
              '暂无帖子',
              style: TextStyle(color: SquareStyle.textSub, fontSize: 18),
            ),
            const SizedBox(height: 8),
            const Text(
              '快来分享你的故事吧',
              style: TextStyle(color: SquareStyle.textSub, fontSize: 12),
            ),
          ],
        ),
      );
    }
    
    return RefreshIndicator(
      onRefresh: _checkConnectionAndLoadData,
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: _posts.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= _posts.length) {
            return _buildLoadMoreIndicator();
          }
          return _buildPostCard(_posts[index]);
        },
      ),
    );
  }

  Widget _buildLoadMoreIndicator() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: _isLoading
            ? const CircularProgressIndicator()
            : TextButton(
                onPressed: _loadMorePosts,
                child: const Text('加载更多'),
              ),
      ),
    );
  }

  Widget _buildPostCard(Post post) {
    return SoftCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 用户信息
          ListTile(
            leading: SquareAvatar(
              avatar: post.avatar,
              name: post.username,
              radius: 20,
              backgroundColor: SquareStyle.soft(0).withOpacity(0.35),
            ),
            title: Text(
              post.username ?? '匿名用户',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(_formatTime(post.created_at)),
            trailing: IconButton(
              icon: const Icon(Icons.more_vert),
              onPressed: () => _showPostOptions(post),
            ),
          ),
          
          // 标题和内容
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (post.category != null && post.category!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SquareTag(label: post.category!),
                  ),
                Text(
                  post.title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: SquareStyle.text,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  post.content,
                  style: const TextStyle(
                      fontSize: 14, height: 1.5, color: SquareStyle.text),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                if (post.tags != null && post.tags!.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: post.tags!.map((tag) {
                      return SquareTag(
                        label: '#$tag',
                        color: SquareStyle.textSub,
                        fontSize: 11,
                      );
                    }).toList(),
                  ),
                if (post.image_url != null && post.image_url!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      post.image_url!,
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          height: 200,
                          child: Center(
                            child: CircularProgressIndicator(
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded /
                                      loadingProgress.expectedTotalBytes!
                                  : null,
                            ),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          height: 200,
                          color: SquareStyle.textSub.withOpacity(0.08),
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.broken_image,
                                    color: SquareStyle.textSub),
                                const SizedBox(height: 8),
                                const Text('图片加载失败',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: SquareStyle.textSub)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                // 评分
                Row(
                  children: [
                    RatingBarIndicator(
                      rating: post.rating ?? 3.0,
                      itemBuilder: (context, index) => const Icon(
                        Icons.star,
                        color: SquareStyle.gold,
                      ),
                      itemCount: 5,
                      itemSize: 16,
                      direction: Axis.horizontal,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${post.rating?.toStringAsFixed(1) ?? "3.0"}',
                      style: const TextStyle(
                          fontSize: 12, color: SquareStyle.textSub),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.visibility,
                        size: 12, color: SquareStyle.textSub),
                    const SizedBox(width: 4),
                    Text(
                      '${post.view_count}次浏览',
                      style: const TextStyle(
                          fontSize: 12, color: SquareStyle.textSub),
                    ),
                    if (post.is_featured) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: SquareStyle.gold.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star,
                                size: 11, color: SquareStyle.gold),
                            const SizedBox(width: 2),
                            const Text(
                              '精选',
                              style: TextStyle(
                                fontSize: 11,
                                color: SquareStyle.gold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          
          // 互动按钮
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        post.is_liked ? Icons.favorite : Icons.favorite_border,
                        color: post.is_liked
                            ? SquareStyle.danger
                            : SquareStyle.textSub,
                      ),
                      onPressed: () => _toggleLikePost(post),
                    ),
                    Text('${post.likes}'),
                    const SizedBox(width: 16),
                    IconButton(
                      icon: const Icon(Icons.comment),
                      onPressed: () => _showCommentsDialog(post),
                    ),
                    Text('${post.comments}'),
                    const SizedBox(width: 16),
                    IconButton(
                      icon: const Icon(Icons.card_giftcard),
                      onPressed: () => _showGiftDialog(post),
                    ),
                    Text('${post.gifts}'),
                  ],
                ),
                ElevatedButton.icon(
                  icon: const Icon(Icons.share, size: 16),
                  label: const Text('传递温暖'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SquareStyle.primary.withOpacity(0.10),
                    foregroundColor: SquareStyle.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                  onPressed: () => _sendGift(post),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showPostDialog() {
    if (!mounted) return;
    
    final TextEditingController titleController = TextEditingController();
    final TextEditingController contentController = TextEditingController();
    String selectedCategory = '全部';
    double rating = 3.0;
    List<String> tags = [];
    String imageUrl = '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return SingleChildScrollView(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
              ),
              child: Container(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                Text(
                  '分享你的暖心故事',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: SquareStyle.primary,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: '标题',
                    border: OutlineInputBorder(),
                  ),
                  maxLength: 50,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: contentController,
                  decoration: const InputDecoration(
                    labelText: '分享你的故事...',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                  maxLines: 5,
                  maxLength: 1000,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField(
                  decoration: const InputDecoration(
                    labelText: '分类',
                    border: OutlineInputBorder(),
                  ),
                  value: selectedCategory,
                  items: _categories.where((c) => c != '全部').map((category) {
                    return DropdownMenuItem(
                      value: category,
                      child: Text(category),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) selectedCategory = value;
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Text('心情评分：'),
                    Expanded(
                      child: RatingBar.builder(
                        initialRating: rating,
                        minRating: 1,
                        direction: Axis.horizontal,
                        allowHalfRating: true,
                        itemCount: 5,
                        itemPadding: const EdgeInsets.symmetric(horizontal: 4.0),
                        itemBuilder: (context, _) => const Icon(
                          Icons.star,
                          color: SquareStyle.gold,
                        ),
                        onRatingUpdate: (newRating) {
                          rating = newRating;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.image),
                      label: Text(imageUrl.isEmpty ? '添加图片链接' : '修改图片链接'),
                      onPressed: () async {
                        final url = await _showImageUrlDialog(context, imageUrl);
                        if (url != null) {
                          setSheetState(() => imageUrl = url);
                        }
                      },
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SquareStyle.primary,
                      ),
                      onPressed: () async {
                        if (titleController.text.isEmpty || 
                            contentController.text.isEmpty) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('请填写标题和内容'),
                              backgroundColor: Colors.red,
                            ),
                          );
                          return;
                        }

                        if (_isOnline) {
                          try {
                            final postData = {
                              'title': titleController.text,
                              'content': contentController.text,
                              'category': selectedCategory,
                              'rating': rating,
                              'tags': tags,
                              'image_url': imageUrl.isEmpty ? null : imageUrl,
                            };
                            
                            await SquareApiService.createPost(postData);
                            
                            if (!mounted) return;
                            Navigator.pop(context);
                            
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('帖子发布成功！'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                              
                              // 刷新帖子列表
                              _loadInitialData();
                            }
                            
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('发布失败: ${e.toString()}'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        } else {
                          if (!mounted) return;
                          Navigator.pop(context);
                          
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('离线模式：帖子仅保留在本次会话，联网后需重新发布'),
                                backgroundColor: Colors.orange,
                              ),
                            );
                            
                            // 在本地添加帖子
                            safeSetState(() {
                              _posts.insert(0, Post(
                                id: _posts.length + 1,
                                user_id: _currentUser?['id'] ?? 0,
                                username: _currentUser?['username'] ?? '我',
                                avatar: '😊',
                                title: titleController.text,
                                content: contentController.text,
                                image_url: imageUrl.isEmpty ? null : imageUrl,
                                category: selectedCategory,
                                tags: tags,
                                likes: 0,
                                comments: 0,
                                gifts: 0,
                                rating: rating,
                                is_featured: false,
                                is_liked: false,
                                view_count: 0,
                                created_at: DateTime.now(),
                              ));
                            });
                          }
                        }
                      },
                      child: const Text('发布'),
                    ),
                  ],
                ),
                if (imageUrl.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      children: [
                        const Icon(Icons.image,
                            size: 16, color: SquareStyle.textSub),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '图片链接：$imageUrl',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12, color: SquareStyle.textSub),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 16),
                          tooltip: '移除图片链接',
                          onPressed: () => setSheetState(() => imageUrl = ''),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
          },
        );
      },
    );
  }

  // 通过图片链接配图（当前项目没有图片选择依赖，使用链接方式真实可用）
  Future<String?> _showImageUrlDialog(BuildContext context, String currentUrl) async {
    final controller = TextEditingController(text: currentUrl);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('添加图片链接'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: '图片地址（http/https）',
            hintText: 'https://example.com/image.jpg',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final url = controller.text.trim();
              Navigator.pop(dialogContext, url.isEmpty ? null : url);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  void _showCommentsDialog(Post post) async {
    if (!mounted) return;
    
    final TextEditingController commentController = TextEditingController();
    List<Map<String, dynamic>> comments = [];
    bool isLoading = true;
    
    // 获取评论数据
    if (_isOnline) {
      try {
        final response = await SquareApiService.getPostComments(post.id);
        final items = response['items'] ?? [];
        
        // 安全转换为Map列表
        comments = [];
        for (var item in items) {
          if (item is Map<String, dynamic>) {
            comments.add({
              'id': item['id'] ?? 0,
              'username': item['username'] ?? '用户',
              'avatar': item['avatar'] ?? '👤',
              'content': item['content'] ?? '',
              'likes': item['likes'] ?? 0,
              'created_at': item['created_at'] ?? DateTime.now().toString(),
            });
          }
        }
        _sortCommentsNewestFirst(comments);
      } catch (e) {
        print('获取评论失败: $e');
      }
    }
    
    isLoading = false;
    
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text('评论 (${post.comments})'),
            content: Container(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (comments.isEmpty)
                    const Column(
                      children: [
                        Icon(Icons.comment,
                            size: 48, color: SquareStyle.textSub),
                        SizedBox(height: 16),
                        Text('暂无评论',
                            style: TextStyle(color: SquareStyle.text)),
                        SizedBox(height: 8),
                        Text('快来第一个评论吧！',
                            style: TextStyle(
                                fontSize: 12, color: SquareStyle.textSub)),
                      ],
                    )
                  else
                    SizedBox(
                      height: 300,
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: comments.length,
                        itemBuilder: (context, index) {
                          final comment = comments[index];
                          return SoftCard(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: ListTile(
                              leading: SquareAvatar(
                                avatar: comment['avatar']?.toString(),
                                name: comment['username']?.toString(),
                                radius: 20,
                                backgroundColor:
                                    SquareStyle.soft(1).withOpacity(0.35),
                              ),
                              title: Text(comment['username'] ?? '用户'),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(comment['content'] ?? ''),
                                  const SizedBox(height: 4),
                                  Text(
                                    _formatTime(DateTime.parse(comment['created_at'])),
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: SquareStyle.textSub),
                                  ),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.favorite_border, size: 16),
                                  const SizedBox(width: 4),
                                  Text('${comment['likes'] ?? 0}'),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: commentController,
                    decoration: InputDecoration(
                      hintText: '发表评论...',
                      border: const OutlineInputBorder(),
                      contentPadding: const EdgeInsets.all(12),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.send),
                        onPressed: () async {
                          if (commentController.text.trim().isEmpty) return;
                          
                          if (_isOnline) {
                            try {
                              await SquareApiService.addPostComment(
                                post.id,
                                commentController.text.trim(),
                              );
                              
                              // 更新帖子评论数
                              safeSetState(() {
                                final index = _posts.indexWhere((p) => p.id == post.id);
                                if (index != -1) {
                                  _posts[index] = Post(
                                    id: post.id,
                                    user_id: post.user_id,
                                    username: post.username,
                                    avatar: post.avatar,
                                    title: post.title,
                                    content: post.content,
                                    image_url: post.image_url,
                                    category: post.category,
                                    tags: post.tags,
                                    likes: post.likes,
                                    comments: post.comments + 1, // 增加评论数
                                    gifts: post.gifts,
                                    rating: post.rating,
                                    is_featured: post.is_featured,
                                    is_liked: post.is_liked,
                                    view_count: post.view_count,
                                    created_at: post.created_at,
                                  );
                                }
                              });
                              
                              // 重新加载评论
                              setState(() => isLoading = true);
                              final response = await SquareApiService.getPostComments(post.id);
                              final items = response['items'] ?? [];
                              
                              comments = [];
                              for (var item in items) {
                                if (item is Map<String, dynamic>) {
                                  comments.add({
                                    'id': item['id'] ?? 0,
                                    'username': item['username'] ?? '用户',
                                    'avatar': item['avatar'] ?? '👤',
                                    'content': item['content'] ?? '',
                                    'likes': item['likes'] ?? 0,
                                    'created_at': item['created_at'] ?? DateTime.now().toString(),
                                  });
                                }
                              }
                              _sortCommentsNewestFirst(comments);

                              setState(() => isLoading = false);
                              commentController.clear();
                              
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('评论已发送'),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              }
                            } catch (e) {
                              print('发表评论失败: $e');
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('评论失败: ${e.toString()}'),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            }
                          } else {
                            // 离线模式
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('离线模式：评论仅保留在本次会话，联网后需重新发送'),
                                  backgroundColor: Colors.orange,
                                ),
                              );
                            }
                          }
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  if (!mounted) return;
                  Navigator.pop(context);
                },
                child: const Text('关闭'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showGiftDialog(Post post) async {
    if (!mounted) return;
    
    // 先加载礼物列表
    List<Map<String, dynamic>> gifts = [];
    bool isLoadingGifts = true;
    
    if (_isOnline) {
      try {
        gifts = await SquareApiService.getGifts(activeOnly: true);
        
        // 在对话框中也进行去重处理，确保万无一失
        gifts = _deduplicateGifts(gifts);
        
      } catch (e) {
        print('获取礼物失败: $e');
        // 使用本地数据
        gifts = [
          {'id': 1, 'name': '小鱼干', 'price': 1, 'icon': '🐟', 'description': '基础小鱼干'},
          {'id': 2, 'name': '温暖抱抱', 'price': 5, 'icon': '🤗', 'description': '温暖的拥抱'},
          {'id': 3, 'name': '暖心花朵', 'price': 10, 'icon': '🌸', 'description': '温暖心灵的鲜花'},
          {'id': 4, 'name': '感恩勋章', 'price': 50, 'icon': '🏅', 'description': '感恩的心'},
          {'id': 5, 'name': '爱心礼盒', 'price': 100, 'icon': '🎁', 'description': '装满爱心的礼盒'},
        ];
      }
    } else {
      gifts = [
        {'id': 1, 'name': '小鱼干', 'price': 1, 'icon': '🐟', 'description': '基础小鱼干'},
        {'id': 2, 'name': '温暖抱抱', 'price': 5, 'icon': '🤗', 'description': '温暖的拥抱'},
        {'id': 3, 'name': '暖心花朵', 'price': 10, 'icon': '🌸', 'description': '温暖心灵的鲜花'},
        {'id': 4, 'name': '感恩勋章', 'price': 50, 'icon': '🏅', 'description': '感恩的心'},
        {'id': 5, 'name': '爱心礼盒', 'price': 100, 'icon': '🎁', 'description': '装满爱心的礼盒'},
      ];
    }
    
    isLoadingGifts = false;
    
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text('赠送礼物给${post.username}'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('选择礼物传递温暖：'),
                    const SizedBox(height: 16),
                    if (isLoadingGifts)
                      const Center(child: CircularProgressIndicator())
                    else if (gifts.isEmpty)
                      const Column(
                        children: [
                          Icon(Icons.card_giftcard,
                              size: 48, color: SquareStyle.textSub),
                          SizedBox(height: 16),
                          Text('暂无可用礼物'),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: gifts.asMap().entries.map((entry) {
                          final int giftIndex = entry.key;
                          final gift = entry.value;
                          final num price = gift['price'] ?? 0;
                          final num balance = _currentUser?['fish_coins'] ?? 0;
                          final bool canAfford = balance >= price;
                          
                          return GestureDetector(
                            onTap: canAfford ? () async {
                              // 先关闭对话框
                              if (!mounted) return;
                              Navigator.pop(context);
                              
                              // 显示确认对话框
                              bool confirmed = await _showGiftConfirmationDialog(post, gift);
                              if (confirmed) {
                                await _sendGiftToPost(post, gift);
                              }
                            } : null,
                            child: Container(
                              width: 80,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: canAfford
                                    ? SquareStyle.soft(giftIndex).withOpacity(0.18)
                                    : SquareStyle.textSub.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: canAfford
                                      ? SquareStyle.soft(giftIndex).withOpacity(0.5)
                                      : SquareStyle.textSub.withOpacity(0.15),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(gift['icon'] ?? '🎁', style: const TextStyle(fontSize: 24)),
                                  const SizedBox(height: 4),
                                  Text(
                                    gift['name'] ?? '礼物',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    AppCurrency.format(price),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: canAfford
                                          ? SquareStyle.primary
                                          : SquareStyle.textSub,
                                    ),
                                  ),
                                  if (!canAfford)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        '小鱼干不足，还差 ${AppCurrency.withName(price - balance)}',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: SquareStyle.danger),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      '您的小鱼干余额: ${AppCurrency.withName(_currentUser?['fish_coins'] ?? 0)}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: SquareStyle.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  if (!mounted) return;
                  Navigator.pop(context);
                },
                child: const Text('取消'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<bool> _showGiftConfirmationDialog(Post post, Map<String, dynamic> gift) async {
    if (!mounted) return false;
    
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认赠送'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('确认要赠送${gift['name']}给${post.username}吗？'),
            const SizedBox(height: 8),
            Text(
              '花费: ${AppCurrency.format(gift['price'] ?? 0)}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: SquareStyle.gold,
              ),
            ),
            const SizedBox(height: 8),
            Text('您的小鱼干余额: ${AppCurrency.withName(_currentUser?['fish_coins'] ?? 0)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (!mounted) return;
              Navigator.pop(context, false);
            },
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: SquareStyle.primary),
            onPressed: () {
              if (!mounted) return;
              Navigator.pop(context, true);
            },
            child: const Text('确认赠送'),
          ),
        ],
      ),
    );
    
    return result ?? false;
  }

  // 礼物去重辅助方法 - 按名称去重
  List<Map<String, dynamic>> _deduplicateGifts(List<Map<String, dynamic>> gifts) {
    if (gifts.isEmpty) return gifts;
    
    print('去重前礼物数量: ${gifts.length}');
    
    Map<String, Map<String, dynamic>> uniqueGifts = {};
    
    for (var gift in gifts) {
      final name = gift['name'];
      if (name != null && name is String && name.trim().isNotEmpty) {
        // 按名称去重（忽略大小写）
        final normalizedName = name.trim().toLowerCase();
        
        // 如果已经有这个名称的礼物，选择ID最小的
        if (uniqueGifts.containsKey(normalizedName)) {
          final existingGift = uniqueGifts[normalizedName]!;
          final existingId = existingGift['id'] ?? 0;
          final newId = gift['id'] ?? 0;
          
          // 保留ID较小的礼物（通常ID越小是越早创建的）
          if (newId < existingId && newId > 0) {
            uniqueGifts[normalizedName] = gift;
            print('更新礼物: "$name" ID $newId 替换 ID $existingId');
          }
        } else {
          uniqueGifts[normalizedName] = gift;
        }
      } else {
        // 如果没有名称，按ID去重
        final id = gift['id'];
        if (id != null) {
          final key = 'no_name_$id';
          uniqueGifts[key] = gift;
        }
      }
    }
    
    List<Map<String, dynamic>> result = uniqueGifts.values.toList();
    
    // 按价格排序
    result.sort((a, b) {
      final priceA = a['price'] ?? 0;
      final priceB = b['price'] ?? 0;
      return priceA.compareTo(priceB);
    });
    
    print('去重后礼物数量: ${result.length}');
    
    // 打印去重后的礼物列表用于调试
    for (int i = 0; i < result.length; i++) {
      final gift = result[i];
      print('去重后礼物[$i]: ID=${gift['id']}, 名称=${gift['name']}, 价格=${gift['price']}');
    }
    
    return result;
  }

  Future<void> _toggleLikePost(Post post) async {
    if (!_isOnline) {
      _showSnackBar('操作失败，请重试', Colors.orange);
      return;
    }

    Map<String, dynamic> response;
    try {
      response = await SquareApiService.toggleLikePost(post.id);
    } catch (e) {
      print('点赞失败: $e');
      // 失败时绝不翻转本地状态、也不弹"点赞成功"
      _showSnackBar('操作失败，请重试', Colors.orange);
      return;
    }

    if (!mounted) return;

    // 后端返回 liked 作为权威状态；只有状态真正变化时才同步计数
    final dynamic rawLiked = response['liked'] ?? response['is_liked'];
    bool liked;
    if (rawLiked is bool) {
      liked = rawLiked;
    } else if (rawLiked is num) {
      liked = rawLiked != 0;
    } else {
      liked = !post.is_liked;
    }
    final bool changed = liked != post.is_liked;

    safeSetState(() {
      final index = _posts.indexWhere((p) => p.id == post.id);
      if (index != -1) {
        _posts[index] = Post(
          id: post.id,
          user_id: post.user_id,
          username: post.username,
          avatar: post.avatar,
          title: post.title,
          content: post.content,
          image_url: post.image_url,
          category: post.category,
          tags: post.tags,
          likes: post.likes + (changed ? (liked ? 1 : -1) : 0),
          comments: post.comments,
          gifts: post.gifts,
          rating: post.rating,
          is_featured: post.is_featured,
          is_liked: liked,
          view_count: post.view_count,
          created_at: post.created_at,
        );
      }
    });

    _showSnackBar(liked ? '点赞成功' : '已取消点赞', Colors.green);
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  Future<void> _sendGiftToPost(Post post, Map<String, dynamic> gift) async {
    if (_isOnline) {
      try {
        // 调用API赠送礼物
        await SquareApiService.sendGift(
          giftId: gift['id'] ?? 1,
          postId: post.id,
          message: '温暖传递~',
        );
        
        // 更新本地帖子数据
        safeSetState(() {
          final index = _posts.indexWhere((p) => p.id == post.id);
          if (index != -1) {
            _posts[index] = Post(
              id: post.id,
              user_id: post.user_id,
              username: post.username,
              avatar: post.avatar,
              title: post.title,
              content: post.content,
              image_url: post.image_url,
              category: post.category,
              tags: post.tags,
              likes: post.likes,
              comments: post.comments,
              gifts: post.gifts + 1,
              rating: post.rating,
              is_featured: post.is_featured,
              is_liked: post.is_liked,
              view_count: post.view_count,
              created_at: post.created_at,
            );
          }
        });
        
        // 重新加载用户信息以更新小鱼干余额
        await _loadCurrentUserInfo();
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${gift['name']}已送出！温暖已传递~'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        print('送礼物失败: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('送礼物失败: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } else {
      // 离线模式
      safeSetState(() {
        final index = _posts.indexWhere((p) => p.id == post.id);
        if (index != -1) {
          _posts[index] = Post(
            id: post.id,
            user_id: post.user_id,
            username: post.username,
            avatar: post.avatar,
            title: post.title,
            content: post.content,
            image_url: post.image_url,
            category: post.category,
            tags: post.tags,
            likes: post.likes,
            comments: post.comments,
            gifts: post.gifts + 1,
            rating: post.rating,
            is_featured: post.is_featured,
            is_liked: post.is_liked,
            view_count: post.view_count,
            created_at: post.created_at,
          );
        }
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('离线模式：礼物记录仅保留在本次会话，联网后需重新赠送'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  void _sendGift(Post post) {
    _showGiftDialog(post);
  }

  void _showPostOptions(Post post) {
    if (!mounted) return;
    
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.bookmark_border),
                title: const Text('收藏帖子'),
                onTap: () {
                  if (!mounted) return;
                  Navigator.pop(context);
                  
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('当前版本暂不支持收藏帖子'),
                        backgroundColor: Colors.orange,
                      ),
                    );
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.report),
                title: const Text('举报帖子'),
                onTap: () {
                  if (!mounted) return;
                  Navigator.pop(context);
                  _showReportDialog(post);
                },
              ),
              if (post.user_id == _currentUser?['id']) ...[
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.copy, color: SquareStyle.primary),
                  title: const Text('复制帖子内容',
                      style: TextStyle(color: SquareStyle.primary)),
                  onTap: () {
                    if (!mounted) return;
                    Navigator.pop(context);
                    _editPost(post);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.delete, color: SquareStyle.danger),
                  title: const Text('删除帖子',
                      style: TextStyle(color: SquareStyle.danger)),
                  onTap: () {
                    if (!mounted) return;
                    Navigator.pop(context);
                    _showDeleteConfirmation(post);
                  },
                ),
              ],
              const Divider(),
              ListTile(
                leading: const Icon(Icons.close),
                title: const Text('取消'),
                onTap: () {
                  if (!mounted) return;
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // 后端没有更新帖子的接口，改为真实复制内容，避免假的“修改成功”
  void _editPost(Post post) {
    final text = '${post.title}\n\n${post.content}';
    Clipboard.setData(ClipboardData(text: text));

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('内容已复制，可粘贴到新帖子；当前版本暂不支持修改已发布的帖子'),
        backgroundColor: Colors.orange,
        duration: Duration(seconds: 4),
      ),
    );
  }

  void _showReportDialog(Post post) {
    if (!mounted) return;
    
    String selectedReason = '不当内容';
    final List<String> reasons = [
      '不当内容',
      '垃圾信息',
      '人身攻击',
      '虚假信息',
      '其他'
    ];
    
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: const Text('举报帖子'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('请选择举报原因：'),
                const SizedBox(height: 16),
                ...reasons.map((reason) {
                  return RadioListTile(
                    title: Text(reason),
                    value: reason,
                    groupValue: selectedReason,
                    onChanged: (value) {
                      setState(() {
                        selectedReason = value!;
                      });
                    },
                  );
                }).toList(),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  if (!mounted) return;
                  Navigator.pop(context);
                },
                child: const Text('取消'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (!mounted) return;
                  Navigator.pop(context);
                  
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('举报功能暂未开放'),
                        backgroundColor: Colors.orange,
                      ),
                    );
                  }
                },
                child: const Text('提交举报'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showDeleteConfirmation(Post post) {
    if (!mounted) return;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: const Text('确定要删除这篇帖子吗？此操作不可撤销。'),
        actions: [
          TextButton(
            onPressed: () {
              if (!mounted) return;
              Navigator.pop(context);
            },
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: SquareStyle.danger),
            onPressed: () {
              if (!mounted) return;
              Navigator.pop(context);
              // 后端没有删除接口，不做本地假删，仅如实提示
              _showSnackBar('删除功能暂未开放', Colors.orange);
            },
            child: const Text('删除'),
          ),
        ],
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
      return '${time.year}年${time.month}月${time.day}日';
    }
  }
}

/// 评论按创建时间倒序排列（最新在前），这样刚发出的评论立即可见
void _sortCommentsNewestFirst(List<Map<String, dynamic>> comments) {
  comments.sort((a, b) {
    final dateA = DateTime.tryParse(a['created_at']?.toString() ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    final dateB = DateTime.tryParse(b['created_at']?.toString() ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return dateB.compareTo(dateA);
  });
}

class Post {
  final int id;
  final int user_id;
  final String? username;
  final String? avatar;
  final String title;
  final String content;
  final String? image_url;
  final String? category;
  final List<String>? tags;
  final int likes;
  final int comments;
  final int gifts;
  final double? rating;
  final bool is_featured;
  final bool is_liked;
  final int view_count;
  final DateTime created_at;

  Post({
    required this.id,
    required this.user_id,
    this.username,
    this.avatar,
    required this.title,
    required this.content,
    this.image_url,
    this.category,
    this.tags,
    required this.likes,
    required this.comments,
    required this.gifts,
    this.rating,
    this.is_featured = false,
    this.is_liked = false,
    required this.view_count,
    required this.created_at,
  });

  factory Post.fromJson(Map<String, dynamic> json) {
    // 安全解析tags
    List<String> tags = [];
    if (json['tags'] != null) {
      if (json['tags'] is List) {
        tags = List<String>.from(json['tags'].map((tag) => tag.toString()));
      }
    }
    
    return Post(
      id: json['id'] ?? 0,
      user_id: json['user_id'] ?? json['userId'] ?? 0,
      username: json['username']?.toString() ?? json['user_name']?.toString(),
      avatar: json['avatar']?.toString(),
      title: json['title']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      image_url: json['image_url']?.toString() ?? json['imageUrl']?.toString(),
      category: json['category']?.toString(),
      tags: tags,
      likes: (json['likes'] ?? json['like_count'] ?? 0) is int ? (json['likes'] ?? json['like_count'] ?? 0) : 0,
      comments: (json['comments'] ?? json['comment_count'] ?? 0) is int ? (json['comments'] ?? json['comment_count'] ?? 0) : 0,
      gifts: (json['gifts'] ?? json['gift_count'] ?? 0) is int ? (json['gifts'] ?? json['gift_count'] ?? 0) : 0,
      rating: json['rating'] is double ? json['rating'] : 
              json['rating'] is int ? json['rating'].toDouble() : 
              json['rating'] is String ? double.tryParse(json['rating']) ?? 3.0 : 3.0,
      is_featured: json['is_featured'] ?? json['isFeatured'] ?? false,
      is_liked: json['is_liked'] ?? json['isLiked'] ?? false,
      view_count: (json['view_count'] ?? json['viewCount'] ?? 0) is int ? (json['view_count'] ?? json['viewCount'] ?? 0) : 0,
      created_at: json['created_at'] != null ? 
                  (json['created_at'] is String ? 
                   DateTime.tryParse(json['created_at']) ?? DateTime.now() : 
                   json['created_at'] is DateTime ? json['created_at'] : DateTime.now()) : 
                  json['createdAt'] != null ?
                  (json['createdAt'] is String ?
                   DateTime.tryParse(json['createdAt']) ?? DateTime.now() :
                   json['createdAt'] is DateTime ? json['createdAt'] : DateTime.now()) :
                  DateTime.now(),
    );
  }
}