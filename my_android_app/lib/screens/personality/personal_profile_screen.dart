// lib/screens/personality/personal_profile_screen.dart
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../services/personality_service.dart';
import '../../services/auth_service.dart';

class PersonalProfileScreen extends StatefulWidget {
  const PersonalProfileScreen({Key? key}) : super(key: key);

  @override
  _PersonalProfileScreenState createState() => _PersonalProfileScreenState();
}

class _PersonalProfileScreenState extends State<PersonalProfileScreen> {
  String _username = '用户';
  String _catName = '未设置';
  String _nickname = '未设置';
  String _title = '萌新';
  int _level = 1;
  int _experience = 0;
  
  List<String> _titles = ['萌新'];
  Map<String, String> _unlockConditions = {};
  
  List<Map<String, dynamic>> _recentVisitors = [];
  int _totalVisitors = 0;
  int _newVisitors = 0;
  bool _isLoading = true;
  String _errorMessage = '';
  
  // 添加TextEditingController
  late TextEditingController _usernameController;
  late TextEditingController _catNameController;
  late TextEditingController _nicknameController;
  
  @override
  void initState() {
    super.initState();
    // 初始化控制器
    _usernameController = TextEditingController();
    _catNameController = TextEditingController();
    _nicknameController = TextEditingController();
    _loadProfileData();
  }
  
  @override
  void dispose() {
    // 释放控制器
    _usernameController.dispose();
    _catNameController.dispose();
    _nicknameController.dispose();
    super.dispose();
  }
  
