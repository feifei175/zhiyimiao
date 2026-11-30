import 'dart:async';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'accompany_mode.dart';

class AlarmService {
  static final AlarmService _instance = AlarmService._internal();
  factory AlarmService() => _instance;
  AlarmService._internal();

  final AudioPlayer _audioPlayer = AudioPlayer();
  Timer? _alarmTimer;
  DateTime? _scheduledTime;
  Function? _onAlarmTriggered;

  Future<void> scheduleWakeUpAlarm(DateTime wakeUpTime) async {
    _scheduledTime = wakeUpTime;
    
    // 取消之前的闹钟
    _alarmTimer?.cancel();
    
    final now = DateTime.now();
    final duration = wakeUpTime.difference(now);
    
    if (duration.inSeconds <= 0) {
      _triggerAlarm();
      return;
    }

    _alarmTimer = Timer(duration, () {
      _triggerAlarm();
    });
  }

  Future<void> _triggerAlarm() async {
    print('起床闹钟触发！');
    
    // 播放渐强的喵喵声
    await _playGradualAlarm();
    
    // 通知界面
    if (_onAlarmTriggered != null) {
      _onAlarmTriggered!();
    }
  }

  Future<void> _playGradualAlarm() async {
    // 播放内置的轻柔唤醒音（C5-E5-G5 琶音，1.65s，见 assets/audio/wake_up.wav）。
    // 即使播放失败也静默降级，由上层完成弹窗负责提醒，不阻塞闹钟回调。
    try {
      await _audioPlayer.setVolume(1.0);
      await _audioPlayer.play(AssetSource('audio/wake_up.wav'));
    } catch (_) {
      // 音频资源缺失时静默跳过，界面弹窗仍会叫醒用户
    }
  }

  void setAlarmCallback(Function callback) {
    _onAlarmTriggered = callback;
  }

  void cancelAlarm() {
    _alarmTimer?.cancel();
    _audioPlayer.stop();
    _scheduledTime = null;
  }

  DateTime? get scheduledTime => _scheduledTime;
}