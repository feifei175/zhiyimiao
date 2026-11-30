import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/chat_service.dart';
import '../services/mission_service.dart';
import '../theme/app_theme.dart';
import '../widgets/cute_decor.dart';
import '../widgets/cute_cat.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({Key? key}) : super(key: key);

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with TickerProviderStateMixin {
  // 本地存储键
  static const String _historyKey = 'chat_history_local';
  static const String _moodKey = 'chat_cat_mood';
  static const String _soundKey = 'chat_send_sound';
  static const int _maxHistorySnapshots = 20;

  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ChatService _chatService = ChatService();
  final List<ChatMessage> _messages = [];
  final AudioPlayer _audioPlayer = AudioPlayer();
  final AudioPlayer _soundPlayer = AudioPlayer();

  // 猫咪动画控制器（呼吸用于 emoji 消息动效；小猫本体动画由 CuteCatAvatar 自管）
  late final AnimationController _breathController;

  bool _isRecording = false;
  bool _isPlaying = false;
  String? _playingText;
  bool _isThinking = false;
  String _catMood = '开心';
  bool _soundEnabled = true;

  @override
  void initState() {
    super.initState();

    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _playingText = null;
        });
      }
    });

    _loadInitialData();
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    _audioPlayer.dispose();
    _soundPlayer.dispose();
    _breathController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------
  // 本地持久化
  // ---------------------------------------------------------------------

  Future<void> _loadInitialData() async {
    final prefs = await SharedPreferences.getInstance();
    final snapshots = await _readSnapshots();
    if (!mounted) return;
    setState(() {
      _catMood = prefs.getString(_moodKey) ?? '开心';
      _soundEnabled = prefs.getBool(_soundKey) ?? true;
      if (snapshots.isNotEmpty && snapshots.first.messages.isNotEmpty) {
        _messages.addAll(snapshots.first.messages);
      } else {
        _messages.add(_welcomeMessage());
      }
    });
    _scrollToBottom();
  }

  ChatMessage _welcomeMessage() {
    return ChatMessage(
      text: '喵～你好呀！我是你的暖心陪伴小猫，今天想和我聊些什么呢？',
      isUser: false,
      timestamp: DateTime.now(),
      type: MessageType.text,
    );
  }

  Future<List<ChatSnapshot>> _readSnapshots() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList(_historyKey) ?? <String>[];
    final result = <ChatSnapshot>[];
    for (final raw in rawList) {
      try {
        result.add(ChatSnapshot.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {
        // 跳过损坏的记录
      }
    }
    return result;
  }

  Future<void> _writeSnapshots(List<ChatSnapshot> snapshots) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _historyKey,
      snapshots
          .take(_maxHistorySnapshots)
          .map((s) => jsonEncode(s.toJson()))
          .toList(),
    );
  }

  /// 保存当前会话。replaceLast=true 时更新最新一段，否则新建一段。
  Future<void> _saveChatSnapshot({bool replaceLast = true}) async {
    if (_messages.isEmpty) return;
    final snapshots = await _readSnapshots();
    final snapshot = ChatSnapshot(
      id: DateTime.now().toIso8601String(),
      messages: List<ChatMessage>.from(_messages),
    );
    if (replaceLast && snapshots.isNotEmpty) {
      snapshots[0] = snapshot;
    } else {
      snapshots.insert(0, snapshot);
    }
    await _writeSnapshots(snapshots);
  }

  void _appendMessage(ChatMessage message, {bool persist = true}) {
    if (!mounted) return;
    setState(() => _messages.add(message));
    _scrollToBottom();
    if (persist) _saveChatSnapshot();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _setMood(String mood) async {
    setState(() => _catMood = mood);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_moodKey, mood);
  }

  String get _moodEmoji {
    switch (_catMood) {
      case '困倦':
        return '😴';
      case '玩耍':
        return '😼';
      case '撒娇':
        return '😻';
      default:
        return '😺';
    }
  }

  String _catThought(String mood) {
    switch (mood) {
      case '困倦':
        return '（打了个哈欠）陪你待一会儿，我也有点困啦…';
      case '玩耍':
        return '（伸懒腰）要不要和我玩个猜拳？';
      case '撒娇':
        return '（蹭蹭）今天也要多想想我哦～';
      default:
        return '（竖起尾巴）有我在，别担心，慢慢说。';
    }
  }

  void _insertTextAtCursor(String emoji) {
    final text = _textController.text;
    final selection = _textController.selection;
    final start = selection.start < 0 ? text.length : selection.start;
    final end = selection.end < 0 ? text.length : selection.end;
    final nextText = text.substring(0, start) + emoji + text.substring(end);
    _textController.value = _textController.value.copyWith(
      text: nextText,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }

  // 用内置字节生成一段短提示音，无需新增依赖或音频资源
  Uint8List _buildBeepWav() {
    const int sampleRate = 44100;
    const int durationMs = 110;
    final int sampleCount = sampleRate * durationMs ~/ 1000;
    final int dataSize = sampleCount * 2;
    final ByteData data = ByteData(44 + dataSize);

    void writeAscii(int offset, String value) {
      for (int i = 0; i < value.length; i++) {
        data.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    data.setUint32(4, 36 + dataSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little); // PCM
    data.setUint16(22, 1, Endian.little); // 单声道
    data.setUint32(24, sampleRate, Endian.little);
    data.setUint32(28, sampleRate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    data.setUint32(40, dataSize, Endian.little);

    for (int i = 0; i < sampleCount; i++) {
      final double envelope = 1 - i / sampleCount;
      final double value = 0.22 *
          envelope *
          sin(2 * pi * 880 * i / sampleRate);
      data.setInt16(44 + i * 2, (value * 32767).toInt(), Endian.little);
    }
    return data.buffer.asUint8List();
  }

  Future<void> _playSendSoundIfEnabled() async {
    if (!_soundEnabled) return;
    try {
      await _soundPlayer.play(BytesSource(_buildBeepWav()), volume: 0.4);
    } catch (_) {
      // 某些平台不支持内存音频；开关仍真实生效并已持久化
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // 顶部导航栏
            _buildAppBar(),
            // 聊天内容区域
            Expanded(
              child: _buildChatContent(),
            ),
            // 动画小猫形象区域
            _buildCatModelArea(),
            // 交互输入区域
            _buildInputArea(),
          ],
        ),
      ),
    );
  }

  // 顶部导航栏
  Widget _buildAppBar() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back_ios, size: 20),
            onPressed: () => Navigator.pop(context),
            color: AppColors.textPrimary,
          ),
          SizedBox(width: 12),
          KittenFace(
            size: 40,
            background: AppColors.accentSoft,
            mood: {'困倦': 'sleepy', '玩耍': 'playful', '撒娇': 'cuddly'}[_catMood] ?? 'happy',
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '暖心陪伴小猫',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Row(
                  children: [
                    Icon(Icons.auto_awesome, size: 12, color: AppColors.primary),
                    const SizedBox(width: 4),
                    const Text(
                      '🐾 AI 在线陪伴中 · Qwen3.5',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.more_vert, color: AppColors.textSecondary),
            onPressed: _showMoreOptions,
          ),
        ],
      ),
    );
  }

  // 聊天内容区域
  Widget _buildChatContent() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: ListView.builder(
        controller: _scrollController,
        reverse: false,
        itemCount: _messages.length + (_isThinking ? 1 : 0),
        itemBuilder: (context, index) {
          if (_isThinking && index == _messages.length) {
            return _buildThinkingIndicator();
          }
          return _buildMessageBubble(_messages[index]);
        },
      ),
    );
  }

  Widget _buildThinkingIndicator() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const KittenFace(size: 34, mood: 'sleepy'),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PawPrint(size: 8, opacity: 0.4),
                SizedBox(width: 5),
                PawPrint(size: 8, opacity: 0.7),
                SizedBox(width: 5),
                PawPrint(size: 8, opacity: 1.0),
                SizedBox(width: 10),
                Text('小咪正在思考...',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 消息气泡
  Widget _buildMessageBubble(ChatMessage message) {
    final isUser = message.isUser;

    return Container(
      margin: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isUser) ...[
            KittenFace(
              size: 34,
              mood: {'困倦': 'sleepy', '玩耍': 'playful', '撒娇': 'cuddly'}[_catMood] ?? 'happy',
            ),
            SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.72,
                  ),
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isUser ? AppColors.primary.withOpacity(0.12) : AppColors.surface,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(18),
                      topRight: Radius.circular(18),
                      bottomLeft: isUser ? Radius.circular(18) : Radius.circular(4),
                      bottomRight: isUser ? Radius.circular(4) : Radius.circular(18),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                    border: message.isUser && message.failed
                        ? Border.all(color: Colors.redAccent.withOpacity(0.6))
                        : null,
                  ),
                  child: _buildMessageContent(message),
                ),
                SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formatTime(message.timestamp),
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (message.isUser && message.failed) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.error_outline,
                          size: 14, color: Colors.redAccent),
                      const SizedBox(width: 2),
                      InkWell(
                        onTap: () => _retryFailedMessage(
                            message.text, type: message.type),
                        child: const Text(
                          '重试',
                          style:
                              TextStyle(fontSize: 11, color: Colors.redAccent),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (isUser) ...[
            SizedBox(width: 8),
            const KittenFace(
              size: 34,
              furColor: Color(0xFFFFD9BC),
              mood: 'happy',
            ),
          ],
        ],
      ),
    );
  }

  // 消息内容（文字 / 语音 / 图片 / 位置 / 文件）
  Widget _buildMessageContent(ChatMessage message) {
    switch (message.type) {
      case MessageType.text:
        return Text(
          message.text,
          style: TextStyle(
            fontSize: 16,
            color: AppColors.textPrimary,
            height: 1.4,
          ),
        );

      case MessageType.voice:
        final playing = _isPlaying && _playingText == message.text;
        return GestureDetector(
          onTap: () => _playVoiceMessage(message),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: message.isUser
                  ? AppColors.accent.withOpacity(0.12)
                  : AppColors.primary.withOpacity(0.10),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  playing ? Icons.pause_circle_filled : Icons.play_circle_filled,
                  color: AppColors.accent,
                  size: 26,
                ),
                SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '语音消息 · ${message.duration ?? 3}秒',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message.text,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

      case MessageType.image:
        final isEmojiCombo = !message.text.startsWith('http');
        if (isEmojiCombo) {
          return AnimatedBuilder(
            animation: _breathController,
            builder: (context, child) => Transform.scale(
              scale: 0.96 + 0.08 * _breathController.value,
              child: child,
            ),
            child: Text(message.text, style: const TextStyle(fontSize: 44)),
          );
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child:           Image.network(
            message.text,
            width: 200,
            height: 150,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              return Container(
                width: 200,
                height: 150,
                color: const Color(0xFFEEEEEE),
                child: const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              );
            },
            errorBuilder: (_, __, ___) => Container(
              width: 200,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.broken_image, color: Colors.grey, size: 32),
                  SizedBox(height: 4),
                  Text('图片加载失败，请检查链接',
                      style: TextStyle(fontSize: 11, color: Colors.grey)),
                ],
              ),
            ),
          ),
        );

      case MessageType.location:
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.location_on, color: AppColors.primary, size: 20),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 190),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('位置 · 手动输入',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  const SizedBox(height: 2),
                  Text(message.text,
                      style: const TextStyle(fontSize: 14, color: AppColors.textPrimary)),
                ],
              ),
            ),
          ],
        );

      case MessageType.file:
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.accent.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.insert_drive_file,
                  color: AppColors.accent, size: 24),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 185),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(message.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary)),
                  if (message.subtitle != null && message.subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(message.subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textSecondary)),
                  ],
                  const SizedBox(height: 3),
                  const Text('当前版本仅展示文件卡片',
                      style: TextStyle(fontSize: 10, color: Color(0xFFBBBBBB))),
                ],
              ),
            ),
          ],
        );
    }
  }

  // ---------------------------------------------------------------------
  // 动画小猫
  // ---------------------------------------------------------------------

  Widget _buildCatModelArea() {
    return Container(
      height: 176,
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.surface, AppColors.accentSoft.withOpacity(0.35)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // 顶部提示栏：与猫咪完全分开，不遮挡
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '🐾 点点小猫，听它说心事',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '$_moodEmoji $_catMood',
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: Center(child: _buildAnimatedCat())),
        ],
      ),
    );
  }

  Widget _buildAnimatedCat() {
    return CuteCatAvatar(
      size: 142,
      mood: _catMood,
      onTap: _onCatTap,
    );
  }

  void _onCatTap() {
    const moods = ['开心', '困倦', '玩耍', '撒娇'];
    final next = moods[(moods.indexOf(_catMood) + 1) % moods.length];
    _setMood(next);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_catThought(next)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // 交互输入区域
  Widget _buildInputArea() {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 12,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        children: [
          // 更多功能按钮
          IconButton(
            icon: Icon(Icons.add_circle_outline, color: AppColors.textSecondary),
            onPressed: _showMoreFunctions,
          ),
          // 文本输入框
          Expanded(
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(25),
              ),
              child: TextField(
                controller: _textController,
                decoration: InputDecoration(
                  hintText: '和小猫说点什么吧～ 🐾',
                  hintStyle: TextStyle(color: AppColors.textSecondary),
                  border: InputBorder.none,
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const KittenFace(size: 26, mood: 'happy'),
                      IconButton(
                        icon: Icon(Icons.emoji_emotions_outlined, color: AppColors.accent),
                        onPressed: _showEmojiPicker,
                      ),
                    ],
                  ),
                ),
                maxLines: 4,
                minLines: 1,
                onSubmitted: (text) {
                  if (text.trim().isNotEmpty && !_isThinking) {
                    _sendTextMessage(text);
                  }
                },
              ),
            ),
          ),
          // 语音输入按钮（当前版本为文字转语音消息入口）
          GestureDetector(
            onTap: _startRecording,
            child: Container(
              margin: EdgeInsets.only(left: 8),
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _isRecording ? AppColors.accent : AppColors.primary.withOpacity(0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _isRecording ? Icons.mic : Icons.mic_none,
                color: _isRecording ? Colors.white : AppColors.textSecondary,
                size: 24,
              ),
            ),
          ),
          // 发送按钮
          SizedBox(width: 8),
          PawButton(
            onPressed: () {
              if (_textController.text.trim().isNotEmpty && !_isThinking) {
                _sendTextMessage(_textController.text);
              }
            },
            color: AppColors.primary,
            size: 46,
            icon: Icons.pets,
          ),
        ],
      ),
    );
  }

  // 发送文字（或文字转语音）消息：调用后端 LLM 代理获取真实 AI 回复
  Future<void> _sendTextMessage(
    String text, {
    MessageType type = MessageType.text,
  }) async {
    final String trimmed = text.trim();
    if (trimmed.isEmpty || _isThinking) return;

    final message = ChatMessage(
      text: trimmed,
      isUser: true,
      timestamp: DateTime.now(),
      type: type,
      duration: type == MessageType.voice
          ? (trimmed.length / 4).round().clamp(1, 99)
          : null,
    );

    setState(() {
      _messages.add(message);
      _textController.clear();
      _isThinking = true;
    });
    _scrollToBottom();
    _saveChatSnapshot();
    _playSendSoundIfEnabled();

    // 组装对话历史：排除刚追加的当前消息，只取最近 N 条，避免把全部旧消息发给 AI
    const int historyLimit = 20;
    final List<ChatMessage> historyCandidates = _messages
        .where((m) =>
            (m.type == MessageType.text || m.type == MessageType.voice) &&
            m.text.isNotEmpty)
        .toList();
    // 当前消息已通过 enrichedMessage 传入，历史里不再重复携带，避免同一句出现两次
    if (historyCandidates.isNotEmpty &&
        historyCandidates.last.isUser &&
        historyCandidates.last.text == trimmed) {
      historyCandidates.removeLast();
    }
    final int historyStart =
        max(0, historyCandidates.length - historyLimit);
    final List<Map<String, String>> history = historyCandidates
        .skip(historyStart)
        .map((m) => {
              'role': m.isUser ? 'user' : 'assistant',
              'content': m.text,
            })
        .toList();

    // 小猫心情作为上下文，真实影响后续 AI 回复
    final String enrichedMessage = '【陪伴小猫当前心情：$_catMood】$trimmed';

    try {
      final String reply = await _chatService.sendMessage(
        message: enrichedMessage,
        history: history,
      );
      if (!mounted) return;
      setState(() {
        _messages.add(ChatMessage(
          text: reply,
          isUser: false,
          timestamp: DateTime.now(),
          type: MessageType.text,
        ));
        _isThinking = false;
      });
      _scrollToBottom();
      _saveChatSnapshot();
      // 上报聊天任务进度（失败不影响聊天体验）
      MissionService().reportChat(count: 1).catchError((_) => <String, dynamic>{});
    } catch (e) {
      if (!mounted) return;
      final String error = e.toString().replaceFirst('Exception: ', '');
      setState(() {
        _isThinking = false;
        // 给失败的用户消息打标记，避免它看起来像发送成功
        final int failedIndex =
            _messages.lastIndexWhere((m) => m.isUser && m.text == trimmed);
        if (failedIndex != -1) {
          final ChatMessage failed = _messages[failedIndex];
          _messages[failedIndex] = ChatMessage(
            text: failed.text,
            isUser: failed.isUser,
            timestamp: failed.timestamp,
            type: failed.type,
            duration: failed.duration,
            audioUrl: failed.audioUrl,
            subtitle: failed.subtitle,
            failed: true,
          );
        }
      });
      _saveChatSnapshot();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('发送失败：$error'),
          backgroundColor: Colors.orange,
          action: SnackBarAction(
            label: '重试',
            textColor: Colors.white,
            onPressed: () => _retryFailedMessage(trimmed, type: type),
          ),
        ),
      );
    }
  }

  // 重试发送失败的消息：先移除带失败标记的那条，再重新走发送流程
  void _retryFailedMessage(String text,
      {MessageType type = MessageType.text}) {
    if (_isThinking) return;
    setState(() {
      final int index = _messages.lastIndexWhere(
          (m) => m.isUser && m.text == text && m.failed);
      if (index != -1) _messages.removeAt(index);
    });
    _sendTextMessage(text, type: type);
  }

  // 开始录音：当前无录音包，诚实说明并提供文字转语音消息替代
  void _startRecording() {
    setState(() => _isRecording = true);
    final controller = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.mic_off, color: AppColors.accent, size: 22),
                      SizedBox(width: 8),
                      Text(
                        '语音输入需要麦克风权限',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    '当前版本未接入真实录音，也不会上传你的语音。你可以把想说的话写成文字，'
                    '我们会以语音消息气泡（播放按钮 + 时长）发送，并正常交给 AI 回复。'
                    '这类消息没有音频源，点播放会如实提示。',
                    style: TextStyle(fontSize: 13, color: Color(0xFF777777), height: 1.5),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: '输入要转换为语音消息的文字…',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () {
                          _stopRecording();
                          Navigator.pop(sheetContext);
                        },
                        child: const Text('取消'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        icon: const Icon(Icons.send, size: 16),
                        label: const Text('作为语音消息发送'),
                        onPressed: () {
                          final text = controller.text.trim();
                          if (text.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('请先输入文字')),
                            );
                            return;
                          }
                          _stopRecording();
                          Navigator.pop(sheetContext);
                          _sendTextMessage(text, type: MessageType.voice);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ).whenComplete(() {
      // 用户直接点遮罩关闭时也要复位
      if (_isRecording) _stopRecording();
    });
  }

  // 停止录音 / 停止播放并复位状态
  void _stopRecording() {
    _audioPlayer.stop();
    if (!mounted) return;
    setState(() {
      _isRecording = false;
      _isPlaying = false;
      _playingText = null;
    });
  }

  // 播放语音消息：有真实音频源则用 audioplayers 播放，否则明确提示
  void _playVoiceMessage(ChatMessage message) async {
    final url = message.audioUrl;
    if (url == null || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('这条语音消息没有音频源（由文字转换而来），请直接阅读气泡内的文字'),
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }

    if (_isPlaying && _playingText == message.text) {
      await _audioPlayer.pause();
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _playingText = null;
        });
      }
      return;
    }

    try {
      await _audioPlayer.play(UrlSource(url));
      if (!mounted) return;
      setState(() {
        _isPlaying = true;
        _playingText = message.text;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('音频播放失败：$e')),
      );
    }
  }

  // 显示更多选项
  void _showMoreOptions() {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.face, color: AppColors.accent),
                title: Text('小猫情绪设置'),
                onTap: () {
                  Navigator.pop(context);
                  _showCatMoodSettings();
                },
              ),
              ListTile(
                leading: Icon(Icons.chat_bubble_outline, color: AppColors.accent),
                title: Text('对话历史'),
                onTap: () {
                  Navigator.pop(context);
                  _showChatHistory();
                },
              ),
              ListTile(
                leading: Icon(Icons.settings, color: AppColors.accent),
                title: Text('聊天设置'),
                onTap: () {
                  Navigator.pop(context);
                  _showChatSettings();
                },
              ),
              ListTile(
                leading: Icon(Icons.help_outline, color: AppColors.accent),
                title: Text('帮助与反馈'),
                onTap: () {
                  Navigator.pop(context);
                  _showHelp();
                },
              ),
              SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('关闭'),
              ),
            ],
          ),
        );
      },
    );
  }

  // 显示更多功能
  void _showMoreFunctions() {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '更多功能',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 16),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  _buildFunctionButton(
                    icon: Icons.image,
                    label: '发送图片',
                    onTap: () => _sendImage(),
                  ),
                  _buildFunctionButton(
                    icon: Icons.gif,
                    label: '表情包',
                    onTap: () => _showGifPicker(),
                  ),
                  _buildFunctionButton(
                    icon: Icons.location_on,
                    label: '位置',
                    onTap: () => _sendLocation(),
                  ),
                  _buildFunctionButton(
                    icon: Icons.attach_file,
                    label: '文件',
                    onTap: () => _sendFile(),
                  ),
                  _buildFunctionButton(
                    icon: Icons.videocam,
                    label: '视频通话',
                    onTap: () => _startVideoCall(),
                  ),
                  _buildFunctionButton(
                    icon: Icons.gamepad,
                    label: '互动游戏',
                    onTap: () => _startGame(),
                  ),
                ],
              ),
              SizedBox(height: 20),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('取消'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFunctionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.10),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              icon,
              color: AppColors.accent,
              size: 28,
            ),
          ),
          SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------
  // 12 个辅助方法：全部实现真实、可见的效果
  // ---------------------------------------------------------------------

  void _showEmojiPicker() {
    const emojis = <String>[
      '😀', '😃', '😄', '😁', '😆', '😅', '😂', '🤣',
      '😊', '😇', '🙂', '🙃', '😉', '😍', '🥰', '😘',
      '😋', '😛', '😜', '🤪', '🤨', '🧐', '🤓', '😎',
      '🥳', '😏', '😒', '😞', '😔', '😟', '😕', '🙁',
      '😣', '😖', '😫', '😩', '🥺', '😢', '😭', '😤',
      '😠', '🤗', '🤔', '🤭', '😶', '😐', '😑', '😴',
      '😪', '😷', '😵', '🤯', '😳', '🥵', '🥶', '😱',
      '👍', '👎', '👏', '🙌', '🙏', '💪', '✌️', '🤝',
      '❤️', '💕', '💖', '✨', '🎉', '🌸', '🍀', '🌈',
      '🐱', '🐾', '☀️', '🌙', '⭐', '🔥', '💤', '🎈',
    ];
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SizedBox(
          height: 330,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('小猫表情 🐾',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary)),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 8,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                  ),
                  itemCount: emojis.length,
                  itemBuilder: (ctx, index) => InkWell(
                    onTap: () {
                      _insertTextAtCursor(emojis[index]);
                      Navigator.pop(sheetContext);
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Center(
                      child: Text(emojis[index],
                          style: const TextStyle(fontSize: 25)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showCatMoodSettings() {
    const moodOptions = <Map<String, String>>[
      {'mood': '开心', 'emoji': '😺', 'desc': '元气满满，积极回应'},
      {'mood': '困倦', 'emoji': '😴', 'desc': '慢悠悠，陪你安静待着'},
      {'mood': '玩耍', 'emoji': '😼', 'desc': '调皮好动，爱开玩笑'},
      {'mood': '撒娇', 'emoji': '😻', 'desc': '黏人温柔，充满关心'},
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('小猫心情',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary)),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  '心情会显示在小猫头顶，并作为上下文写入之后发送给 AI 的消息。',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: 8),
              ...moodOptions.map(
                (option) => ListTile(
                  leading: Text(option['emoji']!,
                      style: const TextStyle(fontSize: 26)),
                  title: Text(option['mood']!),
                  subtitle: Text(option['desc']!,
                      style: const TextStyle(fontSize: 11)),
                  trailing: _catMood == option['mood']
                      ? const Icon(Icons.check_circle, color: AppColors.primary)
                      : null,
                  onTap: () {
                    final mood = option['mood']!;
                    _setMood(mood);
                    Navigator.pop(sheetContext);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('小猫心情已切换为「$mood」，会影响后续回复'),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showChatHistory() async {
    final snapshots = await _readSnapshots();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.72,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('本地对话历史',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary)),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  '记录只保存在本机 SharedPreferences，点击某一段可恢复查看。',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: snapshots.isEmpty
                    ? const Center(
                        child: Text('暂无历史对话',
                            style: TextStyle(
                                fontSize: 14, color: Color(0xFFAAAAAA))),
                      )
                    : ListView.separated(
                        itemCount: snapshots.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (ctx, index) {
                          final snapshot = snapshots[index];
                          final preview = snapshot.messages.isNotEmpty
                              ? snapshot.messages.last.text
                              : '空对话';
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppColors.primary.withOpacity(0.10),
                              child: Icon(Icons.history,
                                  size: 18, color: AppColors.accent),
                            ),
                            title: Text(_formatSnapshotTime(snapshot.id)),
                            subtitle: Text(
                              preview,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Text('${snapshot.messages.length} 条',
                                style: const TextStyle(
                                    fontSize: 11, color: AppColors.textSecondary)),
                            onTap: () {
                              Navigator.pop(sheetContext);
                              setState(() {
                                _messages
                                  ..clear()
                                  ..addAll(snapshot.messages);
                              });
                              _saveChatSnapshot();
                              _scrollToBottom();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '已恢复 ${snapshot.messages.length} 条消息',
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.bookmark_add_outlined),
                      label: const Text('把当前对话另存为新记录'),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await _saveChatSnapshot(replaceLast: false);
                        if (sheetContext.mounted) Navigator.pop(sheetContext);
                        messenger.showSnackBar(
                          const SnackBar(content: Text('已另存为一段新对话')),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showChatSettings() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('聊天设置',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary)),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.volume_up,
                        color: AppColors.accent),
                    title: const Text('发送消息音效'),
                    subtitle: const Text('发送成功时播放一声提示音，设置会保存在本机'),
                    value: _soundEnabled,
                    onChanged: (value) async {
                      setSheetState(() => _soundEnabled = value);
                      setState(() {});
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool(_soundKey, value);
                      if (value) _playSendSoundIfEnabled();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.delete_forever,
                        color: Colors.redAccent),
                    title: const Text('清空聊天记录'),
                    subtitle: const Text('同时删除当前消息与全部本地历史快照'),
                    onTap: () => _confirmClearHistory(sheetContext),
                  ),
                  const ListTile(
                    leading: Icon(Icons.storage, color: Colors.grey),
                    title: Text('本地存储说明'),
                    subtitle: Text('历史与设置仅保存在此设备，不会自动上传'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('完成'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmClearHistory(BuildContext sheetContext) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('清空聊天记录？'),
        content: const Text('当前消息和本机保存的全部历史对话都会被删除，且不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('确认清空',
                style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyKey);
    setState(() {
      _messages
        ..clear()
        ..add(_welcomeMessage());
    });
    if (sheetContext.mounted) Navigator.pop(sheetContext);
    messenger.showSnackBar(
      const SnackBar(content: Text('聊天记录已清空')),
    );
  }

  void _showHelp() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('帮助与隐私说明',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 16),
                _buildHelpSection('这个聊天能做什么', [
                  '情感陪伴与倾听：把烦恼、压力说给小猫听。',
                  '情绪疏导建议：一起做深呼吸、换个角度看问题。',
                  '日常闲聊与互动：表情、图片链接、位置、文件卡片和小游戏。',
                  '心情上下文：切换小猫心情后，后续回复会参考这个状态。',
                ]),
                const SizedBox(height: 12),
                _buildHelpSection('隐私说明', [
                  '文字消息会经自己的后端代理转发给大模型以生成回复。',
                  '聊天历史、心情和音效设置只保存在本机（SharedPreferences）。',
                  '当前版本未接入麦克风录音，语音消息由文字转换而来，没有真实音频。',
                  '图片消息只按你填写的链接加载，不会自动读取相册或定位。',
                ]),
                const SizedBox(height: 12),
                _buildHelpSection('小提示', [
                  '点一下下方的小猫可以切换心情，也可以从右上角菜单里设置。',
                  '「对话历史」里可以查看和恢复之前的对话，或另存新记录。',
                ]),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22)),
                    ),
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('我知道了'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHelpSection(String title, List<String> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.accent)),
        const SizedBox(height: 6),
        ...items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('· ',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                Expanded(
                  child: Text(item,
                      style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.4)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _sendImage() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('发送图片'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '当前版本未接入相册/相机，请粘贴一个图片链接（http/https）。',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                hintText: 'https://example.com/picture.jpg',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent),
            onPressed: () {
              final url = controller.text.trim();
              if (!url.startsWith('http://') && !url.startsWith('https://')) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('请输入以 http(s):// 开头的图片链接')),
                );
                return;
              }
              Navigator.pop(dialogContext);
              _appendMessage(ChatMessage(
                text: url,
                isUser: true,
                timestamp: DateTime.now(),
                type: MessageType.image,
              ));
            },
            child: const Text('发送'),
          ),
        ],
      ),
    );
  }

  void _showGifPicker() {
    const gifOptions = <Map<String, String>>[
      {'emoji': '🎉🎊', 'label': '撒花'},
      {'emoji': '🐱💨', 'label': '小猫飞奔'},
      {'emoji': '😂🤣', 'label': '笑到打滚'},
      {'emoji': '❤️💕', 'label': '爱心'},
      {'emoji': '✨🌟', 'label': '闪闪发光'},
      {'emoji': '🍀🌈', 'label': '好运'},
      {'emoji': '😴💤', 'label': '睡觉觉'},
      {'emoji': '👍🔥', 'label': '点赞'},
      {'emoji': '🙌🎈', 'label': '欢呼'},
      {'emoji': '🌸🦋', 'label': '春天'},
      {'emoji': '🐾💗', 'label': '猫猫'},
      {'emoji': '⚡💥', 'label': '能量'},
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('表情动效',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 0.85,
                  ),
                  itemCount: gifOptions.length,
                  itemBuilder: (ctx, index) => InkWell(
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _appendMessage(ChatMessage(
                        text: gifOptions[index]['emoji']!,
                        isUser: true,
                        timestamp: DateTime.now(),
                        type: MessageType.image,
                      ));
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(gifOptions[index]['emoji']!,
                              style: const TextStyle(fontSize: 30)),
                          const SizedBox(height: 4),
                          Text(gifOptions[index]['label']!,
                              style: const TextStyle(
                                  fontSize: 11, color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.link),
                label: const Text('输入 GIF 图片链接'),
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _sendImage();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _sendLocation() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('发送位置'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '当前版本不自动获取定位，请手动填写位置文字（例如：北京市朝阳区 · 咖啡馆）。',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                hintText: '输入位置文字…',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent),
            onPressed: () {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              Navigator.pop(dialogContext);
              _appendMessage(ChatMessage(
                text: text,
                isUser: true,
                timestamp: DateTime.now(),
                type: MessageType.location,
              ));
            },
            child: const Text('发送'),
          ),
        ],
      ),
    );
  }

  void _sendFile() {
    final nameController = TextEditingController();
    final summaryController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('发送文件卡片'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '当前版本仅展示文件卡片，不会上传真实文件。',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: '文件名',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: summaryController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: '内容摘要（选填）',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent),
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(dialogContext);
              _appendMessage(ChatMessage(
                text: name,
                subtitle: summaryController.text.trim(),
                isUser: true,
                timestamp: DateTime.now(),
                type: MessageType.file,
              ));
            },
            child: const Text('发送'),
          ),
        ],
      ),
    );
  }

  void _startVideoCall() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.videocam_off, color: AppColors.accent),
            SizedBox(width: 8),
            Text('视频通话暂未开放'),
          ],
        ),
        content: const Text(
          '这是 AI 陪伴聊天页面，视频通话功能暂未开放。 '
          '你可以继续用文字、语音消息气泡、图片链接和小猫聊天。',
          style: TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('我知道了'),
          ),
        ],
      ),
    );
  }

  void _startGame() {
    const choices = ['✊', '✌️', '🖐️'];
    const names = ['石头', '剪刀', '布'];
    final random = Random();
    int wins = 0;
    int losses = 0;
    int draws = 0;
    String? playerChoice;
    String? botChoice;
    String result = '选一个出拳吧～';

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            void play(int index) {
              final bot = random.nextInt(3);
              final win = (bot - index + 3) % 3 == 1;
              final draw = bot == index;
              setSheetState(() {
                playerChoice = choices[index];
                botChoice = choices[bot];
                if (draw) {
                  draws++;
                  result = '平局！心有灵犀～';
                } else if (win) {
                  wins++;
                  result = '你赢啦！小猫甘拜下风 🐾';
                } else {
                  losses++;
                  result = '小猫赢了，再来一局？';
                }
              });
            }

            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('和小猫猜拳',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary)),
                  ),
                  Text('比分：你 $wins : $losses 小猫 · 平局 $draws',
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.textSecondary)),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(3, (index) {
                      return GestureDetector(
                        onTap: () => play(index),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 12),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: [
                              Text(choices[index],
                                  style: const TextStyle(fontSize: 36)),
                              const SizedBox(height: 4),
                              Text(names[index],
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    padding: const EdgeInsets.all(14),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppColors.accent.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      playerChoice == null
                          ? result
                          : '你：$playerChoice　小猫：$botChoice\n$result',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF8A5A3B),
                          height: 1.5),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('结束游戏'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _formatSnapshotTime(String iso) {
    final dateTime = DateTime.tryParse(iso);
    if (dateTime == null) return '未知时间';
    final difference = DateTime.now().difference(dateTime);
    if (difference.inMinutes < 1) return '刚刚';
    if (difference.inHours < 1) return '${difference.inMinutes}分钟前';
    if (difference.inDays < 1) {
      return '${dateTime.hour.toString().padLeft(2, '0')}:'
          '${dateTime.minute.toString().padLeft(2, '0')}';
    }
    return '${dateTime.month}月${dateTime.day}日 '
        '${dateTime.hour.toString().padLeft(2, '0')}:'
        '${dateTime.minute.toString().padLeft(2, '0')}';
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);

    if (difference.inMinutes < 1) {
      return '刚刚';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}分钟前';
    } else if (difference.inDays < 1) {
      return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    } else {
      return '${time.month}/${time.day} ${time.hour}:${time.minute.toString().padLeft(2, '0')}';
    }
  }
}

