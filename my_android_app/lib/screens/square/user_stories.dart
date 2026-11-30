// lib/screens/square/user_stories.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'square_theme.dart';
import '../../theme/app_theme.dart';
import '../../services/square_api_service.dart';
import '../../utils/currency.dart';

class UserStoriesScreen extends StatefulWidget {
  const UserStoriesScreen({Key? key}) : super(key: key);

  @override
  State<UserStoriesScreen> createState() => _UserStoriesScreenState();
}

class _UserStoriesScreenState extends State<UserStoriesScreen> {
  bool _isLoading = false;
  bool _isOnline = true;
  int _currentPage = 1;
  final int _pageSize = 20;
  bool _hasMore = true;
  bool _approvedOnly = true;
  bool _featuredOnly = false;
  
  // 故事数据
  List<UserStory> _stories = [];
  final ScrollController _scrollController = ScrollController();
  
  // 统计数据：后端故事列表接口只返回 total，其余不编造
  Map<String, dynamic> _stats = {
    'total_stories': 0,
  };
  
  // 搜索相关
  String _searchKeyword = '';
  final TextEditingController _searchController = TextEditingController();
  List<String> _selectedTags = [];
  
  // 防抖相关
  Timer? _searchDebounceTimer;
  static const Duration _searchDebounceDuration = Duration(milliseconds: 500);

  @override
  void initState() {
    super.initState();
    _checkConnectionAndLoadData();
    
    // 监听滚动到底部加载更多
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    // 清理所有订阅和控制器
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    
    _searchController.removeListener(_onSearchTextChanged);
    _searchController.dispose();
    
    // 取消防抖定时器
    _searchDebounceTimer?.cancel();
    
    super.dispose();
  }

  // 安全的 setState 包装器
  void safeSetState(VoidCallback fn) {
    if (mounted) {
      setState(fn);
    }
  }

  void _onScroll() {
    if (!mounted || _isLoading || !_hasMore) return;
    
    if (_scrollController.position.pixels >= 
        _scrollController.position.maxScrollExtent - 200) {
      _loadMoreStories();
    }
  }

  void _onSearchTextChanged() {
    // 使用防抖技术
    _searchDebounceTimer?.cancel();
    _searchDebounceTimer = Timer(_searchDebounceDuration, () {
      if (!mounted) return;
      
      final newKeyword = _searchController.text.trim();
      if (newKeyword != _searchKeyword) {
        _searchKeyword = newKeyword;
        if (_searchKeyword.isEmpty) {
          _loadInitialData();
        }
      }
    });
  }

