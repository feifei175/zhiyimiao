// lib/screens/square/growth_garden.dart
import 'package:flutter/material.dart';
import '../../services/square_api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/currency.dart';
import 'square_theme.dart';

class GrowthGardenScreen extends StatefulWidget {
  const GrowthGardenScreen({Key? key}) : super(key: key);

  @override
  State<GrowthGardenScreen> createState() => _GrowthGardenScreenState();
}

class _GrowthGardenScreenState extends State<GrowthGardenScreen> {
  int _selectedTab = 0;
  bool _isLoading = false;
  
  final List<GardenTab> _tabs = [
    GardenTab(id: 0, title: '课程体系', icon: Icons.menu_book),
    GardenTab(id: 1, title: '我的进度', icon: Icons.timeline),
    GardenTab(id: 2, title: '装扮奖励', icon: Icons.emoji_events),
  ];

  // 从后端获取的数据
  List<dynamic> _courseSeries = [];
  List<dynamic> _rewards = [];
  Map<String, dynamic> _stats = {
    'total_study_time': 0,
    'courses_completed': 0,
    'current_streak': 0,
    'total_rewards': 0,
    'weekly_goal': 5,
    'weekly_progress': 0,
    'progress_percentage': 0.0,
    'level': '新手',
    'level_progress': 0.0,
    'next_level': '中级',
    'next_level_threshold': 15,
  };

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    // 清理任何可能的异步操作
    super.dispose();
  }

  // 安全的setState包装器
  void safeSetState(VoidCallback fn) {
    if (mounted) {
      setState(fn);
    }
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    
    safeSetState(() {
      _isLoading = true;
    });
    
    try {
      // 加载课程系列
      final seriesData = await SquareApiService.getCourseSeries();
      
      // 加载用户统计
      final statsData = await SquareApiService.getUserStats();
      
      if (!mounted) return;
      
      safeSetState(() {
        _courseSeries = seriesData;
        _stats = {..._stats, ...statsData}; // 合并数据，保留原有字段
      });
      
      // 从后端加载真实奖励数据
      if (!mounted) return;
      await _loadRewards();
      
    } catch (e) {
      print('加载数据失败: $e');
      if (!mounted) return;
      
      safeSetState(() {
        _loadLocalData();
      });
    } finally {
      if (mounted) {
        safeSetState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// 从后端 GET /garden/rewards 读取真实奖励（含 is_unlocked 状态），
  /// 失败时展示空态，不再编造带假日期的本地奖励。
  Future<void> _loadRewards() async {
    final rewards = await SquareApiService.getRewards();
    if (!mounted) return;
    safeSetState(() {
      _rewards = rewards;
    });
  }

  /// 调用后端 POST /garden/rewards/{id}/unlock 解锁奖励
  Future<void> _unlockReward(Map<String, dynamic> reward) async {
    if (!mounted) return;
    final rawId = reward['id'];
    final rewardId = rawId is int ? rawId : int.tryParse('$rawId');
    if (rewardId == null || rewardId <= 0) {
      _showMessage('无法解锁该奖励', SquareStyle.danger);
      return;
    }

    try {
      final result = await SquareApiService.unlockReward(rewardId);
      if (!mounted) return;
      if (result['success'] == true || result.containsKey('data')) {
        _showMessage('奖励解锁成功', SquareStyle.success);
        await _loadRewards();
      } else {
        _showMessage(
          result['message']?.toString() ?? '解锁失败，请重试',
          SquareStyle.danger,
        );
      }
    } catch (e) {
      if (!mounted) return;
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        SquareStyle.danger,
      );
    }
  }

  void _showMessage(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  void _loadLocalData() {
    if (!mounted) return;
    
    // 本地后备数据
    _courseSeries = [
      {
        'id': 1,
        'title': '基础情绪管理',
        'description': '掌握情绪识别和调节的基本技巧',
        'color': '#4A69C0',
        'progress': 80.0,
        'total_courses': 5,
        'completed_courses': 4,
        'icon': '🧠',
      },
      {
        'id': 2,
        'title': '正念冥想',
        'description': '培养专注力，活在当下',
        'color': '#50C878',
        'progress': 60.0,
        'total_courses': 8,
        'completed_courses': 5,
        'icon': '🧘‍♀️',
      },
      {
        'id': 3,
        'title': '积极心理学',
        'description': '建立积极心态，提升幸福感',
        'color': '#FF6B6B',
        'progress': 30.0,
        'total_courses': 6,
        'completed_courses': 2,
        'icon': '😊',
      },
      {
        'id': 4,
        'title': '压力管理',
        'description': '学会应对工作和生活中的压力',
        'color': '#FFD93D',
        'progress': 10.0,
        'total_courses': 7,
        'completed_courses': 1,
        'icon': '⚖️',
      },
      {
        'id': 5,
        'title': '社交技巧',
        'description': '改善人际关系，提升沟通能力',
        'color': '#9B5DE5',
        'progress': 0.0,
        'total_courses': 4,
        'completed_courses': 0,
        'icon': '🤝',
      },
    ];
    
    _stats = {
      'total_study_time': 125,
      'courses_completed': 6,
      'current_streak': 7,
      'total_rewards': 8,
      'weekly_goal': 10,
      'weekly_progress': 7,
      'progress_percentage': 70.0,
      'level': '中级',
      'level_progress': 0.65,
      'next_level': '高级',
      'next_level_threshold': 15,
    };

    // 离线不使用编造的奖励数据，交由"重新加载"从后端获取
    _rewards = [];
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
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: SquareStyle.primary),
          const SizedBox(height: 16),
          const Text('正在加载数据...',
              style: TextStyle(fontSize: 14, color: SquareStyle.textSub)),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    // service 返回的 level_progress 已是 0~1，这里只做安全转换
    final double levelProgress =
        ((_stats['level_progress'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0);
    final int levelPercent = (levelProgress * 100).round();

    return Container(
      decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SquareHeader(
            image: 'assets/images/square/banner_garden.jpg',
            title: '咪的成长花园',
            subtitle: '在这里种下温暖的小种子',
            showBack: false,
            badge: Row(
              children: [
                SquareTag(
                  label: '${_stats['level'] ?? '新手'} $levelPercent%',
                  color: SquareStyle.gold,
                  icon: Icons.eco,
                ),
                const SizedBox(width: 8),
                SquareTag(
                  label: '连续学习${_stats['current_streak']}天',
                  color: SquareStyle.accent,
                  icon: Icons.local_fire_department,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 等级进度条
                Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: levelProgress,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: AppColors.goldGradient,
                        borderRadius: BorderRadius.all(Radius.circular(3)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '下一等级：${_stats['next_level'] ?? '中级'}',
                      style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withOpacity(0.9)),
                    ),
                    Text(
                      '还需${_stats['next_level_threshold'] ?? '15'}个课程',
                      style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withOpacity(0.9)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      height: 60,
      color: SquareStyle.surface,
      child: Row(
        children: _tabs.map((tab) {
          final bool selected = _selectedTab == tab.id;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                safeSetState(() {
                  _selectedTab = tab.id;
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  color: selected ? SquareStyle.primary.withOpacity(0.10) : null,
                  border: Border(
                    bottom: BorderSide(
                      color: selected ? SquareStyle.primary : Colors.transparent,
                      width: 3,
                    ),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      tab.icon,
                      color: selected ? SquareStyle.primary : SquareStyle.textSub,
                      size: 22,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tab.title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                        color: selected ? SquareStyle.primary : SquareStyle.textSub,
                      ),
                    ),
                  ],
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
        return _buildCourseSeries();
      case 1:
        return _buildProgressStats();
      case 2:
        return _buildRewards();
      default:
        return Container();
    }
  }

  Widget _buildCourseSeries() {
    if (_courseSeries.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.menu_book,
                size: 60, color: SquareStyle.textSub.withOpacity(0.4)),
            const SizedBox(height: 16),
            const Text('暂无课程系列数据',
                style: TextStyle(fontSize: 14, color: SquareStyle.textSub)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadData,
              style: ElevatedButton.styleFrom(
                backgroundColor: SquareStyle.primary,
                foregroundColor: SquareStyle.surface,
              ),
              child: const Text('重新加载'),
            ),
          ],
        ),
      );
    }
    
    return ListView.builder(
      padding: EdgeInsets.all(12),
      itemCount: _courseSeries.length,
      itemBuilder: (context, index) {
        final series = _courseSeries[index];
        return _buildSeriesCard(series);
      },
    );
  }

  Widget _buildSeriesCard(Map<String, dynamic> series) {
    // 课程分类色统一映射到低饱和 pastel 色板，不再使用高饱和蓝/绿/红/黄/紫。
    const List<String> seriesColors = [
      '#4A69C0',
      '#50C878',
      '#FF6B6B',
      '#FFD93D',
      '#9B5DE5',
    ];
    final String colorHex = (series['color'] ?? '#4A69C0').toString();
    final int pastelIndex = seriesColors.indexOf(colorHex);
    final Color color = SquareStyle.soft(pastelIndex < 0 ? 0 : pastelIndex);
    final double progress = (series['progress'] ?? 0.0) / 100;
    final int completed = series['completed_courses'] ?? 0;
    final int total = series['total_courses'] ?? 0;

    return SoftCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: Text(
                          series['icon'] ?? '📚',
                          style: const TextStyle(fontSize: 20),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            series['title'] ?? '',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: SquareStyle.text,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            series['description'] ?? '',
                            style: const TextStyle(
                              fontSize: 14,
                              color: SquareStyle.textSub,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$completed/$total',
                  style: const TextStyle(
                    color: SquareStyle.primaryDark,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // 进度条
          Stack(
            children: [
              Container(
                height: 8,
                decoration: BoxDecoration(
                  color: SquareStyle.primary.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Container(
                height: 8,
                width: (MediaQuery.of(context).size.width - 56) * progress,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${(progress * 100).toStringAsFixed(1)}% 完成',
                style: const TextStyle(
                    fontSize: 12, color: SquareStyle.textSub),
              ),
              Text(
                (progress * 100).toInt() >= 100 ? '已完成' : '继续学习',
                style: const TextStyle(
                  fontSize: 12,
                  color: SquareStyle.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (completed < total)
                ElevatedButton(
                  onPressed: () => _viewCourses(series['id']),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SquareStyle.primary,
                    foregroundColor: SquareStyle.surface,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.play_arrow, size: 18),
                      SizedBox(width: 4),
                      Text('继续学习'),
                    ],
                  ),
                )
              else
                ElevatedButton(
                  onPressed: () => _viewCourses(series['id']),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SquareStyle.success,
                    foregroundColor: SquareStyle.surface,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle, size: 18),
                      SizedBox(width: 4),
                      Text('已完成'),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProgressStats() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 统计卡片
        SoftCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Text(
                '学习总览',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: SquareStyle.text,
                ),
              ),
              const SizedBox(height: 16),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                childAspectRatio: 1.5,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                children: [
                  _buildStatCard(
                    icon: Icons.timer,
                    value: '${_stats['total_study_time']}分钟',
                    label: '总学习时长',
                    color: SquareStyle.soft(0),
                  ),
                  _buildStatCard(
                    icon: Icons.school,
                    value: '${_stats['courses_completed']}个',
                    label: '完成课程',
                    color: SquareStyle.soft(1),
                  ),
                  _buildStatCard(
                    icon: Icons.local_fire_department,
                    value: '${_stats['current_streak']}天',
                    label: '连续学习',
                    color: SquareStyle.soft(2),
                  ),
                  _buildStatCard(
                    icon: Icons.card_giftcard,
                    value: '${_stats['total_rewards']}个',
                    label: '获得奖励',
                    color: SquareStyle.soft(3),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // 每周目标
        SoftCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '本周目标',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: SquareStyle.text,
                    ),
                  ),
                  Chip(
                    label: Text(
                      '${_stats['weekly_progress']}/${_stats['weekly_goal']}节课',
                      style: const TextStyle(
                          fontSize: 12, color: SquareStyle.primary),
                    ),
                    backgroundColor: SquareStyle.primary.withOpacity(0.10),
                    side: BorderSide.none,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Stack(
                children: [
                  Container(
                    height: 12,
                    decoration: BoxDecoration(
                      color: SquareStyle.primary.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  Container(
                    height: 12,
                    width: (MediaQuery.of(context).size.width - 64) *
                        (_stats['weekly_progress'] / _stats['weekly_goal']),
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '目标进度',
                    style: TextStyle(fontSize: 12, color: SquareStyle.textSub),
                  ),
                  Text(
                    '${(_stats['weekly_progress'] / _stats['weekly_goal'] * 100).toInt()}%',
                    style: const TextStyle(
                      fontSize: 14,
                      color: SquareStyle.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SquareStyle.gold.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.card_giftcard, color: SquareStyle.gold),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '完成目标奖励',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: SquareStyle.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '+20 ${AppCurrency.name} + 20 经验 + 随机装扮',
                            style: const TextStyle(
                              fontSize: 12,
                              color: SquareStyle.textSub,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // 学习趋势：改成成就鼓励卡片，不再像灰色占位框
        SoftCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '学习趋势',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: SquareStyle.text,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh,
                        size: 20, color: SquareStyle.textSub),
                    onPressed: _loadData,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(SquareStyle.radius),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.20),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.emoji_events,
                          size: 28, color: Colors.white),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                '学习概览',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(Icons.auto_awesome,
                                  size: 14, color: SquareStyle.accent),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '累计学习 ${_stats['total_study_time']} 分钟，连续学习 ${_stats['current_streak']} 天',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withOpacity(0.85),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: SquareStyle.accent.withOpacity(0.22),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              '保持这个节奏，你会越来越棒！',
                              style:
                                  TextStyle(fontSize: 12, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: color.withOpacity(0.16),
        borderRadius: BorderRadius.circular(SquareStyle.radius),
        border: Border.all(color: color.withOpacity(0.28)),
        boxShadow: SquareStyle.shadow,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.30),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Icon(icon, size: 24, color: color),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: SquareStyle.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: SquareStyle.textSub,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRewards() {
    if (_rewards.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.emoji_events,
                size: 60, color: SquareStyle.textSub.withOpacity(0.4)),
            const SizedBox(height: 16),
            const Text('暂无奖励数据',
                style: TextStyle(fontSize: 14, color: SquareStyle.textSub)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadData,
              style: ElevatedButton.styleFrom(
                backgroundColor: SquareStyle.primary,
                foregroundColor: SquareStyle.surface,
              ),
              child: const Text('重新加载'),
            ),
          ],
        ),
      );
    }
    
    return GridView.builder(
      padding: EdgeInsets.all(16),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.85,
      ),
      itemCount: _rewards.length,
      itemBuilder: (context, index) {
        return _buildRewardCard(_rewards[index]);
      },
    );
  }

  Widget _buildRewardCard(Map<String, dynamic> reward) {
    final bool isUnlocked = reward['is_unlocked'] ?? false;
    final String rarity = reward['rarity'] ?? '普通';
    final Color rarityColor = _getRarityColor(rarity);
    final String rawDate = reward['date_unlocked']?.toString() ?? '';
    final String unlockedDate =
        rawDate.length >= 10 ? rawDate.substring(0, 10) : rawDate;

    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: rarityColor.withOpacity(isUnlocked ? 0.14 : 0.08),
              borderRadius: BorderRadius.circular(SquareStyle.radius),
              border: Border.all(
                color: rarityColor.withOpacity(isUnlocked ? 0.30 : 0.16),
                width: 2,
              ),
            ),
            child: Center(
              child: Text(
                reward['icon'] ?? reward['image_url'] ?? '🎁',
                style: const TextStyle(fontSize: 40),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                reward['name'] ?? '',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: SquareStyle.text,
                ),
              ),
            ),
            SquareTag(label: rarity, color: rarityColor, fontSize: 12),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          reward['type'] ?? '',
          style: const TextStyle(fontSize: 12, color: SquareStyle.textSub),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Text(
            reward['description'] ?? '',
            style: const TextStyle(fontSize: 12, color: SquareStyle.textSub),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 8),
        if (isUnlocked)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: SquareStyle.success.withOpacity(0.10),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle,
                    size: 12, color: SquareStyle.success),
                const SizedBox(width: 4),
                Text(
                  '已解锁 $unlockedDate',
                  style: const TextStyle(
                    fontSize: 12, color: SquareStyle.success,
                  ),
                ),
              ],
            ),
          )
        else
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.lock_open, size: 13),
              label: const Text('解锁', style: TextStyle(fontSize: 12)),
              style: ElevatedButton.styleFrom(
                backgroundColor: SquareStyle.primary,
                foregroundColor: SquareStyle.surface,
                padding: const EdgeInsets.symmetric(vertical: 4),
                minimumSize: const Size(0, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => _unlockReward(reward),
            ),
          ),
      ],
    );

    // 未解锁卡：白底 + 浅色描边 + 0.6 透明度内容，避免脏灰色块。
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(SquareStyle.radius),
        border: isUnlocked
            ? null
            : Border.all(color: SquareStyle.textSub.withOpacity(0.2)),
      ),
      child: SoftCard(
        color: SquareStyle.surface,
        padding: const EdgeInsets.all(12),
        child: isUnlocked ? content : Opacity(opacity: 0.6, child: content),
      ),
    );
  }

  Color _getRarityColor(String rarity) {
    switch (rarity) {
      case '普通':
        return SquareStyle.soft(0);
      case '稀有':
        return SquareStyle.soft(3);
      case '史诗':
        return SquareStyle.soft(4);
      case '传说':
        return SquareStyle.gold;
      default:
        return SquareStyle.textSub;
    }
  }

  void _viewCourses(int seriesId) async {
    try {
      final courses = await SquareApiService.getCoursesBySeries(seriesId);
      if (!mounted) return;
      
      // 显示课程列表
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('课程列表'),
          content: Container(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: courses.length,
              itemBuilder: (context, index) {
                final course = courses[index];
                return Card(
                  margin: EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: SquareStyle.primary.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: Text(
                          (index + 1).toString(),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: SquareStyle.primary,
                          ),
                        ),
                      ),
                    ),
                    title: Text(course['title']?.toString() ?? '未命名课程'),
                    subtitle: Text(course['description']?.toString() ?? ''),
                    trailing: (course['is_completed'] ?? false)
                        ? const Icon(Icons.check_circle,
                            color: SquareStyle.success)
                        : const Icon(Icons.lock, color: SquareStyle.textSub),
                    onTap: () => _startCourse(course),
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                if (!mounted) return;
                Navigator.pop(context);
              },
              child: Text('关闭'),
            ),
          ],
        ),
      );
    } catch (e) {
      print('获取课程失败: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('获取课程列表失败'),
            backgroundColor: SquareStyle.danger,
          ),
        );
      }
    }
  }

  void _startCourse(Map<String, dynamic> course) async {
    if (!mounted) return;

    final courseTitle = course['title']?.toString() ?? '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('开始学习'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.play_circle_filled,
                size: 48, color: SquareStyle.primary),
            const SizedBox(height: 16),
            Text(
              '开始学习 $courseTitle',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              course['description']?.toString() ?? '',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: SquareStyle.primary,
              foregroundColor: SquareStyle.surface,
            ),
            child: const Text('开始学习'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    // 真正调用后端开始学习接口，失败时给出真实错误提示
    final rawId = course['id'];
    final courseId = rawId is int
        ? rawId
        : int.tryParse(rawId?.toString() ?? '') ?? 0;
    final result = await SquareApiService.startCourse(courseId);
    if (!mounted) return;
    if (result['success'] != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message']?.toString() ?? '开始学习失败，请重试'),
          backgroundColor: SquareStyle.danger,
        ),
      );
      return;
    }

    // 后端结构：{success, data:{progress:{id}}}；service 又包了一层 data，
    // 所以实际在 result['data']['data']['progress']['id']。做多层兼容避免解析失败。
    final outer = result['data'];
    final payload = outer is Map ? (outer['data'] ?? outer) : null;
    final progressObj = payload is Map ? (payload['progress'] ?? payload) : null;
    final progressId = progressObj is Map
        ? (progressObj['id'] ?? progressObj['progress_id'] ?? progressObj['progressId'])
        : null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _CourseLearningSheet(
        course: course,
        progressId: progressId,
        onCompleted: () {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('课程已完成，奖励已解锁！'),
              backgroundColor: SquareStyle.success,
            ),
          );
          _loadData();
        },
      ),
    );
  }
}

