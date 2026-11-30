import 'package:flutter/material.dart';
import 'accompany_mode.dart';

class SetAccompanyScreen extends StatefulWidget {
  final AccompanyType type;

  const SetAccompanyScreen({Key? key, required this.type}) : super(key: key);

  @override
  _SetAccompanyScreenState createState() => _SetAccompanyScreenState();
}

class _SetAccompanyScreenState extends State<SetAccompanyScreen> {
  DateTime _startTime = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  Duration _duration = const Duration(hours: 1);
  final List<Duration> _durationOptions = [
    const Duration(minutes: 30),
    const Duration(hours: 1),
    const Duration(hours: 2),
    const Duration(hours: 4),
    const Duration(hours: 8),
  ];

  // 年轻活力的色彩搭配
  Map<AccompanyType, Map<String, dynamic>> _colorSchemes = {
    AccompanyType.study: {
      'primary': Color.fromARGB(255, 174, 203, 246),       // 知性蓝
      'secondary': Color.fromARGB(255, 167, 211, 242),     // 天空蓝
      'accent': Color(0xFFA8D5BA),        // 薄荷绿
      'background': Color(0xFFF0F8FF),    // 爱丽丝蓝
      'gradient': [Color.fromARGB(255, 146, 184, 240), Color.fromARGB(255, 183, 219, 245)],
      'light': Color(0xFFE3F2FD),
    },
    AccompanyType.work: {
      'primary': Color.fromARGB(255, 174, 255, 209),       // 海绿色
      'secondary': Color.fromARGB(255, 225, 255, 238),     // 中春天绿
      'accent': Color(0xFF90EE90),        // 淡绿色
      'background': Color(0xFFF0FFF0),    // 蜜瓜绿
      'gradient': [Color.fromARGB(255, 157, 241, 194), Color.fromARGB(255, 205, 241, 221)],
      'light': Color(0xFFE8F5E9),
    },
    AccompanyType.sleep: {
      'primary': Color.fromARGB(255, 174, 152, 218),       // 中紫色
      'secondary': Color.fromARGB(255, 202, 144, 216),     // 中兰花紫
      'accent': Color(0xFFDDA0DD),        // 梅红色
      'background': Color(0xFFFAF0FF),    // 淡紫罗兰
      'gradient': [Color.fromARGB(255, 178, 153, 227), Color.fromARGB(255, 203, 141, 219)],
      'light': Color(0xFFF3E5F5),
    },
    AccompanyType.wakeUp: {
      'primary': Color.fromARGB(255, 249, 160, 115),       // 深橙色
      'secondary': Color(0xFFFFA500),     // 橙色
      'accent': Color.fromARGB(255, 255, 235, 154),        // 金色
      'background': Color(0xFFFFF8DC),    // 玉米丝色
      'gradient': [Color.fromARGB(255, 246, 205, 156), Color.fromARGB(255, 239, 221, 187)],
      'light': Color(0xFFFFF3E0),
    },
  };

