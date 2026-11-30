import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/auth_service.dart';
import 'home_screen.dart';
import 'register_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/constants.dart';  // 添加这行

class LoginScreen extends StatefulWidget {
  const LoginScreen({Key? key}) : super(key: key);

  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _rememberPassword = false;
  String _serverStatus = '正在检查服务器连接...';

  @override
  void initState() {
    super.initState();
    _initApp();
  }

  void _initApp() async {
    // 1. 检查服务器连接
    await _checkServerConnection();
    
    // 2. 加载保存的手机号
    await _loadStoredPhone();
    
    // 3. 检查自动登录
    await _checkAutoLogin();
  }

  Future<void> _checkServerConnection() async {
    final authService = AuthService();
    final isConnected = await authService.checkConnection();
    if (!mounted) return;

    setState(() {
      _serverStatus = isConnected ? '✅ 服务器连接正常' : '❌ 服务器连接失败';
    });
  }

  Future<void> _loadStoredPhone() async {
    final storedPhone = await AuthService.getStoredPhone();
    if (storedPhone != null && mounted) {
      setState(() {
        _phoneController.text = storedPhone;
        _rememberPassword = true;
      });
    }
  }

  Future<void> _checkAutoLogin() async {
    final isLoggedIn = await AuthService.isLoggedIn();
    final token = await AuthService.getToken();
    
    if (isLoggedIn && token != null && mounted) {
      final authService = AuthService();
      final isValid = await authService.verifyToken(token);
      
      if (isValid) {
        final phone = await AuthService.getStoredPhone() ?? '';
        final username = await AuthService.getStoredUsername() ?? '';
        
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => HomeScreen(
              phone: phone,
              username: username,
            ),
          ),
        );
      }
    }
  }

  void _login() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      final phone = _phoneController.text.trim();
      final password = _passwordController.text.trim();
      final authService = AuthService();

      final result = await authService.login(phone, password);
      
      setState(() {
        _isLoading = false;
      });

      if (result['success'] == true) {
        // 保存记住密码设置
        final prefs = await SharedPreferences.getInstance();
        if (_rememberPassword) {
          await prefs.setString(AppConstants.userPhoneKey, phone);
        } else {
          await prefs.remove(AppConstants.userPhoneKey);
        }
        
        // 跳转到首页
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => HomeScreen(
              phone: result['phone'],
              username: result['username'],
            ),
          ),
        );
      } else {
        _showErrorDialog(
            result['message'] ?? result['error'] ?? '登录失败，请检查手机号和密码');
      }
    }
  }

  void _navigateToRegister() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const RegisterScreen(),
      ),
    );
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('登录失败'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  void _showServerInfo() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('服务器信息'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('服务器状态: $_serverStatus'),
            const SizedBox(height: 10),
            Text('服务器地址: ${AppConstants.baseUrl}'),
            const SizedBox(height: 10),
            const Text('API版本: 1.0.0'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _checkServerConnection();
            },
            child: const Text('重新连接'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('用户登录'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: _showServerInfo,
            tooltip: '服务器信息',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 40),
              
              // 服务器状态
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                decoration: BoxDecoration(
                  color: _serverStatus.contains('正常') ? Colors.green[50] : Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _serverStatus.contains('正常') ? Colors.green : Colors.red,
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _serverStatus.contains('正常') ? Icons.check_circle : Icons.error,
                      color: _serverStatus.contains('正常') ? Colors.green : Colors.red,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _serverStatus,
                        style: TextStyle(
                          color: _serverStatus.contains('正常') ? Colors.green : Colors.red,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (_serverStatus.contains('失败'))
                      IconButton(
                        icon: const Icon(Icons.refresh, size: 16),
                        color: Colors.red,
                        onPressed: _checkServerConnection,
                      ),
                  ],
                ),
              ),
              
              const SizedBox(height: 30),
              
              // Logo
              const FlutterLogo(size: 80),
              const SizedBox(height: 20),
              
              const Text(
                '欢迎登录',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              const Text(
                '请输入您的手机号和密码',
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 16,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),
              
              // 手机号输入框
              TextFormField(
                controller: _phoneController,
                decoration: InputDecoration(
                  labelText: '手机号',
                  prefixIcon: const Icon(Icons.phone),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  hintText: '请输入11位手机号',
                ),
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(11),
                ],
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return '请输入手机号';
                  }
                  if (value.length != 11) {
                    return '请输入11位手机号';
                  }
                  if (!RegExp(r'^1[3-9]\d{9}$').hasMatch(value)) {
                    return '请输入有效的手机号';
                  }
                  return null;
                },
              ),
              
              const SizedBox(height: 20),
              
              // 密码输入框
              TextFormField(
                controller: _passwordController,
                decoration: InputDecoration(
                  labelText: '密码',
                  prefixIcon: const Icon(Icons.lock),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  hintText: '请输入密码',
                ),
                obscureText: _obscurePassword,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return '请输入密码';
                  }
                  if (value.length < 6) {
                    return '密码长度至少6位';
                  }
                  return null;
                },
              ),
              
              const SizedBox(height: 20),
              
              // 记住密码和忘记密码
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Checkbox(
                        value: _rememberPassword,
                        onChanged: (value) {
                          setState(() {
                            _rememberPassword = value ?? false;
                          });
                        },
                      ),
                      const Text('记住手机号'),
                    ],
                  ),
                  TextButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('忘记密码'),
                          content: const Text('请联系管理员重置密码'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('确定'),
                            ),
                          ],
                        ),
                      );
                    },
                    child: const Text('忘记密码？'),
                  ),
                ],
              ),
              
              const SizedBox(height: 30),
              
              // 登录按钮
              ElevatedButton(
                onPressed: _isLoading ? null : _login,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  backgroundColor: Theme.of(context).primaryColor,
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                    : const Text(
                        '登录',
                        style: TextStyle(fontSize: 18, color: Colors.white),
                      ),
              ),
              
              const SizedBox(height: 20),
              
              // 注册按钮
              OutlinedButton(
                onPressed: _navigateToRegister,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('注册新账号'),
              ),
              
              const SizedBox(height: 30),
              
              // 演示账号提示：仅用于本地测试/面试演示，需明确标注
              GestureDetector(
                onTap: () {
                  _phoneController.text = '13800138000';
                  _passwordController.text = '123456';
                  setState(() {});
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue[200]!),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.account_circle, color: Colors.blue, size: 16),
                          SizedBox(width: 8),
                          Text(
                            '演示账号（仅本地测试环境）',
                            style: TextStyle(
                              color: Colors.blue,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8),
                      Text(
                        '手机号: 13800138000\n密码: 123456',
                        style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '仅用于面试演示，请勿用于生产环境 · 点击自动填充',
                        style: TextStyle(fontSize: 10, color: Colors.blue),
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // 版本信息
              const Text(
                '客户端版本 1.0.0',
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}