import 'package:flutter/material.dart';
import 'package:flutter_base/utils/currency.dart';
import '../theme/app_theme.dart';
import '../widgets/cute_decor.dart';

/// 会员中心：权益展示（演示页面，不涉及真实支付）
class SubscribeScreen extends StatelessWidget {
  const SubscribeScreen({Key? key}) : super(key: key);

  static const List<_Plan> _plans = [
    _Plan(name: '月度', price: '¥12', period: '/月', days: '30 天', badge: null),
    _Plan(name: '季度', price: '¥30', period: '/季', days: '90 天', badge: '最划算'),
    _Plan(name: '年度', price: '¥98', period: '/年', days: '365 天', badge: '荐'),
  ];

  static const List<(IconData, String, String)> _benefits = [
    (Icons.checkroom, '专属装扮', '解锁限定猫咪服饰与配饰'),
    (Icons.insights, '心情报告 🐾', '每周生成专属情绪分析报告'),
    (Icons.self_improvement, '专注进阶', '更多陪伴模式与白噪音'),
    (Icons.card_giftcard, '每月礼物 🐾', '每月领取专属${AppCurrency.name}礼包'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBarHelper.build('🐾 知意喵会员', context),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildHeroCard(),
          const SizedBox(height: 20),
          const Center(
            child: Text('专属权益',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          ),
          const SizedBox(height: 12),
          ..._benefits.map((b) => _buildBenefitTile(b.$1, b.$2, b.$3)),
          const SizedBox(height: 20),
          const Center(
            child: Text('选择方案',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          ),
          const SizedBox(height: 12),
          ..._plans.map((p) => _buildPlanCard(p, context)),
          const SizedBox(height: 12),
          const Center(child: PawTrail(count: 3, size: 10)),
          const SizedBox(height: 6),
          const Text('注：本页面为作品演示，暂未接入真实支付。',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  Widget _buildHeroCard() {
    return GradientCard(
      gradient: AppColors.warmGradient,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: double.infinity,
            child: Column(
              children: [
                KittenFace(
                  size: 88,
                  background: Colors.white.withOpacity(0.35),
                  mood: 'cuddly',
                ),
                const SizedBox(height: 10),
                const Text('🐱 成为知意喵会员',
                    style: TextStyle(
                        fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                const SizedBox(height: 6),
                const Text('小猫已为你备好温柔陪伴，让温暖更进一步 🐾',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const Positioned(
            right: -6,
            bottom: -12,
            child: PawPrint(size: 76, color: AppColors.accent, opacity: 0.25),
          ),
        ],
      ),
    );
  }

  Widget _buildBenefitTile(IconData icon, String title, String desc) {
    return CatCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      color: AppColors.surface,
      earColor: AppColors.accent.withOpacity(0.4),
      showEars: true,
      radius: 14,
      child: Row(
        children: [
          Stack(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                    color: AppColors.accent.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: AppColors.accent, size: 20),
              ),
              const Positioned(
                right: -2,
                bottom: -2,
                child: PawPrint(size: 10, color: AppColors.accent, opacity: 0.65),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(desc, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const Icon(Icons.check_circle, color: AppColors.success, size: 20),
        ],
      ),
    );
  }

  Widget _buildPlanCard(_Plan plan, BuildContext context) {
    final bool recommended = plan.badge != null;
    final int index = _plans.indexOf(plan);
    final Color furColor = const [
      Color(0xFFFFE0B2), // 奶油
      Color(0xFFFFA726), // 橘
      Color(0xFFFFFFFF), // 白
    ][index];
    final int fishCount = const [30, 100, 300][index];
    final String badgeText = plan.badge == '荐' ? '🐱 推荐' : '🐾 ${plan.badge ?? ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Stack(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: recommended ? AppColors.primary : Colors.transparent, width: 2),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    gradient: AppColors.goldGradient,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: KittenFace(
                    size: 44,
                    furColor: furColor,
                    background: Colors.white.withOpacity(0.3),
                  ),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plan.name,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(plan.days,
                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  ],
                ),
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(plan.price,
                            style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: AppColors.gold)),
                        Text(plan.period,
                            style: const TextStyle(
                                fontSize: 11, color: AppColors.textSecondary)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text('送小猫小鱼干 ×$fishCount',
                        style: const TextStyle(fontSize: 10, color: AppColors.accent)),
                  ],
                ),
              ],
            ),
          ),
          const Positioned(
            left: 8,
            bottom: 4,
            child: PawPrint(size: 14, color: AppColors.accent, opacity: 0.3),
          ),
          if (recommended)
            Positioned(
              right: 12,
              top: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(badgeText,
                    style: const TextStyle(color: Colors.white, fontSize: 10)),
              ),
            ),
        ],
      ),
    );
  }
}

class _Plan {
  final String name;
  final String price;
  final String period;
  final String days;
  final String? badge;

  const _Plan({
    required this.name,
    required this.price,
    required this.period,
    required this.days,
    this.badge,
  });
}
