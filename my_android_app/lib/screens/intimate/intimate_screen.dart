import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/intimate_api_service.dart';
import '../../theme/app_theme.dart';
import 'services/diary_service.dart';
import 'services/mood_service.dart';
import 'models/diary_entry.dart';
import 'models/mood_record.dart';
import 'widgets/mood_chart.dart';
import 'diary_viewer_screen.dart';

class IntimateScreen extends StatefulWidget {
  const IntimateScreen({Key? key}) : super(key: key);

  @override
  _IntimateScreenState createState() => _IntimateScreenState();
}

class _IntimateScreenState extends State<IntimateScreen> {
  List<DiaryEntry> _diaryEntries = [];
  int _intimacyLevel = 0;
  int _moodRecordCount = 0; // 心情记录数，作为趋势图刷新信号
  int _selectedMoodIndex = 2;
  String _moodNote = '';
  bool _isLoading = true;
  String _errorMessage = '';
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();

  // 马卡龙配色方案
  static const Color macaronPink = Color(0xFFFFB6C1);
  static const Color macaronLavender = Color(0xFFE6E6FA);
  static const Color macaronMint = Color(0xFF98FF98);
  static const Color macaronPeach = Color(0xFFFFDAB9);
  static const Color macaronSkyBlue = Color(0xFF87CEEB);
  static const Color macaronLemon = Color(0xFFFFFACD);
  static const Color macaronLilac = Color(0xFFDDA0DD);

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      // 并行加载数据
      final entries = await DiaryService.getDiaryEntries();
      final level = await DiaryService.getIntimacyLevel();
      final moodRecords = await MoodService.getMoodRecords();

      if (!mounted) return;

      setState(() {
        _diaryEntries = entries;
        _intimacyLevel = level;
        _moodRecordCount = moodRecords.length;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      
      setState(() {
        _isLoading = false;
        _errorMessage = '加载数据失败: $e';
      });
    }
  }
Future<void> _addDiary() async {
  if (!_formKey.currentState!.validate()) return;

  setState(() {
    _isLoading = true;
  });

  try {
    // 先获取心情标签，等待异步完成
    final tags = await MoodService.getMoodTags();
    final selectedMood = tags[_selectedMoodIndex];
    
    print('选中的心情标签: $selectedMood');

    // 优先使用后端返回的猫咪反应；失败时用本地随机反应，不再写死单一文案
    String catReaction = _randomCatReaction(selectedMood);
    try {
      final reactionResult = await IntimateApiService().getCatReaction(selectedMood);
      final data = reactionResult['data'];
      if (reactionResult['success'] == true && data is String && data.isNotEmpty) {
        catReaction = data;
      }
    } catch (_) {}

    // 创建新的日记条目
    final newEntry = DiaryEntry(
      id: DiaryEntry.generateLocalId(),
      date: DateTime.now(),
      title: _titleController.text.trim(),
      content: _contentController.text.trim(),
      mood: selectedMood,  // ✅ 这里使用实际的心情字符串
      intimacyPoints: 10,
      catReaction: catReaction,
    );

    await DiaryService.addDiaryEntry(newEntry);
    
    if (!mounted) return;
    
    _titleController.clear();
    _contentController.clear();
    
    await _loadData();  // 重新加载数据
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('日记已保存！亲密度+10'),
        backgroundColor: macaronMint,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
        ),
      ),
    );
  } catch (e) {
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('保存失败: $e'),
        backgroundColor: Colors.red,
      ),
    );
  } finally {
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }
}

    String _randomCatReaction(String mood) {
    final reactions = <String>[
      '小猫听到「$mood」的故事，开心地蹭了蹭你~',
      '小猫竖起耳朵，认真听完了你的分享🐾',
      '小猫打了个哈欠，好像在说"继续讲呀"~',
      '小猫把尾巴轻轻搭在你手上，陪着你呢~',
    ];
    return reactions[DateTime.now().microsecondsSinceEpoch % reactions.length];
  }