  Future<void> _loadProfileData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });
    
    try {
      // 先加载称号列表
      await _loadTitles();
      
      // 然后加载个人资料
      await _loadProfile();
      
      // 加载最近访客
      await _loadRecentVisitors();
      
      // 加载今日统计
      await _loadTodayStats();
    } catch (e) {
      print('加载数据失败: $e');
      setState(() {
        _errorMessage = '加载数据失败: $e';
        _titles = ['萌新'];
        _title = '萌新';
        _username = '用户';
      });
    }
    
    setState(() {
      _isLoading = false;
    });
  }
  
  Future<void> _loadProfile() async {
    print('开始加载个人资料...');
    final result = await PersonalityService.getProfile();
    print('个人资料加载结果: ${result['success']} - ${result['message']}');
    
    if (result['success'] == true) {
      final data = result['data'];
      print('个人资料数据: $data');
      
      setState(() {
        _username = data['nickname'] ?? '用户';
        _catName = data['cat_name'] ?? '未设置';
        _nickname = data['cat_nickname'] ?? '未设置';
        
        // 更新控制器文本
        _usernameController.text = _username;
        _catNameController.text = _catName;
        _nicknameController.text = _nickname;
        
        // 处理称号
        final apiTitle = data['title'];
        if (apiTitle != null && _titles.contains(apiTitle)) {
          _title = apiTitle;
        } else if (_titles.isNotEmpty) {
          _title = _titles[0];
        }
        
        _level = data['level'] ?? 1;
        _experience = data['experience'] ?? 0;
      });
    } else {
      // 检查是否需要登出
      if (result['shouldLogout'] == true) {
        _handleSessionExpired(result['message'] ?? '登录已过期');
        return;
      }
      
      setState(() {
        _errorMessage = result['message'] ?? '加载失败';
      });
      
      // 设置默认值
      setState(() {
        if (_titles.isNotEmpty) {
          _title = _titles[0];
        } else {
          _titles = ['萌新'];
          _title = '萌新';
        }
        _username = '用户';
        _usernameController.text = '用户';
      });
    }
  }
  
  Future<void> _loadRecentVisitors() async {
    final result = await PersonalityService.getRecentVisitors(5);
    if (result['success'] == true) {
      final data = result['data'];
      
      // 适配API返回的数据结构
      List<dynamic> visitors = [];
      if (data is List) {
        visitors = data;
      } else if (data['visitors'] is List) {
        visitors = data['visitors'];
      }
      
      setState(() {
        _recentVisitors = visitors.map<Map<String, dynamic>>((visitor) {
          return {
            'name': visitor['name'] ?? visitor['visitor_name'] ?? '访客',
            'time': _formatTime(visitor['visit_time'] ?? visitor['time'] ?? ''),
            'color': _getRandomColor(),
          };
        }).toList();
      });
    }
  }
  
  Future<void> _loadTodayStats() async {
    final result = await PersonalityService.getTodayStats();
    if (result['success'] == true) {
      final data = result['data'];
      setState(() {
        _totalVisitors = data['total_visitors'] ?? 0;
        _newVisitors = data['new_visitors'] ?? 0;
        _level = data['level'] ?? _level;
        _experience = data['experience'] ?? _experience;
      });
    }
  }
  
  Future<void> _loadTitles() async {
    final result = await PersonalityService.getTitles();
    
    if (result['success'] == true || result['data'] != null) {
      final data = result['data'];
      setState(() {
        // 获取称号列表
        if (data['titles'] is List) {
          _titles = List<String>.from(data['titles']);
        } else {
          _titles = ['萌新'];
        }
        
        // 获取当前称号
        final currentTitle = data['current_title'];
        if (currentTitle != null && _titles.contains(currentTitle)) {
          _title = currentTitle;
        } else if (_titles.isNotEmpty) {
          _title = _titles[0];
        }
        
        _unlockConditions = Map<String, String>.from(data['unlock_conditions'] ?? {});
      });
    } else {
      // 使用默认值
      setState(() {
        _titles = ['萌新'];
        _title = '萌新';
        _errorMessage = result['message'] ?? '加载称号失败';
      });
    }
  }
  
  String _formatTime(String timeStr) {
    if (timeStr.isEmpty) return '未知时间';
    
    try {
      final dateTime = _parseServerTime(timeStr);
      final now = DateTime.now();
      final difference = now.difference(dateTime);
      
      if (difference.inMinutes < 1) {
        return '刚刚';
      } else if (difference.inMinutes < 60) {
        return '${difference.inMinutes}分钟前';
      } else if (difference.inHours < 24) {
        return '${difference.inHours}小时前';
      } else {
        return '${difference.inDays}天前';
      }
    } catch (e) {
      return timeStr;
    }
  }
  
  Color _getRandomColor() {
    final colors = [
      AppColors.pinkSoft,
      AppColors.skyBlue,
      AppColors.greenSoft,
      AppColors.goldBright,
      Color(0xFFFFA500),
    ];
    return colors[(_recentVisitors.length % colors.length)];
  }
  
  void _handleSessionExpired(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('会话过期'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () async {
              // 清除本地登录状态
              await AuthService.clearAllData();
              // 返回登录页
              Navigator.of(context).popUntil((route) => route.isFirst);
              Navigator.pushReplacementNamed(context, '/login');
            },
            child: const Text('重新登录'),
          ),
        ],
      ),
    );
  }
  
  Widget _buildUserCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: AppColors.pinkAccent.withOpacity(0.15),
            blurRadius: 20,
            spreadRadius: 5,
            offset: const Offset(0, 10),
          ),
        ],
        border: Border.all(
          color: const Color(0xFFFFE4E1),
          width: 2,
        ),
      ),
      child: Column(
        children: [
          // 头像和等级
          Stack(
            alignment: Alignment.center,
            children: [
              // 圆形头像背景
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [AppColors.pinkSoft, AppColors.pinkAccent],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.pinkAccent.withOpacity(0.3),
                      blurRadius: 15,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white,
                        width: 4,
                      ),
                      color: Colors.grey[200],
                    ),
                    child: const Icon(
                      Icons.person,
                      size: 50,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              
              // 等级徽章
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.goldBright,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white,
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 8,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: Colors.white,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Lv.$_level',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 20),
          
          // 用户名和称号
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: AppColors.borderMuted,
                      width: 1,
                    ),
                  ),
                  child: TextFormField(
                    controller: _usernameController,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.grayText,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: '输入用户名',
                      hintStyle: TextStyle(color: AppColors.grayHint),
                      contentPadding: EdgeInsets.zero,
                      counterText: '',
                    ),
                    maxLength: 10,
                    onChanged: (value) {
                      setState(() {
                        _username = value;
                      });
                    },
                  ),
                ),
              ),
              
              const SizedBox(width: 12),
              
              // 称号选择
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.skyBlue, AppColors.royalBlue],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.royalBlue.withOpacity(0.3),
                      blurRadius: 8,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _title,
                    icon: const Icon(
                      Icons.arrow_drop_down_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                    isExpanded: false,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                    dropdownColor: AppColors.royalBlue,
                    borderRadius: BorderRadius.circular(15),
                    items: _titles.map((String value) {
                      final condition = _unlockConditions[value];
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            condition != null && condition.isNotEmpty
                                ? '$value · $condition'
                                : value,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      if (newValue != null) {
                        setState(() {
                          _title = newValue;
                        });
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 16),
          
          // 今日访客统计
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Column(
                  children: [
                    Text(
                      '$_totalVisitors',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                    const Text(
                      '今日访客',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.blueGrey,
                      ),
                    ),
                  ],
                ),
                Container(
                  width: 1,
                  height: 40,
                  color: Colors.blue[200],
                ),
                Column(
                  children: [
                    Text(
                      '$_newVisitors',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                    const Text(
                      '新访客',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.blueGrey,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCatInfoCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: AppColors.greenSoft.withOpacity(0.15),
            blurRadius: 20,
            spreadRadius: 5,
            offset: const Offset(0, 10),
          ),
        ],
        border: Border.all(
          color: AppColors.greenPale,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.pets_rounded,
                color: AppColors.success,
                size: 24,
              ),
              const SizedBox(width: 8),
              const Text(
                '猫咪信息',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.success,
                  letterSpacing: 0.5,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.greenPale,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  '专属定制',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.success,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 20),
          
          // 猫咪姓名和爱称
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '猫咪姓名',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.grayMedium,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: AppColors.borderMuted,
                          width: 1,
                        ),
                      ),
                      child: TextFormField(
                        controller: _catNameController,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.grayText,
                        ),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: '输入猫咪名字',
                          hintStyle: TextStyle(color: AppColors.grayHint),
                          contentPadding: EdgeInsets.zero,
                          counterText: '',
                        ),
                        maxLength: 7,
                        onChanged: (value) {
                          setState(() {
                            _catName = value;
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(width: 20),
              
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '爱称',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.grayMedium,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: AppColors.borderMuted,
                          width: 1,
                        ),
                      ),
                      child: TextFormField(
                        controller: _nicknameController,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.grayText,
                        ),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: '输入爱称',
                          hintStyle: TextStyle(color: AppColors.grayHint),
                          contentPadding: EdgeInsets.zero,
                          counterText: '',
                        ),
                        maxLength: 7,
                        onChanged: (value) {
                          setState(() {
                            _nickname = value;
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLevelCard() {
    // 服务端异常数据可能给出负数等级/经验，展示前统一夹紧，避免出现负进度或负需求
    final int safeLevel = _level < 1 ? 1 : _level;
    final int safeExperience = _experience < 0 ? 0 : _experience;
    final double progress =
        ((safeExperience % 100) / 100).clamp(0.0, 1.0).toDouble();
    final int nextLevelExp = (safeLevel + 1) * 100;
    final int expToNext =
        (nextLevelExp - safeExperience).clamp(0, nextLevelExp).toInt();
    
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: AppColors.goldBright.withOpacity(0.15),
            blurRadius: 20,
            spreadRadius: 5,
            offset: const Offset(0, 10),
          ),
        ],
        border: Border.all(
          color: AppColors.orangePale,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.emoji_events_rounded,
                color: AppColors.orangeAccent,
                size: 24,
              ),
              const SizedBox(width: 8),
              const Text(
                '等级进度',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.orangeAccent,
                  letterSpacing: 0.5,
                ),
              ),
              const Spacer(),
              Text(
                'Lv.$safeLevel',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.orangeAccent,
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 20),
          
          // 进度条
          Stack(
            children: [
              Container(
                height: 20,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              Container(
                height: 20,
                width: MediaQuery.of(context).size.width * 0.8 * progress,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.goldBright, AppColors.orangeAccent],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 10),
          
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '经验: $safeExperience',
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.grey,
                ),
              ),
              Text(
                '下一级需要: $expToNext',
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
          
          // 已移除"+10/+50经验"调试按钮：经验应通过聊天/陪伴/逛广场等
          // 真实任务由服务端发放，不能让用户在资料页自助刷等级。
        ],
      ),
    );
  }
  
  // 预留给真实业务事件（由服务端权威发放经验）；资料页不再提供自助刷经验入口。
  // ignore: unused_element
  Future<void> _addExperience(int amount) async {
    final result = await PersonalityService.addExperience(amount);
    if (result['success'] == true) {
      // 以服务端返回的权威等级/经验为准，避免前端本地推算导致刷新后"降级"
      final data = result['data'];
      final bool upgraded = data is Map && data['upgraded'] == true;
      setState(() {
        if (data is Map) {
          if (data['current_experience'] is int) _experience = data['current_experience'];
          if (data['current_level'] is int) _level = data['current_level'];
        } else {
          _experience += amount;
        }
      });
      if (upgraded) _showLevelUpDialog();
    }
  }
  
  void _showLevelUpDialog() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(25),
        ),
        child: Container(
          padding: const EdgeInsets.all(30),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(25),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.emoji_events_rounded,
                size: 60,
                color: AppColors.goldBright,
              ),
              const SizedBox(height: 20),
              const Text(
                '恭喜升级！',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.orangeAccent,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '你已升到 Lv.$_level',
                style: const TextStyle(
                  fontSize: 18,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('继续'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVisitorsCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: AppColors.gold.withOpacity(0.15),
            blurRadius: 20,
            spreadRadius: 5,
            offset: const Offset(0, 10),
          ),
        ],
        border: Border.all(
          color: AppColors.orangePale,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.people_alt_rounded,
                    color: AppColors.orangeAccent,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    '最近访客',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.orangeAccent,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              if (_recentVisitors.isNotEmpty)
                TextButton.icon(
                  onPressed: _viewAllVisitors,
                  icon: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                  ),
                  label: const Text(
                    '查看全部',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.orangeAccent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          
          const SizedBox(height: 20),
          
          // 访客列表
          if (_recentVisitors.isEmpty)
            const Center(
              child: Text(
                '暂无访客记录',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey,
                ),
              ),
            )
          else
            SizedBox(
              height: 90,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _recentVisitors.length,
                itemBuilder: (context, index) {
                  final visitor = _recentVisitors[index];
                  return Container(
                    width: 70,
                    margin: EdgeInsets.only(
                      right: index < _recentVisitors.length - 1 ? 16 : 0,
                    ),
                    child: Column(
                      children: [
                        // 访客头像
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: visitor['color'],
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              visitor['name'].substring(0, 1),
                              style: const TextStyle(
                                fontSize: 20,
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        // 访客名字
                        Text(
                          visitor['name'],
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.grayText,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        // 访问时间
                        Text(
                          visitor['time'],
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.grayMedium.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('个人资料'),
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 20),
              Text('正在加载个人资料...'),
            ],
          ),
        ),
      );
    }
    
    if (_errorMessage.isNotEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('个人资料'),
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error, color: Colors.red, size: 50),
              SizedBox(height: 20),
              Text(
                '加载失败',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 10),
              Text(
                _errorMessage,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              SizedBox(height: 20),
              ElevatedButton(
                onPressed: _loadProfileData,
                child: Text('重新加载'),
              ),
            ],
          ),
        ),
      );
    }
    
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '个人资料',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: AppColors.grayText,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.grayText,
            size: 22,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(25),
          ),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFFFF0F5),
              Color(0xFFF0FFFF),
            ],
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              _buildUserCard(),
              const SizedBox(height: 25),
              _buildCatInfoCard(),
              const SizedBox(height: 25),
              _buildLevelCard(),
              const SizedBox(height: 25),
              _buildVisitorsCard(),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              spreadRadius: 1,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: _saveProfile,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.pinkAccent,
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.symmetric(vertical: 16),
            elevation: 0,
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.pets_rounded, size: 22),
              SizedBox(width: 10),
              Text(
                '保存资料',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  Future<void> _saveProfile() async {
    final profileData = {
      'nickname': _username,
      'title': _title,
      'cat_name': _catName,
      'cat_nickname': _nickname,
      // 不再写死主题色：该页没有主题色选择器，写死会在每次保存时
      // 静默覆盖用户此前的设置。
    };
    
    final result = await PersonalityService.updateProfile(profileData);
    
    if (result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('资料保存成功！'),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('保存失败: ${result['message']}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _viewAllVisitors() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const AllVisitorsScreen(),
      ),
    );
  }
}

