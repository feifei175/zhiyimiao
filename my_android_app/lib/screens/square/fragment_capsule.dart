// lib/screens/square/fragment_capsule.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/square_api_service.dart';
import '../../utils/currency.dart';
import 'square_theme.dart';

class FragmentCapsuleScreen extends StatefulWidget {
  // 完成学习后把后端返回的真实余额回传给广场钱包角标
  final Function(int)? onFishCoinsUpdated;

  const FragmentCapsuleScreen({
    Key? key,
    this.onFishCoinsUpdated,
  }) : super(key: key);

  @override
  State<FragmentCapsuleScreen> createState() => _FragmentCapsuleScreenState();
}

class _FragmentCapsuleScreenState extends State<FragmentCapsuleScreen> {
  int _selectedTab = 0;
  bool _isLoading = false;
  
  final List<CapsuleTab> _tabs = [
    CapsuleTab(
      id: 0,
      title: '30秒课堂',
      icon: Icons.school,
      color: Colors.blue,
    ),
    CapsuleTab(
      id: 1,
      title: '情绪词卡',
      icon: Icons.emoji_emotions,
      color: Colors.purple,
    ),
    CapsuleTab(
      id: 2,
      title: '喵鸡汤',
      icon: Icons.local_drink,
      color: Colors.orange,
    ),
  ];

  // 从后端获取的数据
  List<QuickLessonModel> _quickLessons = [];
  List<EmotionCardModel> _emotionCards = [];
  List<CatInspirationModel> _catInspirations = [];
  int _todayLearnedCount = 0;

  // QuickLessonResponse 没有 is_favorite 字段，用本地 Set 记录已收藏课程 id
  final Set<int> _favoriteLessonIds = <int>{};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (!mounted) return; // 添加mounted检查
    
    setState(() {
      _isLoading = true;
    });
    
