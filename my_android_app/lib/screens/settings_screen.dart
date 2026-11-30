import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';
import '../services/personality_service.dart';
import '../main.dart' show themeModeNotifier;
import '../theme/app_theme.dart';
import '../utils/constants.dart';
import 'login_screen.dart';

/// 设置页：偏好开关本地持久化 + 账号信息 + 退出登录
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notification = true;
  bool _darkMode = false;
  bool _sound = true;
  String? _phone;
  String? _username;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final phone = await AuthService.getStoredPhone();
    final username = await AuthService.getStoredUsername();
    if (!mounted) return;
    setState(() {
      _notification = prefs.getBool('pref_notification') ?? true;
      _darkMode = prefs.getBool('app_theme_mode') ?? prefs.getBool('pref_dark_mode') ?? false;
      _sound = prefs.getBool('pref_sound') ?? true;
      _phone = phone;
      _username = username;
    });
  }

  // 深色模式偏好持久化（新键供后续全局主题读取，旧键保持兼容）
  Future<void> _setDarkMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('app_theme_mode', value);
    await prefs.setBool('pref_dark_mode', value);
    // 通知全局立即切换主题，无需重启
    themeModeNotifier.value = value ? ThemeMode.dark : ThemeMode.light;
  }

  // 根据当前主题选择页面颜色，使切换在本页即时可见
  Color get _pageBackground => _darkMode ? const Color(0xFF121212) : AppColors.background;
  Color get _cardBackground => _darkMode ? const Color(0xFF1F1F1F) : AppColors.surface;
  Color get _secondaryText => _darkMode ? Colors.white70 : AppColors.textSecondary;

  Future<void> _logout() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('退出登录'),
        content: const Text('确定要退出当前账号吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    // 调后端使 token 失效；logout 内部只清登录态，不会清掉主题/通知等偏好
    final token = await AuthService.getToken();
    if (token != null && token.isNotEmpty) {
      await AuthService().logout(token);
    } else {
      await AuthService.clearAllData();
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _darkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
      backgroundColor: _pageBackground,
      appBar: AppBarHelper.build('设置', context),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildProfileCard(),
          const SizedBox(height: 20),
          _buildSectionTitle('偏好设置'),
          _buildSwitchTile(
            icon: Icons.notifications_outlined,
            title: '消息通知（开发中）',
            subtitle: '接收好友申请与社区互动提醒 · 设置暂未生效',
            value: _notification,
            color: AppColors.accent,
            onChanged: null,
          ),
          _buildSwitchTile(
            icon: Icons.volume_up_outlined,
            title: '陪伴音效（开发中）',
            subtitle: '开启计时与闹钟提示音 · 设置暂未生效',
            value: _sound,
            color: AppColors.gold,
            onChanged: null,
          ),
          _buildSwitchTile(
            icon: Icons.dark_mode_outlined,
            title: '深色模式',
            subtitle: '夜间使用更护眼（全应用即时生效）',
            value: _darkMode,
            color: AppColors.primary,
            onChanged: (v) async {
              setState(() => _darkMode = v);
              await _setDarkMode(v);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(v ? '已开启深色模式' : '已切换为浅色模式')),
              );
            },
          ),
          const SizedBox(height: 12),
          _buildSectionTitle('账号与安全'),
          _buildNavTile(Icons.phone_iphone_outlined, '手机号码', _phone ?? '未获取',
              color: AppColors.primary, onTap: _showPhoneDialog),
          _buildNavTile(Icons.person_outline, '昵称', _username ?? '未设置',
              color: AppColors.accent, onTap: _showNicknameDialog),
          const SizedBox(height: 12),
          _buildSectionTitle('关于'),
          _buildNavTile(Icons.info_outline, '关于知意喵', '版本 1.0.0',
              color: AppColors.primary, onTap: () => _showAbout()),
          _buildNavTile(Icons.privacy_tip_outlined, '隐私政策', '',
              color: AppColors.success, onTap: _showPrivacyDialog),
          const SizedBox(height: 30),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text('退出登录'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.red.shade400,
                elevation: 0,
                side: BorderSide(color: Colors.red.shade200),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
      ),
    );
  }

  Widget _buildProfileCard() {
    final String initial = (_username ?? _phone ?? '心').substring(0, 1).toUpperCase();
    return GradientCard(
      gradient: AppColors.primaryGradient,
      child: Row(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: Colors.white.withOpacity(0.25),
            child: Text(initial,
                style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_username ?? '正在成长中的你',
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(_phone != null ? '账号 $_phone' : '登录后同步数据',
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
          const Icon(Icons.favorite, color: Colors.white, size: 22),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(title,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _secondaryText)),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required Color color,
    required ValueChanged<bool>? onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: _cardBackground,
        borderRadius: BorderRadius.circular(14),
      ),
      child: SwitchListTile(
        secondary: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: TextStyle(fontSize: 11, color: _secondaryText)),
        value: value,
        activeColor: AppColors.primary,
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildNavTile(IconData icon, String title, String trailing,
      {required Color color, required VoidCallback onTap}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: _cardBackground, borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (trailing.isNotEmpty)
              Text(trailing, style: TextStyle(fontSize: 12, color: _secondaryText)),
            Icon(Icons.arrow_forward_ios, size: 14, color: _secondaryText),
          ],
        ),
        onTap: onTap,
      ),
    );
  }

  Future<void> _showPhoneDialog() async {
    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString(AppConstants.userPhoneKey);
    final display = (phone == null || phone.isEmpty) ? '未获取' : phone;
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('手机号码'),
        content: Text(display, style: const TextStyle(fontSize: 16)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
          ElevatedButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await Clipboard.setData(ClipboardData(text: display));
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              messenger.showSnackBar(const SnackBar(content: Text('手机号已复制')));
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('复制'),
          ),
        ],
      ),
    );
  }

  void _showNicknameDialog() {
    final controller = TextEditingController(text: _username ?? '');
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('修改昵称'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 30,
          decoration: const InputDecoration(
            labelText: '新昵称',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('保存'),
          ),
        ],
      ),
    ).then((confirmed) async {
      if (confirmed != true) return;
      final newNickname = controller.text.trim();
      if (newNickname.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('昵称不能为空')),
        );
        return;
      }
      final result = await PersonalityService.updateProfile({'nickname': newNickname});
      if (!mounted) return;
      if (result['success'] == true) {
        // 写回本地快照，避免重启后昵称回退（首页欢迎语也读这个键）
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(AppConstants.usernameKey, newNickname);
        setState(() => _username = newNickname);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('昵称已更新')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('更新失败：${result['message'] ?? '未知错误'}')),
        );
      }
    });
  }

  void _showPrivacyDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('隐私政策'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '1. 本地数据存储：应用使用设备本地存储（SharedPreferences）保存登录令牌、手机号、昵称以及主题偏好，用于保持登录状态和界面主题。消息通知、陪伴音效开关当前仅作本地记录，相应功能开发中、暂不生效。退出登录时这些账号信息会被清除。',
              ),
              const SizedBox(height: 12),
              Text(
                '2. 登录令牌用途：令牌会随个人资料、访客记录、猫咪养成等请求发送到应用服务器（${AppConstants.baseUrl}），用于验证你的身份。服务器地址可在编译时通过 API_BASE_URL 配置。',
              ),
              const SizedBox(height: 12),
              const Text(
                '3. AI 对话：你在对话中输入的文字会发送到服务端进行处理并生成回复，请避免在对话中提交身份证号、银行卡号等敏感个人信息。',
              ),
              const SizedBox(height: 12),
              const Text(
                '4. 账号信息：手机号仅用于登录验证与账号识别，应用不会在界面中公开展示其他用户的手机号。',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('我知道了')),
        ],
      ),
    );
  }

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: '知意喵',
      applicationVersion: '1.0.0',
      applicationLegalese: '© 2026 知意喵团队',
      children: const [
        SizedBox(height: 12),
        Text('一款陪伴你记录心情、养成猫咪、连接同好的情感陪伴应用。愿你每天都被温柔以待。'),
      ],
    );
  }
}