// 课程学习底部面板：展示课程内容并通过真实接口标记完成
class _CourseLearningSheet extends StatefulWidget {
  final Map<String, dynamic> course;
  final dynamic progressId;
  final VoidCallback onCompleted;

  const _CourseLearningSheet({
    Key? key,
    required this.course,
    required this.progressId,
    required this.onCompleted,
  }) : super(key: key);

  @override
  State<_CourseLearningSheet> createState() => _CourseLearningSheetState();
}

class _CourseLearningSheetState extends State<_CourseLearningSheet> {
  bool _isSubmitting = false;

  String _field(String key, String fallback) {
    final value = widget.course[key];
    if (value == null) return fallback;
    final text = value.toString();
    return text.isEmpty ? fallback : text;
  }

  void _showMessage(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  Future<void> _markComplete() async {
    if (_isSubmitting) return;

    final rawId = widget.progressId;
    final progressId = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
    if (progressId == null) {
      _showMessage('未获取到学习进度ID，无法标记完成', SquareStyle.danger);
      return;
    }

    setState(() {
      _isSubmitting = true;
    });
    final result = await SquareApiService.updateCourseProgress(progressId, 100);
    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
    });

    if (result['success'] == true) {
      Navigator.of(context).pop();
      widget.onCompleted();
    } else {
      _showMessage(
        result['message']?.toString() ?? '标记完成失败，请重试',
        SquareStyle.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: const BoxDecoration(
          color: SquareStyle.surface,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: SquareStyle.textSub.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: SquareStyle.primary.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.menu_book, color: SquareStyle.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _field('title', '未命名课程'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _field('description', '这门课程将陪你慢慢练习，照顾当下的自己。'),
              style: const TextStyle(fontSize: 14, color: SquareStyle.textSub),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildInfoChip(Icons.schedule, '时长', _field('duration', '未设置')),
                _buildInfoChip(Icons.bar_chart, '难度', _field('difficulty', '未设置')),
                _buildInfoChip(Icons.card_giftcard, '奖励', _field('reward', '暂无')),
              ],
            ),
            const SizedBox(height: 20),
            const Text(
              '学习内容',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: SquareStyle.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _field('content', '课程内容准备中，先跟着引导做个深呼吸吧～'),
                style: const TextStyle(
                    fontSize: 14, height: 1.6, color: SquareStyle.text),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _markComplete,
                icon: _isSubmitting
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle),
                label: Text(_isSubmitting ? '提交中...' : '标记完成'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: SquareStyle.success,
                  foregroundColor: SquareStyle.surface,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: SquareStyle.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: SquareStyle.textSub),
          const SizedBox(width: 4),
          Text(
            '$label：$value',
            style: const TextStyle(fontSize: 12, color: SquareStyle.textSub),
          ),
        ],
      ),
    );
  }
}

class GardenTab {
  final int id;
  final String title;
  final IconData icon;

  GardenTab({required this.id, required this.title, required this.icon});
}