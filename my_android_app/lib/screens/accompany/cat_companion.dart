import 'package:flutter/material.dart';
import 'accompany_mode.dart';

class CatCompanion extends StatefulWidget {
  final AccompanyType type;
  final bool isActive;

  const CatCompanion({
    Key? key,
    required this.type,
    this.isActive = true,
  }) : super(key: key);

  @override
  _CatCompanionState createState() => _CatCompanionState();
}

class _CatCompanionState extends State<CatCompanion> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);
    
    _animation = Tween<double>(begin: 0.95, end: 1.05).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _getCatImage() {
    switch (widget.type) {
      case AccompanyType.study:
        return '📚'; // 学习小猫
      case AccompanyType.work:
        return '💼'; // 工作小猫
      case AccompanyType.sleep:
        return '😴'; // 睡觉小猫
      case AccompanyType.wakeUp:
        return '⏰'; // 起床小猫
      default:
        return '🐱';
    }
  }

  String _getCatDescription() {
    switch (widget.type) {
      case AccompanyType.study:
        return '学习小猫正在认真学习，陪你一起进步！';
      case AccompanyType.work:
        return '工作小猫正在努力工作，给你加油打气！';
      case AccompanyType.sleep:
        return '睡觉小猫已经进入梦乡，陪你安稳入睡...';
      case AccompanyType.wakeUp:
        return '起床小猫准备叫醒你啦！';
      default:
        return '小猫陪伴中';
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _animation,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.3),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _getCatImage(),
              style: const TextStyle(fontSize: 80),
            ),
            const SizedBox(height: 10),
            Text(
              _getCatDescription(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 10),
            if (widget.isActive)
              const Text(
                '陪伴进行中...',
                style: TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
      ),
    );
  }
}