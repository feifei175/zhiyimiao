import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/mission_service.dart';
import 'accompany_mode.dart';
import 'alarm_service.dart';
import 'cat_companion.dart';
import 'set_accompany_screen.dart';

class AccompanyScreen extends StatefulWidget {
  const AccompanyScreen({Key? key}) : super(key: key);

  @override
  _AccompanyScreenState createState() => _AccompanyScreenState();
}

class _AccompanyScreenState extends State<AccompanyScreen> with TickerProviderStateMixin {
  List<AccompanyMode> _activeModes = [];
  AccompanyMode? _currentMode;
  
  // 添加计时器和控制器
  Timer? _timer;
  AnimationController? _progressController;
  Animation<double>? _progressAnimation;

  // 马卡龙色系配置
  final List<Map<String, dynamic>> _modes = [
    {
      'type': AccompanyType.study,
      'title': '陪我学习',
      'icon': Icons.school_rounded,
      'color': Color(0xFFA3D9FF), // 马卡龙蓝
      'gradient': [Color(0xFFA3D9FF), Color(0xFFD6EDFF)],
      'description': '专注学习，小猫相伴',
      'accent': Color(0xFF4A90E2),
    },
    {
      'type': AccompanyType.work,
      'title': '陪我工作',
      'icon': Icons.work_rounded,
      'color': Color(0xFFA8E6CF), // 马卡龙绿
      'gradient': [Color(0xFFA8E6CF), Color(0xFFDCEDC8)],
      'description': '高效工作，小猫监督',
      'accent': Color(0xFF66BB6A),
    },
    {
      'type': AccompanyType.sleep,
      'title': '陪我睡觉',
      'icon': Icons.bedtime_rounded,
      'color': Color(0xFFD4A5E9), // 马卡龙紫
      'gradient': [Color(0xFFD4A5E9), Color(0xFFE8D7FF)],
      'description': '安稳睡眠，小猫守护',
      'accent': Color(0xFFAB47BC),
    },
    {
      'type': AccompanyType.wakeUp,
      'title': '叫我起床',
      'icon': Icons.alarm_rounded,
      'color': Color(0xFFFFD3B6), // 马卡龙橙
      'gradient': [Color(0xFFFFD3B6), Color(0xFFFFEAA7)],
      'description': '温柔唤醒，喵喵铃声',
      'accent': Color(0xFFFF9800),
    },
  ];

  // 背景渐变颜色
  final List<Color> _bgGradient = [
    Color(0xFFFFF9F9), // 淡粉色
    Color(0xFFF0F9FF), // 淡蓝色
  ];

  @override
  void initState() {
    super.initState();
    _initAnimation();
  }

  @override
  void dispose() {
    _stopTimer();
    _progressController?.dispose();
    super.dispose();
  }

