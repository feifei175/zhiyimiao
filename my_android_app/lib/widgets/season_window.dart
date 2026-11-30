import 'package:flutter/material.dart';

import 'cute_cat.dart';

/// 四季风景窗场景数据
class SeasonInfo {
  final String key;
  final String name;
  final String poem;
  final String image;
  final Color accent;

  const SeasonInfo({
    required this.key,
    required this.name,
    required this.poem,
    required this.image,
    required this.accent,
  });
}

const List<SeasonInfo> kSeasons = [
  SeasonInfo(
    key: 'spring',
    name: '春',
    poem: '桃之夭夭，灼灼其华',
    image: 'assets/images/season/window_spring.png',
    accent: Color(0xFFF49FB1),
  ),
  SeasonInfo(
    key: 'summer',
    name: '夏',
    poem: '接天莲叶无穷碧',
    image: 'assets/images/season/window_summer.png',
    accent: Color(0xFF6FB7A8),
  ),
  SeasonInfo(
    key: 'autumn',
    name: '秋',
    poem: '采菊东篱下，悠然见南山',
    image: 'assets/images/season/window_autumn.png',
    accent: Color(0xFFE89B4C),
  ),
  SeasonInfo(
    key: 'winter',
    name: '冬',
    poem: '墙角数枝梅，凌寒独自开',
    image: 'assets/images/season/window_winter.png',
    accent: Color(0xFF90A8C4),
  ),
];

/// 四季风景窗：窗棂插画背景 + 窗台上的猫咪。
/// 点击画面切换猫咪心情；背景图随季节淡入淡出。
class SeasonWindow extends StatefulWidget {
  final int seasonIndex;
  final String catMood;
  final bool showCat;
  final VoidCallback? onCatTap;
  final double catSize;
  final double catBottom;

  const SeasonWindow({
    Key? key,
    this.seasonIndex = 0,
    this.catMood = '开心',
    this.showCat = true,
    this.onCatTap,
    this.catSize = 110,
    this.catBottom = 12,
  }) : super(key: key);

  @override
  State<SeasonWindow> createState() => _SeasonWindowState();
}

class _SeasonWindowState extends State<SeasonWindow> {
  int _displayedSeason = 0;

  @override
  void initState() {
    super.initState();
    _displayedSeason = widget.seasonIndex;
  }

  @override
  void didUpdateWidget(covariant SeasonWindow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seasonIndex != widget.seasonIndex) {
      setState(() => _displayedSeason = widget.seasonIndex);
    }
  }

  @override
  Widget build(BuildContext context) {
    final season = kSeasons[_displayedSeason.clamp(0, kSeasons.length - 1)];

    return Stack(
      fit: StackFit.expand,
      children: [
        // 背景插画，季节切换时交叉淡入（SizedBox.expand 强制图片铺满）
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            child: SizedBox.expand(
              child: Image.asset(
                season.image,
                key: ValueKey<String>(season.key),
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),
            ),
          ),
        ),
        // 窗台上的猫咪：位于画面下方中央
        if (widget.showCat)
          Positioned(
            left: 0,
            right: 0,
            bottom: widget.catBottom,
            child: GestureDetector(
              onTap: widget.onCatTap,
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                height: widget.catSize + 30,
                child: Center(
                  child: CuteCatAvatar(
                    size: widget.catSize,
                    mood: widget.catMood,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