/// 完整访客记录列表：支持下拉刷新、空状态、错误重试
class AllVisitorsScreen extends StatefulWidget {
  const AllVisitorsScreen({Key? key}) : super(key: key);

  @override
  State<AllVisitorsScreen> createState() => _AllVisitorsScreenState();
}

class _AllVisitorsScreenState extends State<AllVisitorsScreen> {
  List<Map<String, dynamic>> _visitors = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadVisitors();
  }

  Future<void> _loadVisitors() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final result = await PersonalityService.getRecentVisitors(50);
      if (!mounted) return;
      if (result['success'] == true) {
        final data = result['data'];
        List<dynamic> raw = [];
        if (data is List) {
          raw = data;
        } else if (data is Map && data['visitors'] is List) {
          raw = data['visitors'];
        }
        setState(() {
          _visitors = raw.map<Map<String, dynamic>>((item) {
            final map = item is Map ? Map<String, dynamic>.from(item) : <String, dynamic>{};
            return {
              'name': (map['name'] ?? map['visitor_name'] ?? '访客').toString(),
              'avatar': map['avatar'] ?? map['visitor_avatar'] ?? map['head_img'],
              'time': _formatVisitorTime(
                (map['visit_time'] ?? map['time'] ?? map['created_at'] ?? '').toString(),
              ),
              'isNew': _parseIsNew(
                map['is_new'] ?? map['isNew'] ?? map['new_visitor'] ?? map['is_new_visitor'],
              ),
            };
          }).toList();
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = result['message']?.toString() ?? '加载失败，请稍后重试';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = '加载失败：$e';
      });
    }
  }

  Widget _buildAvatar(Map<String, dynamic> visitor, int index) {
    final name = visitor['name'] as String;
    final avatar = visitor['avatar'];
    final avatarUrl = avatar == null ? '' : avatar.toString();
    final hasNetworkAvatar = avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://');
    return CircleAvatar(
      radius: 24,
      backgroundColor: _avatarColor(index),
      backgroundImage: hasNetworkAvatar ? NetworkImage(avatarUrl) : null,
      child: hasNetworkAvatar
          ? null
          : Text(
              name.isNotEmpty ? name.substring(0, 1) : '访',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('访客记录'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '刷新',
            onPressed: _loadVisitors,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 48, color: Colors.grey[400]),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadVisitors,
                icon: const Icon(Icons.replay),
                label: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }
    if (_visitors.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadVisitors,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 180),
            Center(
              child: Text('暂无访客记录', style: TextStyle(fontSize: 16, color: Colors.grey)),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadVisitors,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _visitors.length,
        separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
        itemBuilder: (context, index) {
          final visitor = _visitors[index];
          final name = visitor['name'] as String;
          final time = visitor['time'] as String;
          final isNew = visitor['isNew'] as bool;
          return ListTile(
            leading: _buildAvatar(visitor, index),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isNew)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.pink.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '新访客',
                      style: TextStyle(fontSize: 11, color: Colors.pink.shade400),
                    ),
                  ),
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('来访时间：$time', style: const TextStyle(fontSize: 12)),
            ),
          );
        },
      ),
    );
  }
}