// 消息类型枚举
enum MessageType {
  text,
  voice,
  image,
  location,
  file,
}

// 聊天消息模型（支持本地 JSON 持久化）
class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final MessageType type;
  final int? duration; // 语音时长（秒）
  final String? audioUrl; // 真实音频源，null 表示文字转语音无音频
  final String? subtitle; // 文件摘要等补充信息
  final bool failed; // true 表示这条消息发送失败，UI 会显示失败标记和重试入口

  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    required this.type,
    this.duration,
    this.audioUrl,
    this.subtitle,
    this.failed = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'text': text,
      'isUser': isUser,
      'timestamp': timestamp.toIso8601String(),
      'type': type.name,
      'duration': duration,
      'audioUrl': audioUrl,
      'subtitle': subtitle,
      'failed': failed,
    };
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    MessageType type;
    try {
      type = MessageType.values.byName(json['type'] as String? ?? 'text');
    } catch (_) {
      type = MessageType.text;
    }
    return ChatMessage(
      text: json['text'] as String? ?? '',
      isUser: json['isUser'] as bool? ?? false,
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      type: type,
      duration: json['duration'] as int?,
      audioUrl: json['audioUrl'] as String?,
      subtitle: json['subtitle'] as String?,
      failed: json['failed'] as bool? ?? false,
    );
  }
}

// 一段本地对话快照
class ChatSnapshot {
  final String id;
  final List<ChatMessage> messages;

  ChatSnapshot({required this.id, required this.messages});

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'messages': messages.map((message) => message.toJson()).toList(),
    };
  }

  factory ChatSnapshot.fromJson(Map<String, dynamic> json) {
    return ChatSnapshot(
      id: json['id'] as String? ?? '',
      messages: (json['messages'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(ChatMessage.fromJson)
          .toList(),
    );
  }
}
