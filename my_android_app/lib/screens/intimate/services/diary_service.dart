import 'package:shared_preferences/shared_preferences.dart';
import '../models/diary_entry.dart';
import '../../../services/intimate_api_service.dart';
import 'dart:convert';

class DiaryService {
  static const String _diaryKey = 'user_diary_entries';
  static const String _diarySyncKey = 'diary_need_sync';
  static const String _intimacyKey = 'cat_intimacy_level';
  static final IntimateApiService _apiService = IntimateApiService();
  
  // 获取所有日记（优先从API，失败则从本地）
  static Future<List<DiaryEntry>> getDiaryEntries() async {
    try {
      // 尝试从API获取
      // 一次拉取全量，避免统计只算第一页（pageSize 放大以覆盖真实总数）
      final result = await _apiService.getDiaryEntries(pageSize: 1000);
      if (result['success'] == true) {
        final data = result['data'] as Map<String, dynamic>;
        final entries = (data['items'] as List<DiaryEntry>);
        
        // 保存到本地缓存
        await _saveEntriesToLocal(entries);
        return entries;
      }
    } catch (e) {
      print('从API获取日记失败，使用本地数据: $e');
    }
    
    // 从本地获取
    return _getLocalEntries();
  }

  // 获取本地日记
  static Future<List<DiaryEntry>> _getLocalEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final String? entriesJson = prefs.getString(_diaryKey);
    
    if (entriesJson == null) {
      return _getDefaultEntries();
    }
    
    try {
      final List<dynamic> entriesList = json.decode(entriesJson);
      return entriesList.map((e) => DiaryEntry.fromJson(e)).toList();
    } catch (e) {
      return _getDefaultEntries();
    }
  }

  // 保存日记到本地
  static Future<void> _saveEntriesToLocal(List<DiaryEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    final entriesJson = json.encode(entries.map((e) => e.toJson()).toList());
    await prefs.setString(_diaryKey, entriesJson);
  }

  // 添加日记（先存本地，再同步到API）
