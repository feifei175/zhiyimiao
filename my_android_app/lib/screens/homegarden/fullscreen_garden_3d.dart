import 'package:flutter/material.dart';

import '../friends/models/friend_model.dart';
import '../../widgets/season_window.dart';

/// 家园四季窗大图模式。保留原类名以兼容既有调用。
class FullscreenGarden3D extends StatefulWidget {
  final String gardenTheme;
  final List<Friend> visitingFriends;
  final int seasonIndex;
  final ValueChanged<int>? onSeasonChanged;

  const FullscreenGarden3D({
    Key? key,
    required this.gardenTheme,
    required this.visitingFriends,
    this.seasonIndex = 0,
    this.onSeasonChanged,
  }) : super(key: key);

  @override
  _FullscreenGarden3DState createState() => _FullscreenGarden3DState();
}

class _FullscreenGarden3DState extends State<FullscreenGarden3D> {
  String _catMood = '开心';
  bool _showHud = true;
  late int _seasonIndex;

  static const _moods = ['开心', '困倦', '玩耍', '撒娇'];

  @override
  void initState() {
    super.initState();
    _seasonIndex = widget.seasonIndex;
  }

  void _changeSeason(int index) {
    setState(() => _seasonIndex = index);
    widget.onSeasonChanged?.call(index);
  }

  @override
  Widget build(BuildContext context) {
    final season = kSeasons[_seasonIndex];

    return Scaffold(
      backgroundColor: const Color(0xFFF1F8EE),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 四季窗场景铺满，点击切换猫咪心情
          Positioned.fill(
            child: SizedBox.expand(
              child: GestureDetector(
                onTap: () {
                  final next =
                      _moods[(_moods.indexOf(_catMood) + 1) % _moods.length];
                  setState(() => _catMood = next);
                },
                child: SeasonWindow(
                  seasonIndex: _seasonIndex,
                  catMood: _catMood,
                  catSize: 150,
                  catBottom: 130,
                ),
              ),
            ),
          ),

          // 顶部信息栏
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: _showHud
                  ? Row(
                      children: [
                        _roundButton(
                          icon: Icons.arrow_back_ios_new,
                          onTap: () => Navigator.pop(context),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 9),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.88),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Text(
                                  '${season.name}日风景窗',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF33584A),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  season.poem,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Color(0xFF6B8A7C),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: _roundButton(
                        icon: Icons.visibility,
                        onTap: () => setState(() => _showHud = true),
                      ),
                    ),
            ),
            ),
          ),

          // 底部：四季切换 + 提示
          if (_showHud)
            Positioned(
              left: 0,
              right: 0,
              bottom: 22,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 四季切换胶囊
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: List.generate(kSeasons.length, (index) {
                        final s = kSeasons[index];
                        final selected = index == _seasonIndex;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => _changeSeason(index),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: selected
                                    ? s.accent.withValues(alpha: 0.18)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(17),
                              ),
                              child: Text(
                                s.name,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: selected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: selected
                                      ? s.accent
                                      : const Color(0xFF9AAFA4),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 提示条（点它隐藏 HUD）
                  GestureDetector(
                    onTap: () => setState(() => _showHud = false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Text(
                        '点画面逗逗小猫 · 当前心情「$_catMood」',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF6B8A7C),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _roundButton({required IconData icon, required VoidCallback onTap}) {
    return Material(
      color: Colors.white.withValues(alpha: 0.9),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, size: 18, color: const Color(0xFF4E7A5E)),
        ),
      ),
    );
  }
}