/// 后端 datetime.utcnow() 存的是 naive UTC，序列化后无时区后缀。
/// Dart 的 DateTime.parse 对无时区字符串按本地时间解析，会导致 UTC+8 地区差 8 小时。
/// 这里显式按 UTC 解析再转本地，保证"刚刚"等相对时间正确。
DateTime _parseServerTime(String timeStr) {
  final hasZone = timeStr.endsWith('Z') || RegExp(r'[+-]\d{2}:\d{2}$').hasMatch(timeStr);
  final dt = DateTime.parse(hasZone ? timeStr : '${timeStr}Z');
  return dt.toLocal();
}

/// 兼容多种时间格式：相对时间，超过 30 天显示具体日期
String _formatVisitorTime(String timeStr) {
  if (timeStr.isEmpty) return '未知时间';
  try {
    final dateTime = _parseServerTime(timeStr);
    final difference = DateTime.now().difference(dateTime);
    if (difference.inMinutes < 1) return '刚刚';
    if (difference.inMinutes < 60) return '${difference.inMinutes}分钟前';
    if (difference.inHours < 24) return '${difference.inHours}小时前';
    if (difference.inDays < 30) return '${difference.inDays}天前';
    return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')}';
  } catch (_) {
    return timeStr;
  }
}

bool _parseIsNew(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    return value == '1' || value.toLowerCase() == 'true';
  }
  return false;
}

Color _avatarColor(int index) {
  const colors = [
    Color(0xFFF06292),
    Color(0xFF42A5F5),
    AppColors.success,
    Color(0xFFFFCA28),
    Color(0xFFFF8A65),
  ];
  return colors[index % colors.length];
}