  @override
  Widget build(BuildContext context) {
    final colors = _colorSchemes[widget.type]!;
    
    return Scaffold(
      backgroundColor: colors['background'],
      appBar: AppBar(
        title: Text(
          _getTitle(),
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: 1.0,
          ),
        ),
        backgroundColor: colors['primary'],
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(25),
          ),
        ),
        elevation: 0,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildModeCard(colors),
            const SizedBox(height: 30),
            _buildTimeSelection(colors),
            const SizedBox(height: 30),
            _buildDurationSelection(colors),
            const SizedBox(height: 50),
            _buildStartButton(colors),
          ],
        ),
      ),
    );
  }

  Widget _buildModeCard(Map<String, dynamic> colors) {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors['gradient'] as List<Color>,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: colors['primary']!.withOpacity(0.3),
            blurRadius: 15,
            spreadRadius: 3,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Icon(
              _getIcon(),
              size: 40,
              color: colors['primary'],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _getTitle(),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _getDescription(),
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.white.withOpacity(0.9),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeSelection(Map<String, dynamic> colors) {
    String _formatDateTime(DateTime dateTime) {
      final year = dateTime.year;
      final month = dateTime.month.toString().padLeft(2, '0');
      final day = dateTime.day.toString().padLeft(2, '0');
      final hour = dateTime.hour.toString().padLeft(2, '0');
      final minute = dateTime.minute.toString().padLeft(2, '0');
      
      return '$year年$month月$day日 $hour:$minute';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.schedule_rounded, color: colors['primary'], size: 24),
            const SizedBox(width: 10),
            Text(
              '选择开始时间',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: colors['primary'],
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
        InkWell(
          onTap: () async {
            final TimeOfDay? picked = await showTimePicker(
              context: context,
              initialTime: _selectedTime,
              builder: (context, child) {
                return Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: ColorScheme.light(
                      primary: colors['primary'] as Color,
                    ),
                  ),
                  child: child!,
                );
              },
            );
            if (picked != null) {
              setState(() {
                _selectedTime = picked;
                final now = DateTime.now();
                _startTime = DateTime(
                  now.year,
                  now.month,
                  now.day,
                  picked.hour,
                  picked.minute,
                );
                if (_startTime.isBefore(now)) {
                  _startTime = _startTime.add(const Duration(days: 1));
                }
              });
            }
          },
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: colors['accent'] as Color,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: colors['light']!.withOpacity(0.8),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.calendar_today_rounded, 
                        color: colors['primary'], size: 22),
                    const SizedBox(width: 15),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '开始时间',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatDateTime(_startTime),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: colors['primary'],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors['light'],
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.edit_rounded,
                    color: colors['primary'],
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDurationSelection(Map<String, dynamic> colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.timer_rounded, color: colors['primary'], size: 24),
            const SizedBox(width: 10),
            Text(
              '选择陪伴时长',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: colors['primary'],
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: _durationOptions.map((duration) {
            final isSelected = duration == _duration;
            return GestureDetector(
              onTap: () {
                setState(() {
                  _duration = duration;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? colors['primary'] as Color : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected 
                        ? colors['primary'] as Color 
                        : colors['accent'] as Color,
                    width: isSelected ? 0 : 2,
                  ),
                  boxShadow: isSelected ? [
                    BoxShadow(
                      color: colors['primary']!.withOpacity(0.3),
                      blurRadius: 10,
                      spreadRadius: 2,
                      offset: Offset(0, 3),
                    ),
                  ] : [
                    BoxShadow(
                      color: colors['light']!.withOpacity(0.5),
                      blurRadius: 5,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Text(
                  _formatDuration(duration),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? Colors.white : colors['primary'],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildStartButton(Map<String, dynamic> colors) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: colors['primary']!.withOpacity(0.4),
            blurRadius: 15,
            spreadRadius: 2,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: () {
          final mode = AccompanyMode(
            type: widget.type,
            startTime: _startTime,
            endTime: _startTime.add(_duration),
            duration: _duration,
            name: _getTitle(),
            description: _getDescription(),
            icon: _getIconData().codePoint.toString(),
          );
          
          Navigator.pop(context, mode);
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: colors['primary'] as Color,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 60),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(25),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 30),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.play_arrow_rounded, size: 26),
            const SizedBox(width: 12),
            const Text(
              '开始陪伴',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getTitle() {
    switch (widget.type) {
      case AccompanyType.study:
        return '陪我学习';
      case AccompanyType.work:
        return '陪我工作';
      case AccompanyType.sleep:
        return '陪我睡觉';
      case AccompanyType.wakeUp:
        return '叫我起床';
      default:
        return '陪伴';
    }
  }

  String _getDescription() {
    switch (widget.type) {
      case AccompanyType.study:
        return '设置学习时间，小猫会陪你一起专注学习';
      case AccompanyType.work:
        return '设置工作时间，小猫会监督你高效工作';
      case AccompanyType.sleep:
        return '设置睡眠时间，小猫会陪你安稳入睡';
      case AccompanyType.wakeUp:
        return '设置起床时间，小猫会用喵喵声温柔叫醒你';
      default:
        return '陪伴功能';
    }
  }

  IconData _getIconData() {
    switch (widget.type) {
      case AccompanyType.study:
        return Icons.school_rounded;
      case AccompanyType.work:
        return Icons.work_rounded;
      case AccompanyType.sleep:
        return Icons.bedtime_rounded;
      case AccompanyType.wakeUp:
        return Icons.alarm_rounded;
      default:
        return Icons.pets_rounded;
    }
  }

  IconData _getIcon() => _getIconData();

  String _formatDuration(Duration duration) {
    if (duration.inHours > 0) {
      if (duration.inHours == 1) return '1小时';
      return '${duration.inHours}小时';
    } else {
      if (duration.inMinutes == 30) return '30分钟';
      return '${duration.inMinutes}分钟';
    }
  }
}