  Future<void> _checkConnectionAndLoadData() async {
    if (!mounted) return;
    
    safeSetState(() {
      _isLoading = true;
    });
    
    try {
      // 测试连接
      await SquareApiService.getSquareUserInfo();
      if (!mounted) return;
      
      safeSetState(() {
        _isOnline = true;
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

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    
    safeSetState(() {
      _isLoading = true;
      _stories.clear();
      _currentPage = 1;
      _hasMore = true;
    });
    
    if (_isOnline) {
      try {
        await _loadStatsFromApi();
        if (!mounted) return;
        await _loadStoriesFromApi();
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

  Future<void> _loadStatsFromApi() async {
    try {
      final response = await SquareApiService.getUserStories(
        approvedOnly: true,
        featuredOnly: false,
        page: 1,
        pageSize: 1,
      );
      
      final total = response['total'] ?? 0;
      
      if (!mounted) return;
      
      safeSetState(() {
        // 只有 total 是后端真实返回的字段，不使用任何比例估算
        _stats = {'total_stories': total};
      });
    } catch (e) {
      print('加载统计数据失败: $e');
    }
  }

  Future<void> _loadStoriesFromApi() async {
    try {
      final response = await SquareApiService.getUserStories(
        approvedOnly: _approvedOnly,
        featuredOnly: _featuredOnly,
        keyword: _searchKeyword.isNotEmpty ? _searchKeyword : null,
        tags: _selectedTags.isNotEmpty ? _selectedTags.join(',') : null,
        page: _currentPage,
        pageSize: _pageSize,
      );
      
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
      
      final List<UserStory> newStories = [];
      for (var item in items) {
        if (item is Map<String, dynamic>) {
          try {
            newStories.add(UserStory.fromJson(item));
          } catch (e) {
            print('解析故事数据失败: $e');
          }
        }
      }
      
      if (!mounted) return;
      
      safeSetState(() {
        _stories.addAll(newStories);
        _hasMore = _stories.length < total;
      });
    } catch (e) {
      print('加载故事失败: $e');
      if (mounted) {
        safeSetState(() {
          _hasMore = false;
        });
      }
      throw e;
    }
  }

  Future<void> _loadMoreStories() async {
    if (!_hasMore || _isLoading || !mounted) return;
    
    safeSetState(() {
      _isLoading = true;
      _currentPage++;
    });
    
    try {
      final response = await SquareApiService.getUserStories(
        approvedOnly: _approvedOnly,
        featuredOnly: _featuredOnly,
        keyword: _searchKeyword.isNotEmpty ? _searchKeyword : null,
        tags: _selectedTags.isNotEmpty ? _selectedTags.join(',') : null,
        page: _currentPage,
        pageSize: _pageSize,
      );
      
      if (!mounted) return;
      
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
      
      final List<UserStory> newStories = [];
      for (var item in items) {
        if (item is Map<String, dynamic>) {
          try {
            newStories.add(UserStory.fromJson(item));
          } catch (e) {
            print('解析更多故事数据失败: $e');
          }
        }
      }
      
      if (!mounted) return;
      
      safeSetState(() {
        _stories.addAll(newStories);
        _hasMore = _stories.length < total;
        _isLoading = false;
      });
    } catch (e) {
      print('加载更多故事失败: $e');
      if (mounted) {
        safeSetState(() {
          _currentPage--;
          _isLoading = false;
        });
      }
    }
  }

  void _loadLocalData() {
    // 离线时同样不编造统计数字
    _stats = {'total_stories': 0};
    
    _stories = [
      UserStory(
        id: 1,
        user_id: 1,
        title: '从抑郁深渊到阳光生活',
        excerpt: '三年的抑郁折磨，我如何通过心理治疗和自我调节找回生活希望...',
        content: '三年的抑郁折磨，我如何通过心理治疗和自我调节找回生活希望...', // 离线/示例数据：正文回退为摘要
        author: '匿名用户',
        tags: ['抑郁', '心理治疗', '康复'],
        read_count: 2345,
        gift_count: 156,
        is_featured: true,
        is_approved: true,
        status: 'approved',
        submitted_at: DateTime.now().subtract(const Duration(days: 10)),
      ),
      UserStory(
        id: 2,
        user_id: 2,
        title: '焦虑症患者的自救指南',
        excerpt: '分享我缓解焦虑的实用方法和工具，希望能帮助更多人...',
        content: '分享我缓解焦虑的实用方法和工具，希望能帮助更多人...', // 离线/示例数据：正文回退为摘要
        author: '勇敢的心',
        tags: ['焦虑', '自救', '方法'],
        read_count: 1876,
        gift_count: 89,
        is_featured: true,
        is_approved: true,
        status: 'approved',
        submitted_at: DateTime.now().subtract(const Duration(days: 8)),
      ),
      UserStory(
        id: 3,
        user_id: 3,
        title: '失去亲人后的陪伴之路',
        excerpt: '如何面对失去亲人的痛苦，在悲伤中寻找力量...',
        content: '如何面对失去亲人的痛苦，在悲伤中寻找力量...', // 离线/示例数据：正文回退为摘要
        author: '思念的风',
        tags: ['悲伤', '失去', '暖心'],
        read_count: 3124,
        gift_count: 203,
        is_featured: false,
        is_approved: true,
        status: 'approved',
        submitted_at: DateTime.now().subtract(const Duration(days: 15)),
      ),
      UserStory(
        id: 4,
        user_id: 4,
        title: '走出社交恐惧的困境',
        excerpt: '从小害怕与人交流，我是如何一步步克服社交恐惧的...',
        content: '从小害怕与人交流，我是如何一步步克服社交恐惧的...', // 离线/示例数据：正文回退为摘要
        author: '成长者',
        tags: ['社交恐惧', '成长', '勇气'],
        read_count: 1456,
        gift_count: 67,
        is_featured: false,
        is_approved: true,
        status: 'approved',
        submitted_at: DateTime.now().subtract(const Duration(days: 20)),
      ),
    ];
  }

  Future<void> _performSearch() async {
    if (_searchKeyword.isNotEmpty) {
      await _loadInitialData();
    }
  }

  Future<void> _toggleFilter(bool approvedOnly, bool featuredOnly) async {
    if (!mounted) return;
    
    safeSetState(() {
      _approvedOnly = approvedOnly;
      _featuredOnly = featuredOnly;
    });
    await _loadInitialData();
  }

  Future<void> _toggleTag(String tag) async {
    if (!mounted) return;
    
    safeSetState(() {
      if (_selectedTags.contains(tag)) {
        _selectedTags.remove(tag);
      } else {
        _selectedTags.add(tag);
      }
    });
    await _loadInitialData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _buildHeader(),
          if (!_isOnline) _buildOfflineWarning(),
          _buildStatsBar(),
          _buildSearchAndFilter(),
          if (_selectedTags.isNotEmpty) _buildSelectedTags(),
          Expanded(
            child: _isLoading && _stories.isEmpty
                ? _buildLoading()
                : _buildStoriesList(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showSubmitDialog,
        backgroundColor: SquareStyle.primary,
        child: const Icon(Icons.edit, color: Colors.white),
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
          Text('正在加载故事...'),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return SquareHeader(
      image: 'assets/images/square/banner_stories.jpg',
      title: '用户故事库',
      subtitle: '真实故事，温暖人心。80%打赏收入归创作者所有。',
      badge: SquareTag(
        label: _isOnline ? '在线' : '离线',
        icon: _isOnline ? Icons.cloud_done : Icons.cloud_off,
        color: Colors.white,
      ),
      showBack: false,
    );
  }

  Widget _buildOfflineWarning() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: SquareStyle.warning.withValues(alpha: 0.12),
      child: Row(
        children: [
          Icon(Icons.wifi_off, size: 16, color: SquareStyle.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '离线模式，使用本地数据',
              style: const TextStyle(color: SquareStyle.text, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: _checkConnectionAndLoadData,
            child: const Text('重试', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SoftCard(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          // 后端只提供 total，其余统计项无真实字段时不展示
          children: [
            _buildStatItem('总故事', '${_stats['total_stories']}', Icons.library_books, SquareStyle.primary),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, [Color? color]) {
    final c = color ?? SquareStyle.primary;
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: c),
            const SizedBox(width: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: c,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: SquareStyle.textSub),
        ),
      ],
    );
  }

  Widget _buildSearchAndFilter() {
    return Container(
      padding: const EdgeInsets.all(12),
      color: SquareStyle.surface,
      child: Column(
        children: [
          // 搜索框
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: '搜索故事...',
              prefixIcon: const Icon(Icons.search, color: SquareStyle.textSub),
              suffixIcon: _searchKeyword.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        _searchKeyword = '';
                        _loadInitialData();
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(25),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(25),
                borderSide: BorderSide(
                  color: SquareStyle.primary.withValues(alpha: 0.25),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(25),
                borderSide: const BorderSide(color: SquareStyle.primary),
              ),
            ),
            onChanged: (_) => _onSearchTextChanged(),
            onSubmitted: (value) {
              _searchKeyword = value.trim();
              _performSearch();
            },
          ),
          const SizedBox(height: 12),
          // 筛选按钮
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              FilterChip(
                label: const Text('全部'),
                selected: !_approvedOnly && !_featuredOnly,
                selectedColor: SquareStyle.primary.withValues(alpha: 0.12),
                checkmarkColor: SquareStyle.primary,
                onSelected: (selected) {
                  _toggleFilter(false, false);
                },
              ),
              FilterChip(
                label: const Text('已审核'),
                selected: _approvedOnly && !_featuredOnly,
                selectedColor: SquareStyle.primary.withValues(alpha: 0.12),
                checkmarkColor: SquareStyle.primary,
                onSelected: (selected) {
                  _toggleFilter(true, false);
                },
              ),
              FilterChip(
                label: const Text('精选'),
                selected: _featuredOnly,
                selectedColor: SquareStyle.primary.withValues(alpha: 0.12),
                checkmarkColor: SquareStyle.primary,
                onSelected: (selected) {
                  _toggleFilter(true, true);
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          // 标签云
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Wrap(
              spacing: 6,
              children: [
                '全部',
                '焦虑',
                '抑郁',
                '悲伤',
                '恐惧',
                '成长',
                '希望',
                '感恩',
                '暖心',
                '康复',
                '经历',
                '自我关爱',
              ].map((tag) {
                final isSelected = tag == '全部' 
                    ? _selectedTags.isEmpty 
                    : _selectedTags.contains(tag);
                
                return GestureDetector(
                  onTap: () {
                    if (tag == '全部') {
                      _selectedTags.clear();
                      // 清空标签后必须重新拉取，否则列表不会恢复
                      _loadInitialData();
                    } else {
                      _toggleTag(tag);
                    }
                  },
                  child: SquareTag(
                    label: tag,
                    color: isSelected ? SquareStyle.primary : SquareStyle.textSub,
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedTags() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: SquareStyle.primary.withValues(alpha: 0.08),
      child: Row(
        children: [
          const Icon(Icons.label, size: 16, color: SquareStyle.primary),
          const SizedBox(width: 8),
          const Text('已选标签:', style: TextStyle(fontSize: 12, color: SquareStyle.primary)),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 4,
              children: _selectedTags.map((tag) {
                return Chip(
                  label: Text(tag, style: const TextStyle(fontSize: 12)),
                  onDeleted: () => _toggleTag(tag),
                  deleteIcon: const Icon(Icons.close, size: 14),
                  backgroundColor: SquareStyle.primary.withValues(alpha: 0.12),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStoriesList() {
    if (_stories.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox, size: 64, color: SquareStyle.textSub),
            const SizedBox(height: 16),
            const Text(
              '暂无故事',
              style: TextStyle(color: SquareStyle.textSub, fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              _searchKeyword.isNotEmpty 
                  ? '没有找到相关故事'
                  : '快来分享你的故事吧',
              style: const TextStyle(color: SquareStyle.textSub),
            ),
            if (_searchKeyword.isNotEmpty)
              TextButton(
                onPressed: () {
                  _searchController.clear();
                  _searchKeyword = '';
                  _loadInitialData();
                },
                child: const Text('清空搜索'),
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
        itemCount: _stories.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= _stories.length) {
            return _buildLoadMoreIndicator();
          }
          return _buildStoryCard(_stories[index]);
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
                onPressed: _loadMoreStories,
                child: const Text('加载更多'),
              ),
      ),
    );
  }

  Widget _buildStoryCard(UserStory story) {
    return SoftCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(14),
      onTap: () => _readStory(story),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hero 动画 - 使用故事ID创建唯一标签
          Hero(
            tag: 'story-card-title-${story.id}',
            child: Material(
              color: Colors.transparent,
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (story.is_featured)
                    const SquareTag(
                      label: '精选故事',
                      icon: Icons.star,
                      color: SquareStyle.gold,
                    ),
                  if (!story.is_approved)
                    const SquareTag(
                      label: '审核中',
                      icon: Icons.access_time,
                      color: SquareStyle.success,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Hero 动画 - 故事标题
          Hero(
            tag: 'story-title-${story.id}',
            child: Material(
              color: Colors.transparent,
              child: Text(
                story.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: SquareStyle.text,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            story.excerpt,
            style: const TextStyle(
              fontSize: 14,
              color: SquareStyle.textSub,
              height: 1.5,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),
          if (story.tags.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: story.tags.map((tag) {
                return SquareTag(label: tag, fontSize: 11);
              }).toList(),
            ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Hero(
                tag: 'story-author-${story.id}',
                child: Material(
                  color: Colors.transparent,
                  child: Text(
                    '作者：${story.author}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: SquareStyle.textSub,
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  const Icon(Icons.remove_red_eye, size: 14, color: SquareStyle.textSub),
                  const SizedBox(width: 4),
                  Text('${story.read_count}',
                      style: const TextStyle(color: SquareStyle.textSub)),
                  const SizedBox(width: 16),
                  const Icon(Icons.card_giftcard, size: 14, color: SquareStyle.gold),
                  const SizedBox(width: 4),
                  Text(AppCurrency.withName(story.gift_count),
                      style: const TextStyle(color: SquareStyle.textSub)),
                ],
              ),
            ],
          ),
          if (story.status == 'pending')
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                '审核中，请耐心等待管理员审核',
                style: const TextStyle(fontSize: 12, color: SquareStyle.warning),
              ),
            ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  icon: const Icon(Icons.book, size: 16),
                  label: const Text('阅读全文'),
                  onPressed: () => _readStory(story),
                  style: TextButton.styleFrom(foregroundColor: SquareStyle.primary),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextButton.icon(
                  icon: const Icon(Icons.card_giftcard, size: 16),
                  label: const Text('投喂打赏'),
                  onPressed: () => _showRewardDialog(story),
                  style: TextButton.styleFrom(foregroundColor: SquareStyle.gold),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _readStory(UserStory story) async {
    // 增加阅读量
    if (_isOnline) {
      try {
        final storyDetail = await SquareApiService.getStoryDetail(story.id);
        story = UserStory.fromJson(storyDetail);
      } catch (e) {
        print('获取故事详情失败: $e');
      }
    }
    
    // 使用 Hero 动画导航
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => HeroDetailScreen(
          story: story,
          isOnline: _isOnline,
          onReward: () => _showRewardDialog(story),
        ),
      ),
    );
  }

  void _showRewardDialog(UserStory story) {
    showDialog(
      context: context,
      builder: (context) => RewardDialog(
        story: story,
        isOnline: _isOnline,
        onRewardSuccess: (amount) {
          // 只有在线真实打赏成功才会走到这里
          if (!_isOnline) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('已打赏${AppCurrency.withName(amount)}给创作者！'),
              backgroundColor: SquareStyle.success,
            ),
          );
          
          if (mounted) {
            safeSetState(() {
              final index = _stories.indexWhere((s) => s.id == story.id);
              if (index != -1) {
                _stories[index] = UserStory(
                  id: story.id,
                  user_id: story.user_id,
                  title: story.title,
                  excerpt: story.excerpt,
                  content: story.content, // 保留完整正文，不用摘要覆盖
                  author: story.author,
                  tags: story.tags,
                  read_count: story.read_count,
                  gift_count: story.gift_count + amount,
                  is_featured: story.is_featured,
                  is_approved: story.is_approved,
                  status: story.status,
                  submitted_at: story.submitted_at,
                );
              }
            });
          }
        },
      ),
    );
  }

  void _showSubmitDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StorySubmitScreen(
          isOnline: _isOnline,
          onSubmitSuccess: () {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(_isOnline ? '故事已提交审核！' : '离线状态无法投稿，请联网后重试'),
                backgroundColor: SquareStyle.success,
              ),
            );
            if (_isOnline && mounted) {
              _loadInitialData();
            }
          },
        );
      },
    );
  }
}

// Hero 包装的详情页面
class HeroDetailScreen extends StatelessWidget {
  final UserStory story;
  final bool isOnline;
  final VoidCallback onReward;

  const HeroDetailScreen({
    Key? key,
    required this.story,
    required this.isOnline,
    required this.onReward,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: SquareStyle.primary,
        foregroundColor: Colors.white,
        title: Hero(
          tag: 'story-title-${story.id}',
          child: Material(
            color: Colors.transparent,
            child: Text(
              story.title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
      body: StoryDetailScreen(
        story: story,
        isOnline: isOnline,
        onReward: onReward,
      ),
    );
  }
}

class StoryDetailScreen extends StatefulWidget {
  final UserStory story;
  final bool isOnline;
  final VoidCallback onReward;

  const StoryDetailScreen({
    Key? key,
    required this.story,
    required this.isOnline,
    required this.onReward,
  }) : super(key: key);

  @override
  State<StoryDetailScreen> createState() => _StoryDetailScreenState();
}

class _StoryDetailScreenState extends State<StoryDetailScreen> {
  bool _isBookmarked = false;
  String? _fullContent;
  Timer? _contentLoadTimer;

  @override
  void initState() {
    super.initState();
    _loadFullContent();
  }

  @override
  void dispose() {
    _contentLoadTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadFullContent() async {
    // 直接展示后端返回的真实正文。列表接口给的是 excerpt，详情页应从 API 取完整内容；
    // 这里优先用 story.content（若为完整正文），避免任何硬编码假文章。
    _contentLoadTimer?.cancel();
    _contentLoadTimer = Timer(const Duration(milliseconds: 100), () {
      if (!mounted) return;
      setState(() {
        _fullContent = widget.story.content.isNotEmpty
            ? widget.story.content
            : '（这篇故事暂时没有正文）';
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 作者信息 - Hero 动画
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Hero(
                tag: 'story-author-${widget.story.id}',
                child: Material(
                  color: Colors.transparent,
                  child: SquareTag(label: widget.story.author),
                ),
              ),
              Row(
                children: [
                  const Icon(Icons.calendar_today, size: 14, color: SquareStyle.textSub),
                  const SizedBox(width: 4),
                  Text(
                    _formatDate(widget.story.submitted_at),
                    style: const TextStyle(fontSize: 12, color: SquareStyle.textSub),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          // 标签
          if (widget.story.tags.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: widget.story.tags.map((tag) {
                return SquareTag(label: '#$tag', fontSize: 11);
              }).toList(),
            ),
          const SizedBox(height: 16),
          // 统计信息
          SoftCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatItem('阅读', '${widget.story.read_count}', Icons.remove_red_eye),
                _buildStatItem('打赏', '${widget.story.gift_count}', Icons.attach_money),
                _buildStatItem('字数', '${_fullContent?.length ?? 0}', Icons.text_fields),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // 内容
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Text(
              _fullContent ?? '正在加载内容...',
              style: const TextStyle(
                fontSize: 16,
                height: 1.6,
                color: SquareStyle.text,
              ),
            ),
          ),
          const SizedBox(height: 32),
          // 创作者信息
          SoftCard(
            color: SquareStyle.surface,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '关于创作者',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: SquareStyle.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '作者：${widget.story.author}',
                  style: const TextStyle(fontSize: 14, color: SquareStyle.text),
                ),
                const SizedBox(height: 8),
                const Text(
                  '80%的打赏收入将直接归创作者所有，用于支持创作者继续创作。',
                  style: TextStyle(fontSize: 12, color: SquareStyle.textSub),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: SquareStyle.textSub),
            const SizedBox(width: 4),
            Text(value,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: SquareStyle.text)),
          ],
        ),
        const SizedBox(height: 4),
        Text(label,
            style: const TextStyle(fontSize: 12, color: SquareStyle.textSub)),
      ],
    );
  }

  String _formatDate(DateTime date) {
    return '${date.year}年${date.month}月${date.day}日';
  }
}

class RewardDialog extends StatefulWidget {
  final UserStory story;
  final bool isOnline;
  final Function(int) onRewardSuccess;

  const RewardDialog({
    Key? key,
    required this.story,
    required this.isOnline,
    required this.onRewardSuccess,
  }) : super(key: key);

  @override
  State<RewardDialog> createState() => _RewardDialogState();
}

class _RewardDialogState extends State<RewardDialog> {
  final List<int> _amounts = [5, 10, 20, 50, 100, 200];
  int? _selectedAmount;
  final TextEditingController _customAmountController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();

  @override
  void dispose() {
    _customAmountController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _processReward() async {
    int amount;
    
    if (_customAmountController.text.isNotEmpty) {
      amount = int.tryParse(_customAmountController.text) ?? 0;
    } else if (_selectedAmount != null) {
      amount = _selectedAmount!;
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('请选择或输入打赏金额'),
          backgroundColor: SquareStyle.danger,
        ),
      );
      return;
    }
    
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('打赏金额必须大于0'),
          backgroundColor: SquareStyle.danger,
        ),
      );
      return;
    }
    
    // 在线模式必须真实打赏成功才提示成功，失败时不假装成功
    if (widget.isOnline) {
      try {
        await SquareApiService.rewardStory(widget.story.id, amount);
      } catch (e) {
        print('打赏失败: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('打赏暂不可用，请稍后重试'),
              backgroundColor: SquareStyle.danger,
            ),
          );
        }
        return;
      }
    } else {
      // 离线不能打赏：明确失败，不回调成功、不增加 gift_count
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('离线状态无法打赏，请联网后重试'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    Navigator.pop(context);
    widget.onRewardSuccess(amount);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('赞赏创作者'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('感谢您对创作者的支持！'),
            const SizedBox(height: 8),
            const Text(
              '80%打赏收入将归创作者所有，20%用于平台运营',
              style: TextStyle(
                fontSize: 11,
                color: SquareStyle.textSub,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            const Text('选择金额：', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _amounts.map((amount) {
                return ChoiceChip(
                  label: Text(AppCurrency.format(amount)),
                  selected: _selectedAmount == amount,
                  selectedColor: SquareStyle.primary.withValues(alpha: 0.12),
                  checkmarkColor: SquareStyle.primary,
                  onSelected: (selected) {
                    setState(() {
                      _selectedAmount = selected ? amount : null;
                      if (selected) {
                        _customAmountController.clear();
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _customAmountController,
              decoration: InputDecoration(
                labelText: '自定义金额',
                prefixIcon: const Icon(Icons.pets, color: SquareStyle.primary),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: SquareStyle.primary),
                ),
                hintText: '输入金额',
              ),
              keyboardType: TextInputType.number,
              onChanged: (value) {
                if (value.isNotEmpty) {
                  setState(() {
                    _selectedAmount = null;
                  });
                }
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _messageController,
              decoration: InputDecoration(
                labelText: '留言鼓励 (选填)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: SquareStyle.primary),
                ),
                hintText: '写下对创作者的鼓励...',
              ),
              maxLines: 2,
            ),
            if (!widget.isOnline)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Row(
                  children: [
                    const Icon(Icons.wifi_off, size: 16, color: SquareStyle.warning),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '离线状态无法打赏，请联网后重试',
                        style: const TextStyle(fontSize: 12, color: SquareStyle.warning),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: _processReward,
          style: ElevatedButton.styleFrom(
            backgroundColor: SquareStyle.primary,
            foregroundColor: Colors.white,
          ),
          child: const Text('确认打赏'),
        ),
      ],
    );
  }
}

class StorySubmitScreen extends StatefulWidget {
  final bool isOnline;
  final VoidCallback onSubmitSuccess;

  const StorySubmitScreen({
    Key? key,
    required this.isOnline,
    required this.onSubmitSuccess,
  }) : super(key: key);

  @override
  State<StorySubmitScreen> createState() => _StorySubmitScreenState();
}

class _StorySubmitScreenState extends State<StorySubmitScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  final TextEditingController _authorController = TextEditingController();
  List<String> _selectedTags = [];
  
  final List<String> _availableTags = [
    '焦虑',
    '抑郁',
    '悲伤',
    '恐惧',
    '成长',
    '希望',
    '感恩',
    '暖心',
    '康复',
    '经历',
    '自我关爱',
    '心理咨询',
    '家庭关系',
    '工作压力',
    '社交恐惧',
    '自我认同',
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    _authorController.dispose();
    super.dispose();
  }

  Future<void> _submitStory() async {
    if (_titleController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请填写标题'), backgroundColor: SquareStyle.danger),
      );
      return;
    }

    if (_contentController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请填写内容'), backgroundColor: SquareStyle.danger),
      );
      return;
    }

    if (widget.isOnline) {
      try {
        await SquareApiService.createStory({
          'title': _titleController.text,
          'content': _contentController.text,
          'author': _authorController.text.isNotEmpty ? _authorController.text : '匿名用户',
          'tags': _selectedTags,
        });
        
        widget.onSubmitSuccess();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('提交失败: ${e.toString()}'),
            backgroundColor: SquareStyle.danger,
          ),
        );
      }
    } else {
      // 离线不伪造投稿成功，也不走成功回调
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('离线状态无法投稿，请联网后重试'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBarHelper.build(
        '投稿你的故事',
        context,
        actions: [
          TextButton(
            onPressed: _submitStory,
            child: const Text(
              '提交',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '分享你的暖心故事，温暖更多人。优质故事将获得更多曝光和打赏。',
              style: TextStyle(color: SquareStyle.textSub),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: '故事标题',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: SquareStyle.primary),
                ),
                hintText: '请为你的故事起一个标题',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _authorController,
              decoration: InputDecoration(
                labelText: '作者名称（可选）',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: SquareStyle.primary),
                ),
                hintText: '可以填写昵称或选择匿名',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _contentController,
              decoration: InputDecoration(
                labelText: '故事内容',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: SquareStyle.primary),
                ),
                alignLabelWithHint: true,
                hintText: '请详细分享你的经历和感悟...',
              ),
              maxLines: 10,
              maxLength: 5000,
            ),
            const SizedBox(height: 16),
            const Text(
              '选择标签：',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _availableTags.map((tag) {
                final isSelected = _selectedTags.contains(tag);
                return FilterChip(
                  label: Text(tag),
                  selected: isSelected,
                  selectedColor: SquareStyle.primary.withValues(alpha: 0.12),
                  checkmarkColor: SquareStyle.primary,
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _selectedTags.add(tag);
                      } else {
                        _selectedTags.remove(tag);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Icon(Icons.info, color: SquareStyle.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '平台将审核内容，80%打赏收入归您所有',
                    style: const TextStyle(
                      fontSize: 12,
                      color: SquareStyle.primary,
                    ),
                  ),
                ),
              ],
            ),
            if (!widget.isOnline)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Row(
                  children: [
                    Icon(Icons.wifi_off, size: 16, color: SquareStyle.warning),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '离线状态无法投稿，请联网后重试',
                        style: const TextStyle(fontSize: 12, color: SquareStyle.warning),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class UserStory {
  final int id;
  final int user_id;
  final String title;
  final String excerpt;
  final String content; // 完整正文（详情接口返回；列表接口回退为 excerpt）
  final String author;
  final List<String> tags;
  final int read_count;
  final int gift_count;
  final bool is_featured;
  final bool is_approved;
  final String status;
  final DateTime submitted_at;

  UserStory({
    required this.id,
    required this.user_id,
    required this.title,
    required this.excerpt,
    required this.content,
    required this.author,
    required this.tags,
    required this.read_count,
    required this.gift_count,
    required this.is_featured,
    required this.is_approved,
    required this.status,
    required this.submitted_at,
  });

  factory UserStory.fromJson(Map<String, dynamic> json) {
    List<String> tags = [];
    if (json['tags'] != null) {
      if (json['tags'] is List) {
        tags = List<String>.from(json['tags'].map((tag) => tag.toString()));
      }
    }
    
    String excerpt = json['excerpt']?.toString() ?? '';
    if (excerpt.isEmpty && json['content'] != null) {
      final content = json['content'].toString();
      excerpt = content.substring(0, content.length < 200 ? content.length : 200) + '...';
    }
    
    DateTime submittedAt = DateTime.now();
    if (json['submitted_at'] != null) {
      if (json['submitted_at'] is String) {
        submittedAt = DateTime.tryParse(json['submitted_at']) ?? DateTime.now();
      } else if (json['submitted_at'] is DateTime) {
        submittedAt = json['submitted_at'];
      }
    } else if (json['created_at'] != null) {
      if (json['created_at'] is String) {
        submittedAt = DateTime.tryParse(json['created_at']) ?? DateTime.now();
      } else if (json['created_at'] is DateTime) {
        submittedAt = json['created_at'];
      }
    }
    
    return UserStory(
      id: json['id'] ?? 0,
      user_id: json['user_id'] ?? json['userId'] ?? 0,
      title: json['title']?.toString() ?? '',
      excerpt: excerpt,
      // 详情接口给完整 content；列表接口没有时用 excerpt 兜底
      content: json['content']?.toString() ?? excerpt,
      author: json['author']?.toString() ?? '匿名用户',
      tags: tags,
      read_count: (json['read_count'] ?? json['readCount'] ?? 0) is int ? (json['read_count'] ?? json['readCount'] ?? 0) : 0,
      gift_count: (json['gift_count'] ?? json['giftCount'] ?? 0) is int ? (json['gift_count'] ?? json['giftCount'] ?? 0) : 0,
      is_featured: json['is_featured'] ?? json['isFeatured'] ?? false,
      is_approved: json['is_approved'] ?? json['isApproved'] ?? false,
      status: json['status']?.toString() ?? 'pending',
      submitted_at: submittedAt,
    );
  }
}