    try {
      // 加载30秒课堂
      final lessonsData = await SquareApiService.getQuickLessons();
      if (!mounted) return; // 添加mounted检查
      _quickLessons = lessonsData.map((item) => 
        QuickLessonModel.fromJson(item)).toList();
      
      // 计算今日已学习数量
      _todayLearnedCount = _quickLessons.where((lesson) => lesson.isCompleted).length;
      
      // 加载情绪词卡
      final cardsData = await SquareApiService.getEmotionCards();
      if (!mounted) return; // 添加mounted检查
      _emotionCards = cardsData.map((item) => 
        EmotionCardModel.fromJson(item)).toList();
      
      // 加载喵鸡汤
      final inspirationsData = await SquareApiService.getCatInspirations();
      if (!mounted) return; // 添加mounted检查
      _catInspirations = inspirationsData.map((item) => 
        CatInspirationModel.fromJson(item)).toList();
      
    } catch (e) {
      print('加载数据失败: $e');
      if (!mounted) return; // 添加mounted检查
      // 如果API失败，使用本地数据作为后备
      _loadLocalData();
    } finally {
      if (mounted) { // 添加mounted检查
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _loadLocalData() {
    // 本地后备数据
    _quickLessons = [
      QuickLessonModel(
        id: 1,
        title: '呼吸放松法',
        content: '吸气4秒，屏气7秒，呼气8秒，重复5次，可有效缓解焦虑。',
        duration: '30秒',
        category: '焦虑管理',
        difficulty: '简单',
        isCompleted: true,
        createdAt: DateTime.now(),
      ),
      QuickLessonModel(
        id: 2,
        title: '感恩练习',
        content: '每天写下3件感恩的事，提升幸福感指数。',
        duration: '30秒',
        category: '积极心理',
        difficulty: '简单',
        isCompleted: true,
        createdAt: DateTime.now(),
      ),
      QuickLessonModel(
        id: 3,
        title: '5-4-3-2-1感官法',
        content: '描述你看到的5样东西、4样触摸、3样听到、2样闻到、1样尝到的东西',
        duration: '30秒',
        category: '正念练习',
        difficulty: '中等',
        isCompleted: false,
        createdAt: DateTime.now(),
      ),
      QuickLessonModel(
        id: 4,
        title: '微笑练习',
        content: '即使不想笑也做出微笑表情30秒，大脑会分泌快乐激素',
        duration: '30秒',
        category: '情绪调节',
        difficulty: '简单',
        isCompleted: false,
        createdAt: DateTime.now(),
      ),
    ];
    
    _emotionCards = [
      EmotionCardModel(
        id: 1,
        emotion: '焦虑',
        description: '对未来的担忧和不安感',
        color: '#FF6B6B',
        tips: ['深呼吸10次', '写下担忧清单', '尝试5-4-3-2-1感官法'],
        icon: '😰',
      ),
      EmotionCardModel(
        id: 2,
        emotion: '快乐',
        description: '愉快、满足的感受',
        color: '#FFD93D',
        tips: ['记录三件开心事', '分享给朋友', '回想美好记忆'],
        icon: '😊',
      ),
      EmotionCardModel(
        id: 3,
        emotion: '悲伤',
        description: '失落、伤心的情绪',
        color: '#6BC5D2',
        tips: ['给自己拥抱', '写日记表达', '听舒缓音乐'],
        icon: '😢',
      ),
      EmotionCardModel(
        id: 4,
        emotion: '平静',
        description: '安宁、放松的状态',
        color: '#95CD41',
        tips: ['腹式呼吸', '喝杯温水', '观察周围环境'],
        icon: '😌',
      ),
    ];
    
    _catInspirations = [
      CatInspirationModel(
        id: 1,
        quote: '喵~今天的你比昨天又进步了一点点',
        author: '智慧老猫',
        category: '鼓励',
        likes: 100,
        isFavorite: true,
      ),
      CatInspirationModel(
        id: 2,
        quote: '不完美才美，就像我的毛色从来不均匀',
        author: '斑点猫',
        category: '接纳',
        likes: 85,
        isFavorite: false,
      ),
      CatInspirationModel(
        id: 3,
        quote: '累了就躺平，就像我一样，太阳底下打打盹',
        author: '慵懒橘猫',
        category: '休息',
        likes: 120,
        isFavorite: true,
      ),
      CatInspirationModel(
        id: 4,
        quote: '想要就去追，像追激光笔一样执着',
        author: '好奇小猫',
        category: '动力',
        likes: 75,
        isFavorite: false,
      ),
    ];
    
    _todayLearnedCount = 2;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _buildHeader(),
          _buildTabBar(),
          Expanded(
            child: _isLoading 
                ? _buildLoading()
                : _buildContent(),
          ),
        ],
      ),
      // 为FloatingActionButton添加唯一heroTag避免冲突
      floatingActionButton: _selectedTab == 0 ? FloatingActionButton(
        onPressed: _showAddLessonDialog,
        backgroundColor: SquareStyle.primary,
        child: Icon(Icons.add, color: SquareStyle.surface),
        heroTag: 'fragment-capsule-fab-${DateTime.now().millisecondsSinceEpoch}', // 唯一标签
      ) : null,
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: SquareStyle.primary),
          SizedBox(height: 16),
          Text('正在加载数据...'),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return SquareHeader(
      image: 'assets/images/square/banner_capsule.jpg',
      title: '碎片胶囊',
      subtitle: '每天一点点，暖心小碎片',
      badge: SquareTag(
        label: '已学习 $_todayLearnedCount 个',
        color: SquareStyle.gold,
        icon: Icons.star,
      ),
      showBack: false,
    );
  }

  Widget _buildTabBar() {
    return Container(
      height: 60,
      color: SquareStyle.background,
      child: Row(
        children: _tabs.map((tab) {
          final bool selected = _selectedTab == tab.id;
          final Color tabColor = selected ? SquareStyle.primary : SquareStyle.textSub;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                if (!mounted) return; // 添加mounted检查
                setState(() {
                  _selectedTab = tab.id;
                });
              },
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected
                        ? SquareStyle.primary.withOpacity(0.10)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(tab.icon, color: tabColor, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        tab.title,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                          color: tabColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildContent() {
    switch (_selectedTab) {
      case 0:
        return _buildQuickLessons();
      case 1:
        return _buildEmotionCards();
      case 2:
        return _buildCatInspirations();
      default:
        return Container();
    }
  }

  Widget _buildQuickLessons() {
    if (_quickLessons.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.school,
                size: 60, color: SquareStyle.textSub.withOpacity(0.5)),
            SizedBox(height: 16),
            Text(
              '暂无30秒课堂数据',
              style: TextStyle(color: SquareStyle.textSub),
            ),
          ],
        ),
      );
    }
    
    return ListView.builder(
      padding: EdgeInsets.all(12),
      itemCount: _quickLessons.length,
      itemBuilder: (context, index) {
        return _buildLessonCard(_quickLessons[index]);
      },
    );
  }

  Widget _buildLessonCard(QuickLessonModel lesson) {
    return SoftCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  SquareTag(label: lesson.duration, color: SquareStyle.soft(0)),
                  const SizedBox(width: 6),
                  SquareTag(label: lesson.category, color: SquareStyle.soft(1)),
                  const SizedBox(width: 6),
                  SquareTag(label: lesson.difficulty, color: SquareStyle.soft(2)),
                ],
              ),
              if (lesson.isCompleted)
                const Icon(Icons.check_circle,
                    color: SquareStyle.success, size: 20)
              else
                const Icon(Icons.radio_button_unchecked,
                    color: SquareStyle.textSub, size: 20),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            lesson.title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: SquareStyle.text,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            lesson.content,
            style: const TextStyle(
              fontSize: 14,
              color: SquareStyle.textSub,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                icon: Icon(
                  _favoriteLessonIds.contains(lesson.id)
                      ? Icons.bookmark
                      : Icons.bookmark_border,
                  size: 20,
                ),
                onPressed: () => _toggleFavorite('lesson', lesson.id),
              ),
              ElevatedButton.icon(
                icon: const Icon(Icons.play_arrow, size: 16),
                label: const Text('开始学习'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: SquareStyle.primary,
                  foregroundColor: SquareStyle.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
                onPressed: () => _startLesson(lesson),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmotionCards() {
    if (_emotionCards.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.emoji_emotions,
                size: 60, color: SquareStyle.textSub.withOpacity(0.5)),
            SizedBox(height: 16),
            Text(
              '暂无情绪词卡数据',
              style: TextStyle(color: SquareStyle.textSub),
            ),
          ],
        ),
      );
    }
    
    return GridView.builder(
      padding: EdgeInsets.all(12),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.8,
      ),
      itemCount: _emotionCards.length,
      itemBuilder: (context, index) {
        return _buildEmotionCard(_emotionCards[index]);
      },
    );
  }

  Widget _buildEmotionCard(EmotionCardModel card) {
    final int cardIndex = _emotionCards.indexOf(card);
    final Color color = SquareStyle
        .pastel[(cardIndex.isNegative ? 0 : cardIndex) % SquareStyle.pastel.length];

    return SoftCard(
      color: color.withOpacity(0.10),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: color.withOpacity(0.22),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  card.icon,
                  style: const TextStyle(fontSize: 30),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            card.emotion,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            card.description,
            style: const TextStyle(
              fontSize: 12,
              color: SquareStyle.textSub,
            ),
            textAlign: TextAlign.center,
          ),
          Divider(color: color.withOpacity(0.25), height: 20),
          Expanded(
            child: ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: card.tips.length,
              itemBuilder: (context, index) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle, size: 14, color: color),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          card.tips[index],
                          style: const TextStyle(
                              fontSize: 12, color: SquareStyle.textSub),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCatInspirations() {
    if (_catInspirations.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.local_drink,
                size: 60, color: SquareStyle.textSub.withOpacity(0.5)),
            SizedBox(height: 16),
            Text(
              '暂无喵鸡汤数据',
              style: TextStyle(color: SquareStyle.textSub),
            ),
          ],
        ),
      );
    }
    
    return ListView.builder(
      padding: EdgeInsets.all(12),
      itemCount: _catInspirations.length,
      itemBuilder: (context, index) {
        return _buildInspirationCard(_catInspirations[index]);
      },
    );
  }

  Widget _buildInspirationCard(CatInspirationModel inspiration) {
    return SoftCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SquareTag(label: inspiration.category, color: SquareStyle.accent),
              Row(
                children: [
                  const Icon(Icons.favorite,
                      size: 14, color: SquareStyle.accent),
                  const SizedBox(width: 4),
                  Text(
                    '${inspiration.likes}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: SquareStyle.textSub,
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    icon: Icon(
                      inspiration.isFavorite
                          ? Icons.favorite
                          : Icons.favorite_border,
                      color: inspiration.isFavorite
                          ? SquareStyle.accent
                          : SquareStyle.textSub,
                    ),
                    onPressed: () => _toggleFavoriteInspiration(inspiration),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '"${inspiration.quote}"',
              style: const TextStyle(
                fontSize: 15,
                fontStyle: FontStyle.italic,
                height: 1.5,
                color: SquareStyle.text,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '—— ${inspiration.author}',
                style: const TextStyle(
                  fontSize: 12,
                  color: SquareStyle.textSub,
                  fontStyle: FontStyle.italic,
                ),
              ),
              ElevatedButton.icon(
                icon: const Icon(Icons.share, size: 16),
                label: const Text('分享喵句'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: SquareStyle.accent.withOpacity(0.12),
                  foregroundColor: SquareStyle.accent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                ),
                onPressed: () => _shareInspiration(inspiration),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _startLesson(QuickLessonModel lesson) async {
    if (!mounted) return; // 添加mounted检查
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.timer, size: 28, color: SquareStyle.primary),
            SizedBox(width: 8),
            Text('30秒课堂'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: SquareStyle.primary.withOpacity(0.10),
                shape: BoxShape.circle,
              ),
              child: Center(
                child:
                    Icon(Icons.school, size: 40, color: SquareStyle.primary),
              ),
            ),
            SizedBox(height: 20),
            Text(
              lesson.title,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 12),
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SquareStyle.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                lesson.content,
                style: TextStyle(fontSize: 14, height: 1.5),
                textAlign: TextAlign.center,
              ),
            ),
            SizedBox(height: 20),
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SquareStyle.primary.withOpacity(0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '倒计时：30秒',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: SquareStyle.primary,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (!mounted) return;
              Navigator.pop(context);
            },
            child: Text('稍后学习'),
          ),
          ElevatedButton(
            onPressed: () async {
              // 已完成的课程不再重复弹"获得奖励"，如实提示已完成
              if (lesson.isCompleted) {
                Navigator.pop(context);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('已完成'),
                      backgroundColor: Colors.orange,
                    ),
                  );
                }
                return;
              }

              try {
                final result =
                    await SquareApiService.completeLesson(lesson.id, 30);
                if (!mounted) return;

                final dynamic rawData = result['data'];
                final Map<String, dynamic> data = rawData is Map
                    ? Map<String, dynamic>.from(rawData)
                    : <String, dynamic>{};
                final dynamic rawRecord = data['record'];
                final bool completed = rawRecord is Map
                    ? rawRecord['completed'] == true
                    : result['completed'] == true;
                if (!completed) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('学习完成失败，请重试'),
                      backgroundColor: SquareStyle.danger,
                    ),
                  );
                  return;
                }

                final int fishCoins = data['fish_coins'] is num
                    ? (data['fish_coins'] as num).toInt()
                    : 0;
                final int experience = data['user_experience'] is num
                    ? (data['user_experience'] as num).toInt()
                    : 0;

                setState(() {
                  final index =
                      _quickLessons.indexWhere((l) => l.id == lesson.id);
                  if (index != -1) {
                    _quickLessons[index] = QuickLessonModel(
                      id: lesson.id,
                      title: lesson.title,
                      content: lesson.content,
                      duration: lesson.duration,
                      category: lesson.category,
                      difficulty: lesson.difficulty,
                      isCompleted: true,
                      createdAt: lesson.createdAt,
                    );
                    _todayLearnedCount++;
                  }
                });

                // 用后端返回的真实余额刷新广场顶部钱包角标
                widget.onFishCoinsUpdated?.call(fishCoins);

                Navigator.pop(context);
                _showCompletionDialog(
                  fishCoins: fishCoins,
                  experience: experience,
                );
              } catch (e) {
                print('完成学习失败: $e');
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('学习完成失败，请重试'),
                      backgroundColor: SquareStyle.danger,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: SquareStyle.primary,
              foregroundColor: SquareStyle.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text('开始学习'),
          ),
        ],
      ),
    );
  }

  void _showCompletionDialog({
    required int fishCoins,
    required int experience,
  }) {
    if (!mounted) return; // 添加mounted检查

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.star, color: SquareStyle.gold, size: 24),
            SizedBox(width: 8),
            Text('学习完成！', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: SquareStyle.gold.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.check_circle,
                  size: 48, color: SquareStyle.success),
            ),
            SizedBox(height: 16),
            Text('恭喜完成30秒学习！'),
            SizedBox(height: 12),
            Text('当前余额：'),
            SizedBox(height: 8),
            Chip(
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(AppCurrency.icon),
                  SizedBox(width: 4),
                  Text('${AppCurrency.format(fishCoins)} · 经验 $experience'),
                ],
              ),
              backgroundColor: SquareStyle.gold.withOpacity(0.12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (!mounted) return;
              Navigator.pop(context);
            },
            style: TextButton.styleFrom(foregroundColor: SquareStyle.primary),
            child: Text('继续学习'),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleFavorite(String itemType, int itemId) async {
    try {
      // 使用正确的收藏接口（原来误用帖子点赞接口，会污染无关帖子点赞数）
      final result = await SquareApiService.toggleFavorite(itemType, itemId);

      if (!mounted) return;

      // 后端返回 data.favorited 作为权威状态，用它驱动 UI
      final dynamic rawData = result['data'];
      final dynamic rawFavorited =
          rawData is Map ? rawData['favorited'] : null;

      setState(() {
        if (itemType == 'lesson') {
          final bool favorite = rawFavorited is bool
              ? rawFavorited
              : !_favoriteLessonIds.contains(itemId);
          if (favorite) {
            _favoriteLessonIds.add(itemId);
          } else {
            _favoriteLessonIds.remove(itemId);
          }
        } else if (itemType == 'inspiration') {
          final index = _catInspirations.indexWhere((i) => i.id == itemId);
          if (index != -1) {
            final bool favorite = rawFavorited is bool
                ? rawFavorited
                : !_catInspirations[index].isFavorite;
            _catInspirations[index] = CatInspirationModel(
              id: _catInspirations[index].id,
              quote: _catInspirations[index].quote,
              author: _catInspirations[index].author,
              category: _catInspirations[index].category,
              likes: _catInspirations[index].likes,
              isFavorite: favorite,
            );
          }
        }
      });
    } catch (e) {
      print('收藏失败: $e');
      if (!mounted) return;
      // 失败时绝不修改任何本地状态（尤其不能动 likes）
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('操作失败，请重试'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  void _toggleFavoriteInspiration(CatInspirationModel inspiration) {
    _toggleFavorite('inspiration', inspiration.id);
  }

  void _shareInspiration(CatInspirationModel inspiration) {
    final text = '“${inspiration.quote}”\n—— ${inspiration.author}';
    Clipboard.setData(ClipboardData(text: text));
    
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('喵鸡汤已复制，可以粘贴分享啦'),
        backgroundColor: SquareStyle.success,
      ),
    );
  }

  void _showAddLessonDialog() {
    if (!mounted) return; // 添加mounted检查
    
    String title = '';
    String content = '';
    String category = '焦虑管理';
    
    final categories = [
      '焦虑管理',
      '情绪调节',
      '正念练习',
      '自我关爱',
      '社交技巧'
    ];
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Container(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '添加我的小技巧',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: SquareStyle.primary,
                  ),
                ),
                SizedBox(height: 16),
                TextField(
                  decoration: InputDecoration(
                    labelText: '技巧标题',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) => title = value,
                ),
                SizedBox(height: 16),
                TextField(
                  decoration: InputDecoration(
                    labelText: '技巧内容（30秒内可完成）',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                  onChanged: (value) => content = value,
                ),
                SizedBox(height: 16),
                DropdownButtonFormField(
                  decoration: InputDecoration(
                    labelText: '分类',
                    border: OutlineInputBorder(),
                  ),
                  value: category,
                  items: categories.map((cat) {
                    return DropdownMenuItem(
                      value: cat,
                      child: Text(cat),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) category = value;
                  },
                ),
                SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () {
                        if (!mounted) return;
                        Navigator.pop(context);
                      },
                      child: Text('取消'),
                    ),
                    SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () async {
                        if (title.isEmpty || content.isEmpty) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('请填写标题和内容'),
                              backgroundColor: SquareStyle.danger,
                            ),
                          );
                          return;
                        }
                        
                        try {
                          await SquareApiService.createQuickLesson({
                            'title': title,
                            'content': content,
                            'category': category,
                            'duration': '30秒',
                            'difficulty': '简单',
                          });
                          
                          if (!mounted) return;
                          Navigator.pop(context);
                          
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('技巧已提交，审核通过后会展示给大家~'),
                                backgroundColor: SquareStyle.success,
                              ),
                            );
                            
                            // 刷新数据
                            _loadData();
                          }
                          
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('提交失败: $e'),
                                backgroundColor: SquareStyle.danger,
                              ),
                            );
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SquareStyle.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text('提交'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// 数据模型类
class QuickLessonModel {
  final int id;
  final String title;
  final String content;
  final String duration;
  final String category;
  final String difficulty;
  final bool isCompleted;
  final DateTime createdAt;

  QuickLessonModel({
    required this.id,
    required this.title,
    required this.content,
    required this.duration,
    required this.category,
    required this.difficulty,
    required this.isCompleted,
    required this.createdAt,
  });

  factory QuickLessonModel.fromJson(Map<String, dynamic> json) {
    return QuickLessonModel(
      id: json['id'] ?? 0,
      title: json['title'] ?? '',
      content: json['content'] ?? '',
      duration: json['duration'] ?? '30秒',
      category: json['category'] ?? '未分类',
      difficulty: json['difficulty'] ?? '简单',
      isCompleted: json['is_completed'] ?? json['isCompleted'] ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }
}

class EmotionCardModel {
  final int id;
  final String emotion;
  final String description;
  final String color;
  final List<String> tips;
  final String icon;

  EmotionCardModel({
    required this.id,
    required this.emotion,
    required this.description,
    required this.color,
    required this.tips,
    required this.icon,
  });

  factory EmotionCardModel.fromJson(Map<String, dynamic> json) {
    return EmotionCardModel(
      id: json['id'] ?? 0,
      emotion: json['emotion'] ?? '',
      description: json['description'] ?? '',
      color: json['color'] ?? '#9CC9BA',
      tips: List<String>.from(json['tips'] ?? []),
      icon: json['icon'] ?? '😊',
    );
  }
}

class CatInspirationModel {
  final int id;
  final String quote;
  final String author;
  final String category;
  final int likes;
  final bool isFavorite;

  CatInspirationModel({
    required this.id,
    required this.quote,
    required this.author,
    required this.category,
    required this.likes,
    required this.isFavorite,
  });

  factory CatInspirationModel.fromJson(Map<String, dynamic> json) {
    return CatInspirationModel(
      id: json['id'] ?? 0,
      quote: json['quote'] ?? '',
      author: json['author'] ?? '智慧老猫',
      category: json['category'] ?? '鼓励',
      likes: json['likes'] ?? 0,
      isFavorite: json['is_favorite'] ?? json['isFavorite'] ?? false,
    );
  }
}

class CapsuleTab {
  final int id;
  final String title;
  final IconData icon;
  final Color color;

  CapsuleTab({
    required this.id,
    required this.title,
    required this.icon,
    required this.color,
  });
}