import 'package:flutter/material.dart';
import 'package:flutter_base/utils/currency.dart';
import '../services/mission_service.dart';
import '../theme/app_theme.dart';

/// 任务中心：小鱼干钱包 + 每日任务 + 领取奖励
class MissionScreen extends StatefulWidget {
  const MissionScreen({Key? key}) : super(key: key);

  @override
  State<MissionScreen> createState() => _MissionScreenState();
}

class _MissionScreenState extends State<MissionScreen> {
  final MissionService _service = MissionService();

  Map<String, dynamic>? _wallet;
  List<dynamic> _tasks = [];
  Map<String, dynamic>? _summary;
  bool _loading = true;
  String? _error;
  final Set<String> _claiming = {};

  static const Map<String, IconData> _taskIcons = {
    'daily_login': Icons.login,
    'login': Icons.login,
    'companion': Icons.self_improvement,
    'chat': Icons.chat_bubble_outline,
    'square_visit': Icons.forum_outlined,
    'square': Icons.forum_outlined,
  };

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _service.getWallet(),
        _service.getDailyTasks(),
        _service.getDailySummary(),
      ]);
      if (!mounted) return;
      setState(() {
        _wallet = results[0] as Map<String, dynamic>;
        _tasks = results[1] as List<dynamic>;
        _summary = results[2] as Map<String, dynamic>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _claimTask(String taskType) async {
    if (_claiming.contains(taskType)) return;
    setState(() => _claiming.add(taskType));
    try {
      final result = await _service.completeTask(taskType);
      if (!mounted) return;
      final bool ok = result['success'] == true ||
          (result['data'] != null && result['data']['success'] == true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok ? '🎉 奖励已到账！' : (result['message']?.toString() ?? '任务未完成')),
          backgroundColor: ok ? AppColors.primary : Colors.orange,
        ),
      );
      await _loadData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('领取失败：${e.toString().replaceFirst('Exception: ', '')}')),
      );
    } finally {
      if (mounted) setState(() => _claiming.remove(taskType));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBarHelper.build('任务中心', context, actions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: _loadData, tooltip: '刷新'),
      ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _error != null
              ? _buildError()
              : RefreshIndicator(
                  onRefresh: _loadData,
                  color: AppColors.primary,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _buildWalletCard(),
                      const SizedBox(height: 20),
                      _buildProgressHeader(),
                      const SizedBox(height: 12),
                      if (_tasks.isEmpty) _buildEmptyTasks(),
                      ..._tasks.map((task) => _buildTaskCard(task as Map<String, dynamic>)),
                      const SizedBox(height: 20),
                      _buildTipCard(),
                    ],
                  ),
                ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off, size: 64, color: AppColors.textSecondary),
            const SizedBox(height: 16),
            Text('加载失败', style: TextStyle(fontSize: 18, color: AppColors.textPrimary)),
            const SizedBox(height: 8),
            Text(_error ?? '', textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadData,
              icon: const Icon(Icons.refresh),
              label: const Text('重试'),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWalletCard() {
    final balance = _wallet?['balance'] ?? 0;
    final earned = _wallet?['total_earned'] ?? 0;
    return GradientCard(
      gradient: AppColors.goldGradient,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.3), shape: BoxShape.circle),
            child: const Text(AppCurrency.icon, style: TextStyle(fontSize: 32)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('我的${AppCurrency.name}', style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 2),
                Text('$balance',
                    style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Icon(Icons.trending_up, color: Colors.white, size: 20),
              const SizedBox(height: 4),
              Text('${AppCurrency.icon} 累计 $earned',
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProgressHeader() {
    final total = _summary?['total_tasks'] ?? _tasks.length;
    final completed = _summary?['completed_tasks'] ??
        _tasks.where((t) => t['completed'] == true).length;
    final rate = _summary?['completion_rate'] ??
        (total > 0 ? (completed / total * 100).round() : 0);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text('每日任务',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text('已完成 $completed/$total · $rate%',
              style: const TextStyle(color: AppColors.primaryDark, fontSize: 12, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Widget _buildEmptyTasks() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 44),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.event_available_outlined,
              size: 48, color: AppColors.textSecondary),
          const SizedBox(height: 12),
          Text('今日暂无任务',
              style: TextStyle(fontSize: 15, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  Widget _buildTaskCard(Map<String, dynamic> task) {
    final String type = (task['task_type'] ?? '').toString();
    final bool completed = task['completed'] == true;
    final int progress = task['progress'] ?? 0;
    final int maxProgress = task['max_progress'] ?? 1;
    final int reward = task['reward_amount'] ?? 0;
    final String desc = task['description'] ?? '完成任务领取奖励';
    final double percent = maxProgress > 0 ? (progress / maxProgress).clamp(0.0, 1.0) : 0.0;
    final bool isClaiming = _claiming.contains(type);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: completed ? AppColors.success.withOpacity(0.12) : AppColors.accent.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(_taskIcons[type] ?? Icons.star_border,
                color: completed ? AppColors.success : AppColors.accent, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(desc, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                const SizedBox(height: 4),
                Text('进度 $progress/$maxProgress', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: percent,
                    backgroundColor: AppColors.background,
                    valueColor: AlwaysStoppedAnimation(completed ? AppColors.success : AppColors.primary),
                    minHeight: 6,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          completed
              ? const Icon(Icons.check_circle, color: AppColors.success, size: 28)
              // 只有每日登录需要手动领取；陪伴/聊天/逛广场是进度达标后后端自动发奖
              : type == 'daily_login' || type == 'login'
                  ? isClaiming
                      ? const SizedBox(width: 24, height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
                      : ElevatedButton(
                          onPressed: () => _claimTask(type),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.gold,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          child: Text('${AppCurrency.icon} +$reward',
                              style: const TextStyle(fontWeight: FontWeight.bold)),
                        )
                  : Text('进行中',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  Widget _buildTipCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(gradient: AppColors.warmGradient, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: const [
          Icon(Icons.lightbulb_outline, color: Colors.orange, size: 24),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              '每天登录、陪伴猫咪、聊天和逛广场都能获得${AppCurrency.name}，攒起来兑换心意礼物吧～',
              style: TextStyle(fontSize: 13, color: Color(0xFF8A6D3B)),
            ),
          ),
        ],
      ),
    );
  }
}