static Future<void> addDiaryEntry(DiaryEntry entry) async {
  final prefs = await SharedPreferences.getInstance();
  
  // 保存到本地
  final entries = await _getLocalEntries();
  entries.insert(0, entry);
  await _saveEntriesToLocal(entries);
  
  // 标记需要同步
  final unsyncedEntries = await _getUnsyncedEntries();
  unsyncedEntries.add(entry.toSyncJson());
  await prefs.setString(_diarySyncKey, json.encode(unsyncedEntries));
  
  try {
    // 尝试同步到API - 确保字段不为空
    print('正在同步日记到API...');
    final result = await _apiService.createDiaryEntry(
      title: entry.title.trim(),  // 去除空格
      content: entry.content.trim(),
      mood: entry.mood.trim(),
      images: entry.images,
    );
    
    if (result['success'] == true) {
      print('API同步成功！');
      final apiEntry = result['data'] as DiaryEntry;
      final index = entries.indexWhere((e) => e.id == entry.id);
      if (index != -1) {
        entries[index] = apiEntry;
        await _saveEntriesToLocal(entries);
      }
      
      // 移除已同步的条目
      unsyncedEntries.removeWhere((e) => e['id'] == entry.id);
      await prefs.setString(_diarySyncKey, json.encode(unsyncedEntries));
      
      // 增加亲密度
      await _updateIntimacy(entry.intimacyPoints);
    } else {
      print('API同步失败：${result['message']}');
    }
  } catch (e) {
    print('同步日记到API失败: $e');
    // 本地保存已成功，用户可继续使用
  }
}
  // 删除日记
  static Future<void> deleteDiaryEntry(String id) async {
    final entries = await _getLocalEntries();
    final index = entries.indexWhere((entry) => entry.id == id);
    if (index != -1) {
      entries.removeAt(index);
      await _saveEntriesToLocal(entries);
      
      // 尝试从API删除
      try {
        await _apiService.deleteDiaryEntry(id);
      } catch (e) {
        print('从API删除日记失败: $e');
        // 本地已删除，记录到待删除列表
        await _addToDeleteQueue(id);
      }
    }
  }

  // 获取亲密度（优先API，失败则本地）
  static Future<int> getIntimacyLevel() async {
    try {
      final result = await _apiService.getIntimacyLevel();
      if (result['success'] == true) {
        final data = result['data'] as Map<String, dynamic>;
        final intimacy = data['user_intimacy'] as int;
        
        // 保存到本地
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_intimacyKey, intimacy);
        
        return intimacy;
      }
    } catch (e) {
      print('从API获取亲密度失败: $e');
    }
    
    // 从本地获取
    final prefs = await SharedPreferences.getInstance();
    // 不虚构亲密度：接口失败且无本地缓存时按 0 处理
    return prefs.getInt(_intimacyKey) ?? 0;
  }

  // 更新亲密度（本地缓存）
  // 注意：后端 POST /diary 的 create_diary_entry 内部已经增加了亲密度，
  // 这里只能更新本地显示值，不能再调用 adjustIntimacy，否则会重复加分（实际 +20）。
  static Future<void> _updateIntimacy(int points) async {
    final currentLevel = await getIntimacyLevel();
    final newLevel = (currentLevel + points).clamp(0, 100);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_intimacyKey, newLevel);
  }

  // 获取需要同步的日记
  static Future<List<Map<String, dynamic>>> _getUnsyncedEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final String? syncJson = prefs.getString(_diarySyncKey);
    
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

  // 添加到删除队列
  static Future<void> _addToDeleteQueue(String id) async {
    final prefs = await SharedPreferences.getInstance();
    const deleteQueueKey = 'diary_delete_queue';
    
    final String? queueJson = prefs.getString(deleteQueueKey);
    List<String> deleteQueue = [];
    
    if (queueJson != null) {
      try {
        deleteQueue = List<String>.from(json.decode(queueJson));
      } catch (e) {
        deleteQueue = [];
      }
    }
    
    deleteQueue.add(id);
    await prefs.setString(deleteQueueKey, json.encode(deleteQueue));
  }

  // 同步所有未同步的数据
  static Future<void> syncAllData() async {
    try {
      // 同步未同步的日记
      final unsyncedEntries = await _getUnsyncedEntries();
      if (unsyncedEntries.isNotEmpty) {
        final result = await _apiService.batchSyncData(diaries: unsyncedEntries);
        if (result['success'] == true) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove(_diarySyncKey);
        }
      }
      
      // 同步删除队列
      final prefs = await SharedPreferences.getInstance();
      const deleteQueueKey = 'diary_delete_queue';
      final String? queueJson = prefs.getString(deleteQueueKey);
      
      if (queueJson != null) {
        final deleteQueue = List<String>.from(json.decode(queueJson));
        for (final id in deleteQueue) {
          try {
            await _apiService.deleteDiaryEntry(id);
          } catch (e) {
            print('删除日记失败: $e');
          }
        }
        await prefs.remove(deleteQueueKey);
      }
    } catch (e) {
      print('同步数据失败: $e');
    }
  }

  // 默认日记（示例数据）
  // 没有本地缓存时返回空列表，不再注入示例日记。
  // 示例数据会被当成真实日记展示、统计并被写回缓存，导致新用户看到自己没写过的日记。
  static List<DiaryEntry> _getDefaultEntries() => [];

  // 暖心文案
  static Future<List<String>> getWarmMessages() async {
    try {
      final result = await _apiService.getWarmMessages();
      if (result['success'] == true) {
        return (result['data'] as List).map((e) => e.toString()).toList();
      }
    } catch (e) {
      print('获取暖心文案失败: $e');
    }
    
    // 本地默认文案
    return [
      '每一次记录，都是与小猫咪心灵对话的时刻~',
      '你的陪伴，让小猫的世界充满阳光☀️',
      '小小的日常，大大的幸福，感谢你的分享❤️',
      '猫咪的耳朵会记住你的声音，心会记住你的温度',
      '今天也辛苦啦，来和小猫说说话吧~',
    ];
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