import 'package:flutter/material.dart';
import '../services/mood_service.dart';
import '../models/mood_record.dart';

class MoodChart extends StatefulWidget {
  // 记录数变化即视为刷新信号
  final int refreshKey;

  const MoodChart({Key? key, this.refreshKey = 0}) : super(key: key);

  @override
  _MoodChartState createState() => _MoodChartState();
}

class _MoodChartState extends State<MoodChart> {
  late Future<MoodStats> _statsFuture;
  bool _hasError = false;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _statsFuture = _loadMoodStats();
  }

  @override
  void didUpdateWidget(covariant MoodChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshKey != widget.refreshKey) {
      _refreshStats();
    }
  }

  Future<MoodStats> _loadMoodStats() async {
    try {
      return await MoodService.getMoodStats();
    } catch (e) {
      _hasError = true;
      _errorMessage = e.toString();
      return MoodStats(
        averageScore: 0,
        moodDistribution: {},
        recentRecords: [],
      );
    }
  }

  void _refreshStats() {
    setState(() {
      _statsFuture = _loadMoodStats();
      _hasError = false;
      _errorMessage = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MoodStats>(
      future: _statsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoading();
        }

        if (snapshot.hasError || _hasError) {
          return _buildError();
        }

        if (!snapshot.hasData) {
          return _buildEmpty();
        }

        final stats = snapshot.data!;

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '心情趋势',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: _refreshStats,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(Icons.emoji_emotions, color: Colors.amber),
                  const SizedBox(width: 8),
                  Text(
                    '平均心情值: ${stats.averageScore}',
                    style: const TextStyle(fontSize: 16),
                  ),
                  const Spacer(),
                  Text(
                    '${stats.recentRecords.length} 条记录',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 150,
                child: _buildChart(stats),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLoading() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: const Center(
        child: CircularProgressIndicator(),
      ),
    );
  }

  Widget _buildError() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 40),
          const SizedBox(height: 8),
          const Text(
            '加载失败',
            style: TextStyle(
              fontSize: 16,
              color: Colors.red,
            ),
          ),
          Text(
            _errorMessage,
            style: const TextStyle(color: Colors.grey),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: _refreshStats,
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: const Center(
        child: Text('暂无数据，开始记录你的心情吧~'),
      ),
    );
  }

  Widget _buildChart(MoodStats stats) {
    if (stats.recentRecords.isEmpty) {
      return const Center(
        child: Text('最近7天没有心情记录'),
      );
    }

    // 按日期分组
    final Map<String, List<MoodRecord>> recordsByDate = {};
    for (final record in stats.recentRecords) {
      final dateStr = '${record.date.month}/${record.date.day}';
      if (!recordsByDate.containsKey(dateStr)) {
        recordsByDate[dateStr] = [];
      }
      recordsByDate[dateStr]!.add(record);
    }

    // 计算每天的平均分
    final List<double> dailyAverages = [];
    final List<String> dateLabels = recordsByDate.keys.toList();
    
    for (final date in dateLabels) {
      final records = recordsByDate[date]!;
      final avg = records.map((r) => r.score).reduce((a, b) => a + b) / records.length;
      dailyAverages.add(avg);
    }

    return ListView(
      scrollDirection: Axis.horizontal,
      children: [
        for (int i = 0; i < dateLabels.length; i++)
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  dailyAverages[i].toStringAsFixed(1),
                  style: TextStyle(
                    fontSize: 12,
                    color: _getScoreColor(dailyAverages[i]),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: 30,
                  height: dailyAverages[i] * 20,
                  decoration: BoxDecoration(
                    color: _getScoreColor(dailyAverages[i]),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  dateLabels[i],
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Color _getScoreColor(double score) {
    if (score >= 4) return Colors.green;
    if (score >= 3) return Colors.blue;
    if (score >= 2) return Colors.orange;
    return Colors.red;
  }
}