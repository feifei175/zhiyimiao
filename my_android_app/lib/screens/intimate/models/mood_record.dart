import 'package:flutter/material.dart';

class MoodRecord {
  final String id;
  final DateTime date;
  final String mood;
  final String note;
  final int score; // 1-5分
  final DateTime? createdAt;

  MoodRecord({
    required this.id,
    required this.date,
    required this.mood,
    required this.note,
    required this.score,
    this.createdAt,
  });

  // 从本地JSON解析
  factory MoodRecord.fromJson(Map<String, dynamic> json) {
    return MoodRecord(
      id: json['id']?.toString() ?? '',
      date: DateTime.parse(json['date']),
      mood: json['mood'] ?? '',
      note: json['note'] ?? '',
      score: json['score'] ?? 3,
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at']) : null,
    );
  }

  // 从API JSON解析
  factory MoodRecord.fromApiJson(Map<String, dynamic> json) {
    return MoodRecord(
      id: json['id']?.toString() ?? '',
      date: DateTime.parse(json['date']),
      mood: json['mood'] ?? '',
      note: json['note'] ?? '',
      score: json['score'] ?? 3,
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at']) : null,
    );
  }

  // 转换为本地JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'mood': mood,
      'note': note,
      'score': score,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  // 转换为API请求格式
  Map<String, dynamic> toApiJson() {
    return {
      'mood': mood,
      'note': note,
      'score': score,
    };
  }

  // 生成本地ID
  static String generateLocalId() {
    return 'mood_${DateTime.now().millisecondsSinceEpoch}';
  }

  // 用于批量同步
  Map<String, dynamic> toSyncJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'mood': mood,
      'note': note,
      'score': score,
    };
  }

  // 复制方法
  MoodRecord copyWith({
    String? id,
    DateTime? date,
    String? mood,
    String? note,
    int? score,
    DateTime? createdAt,
  }) {
    return MoodRecord(
      id: id ?? this.id,
      date: date ?? this.date,
      mood: mood ?? this.mood,
      note: note ?? this.note,
      score: score ?? this.score,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MoodRecord &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() {
    return 'MoodRecord{id: $id, mood: $mood, score: $score, date: $date}';
  }
}

class MoodStats {
  final double averageScore;
  final Map<String, int> moodDistribution;
  final List<MoodRecord> recentRecords;
  final List<Map<String, dynamic>>? weeklyAverages;

  MoodStats({
    required this.averageScore,
    required this.moodDistribution,
    required this.recentRecords,
    this.weeklyAverages,
  });

  factory MoodStats.fromJson(Map<String, dynamic> json) {
    final recentRecords = (json['recent_records'] as List)
        .map((e) => MoodRecord.fromApiJson(e))
        .toList();
    
    return MoodStats(
      averageScore: (json['average_score'] as num).toDouble(),
      moodDistribution: Map<String, int>.from(json['mood_distribution'] ?? {}),
      recentRecords: recentRecords,
      weeklyAverages: json['weekly_averages'] != null 
          ? List<Map<String, dynamic>>.from(json['weekly_averages'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'average_score': averageScore,
      'mood_distribution': moodDistribution,
      'recent_records': recentRecords.map((e) => e.toJson()).toList(),
      if (weeklyAverages != null) 'weekly_averages': weeklyAverages,
    };
  }

  // 获取心情颜色
  static Color getMoodColor(String mood) {
    switch (mood) {
      case '开心':
      case '幸福':
      case '兴奋':
        return Colors.orange;
      case '平静':
      case '放松':
        return Colors.blue;
      case '期待':
      case '感动':
        return Colors.purple;
      case '感恩':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  // 获取分数颜色
  static Color getScoreColor(double score) {
    if (score >= 4) return Colors.green;
    if (score >= 3) return Colors.blue;
    if (score >= 2) return Colors.orange;
    return Colors.red;
  }

  @override
  String toString() {
    return 'MoodStats{averageScore: $averageScore, moodDistribution: $moodDistribution, recentRecords: ${recentRecords.length}}';
  }
}