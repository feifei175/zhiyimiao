import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../friends/models/friend_model.dart';
import 'invite_friend.dart';
import 'fullscreen_garden_3d.dart';
import '../../widgets/season_window.dart';

class HomegardenScreen extends StatefulWidget {
  final Friend? invitedFriend;

  const HomegardenScreen({Key? key, this.invitedFriend}) : super(key: key);

  @override
  State<HomegardenScreen> createState() => _HomegardenScreenState();
}

class _HomegardenScreenState extends State<HomegardenScreen> {
  String _gardenTheme = '温馨小屋';
  int _seasonIndex = 0;  // 当前季节：0春 1夏 2秋 3冬
  List<Friend> _visitingFriends = [];
  
  @override
  void initState() {
    super.initState();
    
    // 如果有邀请的好友，添加到访客列表
    if (widget.invitedFriend != null) {
      _visitingFriends.add(widget.invitedFriend!);
    }
    
    // 演示用模拟访客：不是从服务端拉取的真实在线好友，界面已标注为演示数据
    _visitingFriends.addAll([
      Friend(
        id: 2,
        name: '温暖陪伴者',
        avatar: '😊',
        status: '在花园玩耍',
        lastActive: DateTime.now(),
        isOnline: true,
        isInvitedToGarden: true,
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '我的家园',
          style: TextStyle(
            color: AppColors.forestDeep, // 浅蓝色文字
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.white, // 白色背景
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.forestDeep),
        actions: [
          IconButton(
            icon: Icon(Icons.group_add, color: AppColors.forestDeep),
            onPressed: _inviteMoreFriends,
          ),
        ],
      ),
      body: Container(
        color: Color(0xFFF4F9F3), // 非常浅的蓝色背景
        child: SingleChildScrollView(
          child: Column(
            children: [
              // 家园主题标题
              Container(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: AppColors.greenMist, // 浅蓝色
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0xFF9FCBA9).withOpacity(0.2),
                            blurRadius: 15,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.home,
                        size: 40,
                        color: AppColors.primary, // 中等蓝色
                      ),
                    ),
                    SizedBox(height: 16),
                    Text(
                      _gardenTheme,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: AppColors.forestDeep, // 浅蓝色文字
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      '欢迎来到你的温馨小窝',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.sage, // 灰色文字
                      ),
                    ),
                  ],
                ),
              ),
              
              // 2D 家园主展示区
              Container(
                height: 300,
                margin: EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0xFF9FD39A).withOpacity(0.18),
                      blurRadius: 22,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: SeasonWindow(
                        seasonIndex: _seasonIndex,
                        catSize: 105,
                      ),
                    ),
                    // 季节诗句标签
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.88),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          kSeasons[_seasonIndex].poem,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.forest,
                          ),
                        ),
                      ),
                    ),
                    // 全屏按钮
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: Material(
                        color: Colors.white.withOpacity(0.92),
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => FullscreenGarden3D(
                                  gardenTheme: _gardenTheme,
                                  visitingFriends: _visitingFriends,
                                  seasonIndex: _seasonIndex,
                                  onSeasonChanged: (index) {
                                    setState(() => _seasonIndex = index);
                                  },
                                ),
                              ),
                            );
                          },
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 7),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.fullscreen,
                                  size: 16,
                                  color: AppColors.forest,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  '全屏看看',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.forest,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
              SizedBox(height: 16),

              // 四季切换栏
              Container(
                margin: EdgeInsets.symmetric(horizontal: 20),
                padding: EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: List.generate(kSeasons.length, (index) {
                    final season = kSeasons[index];
                    final selected = index == _seasonIndex;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _seasonIndex = index),
                        child: AnimatedContainer(
                          duration: Duration(milliseconds: 250),
                          padding: EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: selected
                                ? season.accent.withOpacity(0.16)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: [
                              Text(
                                season.name,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: selected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: selected
                                      ? season.accent
                                      : Color(0xFF9AAFA4),
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                ['花开', '荷塘', '菊黄', '雪梅'][index],
                                style: TextStyle(
                                  fontSize: 10,
                                  color: selected
                                      ? season.accent
                                      : AppColors.sagePale,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),

              SizedBox(height: 24),
              
              // 访客信息卡片
              Container(
                margin: EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 15,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '当前访客（演示）',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: AppColors.forestDeep,
                              ),
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              child: Text(
                                '${_visitingFriends.length}人（演示）',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 16),
                      if (_visitingFriends.isEmpty)
                        Center(
                          child: Column(
                            children: [
                              Icon(
                                Icons.group_off,
                                color: AppColors.sagePale,
                                size: 40,
                              ),
                              SizedBox(height: 8),
                              Text(
                                '暂无访客，快去邀请好友吧',
                                style: TextStyle(
                                  color: AppColors.sage,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: _visitingFriends.map((friend) {
                            return Container(
                              decoration: BoxDecoration(
                                color: Color(0xFFF2F8F0),
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(
                                  color: Color(0xFFEDF6EC),
                                ),
                              ),
                              child: Padding(
                                padding: EdgeInsets.all(8),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircleAvatar(
                                      radius: 14,
                                      backgroundColor: AppColors.greenMist,
                                      child: Text(
                                        friend.avatar,
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      friend.name,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.forestDeep,
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: () => _removeVisitor(friend),
                                      child: Icon(
                                        Icons.close,
                                        size: 14,
                                        color: AppColors.sagePale,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '访客为演示数据，互动与亲密度暂未接入真实服务',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.sage,
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.refresh, size: 18, color: AppColors.primary),
                            onPressed: _refreshVisitors,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              
              SizedBox(height: 20),
              
              // 互动功能区
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.greenPale,
                              Color(0xFFC8E6C9),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.greenAccent.withOpacity(0.1),
                              blurRadius: 10,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap: _feedCat,
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.pets, color: AppColors.greenAccent),
                                  SizedBox(width: 8),
                                  Text(
                                    '喂食猫咪',
                                    style: TextStyle(
                                      color: AppColors.greenAccent,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.greenMist,
                              Color(0xFFCFE7D3),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withOpacity(0.1),
                              blurRadius: 10,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap: _takePhoto,
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.photo_camera, color: AppColors.primary),
                                  SizedBox(width: 8),
                                  Text(
                                    '拍照留念',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
              SizedBox(height: 20),
              
              // 家园统计卡片
              Container(
                margin: EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 15,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildGardenStat('访客（演示）', '${_visitingFriends.length}', Icons.group, AppColors.greenAccent),
                      _buildGardenStat('亲密度（演示）', '+5', Icons.favorite, AppColors.danger),
                      _buildGardenStat('等级（演示）', '2', Icons.star, AppColors.gold),
                    ],
                  ),
                ),
              ),
              
              SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGardenStat(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Icon(
              icon,
              color: color,
              size: 24,
            ),
          ),
        ),
        SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: AppColors.sage,
          ),
        ),
      ],
    );
  }

  void _inviteMoreFriends() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => InviteFriendScreen(
          onInvite: (friend) {
            setState(() {
              _visitingFriends.add(friend);
            });
          },
        ),
      ),
    );
  }

  void _refreshVisitors() {
    setState(() {
      // 模拟刷新访客列表
      _visitingFriends.shuffle();
    });
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('访客列表已更新（演示数据）'),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  void _removeVisitor(Friend friend) {
    setState(() {
      _visitingFriends.remove(friend);
    });
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${friend.name}已从演示访客列表移除'),
        backgroundColor: AppColors.sage,
      ),
    );
  }

  void _feedCat() {
    // 喂食尚未接入后端状态，明确标注为演示互动，避免让用户误以为有真实状态变化。
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('演示互动：猫咪开心地蹭了蹭你（喂食状态暂未接入）'),
        backgroundColor: AppColors.greenAccent,
      ),
    );
  }

  void _takePhoto() {
    // 未真正截图/写相册，不再谎报"已保存到相册"。
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('拍照功能开发中，暂时无法保存到相册'),
        backgroundColor: AppColors.primary,
      ),
    );
  }
}