  void _initAnimation() {
    _progressController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _progressAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _progressController!,
        curve: Curves.easeInOut,
      ),
    );
  }

  void _startTimer() {
    _stopTimer(); // 确保没有重复的计时器
    
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_currentMode != null && _currentMode!.isActive) {
        setState(() {
          // 更新UI
        });
        
        // 检查是否时间结束
        final remaining = _currentMode!.remainingTime;
        if (remaining <= Duration.zero) {
          _showTimeCompleteDialog();
        }
      } else {
        _stopTimer();
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '陪伴时光',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: Color(0xFF5D5D5D),
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, 
            color: Color(0xFF5D5D5D),
            size: 22,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _bgGradient,
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_currentMode != null && _currentMode!.isActive) {
      return _buildCompanionView();
    } else {
      return _buildModeSelection();
    }
  }

  Widget _buildCompanionView() {
    final currentModeData = _modes.firstWhere(
      (mode) => mode['type'] == _currentMode!.type,
    );
    
    return Stack(
      children: [
        // 背景装饰元素
        Positioned(
          top: 50,
          left: 20,
          child: _buildFloatingShape(currentModeData['color']!.withOpacity(0.3), 60),
        ),
        Positioned(
          bottom: 150,
          right: 30,
          child: _buildFloatingShape(currentModeData['color']!.withOpacity(0.2), 80),
        ),
        Positioned(
          top: 150,
          right: 50,
          child: _buildFloatingShape(Colors.white.withOpacity(0.4), 40),
        ),
        
        // 主要内容区域
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  margin: const EdgeInsets.only(bottom: 30),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.1),
                        blurRadius: 20,
                        spreadRadius: 5,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: CatCompanion(
                    type: _currentMode!.type,
                    isActive: true,
                  ),
                ),
                _buildTimerDisplay(currentModeData),
                const SizedBox(height: 20),
                _buildActionButtons(currentModeData),
              ],
            ),
          ),
        ),
        
        // 关闭按钮
        Positioned(
          top: 20,
          right: 20,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.2),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: IconButton(
              onPressed: () {
                _stopTimer();
                setState(() {
                  _currentMode = null;
                });
              },
              icon: const Icon(
                Icons.close_rounded,
                color: Color(0xFFF44336),
              ),
              iconSize: 24,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimerDisplay(Map<String, dynamic> currentModeData) {
    final remaining = _currentMode?.remainingTime ?? Duration.zero;
    final totalDuration = _currentMode?.duration ?? Duration.zero;
    final progress = totalDuration.inSeconds > 0 
      ? 1.0 - (remaining.inSeconds / totalDuration.inSeconds)
      : 0.0;
    
    // 更新动画
    _progressController?.animateTo(progress);
    
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes.remainder(60);
    final seconds = remaining.inSeconds.remainder(60);
    
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: currentModeData['gradient'] as List<Color>,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: currentModeData['accent']!.withOpacity(0.2),
            blurRadius: 15,
            spreadRadius: 3,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '剩余陪伴时间',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: currentModeData['accent'],
                  letterSpacing: 0.5,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${(progress * 100).toInt()}%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.9),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: currentModeData['accent']!.withOpacity(0.1),
                  blurRadius: 8,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Column(
              children: [
                Text(
                  '${hours.toString().padLeft(2, '0')}:'
                  '${minutes.toString().padLeft(2, '0')}:'
                  '${seconds.toString().padLeft(2, '0')}',
                  style: TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.w800,
                    color: currentModeData['accent'],
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 8),
                AnimatedBuilder(
                  animation: _progressAnimation!,
                  builder: (context, child) {
                    return LinearProgressIndicator(
                      value: _progressAnimation!.value,
                      backgroundColor: Colors.white.withOpacity(0.3),
                      valueColor: AlwaysStoppedAnimation<Color>(currentModeData['accent']!),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _currentMode?.name ?? '',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: currentModeData['accent']!.withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(Map<String, dynamic> currentModeData) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ElevatedButton.icon(
          onPressed: () {
            HapticFeedback.mediumImpact();
            _toggleTimer();
          },
          icon: Icon(
            _timer?.isActive == true ? Icons.pause : Icons.play_arrow,
            size: 20,
          ),
          label: Text(
            _timer?.isActive == true ? '暂停' : '继续',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: currentModeData['accent'],
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: currentModeData['accent'],
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
              side: BorderSide(color: currentModeData['accent']!, width: 2),
            ),
            elevation: 3,
          ),
        ),
        const SizedBox(width: 16),
        ElevatedButton.icon(
          onPressed: () {
            HapticFeedback.mediumImpact();
            _addMoreTime();
          },
          icon: const Icon(Icons.add_alarm, size: 20),
          label: const Text(
            '延长时间',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: currentModeData['accent'],
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            elevation: 3,
          ),
        ),
      ],
    );
  }

  Widget _buildModeSelection() {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 标题区域
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              child: const Text(
                '选择陪伴模式',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF5D5D5D),
                  height: 1.3,
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.only(bottom: 30),
              child: const Text(
                '让可爱的小猫陪伴你度过每一个重要时刻',
                style: TextStyle(
                  fontSize: 16,
                  color: Color(0xFF8D8D8D),
                  height: 1.5,
                ),
              ),
            ),
            
            // 模式卡片网格
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 0.9,
              ),
              itemCount: _modes.length,
              itemBuilder: (context, index) {
                final mode = _modes[index];
                return _buildModeCard(mode);
              },
            ),
            
            // 装饰性底部文本
            Container(
              margin: const EdgeInsets.only(top: 40),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.7),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFFF0F0F0),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.pets_rounded,
                    color: const Color(0xFFD4A5E9),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '让陪伴更有趣',
                    style: TextStyle(
                      fontSize: 14,
                      color: const Color(0xFF8D8D8D),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeCard(Map<String, dynamic> mode) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      child: GestureDetector(
        onTap: () => _onModeSelected(mode['type']),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: mode['gradient'] as List<Color>,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: mode['accent']!.withOpacity(0.1),
                  blurRadius: 15,
                  spreadRadius: 3,
                  offset: const Offset(0, 5),
                ),
                BoxShadow(
                  color: Colors.white.withOpacity(0.8),
                  blurRadius: 5,
                  spreadRadius: -3,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: Stack(
              children: [
                // 装饰背景
                Positioned(
                  top: 10,
                  right: 10,
                  child: _buildFloatingShape(
                    Colors.white.withOpacity(0.3),
                    50,
                  ),
                ),
                Positioned(
                  bottom: 10,
                  left: 10,
                  child: _buildFloatingShape(
                    Colors.white.withOpacity(0.3),
                    30,
                  ),
                ),
                
                // 卡片内容
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.9),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: mode['accent']!.withOpacity(0.2),
                              blurRadius: 10,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Icon(
                          mode['icon'],
                          size: 32,
                          color: mode['accent'],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        mode['title'],
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        mode['description'],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withOpacity(0.9),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingShape(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }

  Future<void> _onModeSelected(AccompanyType type) async {
    final result = await Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            SetAccompanyScreen(type: type),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );

    if (result != null && result is AccompanyMode) {
      setState(() {
        _currentMode = result;
        _activeModes.add(result);
        _startTimer();
      });

      if (type == AccompanyType.wakeUp && result.endTime != null) {
        // 启用起床闹钟：到点会触发渐强提醒 + 完成弹窗（倒计时本身也有完成弹窗）。
        AlarmService().scheduleWakeUpAlarm(result.endTime!);
      }

      // 显示开始成功的消息
      _showStartSuccessSnackbar(result.name);
    }
  }

  void _showStartSuccessSnackbar(String modeName) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              Icons.check_circle_rounded,
              color: Colors.white,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '$modeName已开始！小猫正在赶来...',
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF66BB6A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
        margin: const EdgeInsets.all(20),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showTimeCompleteDialog() {
    // 陪伴计时完成，上报任务进度（失败不影响完成提示）
    final minutes = _currentMode?.duration.inMinutes ?? 1;
    MissionService().reportCompanion(minutes: minutes < 1 ? 1 : minutes)
        .catchError((_) => <String, dynamic>{});

    final modeData = _modes.firstWhere(
      (m) => m['type'] == _currentMode?.type,
      orElse: () => _modes[0],
    );
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Icon(
                Icons.celebration_rounded,
                color: modeData['accent'],
                size: 28,
              ),
              const SizedBox(width: 10),
              const Text(
                '陪伴完成！',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '恭喜完成本次陪伴！\n小猫已经累啦，让它休息一下吧～',
                style: TextStyle(
                  fontSize: 16,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Container(
                height: 100,
                decoration: BoxDecoration(
                  color: modeData['color']!.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Center(
                  child: Icon(
                    Icons.pets_rounded,
                    size: 60,
                    color: Color(0xFFD4A5E9),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _stopTimer();
                setState(() {
                  _currentMode = null;
                });
              },
              child: const Text(
                '确定',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _addMoreTime() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('延长时间'),
          content: const Text('选择要延长的分钟数：'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _extendTime(15);
              },
              child: const Text('15分钟'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _extendTime(30);
              },
              child: const Text('30分钟'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _extendTime(60);
              },
              child: const Text('1小时'),
            ),
          ],
        );
      },
    );
  }

  void _extendTime(int minutes) {
    final mode = _currentMode;
    if (mode == null) return;

    // AccompanyMode 不可变，重建一个延长后的实例并替换当前/列表中的旧对象
    final extended = AccompanyMode(
      type: mode.type,
      startTime: mode.startTime,
      endTime: (mode.endTime ?? DateTime.now()).add(Duration(minutes: minutes)),
      duration: mode.duration + Duration(minutes: minutes),
      name: mode.name,
      description: mode.description,
      icon: mode.icon,
    );
    setState(() {
      _currentMode = extended;
      final idx = _activeModes.indexWhere((m) => m.type == mode.type);
      if (idx != -1) {
        _activeModes[idx] = extended;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('已延长 $minutes 分钟，倒计时已更新'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _toggleTimer() {
    if (_timer?.isActive == true) {
      _stopTimer();
    } else {
      _startTimer();
    }
    setState(() {});
  }
}