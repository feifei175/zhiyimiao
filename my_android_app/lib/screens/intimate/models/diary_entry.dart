import 'package:flutter/material.dart';

class DiaryEntry {
  final String id;
  final DateTime date;
  final String title;
  final String content;
  final List<String> images; // 图片路径列表
  final String mood; // 心情标签
  final int intimacyPoints; // 增加的亲密度
  final String catReaction; // 小猫的反应文案
  final DateTime? createdAt;

  DiaryEntry({
    required this.id,
    required this.date,
    required this.title,
    required this.content,
    this.images = const [],
    required this.mood,
    this.intimacyPoints = 10,
    required this.catReaction,
    this.createdAt,
  });

  // 从本地JSON解析
  // 在 diary_entry.dart 中，修复 fromJson 方法
factory DiaryEntry.fromJson(Map<String, dynamic> json) {
  return DiaryEntry(
    id: json['id']?.toString() ?? '',
    date: DateTime.parse(json['date']),
    title: json['title']?.toString() ?? '',  // 确保是字符串
    content: json['content']?.toString() ?? '',
    images: List<String>.from(json['images'] ?? []),
    mood: json['mood']?.toString() ?? '',  // 确保是字符串
    intimacyPoints: json['intimacyPoints'] ?? 10,
    catReaction: json['catReaction']?.toString() ?? '',
    createdAt: json['created_at'] != null ? DateTime.parse(json['created_at']) : null,
  );
}

  // 从API JSON解析
  factory DiaryEntry.fromApiJson(Map<String, dynamic> json) {
    return DiaryEntry(
      id: json['id']?.toString() ?? '',
      date: DateTime.parse(json['date']),
      title: json['title'] ?? '',
      content: json['content'] ?? '',
      images: List<String>.from(json['images'] ?? []),
      mood: json['mood'] ?? '',
      intimacyPoints: json['intimacy_points'] ?? 10,
      catReaction: json['cat_reaction'] ?? '',
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at']) : null,
    );
  }

  // 转换为本地JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'title': title,
      'content': content,
      'images': images,
      'mood': mood,
      'intimacyPoints': intimacyPoints,
      'catReaction': catReaction,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  // 转换为API请求格式
  // 转换为API请求格式
Map<String, dynamic> toApiJson() {
  return {
    'title': title.trim(),
    'content': content.trim(),
    'mood': mood.trim(),
    'images': images ?? [],  // 确保不为null
  };
}

  // 生成本地ID
  static String generateLocalId() {
    return DateTime.now().millisecondsSinceEpoch.toString();
  }

  // 用于批量同步
  Map<String, dynamic> toSyncJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'title': title,
      'content': content,
      'images': images,
      'mood': mood,
      'intimacy_points': intimacyPoints,
      'cat_reaction': catReaction,
    };
  }

  // 复制方法
  DiaryEntry copyWith({
    String? id,
    DateTime? date,
    String? title,
    String? content,
    List<String>? images,
    String? mood,
    int? intimacyPoints,
    String? catReaction,
    DateTime? createdAt,
  }) {
    return DiaryEntry(
      id: id ?? this.id,
      date: date ?? this.date,
      title: title ?? this.title,
      content: content ?? this.content,
      images: images ?? this.images,
      mood: mood ?? this.mood,
      intimacyPoints: intimacyPoints ?? this.intimacyPoints,
      catReaction: catReaction ?? this.catReaction,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DiaryEntry &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() {
    return 'DiaryEntry{id: $id, title: $title, date: $date, mood: $mood}';
  }
}