Future<void> _addMoodRecord() async {
  if (_moodNote.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('请输入心情备注'),
        backgroundColor: macaronPeach,
      ),
    );
    return;
  }

  setState(() {
    _isLoading = true;
  });

  try {
    // 等待获取心情标签
    final tags = await MoodService.getMoodTags();
    final selectedMood = tags[_selectedMoodIndex];
    
    print('记录心情: $selectedMood');

    final newRecord = MoodRecord(
      id: MoodRecord.generateLocalId(),
      date: DateTime.now(),
      mood: selectedMood,  // ✅ 使用实际的心情字符串
      note: _moodNote,
      score: _selectedMoodIndex + 1,
    );

    await MoodService.addMoodRecord(newRecord);
    _moodNote = '';
    
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('心情记录已保存'),
        backgroundColor: macaronMint,
      ),
    );

    // 记录数变化会触发 MoodChart 重新加载统计
    setState(() {
      _moodRecordCount++;
    });
  } catch (e) {
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('保存失败: $e'),
        backgroundColor: Colors.red,
      ),
    );
  } finally {
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }
}

  void _viewDiaries() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const DiaryViewerScreen()),
    ).then((_) {
      if (mounted) {
        _loadData();
      }
    });
  }

  Widget _buildSectionCard(String title, Color color, Widget child) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.brown,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          child,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _diaryEntries.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text(
            '亲密度记',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          backgroundColor: macaronLavender,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_errorMessage.isNotEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('亲密度记'),
          backgroundColor: macaronLavender,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, color: Colors.red, size: 60),
              const SizedBox(height: 20),
              Text(
                _errorMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _loadData,
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '亲密度记',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: macaronLavender,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(20),
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              height: 120,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [macaronLavender, macaronSkyBlue.withOpacity(0.7)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(25),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Text(
                    '🐱 记录与小猫的温馨时光 🐱',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  // 顶部统计卡片
                  _buildSectionCard(
                    '📊 统计概览',
                    macaronLemon,
                    Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '小猫亲密度',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.brown[700],
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '$_intimacyLevel%',
                                  style: const TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF8B4513),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '日记数: ${_diaryEntries.length}篇',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.brown[600],
                                  ),
                                ),
                              ],
                            ),
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox(
                                  width: 90,
                                  height: 90,
                                  child: CircularProgressIndicator(
                                    value: _intimacyLevel / 100,
                                    strokeWidth: 10,
                                    backgroundColor: Colors.white.withOpacity(0.5),
                                    valueColor: const AlwaysStoppedAnimation<Color>(
                                      Color(0xFFFF8E8E),
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(15),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: macaronPink,
                                  ),
                                  child: const Icon(
                                    Icons.pets,
                                    size: 35,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 15),
                        FutureBuilder<List<String>>(
                          future: DiaryService.getWarmMessages(),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return const CircularProgressIndicator();
                            }
                            if (snapshot.hasError || !snapshot.hasData) {
                              return const Text('获取暖心文案失败');
                            }
                            final messages = snapshot.data!;
                            if (messages.isEmpty) {
                              return const Text('愿你今天也被温柔以待');
                            }
                            final message = messages[DateTime.now().day % messages.length];
                            return Text(
                              message,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.brown[700],
                                fontStyle: FontStyle.italic,
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 15),
                        
                        // 翻看日记按钮
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(15),
                            gradient: LinearGradient(
                              colors: [macaronLilac, macaronLavender],
                            ),
                          ),
                          child: ElevatedButton.icon(
                            onPressed: _diaryEntries.isEmpty ? null : _viewDiaries,
                            icon: const Icon(Icons.book, color: Colors.white),
                            label: Text(
                              '翻看日记 (${_diaryEntries.length}篇)',
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  // 添加日记卡片
                  _buildSectionCard(
                    '📝 写下今天的日记',
                    const Color.fromARGB(255, 150, 219, 247),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextFormField(
                                controller: _titleController,
                                decoration: InputDecoration(
                                  labelText: '标题',
                                  labelStyle: const TextStyle(color: Colors.brown),
                                  filled: true,
                                  fillColor: Colors.white.withOpacity(0.9),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                  contentPadding: const EdgeInsets.all(16),
                                ),
                                style: const TextStyle(color: Colors.brown),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return '请输入标题';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _contentController,
                                decoration: InputDecoration(
                                  labelText: '内容',
                                  labelStyle: const TextStyle(color: Colors.brown),
                                  filled: true,
                                  fillColor: Colors.white.withOpacity(0.9),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                  contentPadding: const EdgeInsets.all(16),
                                ),
                                maxLines: 3,
                                style: const TextStyle(color: Colors.brown),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return '请输入内容';
                                  }
                                  return null;
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          '选择心情:',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.brown,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        FutureBuilder<List<String>>(
                          future: MoodService.getMoodTags(),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return const CircularProgressIndicator();
                            }
                            if (snapshot.hasError || !snapshot.hasData) {
                              return const Text('加载心情标签失败');
                            }
                            final tags = snapshot.data!;
                            return Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: tags.asMap().entries.map((entry) {
                                final index = entry.key;
                                final mood = entry.value;
                                return FilterChip(
                                  label: Text(
                                    mood,
                                    style: TextStyle(
                                      color: _selectedMoodIndex == index 
                                          ? Colors.white 
                                          : Colors.brown,
                                    ),
                                  ),
                                  selected: _selectedMoodIndex == index,
                                  backgroundColor: Colors.white.withOpacity(0.8),
                                  selectedColor: _getMoodColor(mood),
                                  onSelected: (selected) {
                                    setState(() {
                                      _selectedMoodIndex = index;
                                    });
                                  },
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                );
                              }).toList(),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _addDiary,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : const Text(
                                    '✨ 保存日记 ✨',
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  // 心情记录卡片
                  _buildSectionCard(
                    '😊 记录今日心情',
                    macaronPeach,
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          onChanged: (value) => _moodNote = value,
                          decoration: InputDecoration(
                            hintText: '写写今天的心情...',
                            hintStyle: const TextStyle(color: Colors.brown),
                            filled: true,
                            fillColor: Colors.white.withOpacity(0.9),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.all(16),
                          ),
                          maxLines: 2,
                          style: const TextStyle(color: Colors.brown),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _isLoading ? null : _addMoodRecord,
                            icon: const Icon(Icons.emoji_emotions, color: Colors.white),
                            label: Text(
                              _isLoading ? '保存中...' : '记录心情',
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  // 心情趋势图表卡片
                  _buildSectionCard(
                    '📈 心情趋势',
                    const Color.fromARGB(255, 252, 194, 252),
                    MoodChart(refreshKey: _moodRecordCount),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getMoodColor(String mood) {
    switch (mood) {
      case '开心':
        return const Color(0xFFFFD700);
      case '幸福':
        return const Color(0xFFFF69B4);
      case '兴奋':
        return const Color(0xFFFF8C00);
      case '平静':
        return const Color(0xFF87CEEB);
      case '放松':
        return const Color(0xFF98FF98);
      case '期待':
        return const Color(0xFFDDA0DD);
      case '感动':
        return const Color(0xFFBA55D3);
      case '感恩':
        return const Color(0xFF20B2AA);
      default:
        return Colors.grey;
    }
  }
}