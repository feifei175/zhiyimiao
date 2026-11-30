import 'package:flutter/material.dart';

enum AccompanyType {
  study,
  work,
  sleep,
  wakeUp
}

class AccompanyMode {
  final AccompanyType type;
  final DateTime startTime;
  final DateTime? endTime;
  final Duration duration;
  final String name;
  final String description;
  final String icon;

  AccompanyMode({
    required this.type,
    required this.startTime,
    this.endTime,
    required this.duration,
    required this.name,
    required this.description,
    required this.icon,
  });

  bool get isActive {
    final now = DateTime.now();
    return now.isAfter(startTime) && 
           (endTime == null || now.isBefore(endTime!));
  }

  Duration get remainingTime {
    if (!isActive) return Duration.zero;
    final now = DateTime.now();
    return endTime?.difference(now) ?? Duration.zero;
  }
}