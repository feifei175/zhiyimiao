import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'models/diary_entry.dart';
import 'services/diary_service.dart';  // 修改这里
class DiaryViewerScreen extends StatefulWidget {
  final String? initialDiaryId;

  const DiaryViewerScreen({Key? key, this.initialDiaryId}) : super(key: key);

  @override
  _DiaryViewerScreenState createState() => _DiaryViewerScreenState();
}

class _DiaryViewerScreenState extends State<DiaryViewerScreen> {
  List<DiaryEntry> _diaryEntries = [];
  int _currentIndex = 0;
  bool _isLoading = true;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _loadDiaryEntries();
  }

  Future<void> _loadDiaryEntries() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final entries = await DiaryService.getDiaryEntries();
      
      if (!mounted) return;
      
      setState(() {
        _diaryEntries = entries;
        _isLoading = false;
        
        // 如果有初始日记ID，定位到该日记
        if (widget.initialDiaryId != null) {
          final index = entries.indexWhere((entry) => entry.id == widget.initialDiaryId);
          if (index != -1) {
            _currentIndex = index;
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      
      setState(() {
        _isLoading = false;
        _errorMessage = '加载日记失败: $e';
      });
    }
  }

  Future<void> _deleteCurrentDiary() async {
    if (_diaryEntries.isEmpty) return;
    final entry = _diaryEntries[_currentIndex];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: const Text('确定要删除这篇日记吗？删除后无法恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await DiaryService.deleteDiaryEntry(entry.id);
      if (!mounted) return;
      setState(() {
        _diaryEntries.removeWhere((e) => e.id == entry.id);
        if (_diaryEntries.isEmpty) {
          _currentIndex = 0;
        } else if (_currentIndex >= _diaryEntries.length) {
          _currentIndex = _diaryEntries.length - 1;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('日记已删除'), backgroundColor: Colors.green),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('删除失败: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _goToPreviousPage() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
      });
    }
  }

  void _goToNextPage() {
    if (_currentIndex < _diaryEntries.length - 1) {
      setState(() {
        _currentIndex++;
      });
    }
  }

  Widget _buildNavigationButton(IconData icon, VoidCallback onPressed, bool isEnabled) {
    return GestureDetector(
      onTap: isEnabled ? onPressed : null,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.95),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.25),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Icon(
          icon,
          color: isEnabled ? const Color(0xFF7B6CD9) : Colors.grey[400],
          size: 32,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('日记本'),
          backgroundColor: const Color(0xFFA5D8FF),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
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
          title: const Text('日记本'),
          backgroundColor: const Color(0xFFA5D8FF),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 80,
                color: Colors.red[300],
              ),
              const SizedBox(height: 20),
              Text(
                _errorMessage,
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey[600],
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: _loadDiaryEntries,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7B6CD9),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }

    if (_diaryEntries.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('日记本'),
          backgroundColor: const Color(0xFFA5D8FF),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.book,
                size: 80,
                color: const Color(0xFFC8B6FF),
              ),
              const SizedBox(height: 20),
              Text(
                '还没有日记',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF7B6CD9),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '去亲密页面写第一篇日记吧~',
                style: const TextStyle(color: Color(0xFF90A0A5)),
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7B6CD9),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Text('返回'),
              ),
            ],
          ),
        ),
      );
    }

    final entry = _diaryEntries[_currentIndex];
    final dateFormatter = DateFormat('yyyy年MM月dd日');

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '日记本 (${_currentIndex + 1}/${_diaryEntries.length})',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
        ),
        backgroundColor: const Color(0xFF7B6CD9),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.white),
            tooltip: '删除日记',
            onPressed: _deleteCurrentDiary,
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/5.jpg'),
            fit: BoxFit.cover,
          ),
        ),
        child: Stack(
          children: [
            // 主内容区域
            Positioned.fill(
              child: Column(
                children: [
                  // 页面指示器
                  Container(
                    padding: const EdgeInsets.only(top: 15, bottom: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (int i = 0; i < _diaryEntries.length; i++)
                          Container(
                            width: 12,
                            height: 12,
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i == _currentIndex 
                                  ? const Color(0xFFFFD6E0)
                                  : Colors.white.withOpacity(0.5),
                              boxShadow: i == _currentIndex 
                                  ? [BoxShadow(
                                      color: const Color(0xFFFFD6E0).withOpacity(0.5),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    )]
                                  : null,
                            ),
                          ),
                      ],
                    ),
                  ),

                  // 日记内容区域
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Column(
                        children: [
                          // 日记标题
                          Text(
                            entry.title,
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF4A4E69),
                              shadows: const [
                                Shadow(
                                  blurRadius: 6,
                                  color: Colors.white,
                                  offset: Offset(2, 2),
                                ),
                              ],
                              letterSpacing: 1.2,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),

                          const SizedBox(height: 12),

                          // 日期和心情
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFA5D8FF).withOpacity(0.3),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFFA5D8FF),
                                    width: 1.5,
                                  ),
                                ),
                                child: Text(
                                  dateFormatter.format(entry.date),
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: const Color(0xFF4A4E69),
                                    fontWeight: FontWeight.w500,
                                    shadows: const [
                                      Shadow(
                                        blurRadius: 2,
                                        color: Colors.white,
                                        offset: Offset(1, 1),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: _getMoodColor(entry.mood).withOpacity(0.3),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: _getMoodColor(entry.mood),
                                    width: 1.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: _getMoodColor(entry.mood).withOpacity(0.2),
                                      blurRadius: 6,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  entry.mood,
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: _getMoodColor(entry.mood),
                                    fontWeight: FontWeight.bold,
                                    shadows: const [
                                      Shadow(
                                        blurRadius: 2,
                                        color: Colors.white,
                                        offset: Offset(1, 1),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 20),

                          // 装饰性分隔线
                          Container(
                            width: 180,
                            height: 2,
                            margin: const EdgeInsets.only(bottom: 20),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.transparent,
                                  const Color(0xFFC8B6FF).withOpacity(0.6),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),

                          // 日记正文区域
                          Expanded(
                            child: Stack(
                              children: [
                                // 翻页按钮
                                Positioned(
                                  left: 0,
                                  top: MediaQuery.of(context).size.height / 2 - 150,
                                  child: _buildNavigationButton(
                                    Icons.arrow_back_ios,
                                    _goToPreviousPage,
                                    _currentIndex > 0,
                                  ),
                                ),
                                Positioned(
                                  right: 0,
                                  top: MediaQuery.of(context).size.height / 2 - 150,
                                  child: _buildNavigationButton(
                                    Icons.arrow_forward_ios,
                                    _goToNextPage,
                                    _currentIndex < _diaryEntries.length - 1,
                                  ),
                                ),

                                // 日记内容滚动区域
                                SingleChildScrollView(
                                  physics: const BouncingScrollPhysics(),
                                  padding: const EdgeInsets.only(left: 60, right: 60, bottom: 180),
                                  child: Column(
                                    children: [
                                      // 日记正文
                                      Text(
                                        entry.content,
                                        style: TextStyle(
                                          fontSize: 22,
                                          height: 1.8,
                                          color: const Color(0xFF4A4E69),
                                          fontWeight: FontWeight.w500,
                                          shadows: const [
                                            Shadow(
                                              blurRadius: 4,
                                              color: Colors.white,
                                              offset: Offset(1, 1),
                                            ),
                                          ],
                                          letterSpacing: 0.8,
                                        ),
                                        textAlign: TextAlign.justify,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 小猫反应卡片
            Positioned(
              bottom: 80,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    // 猫咪图标
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.95),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.15),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.pets,
                        color: const Color.fromARGB(255, 186, 176, 250),
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 16),
                    
                    // 猫咪反应文本
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '猫咪说：',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              shadows: [
                                Shadow(
                                  blurRadius: 4,
                                  color: Colors.black.withOpacity(0.3),
                                  offset: const Offset(1, 1),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            entry.catReaction,
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                              fontStyle: FontStyle.italic,
                              height: 1.4,
                              shadows: [
                                Shadow(
                                  blurRadius: 6,
                                  color: Colors.black.withOpacity(0.4),
                                  offset: const Offset(2, 2),
                                ),
                              ],
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    
                    // 亲密度点数
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.95),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.favorite,
                            color: const Color.fromARGB(255, 169, 156, 254),
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '+${entry.intimacyPoints}',
                            style: TextStyle(
                              fontSize: 16,
                              color: const Color(0xFF4A4E69),
                              fontWeight: FontWeight.bold,
                              shadows: [
                                Shadow(
                                  blurRadius: 2,
                                  color: Colors.white.withOpacity(0.8),
                                  offset: const Offset(1, 1),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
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
      case '幸福':
      case '兴奋':
        return const Color(0xFFFFB3BA);
      case '平静':
      case '放松':
        return const Color(0xFFA5D8FF);
      case '期待':
      case '感动':
        return const Color(0xFFC8B6FF);
      case '感恩':
        return const Color(0xFFBAFCA2);
      default:
        return const Color(0xFFFFD6E0);
    }
  }
}