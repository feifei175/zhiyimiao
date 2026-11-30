import 'package:shared_preferences/shared_preferences.dart';
import '../models/mood_record.dart';
import '../../../services/intimate_api_service.dart';
import 'dart:convert';

class MoodService {
  static const String _moodKey = 'user_mood_records';
  static const String _moodSyncKey = 'mood_need_sync';
  static final IntimateApiService _apiService = IntimateApiService();

  // 获取所有心情记录（优先从API，失败则从本地）
  static Future<List<MoodRecord>> getMoodRecords() async {
    try {
      // 尝试从API获取
      final result = await _apiService.getMoodRecords();
      if (result['success'] == true) {
        final data = result['data'] as Map<String, dynamic>;
        final records = (data['items'] as List<MoodRecord>);
        
        // 保存到本地缓存
        await _saveRecordsToLocal(records);
        return records;
      }
    } catch (e) {
      print('从API获取心情记录失败，使用本地数据: $e');
    }
    
    // 从本地获取
    return _getLocalRecords();
  }

  // 获取本地记录
  static Future<List<MoodRecord>> _getLocalRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final String? recordsJson = prefs.getString(_moodKey);
    
    if (recordsJson == null) {
      return _getDefaultRecords();
    }
    
    try {
      final List<dynamic> recordsList = json.decode(recordsJson);
      return recordsList.map((e) => MoodRecord.fromJson(e)).toList();
    } catch (e) {
      return _getDefaultRecords();
    }
  }

  // 保存记录到本地
  static Future<void> _saveRecordsToLocal(List<MoodRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    final recordsJson = json.encode(records.map((e) => e.toJson()).toList());
    await prefs.setString(_moodKey, recordsJson);
  }

  // 添加心情记录
  static Future<void> addMoodRecord(MoodRecord record) async {
    final prefs = await SharedPreferences.getInstance();
    
    // 保存到本地
    final records = await _getLocalRecords();
    records.add(record);
    await _saveRecordsToLocal(records);
    
    // 标记需要同步
    final unsyncedRecords = await _getUnsyncedRecords();
    unsyncedRecords.add(record.toSyncJson());
    await prefs.setString(_moodSyncKey, json.encode(unsyncedRecords));
    
    try {
      // 尝试同步到API
      final result = await _apiService.createMoodRecord(
        mood: record.mood,
        note: record.note,
        score: record.score,
      );
      
      if (result['success'] == true) {
        // 更新本地ID为服务器ID
        final apiRecord = result['data'] as MoodRecord;
        final index = records.indexWhere((r) => r.id == record.id);
        if (index != -1) {
          records[index] = apiRecord;
          await _saveRecordsToLocal(records);
        }
        
        // 移除已同步的条目
        unsyncedRecords.removeWhere((r) => r['id'] == record.id);
        await prefs.setString(_moodSyncKey, json.encode(unsyncedRecords));
      }
    } catch (e) {
      print('同步心情记录到API失败: $e');
    }
  }

  // 获取心情统计
  static Future<MoodStats> getMoodStats() async {
    try {
      // 优先从API获取
      final result = await _apiService.getMoodStats();
      if (result['success'] == true) {
        return result['data'] as MoodStats;
      }
    } catch (e) {
      print('从API获取心情统计失败，使用本地数据: $e');
    }
    
    // 从本地数据计算
    final records = await _getLocalRecords();
    if (records.isEmpty) {
      return MoodStats(
        averageScore: 0,
        moodDistribution: {},
        recentRecords: [],
      );
    }

    // 计算平均分
    final averageScore = records.map((r) => r.score).reduce((a, b) => a + b) / records.length;

    // 统计心情分布
    final moodDistribution = <String, int>{};
    for (final record in records) {
      moodDistribution[record.mood] = (moodDistribution[record.mood] ?? 0) + 1;
    }

    // 最近7天的记录
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final recentRecords = records.where((r) => r.date.isAfter(weekAgo)).toList();

    return MoodStats(
      averageScore: double.parse(averageScore.toStringAsFixed(1)),
      moodDistribution: moodDistribution,
      recentRecords: recentRecords,
    );
  }

  // 获取需要同步的记录
  static Future<List<Map<String, dynamic>>> _getUnsyncedRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final String? syncJson = prefs.getString(_moodSyncKey);
    
    if (syncJson == null) {
      return [];
    }
    
    try {
      final List<dynamic> syncList = json.decode(syncJson);
      return syncList.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      return [];
    }
  }

  // 同步所有未同步的数据
  static Future<void> syncAllData() async {
    try {
      final unsyncedRecords = await _getUnsyncedRecords();
      if (unsyncedRecords.isNotEmpty) {
        final result = await _apiService.batchSyncData(moodRecords: unsyncedRecords);
        if (result['success'] == true) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove(_moodSyncKey);
        }
      }
    } catch (e) {
      print('同步心情记录失败: $e');
    }
  }

  // 默认记录（示例数据）
  // 没有本地缓存时返回空列表，不再注入示例心情记录。
  // 示例数据会被当成真实记录展示并参与心情趋势统计，误导用户。
  static List<MoodRecord> _getDefaultRecords() => [];

  // 心情标签
  static Future<List<String>> getMoodTags() async {
    try {
      final result = await _apiService.getMoodTags();
      if (result['success'] == true) {
        return (result['data'] as List).map((e) => e.toString()).toList();
      }
    } catch (e) {
      print('获取心情标签失败: $e');
    }
    
    // 本地默认标签
    // 与后端 mood-tags 保持一致：5 个标签，对应 score 1-5
    return ['开心', '平静', '幸福', '期待', '感动'];
  }

  // 检查网络连接并同步
  static Future<void> checkAndSync() async {
    try {
      await syncAllData();
    } catch (e) {
      print('同步检查失败: $e');
    }
  }
}