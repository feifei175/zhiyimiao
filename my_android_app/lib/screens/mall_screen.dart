import 'package:flutter/material.dart';
import 'package:flutter_base/utils/currency.dart';
import '../services/mission_service.dart';
import '../theme/app_theme.dart';
import '../widgets/cute_decor.dart';

/// 心意商城：小鱼干兑换商品，与任务钱包实时联动
class MallScreen extends StatefulWidget {
  const MallScreen({Key? key}) : super(key: key);

  @override
  State<MallScreen> createState() => _MallScreenState();
}

class _MallScreenState extends State<MallScreen> {
  final MissionService _service = MissionService();

  List<dynamic> _items = [];
  int _balance = 0;
  bool _loading = true;
  String? _error;
  String? _exchanging;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _service.getShopItems(),
        _service.getWallet(),
      ]);
      if (!mounted) return;
      setState(() {
        _items = results[0] as List<dynamic>;
        _balance = (results[1] as Map<String, dynamic>)['balance'] ?? 0;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _exchange(Map<String, dynamic> item) async {
    final String id = item['id'] as String;
    final String name = item['name'] as String;
    final int price = item['price'] as int;

    if (_balance < price) {
      _showMessage(
        '小鱼干不足，还差 ${AppCurrency.withName(price - _balance)}',
        isError: true,
      );
      return;
    }

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('兑换 ${item['icon']} $name'),
        content: Text('将花费 ${AppCurrency.withName(price)}，确定兑换吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('再想想'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('确定兑换'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _exchanging = id);
    try {
      final result = await _service.exchangeItem(id);
      if (!mounted) return;
      final bool ok = result['success'] == true;
      // 后端成功响应会带回最新钱包，先用它立即更新余额，再重新拉取商品与钱包保持一致
      final dynamic wallet = result['wallet'];
      if (ok && wallet is Map && wallet['balance'] is int) {
        setState(() => _balance = wallet['balance'] as int);
      }
      _showMessage(
        ok
            ? (result['message'] ?? '兑换成功！')
            : (result['message'] ?? result['error'] ?? '兑换未成功'),
        isError: !ok,
      );
      await _loadData();
    } catch (e) {
      if (!mounted) return;
      _showMessage(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _exchanging = null);
    }
  }

  void _showMessage(String text, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: isError ? const Color(0xFFE88B8B) : AppColors.primary,
      ),
    );
  }

  /// 解析后端返回的商品颜色（形如 #FFB74D），失败时用强调色兜底
  Color _parseColor(dynamic value) {
    if (value is! String || !value.startsWith('#') || value.length != 7) {
      return AppColors.accent;
    }
    try {
      return Color(int.parse('FF${value.substring(1)}', radix: 16));
    } catch (_) {
      return AppColors.accent;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBarHelper.build(
        '🐾 心意商城',
        context,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadData,
            tooltip: '刷新',
          ),
        ],
      ),
      body: _loading
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  KittenFace(size: 64),
                  SizedBox(height: 14),
                  CircularProgressIndicator(
                    color: AppColors.primary,
                    strokeWidth: 3,
                  ),
                  SizedBox(height: 12),
                  Text(
                    '🐱 小猫正在整理货架…',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            )
          : _error != null
          ? CuteEmptyState(
              title: '小猫把货架弄乱了…',
              subtitle: _error,
              emoji: '🙀',
              onAction: _loadData,
              actionLabel: '再试一次',
            )
          : _items.isEmpty
          // 空商品时改用 ListView，让空状态拥有完整宽度，避免网格单元格内溢出
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildBalanceBanner(),
                const CuteEmptyState(
                  title: '货架补货中…',
                  subtitle: '小猫正在搬运商品 🐱📦',
                  emoji: '🐱',
                ),
              ],
            )
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 0.82,
              ),
              itemCount: _items.length + 1, // +1 是顶部余额横幅
              itemBuilder: (context, index) {
                if (index == 0) return _buildBalanceBanner();
                return _buildItemCard(
                  _items[index - 1] as Map<String, dynamic>,
                );
              },
            ),
    );
  }

  Widget _buildBalanceBanner() {
    return GradientCard(
      gradient: AppColors.goldGradient,
      padding: const EdgeInsets.all(16),
      onTap: () => Navigator.pushNamed(context, '/mission'),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.account_balance_wallet,
                    color: Colors.white,
                    size: 22,
                  ),
                  SizedBox(width: 6),
                  Text(
                    '🐾 我的余额',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${AppCurrency.icon} $_balance',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                '${AppCurrency.name} · 点小猫去做任务赚更多～',
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
          const Positioned(
            right: 0,
            bottom: 0,
            child: PawPrint(size: 72, color: Colors.white, opacity: 0.18),
          ),
        ],
      ),
    );
  }

  Widget _buildItemCard(Map<String, dynamic> item) {
    final int price = item['price'] ?? 0;
    final String id = item['id'] ?? '';
    final bool affordable = _balance >= price;
    final bool isExchanging = _exchanging == id;

    return CatCard(
      padding: EdgeInsets.zero,
      radius: 18,
      showEars: true,
      earColor: _parseColor(item['color']).withOpacity(0.55),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    _parseColor(item['color']).withOpacity(0.18),
                    AppColors.background,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Text(
                      item['icon'] ?? '🐱',
                      style: const TextStyle(fontSize: 46),
                    ),
                  ),
                  const Positioned(
                    top: 6,
                    right: 6,
                    child: PawPrint(
                      size: 18,
                      color: AppColors.accent,
                      opacity: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              item['name'] ?? '',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              item['description'] ?? '',
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: SizedBox(
              height: 34,
              child: isExchanging
                  ? const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    )
                  : ElevatedButton(
                      onPressed: affordable ? () => _exchange(item) : null,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          PawPrint(
                            size: 14,
                            color: affordable
                                ? Colors.white
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            AppCurrency.format(price),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: affordable
                            ? AppColors.gold
                            : AppColors.accentSoft,
                        foregroundColor: Colors.white,
                        disabledForegroundColor: AppColors.textSecondary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: EdgeInsets.zero,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
