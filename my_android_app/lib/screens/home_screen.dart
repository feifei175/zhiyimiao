import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/constants.dart';
import '../services/auth_service.dart';
import '../widgets/cute_cat.dart';
import '../widgets/flower_garden.dart';
import 'login_screen.dart';

// 导入所有页面
import 'accompany/accompany_screen.dart';
import 'square/square_screen.dart';
import 'homegarden/homegarden_screen.dart';
import 'chat_screen.dart';
import 'subscribe_screen.dart';
import 'intimate/intimate_screen.dart';
import 'friends/friends_screen.dart';
import 'mall_screen.dart';
import 'mission_screen.dart';
import 'personality/personality_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  final String phone;
  final String username;  // 添加username参数

  const HomeScreen({
    Key? key, 
    required this.phone,
    this.username = '',  // 设置默认值
  }) : super(key: key);

  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  bool _showCarousel = true;
  bool _showButtons = true;

  // 首页猫咪动画控制器：呼吸 + 上下浮动
  late AnimationController _floatController;
  late Animation<double> _floatAnimation;

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
    _floatAnimation = Tween<double>(begin: 0, end: -10).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _floatController.dispose();
    super.dispose();
  }

  Future<void> _logout(BuildContext context) async {
    // 调后端 logout 让服务端 token 立即失效，避免退出后 token 仍可用
    final token = await AuthService.getToken();
    if (token != null && token.isNotEmpty) {
      await AuthService().logout(token);
    } else {
      await AuthService.clearAllData();
    }
    if (!context.mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  void _toggleButtonsVisibility() {
    setState(() {
      _showButtons = !_showButtons;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          if (!_showCarousel) _buildMainContent(),
          if (_showCarousel) _buildCarouselOverlay(),
          if (!_showCarousel && _showButtons) _buildLeftButtons(),
          if (!_showCarousel && _showButtons) _buildRightButtons(),
          if (!_showCarousel && _showButtons) _buildFloatingButtons(),
          if (!_showCarousel) _buildControlButton(),
        ],
      ),
    );
  }

  Widget _buildControlButton() {
    return Positioned(
      top: 70,
      right: 15,
      child: InkWell(
        onTap: _toggleButtonsVisibility,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.9),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.3),
                blurRadius: 5,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(
            _showButtons ? Icons.visibility_off : Icons.visibility,
            size: 20,
            color: const Color(0xFF6C9E8F),
          ),
        ),
      ),
    );
  }

  Widget _buildCarouselOverlay() {
    // 引导页统一使用 Q 版猫咪形象，避免与首页画风割裂
    final List<Map<String, String>> slides = [
      {'title': '你好，我是小咪 🐾', 'desc': '你的专属陪伴小猫，陪你度过每一天'},
      {'title': '记录每一份心情', 'desc': '写日记、记心情，看见自己的情绪轨迹'},
      {'title': '在社区找到共鸣', 'desc': '广场、好友、家园，和同好一起成长'},
    ];
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFEAF4F0), Color(0xFFFDF0E6)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 400,
            child: PageView.builder(
              itemCount: slides.length,
              itemBuilder: (context, index) {
                final slide = slides[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CuteCatAvatar(size: 200, mood: '开心'),
                      const SizedBox(height: 32),
                      Text(
                        slide['title']!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF4A7A6B),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        slide['desc']!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF88958F),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 40),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _showCarousel = false;
                _showButtons = true;
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6C9E8F),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
            ),
            child: const Text(
              '进入首页',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            '左右滑动查看',
            style: TextStyle(color: Color(0xFF88958F), fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent() {
    return Column(
      children: [
        SafeArea(
          bottom: false,
          child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF7CB6A4), Color(0xFF5A8F7E)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.pets, color: Colors.white, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.username.isNotEmpty
                    ? '欢迎回来，${widget.username}'
                    : '欢迎回来，${widget.phone}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Icon(Icons.auto_awesome, color: Colors.white70, size: 18),
            ],
          ),
          ),
        ),
        Expanded(child: _buildAnimatedCenter()),
      ],
    );
  }

  /// 首页中央：会呼吸浮动的猫咪 + 漂浮爱心 + 渐变氛围
  Widget _buildAnimatedCenter() {
    return AnimatedBuilder(
      animation: _floatController,
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: [
            // 花团锦簇背景，铺满整个内容区
            const Positioned.fill(child: FlowerGarden()),
            // 主体内容：猫咪与文字浮在花海之上
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Transform.translate(
                  offset: Offset(0, _floatAnimation.value),
                  child: _buildCatAvatar(),
                ),
                const SizedBox(height: 24),
                // 文字加半透明白底，保证在花海上清晰可读
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.72),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '你好，${widget.username.isNotEmpty ? widget.username : widget.phone} 🐾',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF4A7A6B),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        '小咪在这里陪你度过每一天',
                        style: TextStyle(fontSize: 14, color: Color(0xFF6C7F76)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
              if (!_showButtons)
                Positioned(
                  bottom: 30,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.info, size: 16, color: Color(0xFF6C9E8F)),
                        SizedBox(width: 8),
                        Text('按钮已隐藏，点击右上角眼睛图标恢复',
                            style: TextStyle(fontSize: 12, color: Color(0xFF4A7A6B))),
                      ],
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  Widget _buildCatAvatar() {
    // 使用全 App 统一的 Q 版金渐层猫咪素材（自带呼吸/摇摆/点击弹跳动画）
    return Stack(
      alignment: Alignment.center,
      children: [
        // 柔和光晕衬底
        Container(
          width: 200,
          height: 200,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                const Color(0xFFFFD6E0).withOpacity(0.55),
                Colors.transparent,
              ],
            ),
          ),
        ),
        CuteCatAvatar(
          size: 170,
          mood: '开心',
          onTap: () => _navigateToScreen(const ChatScreen()),
        ),
        // 悬浮的"在线"小标记
        Positioned(
          right: 42,
          bottom: 14,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(
              color: Color(0xFF66BB6A),
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
            ),
            child: const Icon(Icons.check, size: 12, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _buildLeftButtons() {
    return Positioned(
      left: 15,
      top: 100,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildVerticalButton(
            icon: Icons.person,
            label: '个性',
            color: const Color.fromARGB(255, 195, 226, 252),
            onTap: () => _navigateToScreen(const PersonalityScreen()),
          ),
          const SizedBox(height: 15),
          _buildVerticalButton(
            icon: Icons.settings,
            label: '设置',
            color: const Color.fromARGB(255, 255, 207, 223),
            onTap: () => _navigateToScreen(const SettingsScreen()),
          ),
        ],
      ),
    );
  }

  Widget _buildRightButtons() {
    return Positioned(
      right: 15,
      top: 100,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildVerticalButton(
            icon: Icons.subscriptions,
            label: '订阅',
            color: const Color.fromARGB(255, 216, 187, 221)!,
            onTap: () => _navigateToScreen(const SubscribeScreen()),
          ),
          const SizedBox(height: 15),
          _buildVerticalButton(
            icon: Icons.favorite,
            label: '亲密',
            color: Colors.pink[100]!,
            onTap: () => _navigateToScreen(const IntimateScreen()),
          ),
          const SizedBox(height: 15),
          _buildVerticalButton(
            icon: Icons.group,
            label: '好友',
            color: Colors.green[100]!,
            onTap: () => _navigateToScreen(const FriendsScreen()),
          ),
          const SizedBox(height: 15),
          _buildVerticalButton(
            icon: Icons.shopping_cart,
            label: '商城',
            color: Colors.amber[100]!,
            onTap: () => _navigateToScreen(const MallScreen()),
          ),
          const SizedBox(height: 15),
          _buildVerticalButton(
            icon: Icons.assignment,
            label: '任务',
            color: Colors.cyan[100]!,
            onTap: () => _navigateToScreen(const MissionScreen()),
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(25),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              blurRadius: 3,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: _getIconColor(color),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: _getIconColor(color),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingButtons() {
    return Positioned(
      bottom: 20,
      left: 0,
      right: 0,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildFloatingButton(
            icon: Icons.people,
            label: '陪伴',
            color: Colors.blue[100]!,
            onTap: () => _navigateToScreen(const AccompanyScreen()),
          ),
          _buildFloatingButton(
            icon: Icons.location_city,
            label: '广场',
            color: Colors.green[100]!,
            onTap: () => _navigateToScreen(const SquareScreen()),
          ),
          _buildFloatingButton(
            icon: Icons.home,
            label: '家园',
            color: Colors.orange[100]!,
            onTap: () => _navigateToScreen(const HomegardenScreen()),
          ),
          _buildFloatingButton(
            icon: Icons.chat,
            label: '聊天',
            color: Colors.purple[100]!,
            onTap: () => _navigateToScreen(const ChatScreen()),
            isLarge: false,
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    bool isLarge = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: isLarge ? 60 : 50,
            height: isLarge ? 60 : 50,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.2),
                  blurRadius: 5,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(
              icon,
              size: isLarge ? 26 : 22,
              color: _getIconColor(color),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: _getIconColor(color),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Color _getIconColor(Color backgroundColor) {
    final brightness = ThemeData.estimateBrightnessForColor(backgroundColor);
    return brightness == Brightness.light ? Colors.black54 : Colors.white;
  }

  void _navigateToScreen(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => screen),
    );
  }
}