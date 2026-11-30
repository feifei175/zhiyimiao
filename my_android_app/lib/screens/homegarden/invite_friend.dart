import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../friends/models/friend_model.dart';

class InviteFriendScreen extends StatefulWidget {
  final Function(Friend) onInvite;

  const InviteFriendScreen({Key? key, required this.onInvite}) : super(key: key);

  @override
  State<InviteFriendScreen> createState() => _InviteFriendScreenState();
}

class _InviteFriendScreenState extends State<InviteFriendScreen> {
  final List<Friend> _friends = [
    Friend(
      id: 1,
      name: '阳光的小猫',
      avatar: '😺',
      status: '可以邀请到家园',
      lastActive: DateTime.now(),
      isOnline: true,
      isInvitedToGarden: false,
    ),
    Friend(
      id: 2,
      name: '温暖陪伴者',
      avatar: '😊',
      status: '正在线',
      lastActive: DateTime.now(),
      isOnline: true,
      isInvitedToGarden: true,
    ),
    Friend(
      id: 3,
      name: '勇敢的心',
      avatar: '💪',
      status: '不在线',
      lastActive: DateTime.now().subtract(Duration(hours: 2)),
      isOnline: false,
      isInvitedToGarden: false,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '邀请好友',
          style: TextStyle(
            color: AppColors.macaronPurple, // 马卡龙紫色文字
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: AppColors.lavenderPale, // 淡紫色背景
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.macaronPurple),
      ),
      body: Container(
        color: AppColors.lavenderPale, // 淡紫色背景
        child: ListView(
          children: [
            // 邀请说明卡片
            Container(
              margin: EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.lavenderMist, // 淡粉色
                    AppColors.lavenderPale, // 淡紫色
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.macaronPurple.withOpacity(0.1),
                    blurRadius: 15,
                    offset: Offset(0, 6),
                  ),
                ],
                border: Border.all(
                  color: Color(0xFFE8E7FF), // 淡紫色边框
                  width: 1,
                ),
              ),
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: AppColors.pinkCoral.withOpacity(0.1), // 淡粉色
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.pinkCoral.withOpacity(0.3),
                          width: 2,
                        ),
                      ),
                      child: Icon(
                        Icons.home,
                        color: AppColors.macaronPurple, // 紫色图标
                        size: 30,
                      ),
                    ),
                    SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '邀请好友到家园',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.macaronPurple, // 紫色文字
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            '邀请好友到您的家园一起玩耍（当前为演示数据，不会发送真实请求或增加亲密度）',
                            style: TextStyle(
                              color: AppColors.lavenderText, // 淡紫色文字
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            // 好友列表
            Container(
              margin: EdgeInsets.symmetric(horizontal: 16),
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
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.macaronPurple.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Text(
                            '可邀请的好友',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.macaronPurple,
                            ),
                          ),
                        ),
                        SizedBox(width: 8),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.pinkCoral.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${_friends.where((f) => !f.isInvitedToGarden && f.isOnline).length}位可邀请',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.pinkCoral,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16),
                    ..._friends.map((friend) {
                      return _buildFriendItem(friend);
                    }).toList(),
                  ],
                ),
              ),
            ),
            SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildFriendItem(Friend friend) {
    return Container(
      margin: EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Color(0xFFFDFCFF), // 非常淡的紫色背景
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Color(0xFFF1F0FF), // 淡紫色边框
          width: 1,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Row(
          children: [
            // 头像
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: friend.isOnline
                      ? [
                          AppColors.pinkSoft, // 粉色
                          Color(0xFFA29BFE), // 紫色
                        ]
                      : [
                          AppColors.grayLight, // 灰色
                          AppColors.grayDark, // 深灰色
                        ],
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  friend.avatar,
                  style: TextStyle(fontSize: 24),
                ),
              ),
            ),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    friend.name,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF4A4A4A),
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    friend.status,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.lavenderText, // 淡紫色
                    ),
                  ),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: friend.isOnline
                              ? AppColors.greenPale.withOpacity(0.5) // 淡绿色
                              : Color(0xFFF5F5F5).withOpacity(0.5), // 淡灰色
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: friend.isOnline
                                ? AppColors.greenAccent.withOpacity(0.3)
                                : AppColors.grayOnline.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              friend.isOnline ? Icons.wifi : Icons.wifi_off,
                              size: 10,
                              color: friend.isOnline
                                  ? AppColors.greenAccent
                                  : AppColors.grayOnline,
                            ),
                            SizedBox(width: 4),
                            Text(
                              friend.isOnline ? '在线' : '离线',
                              style: TextStyle(
                                fontSize: 10,
                                color: friend.isOnline
                                    ? AppColors.greenAccent
                                    : AppColors.grayOnline,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 8),
                      if (friend.isInvitedToGarden)
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.orangePale.withOpacity(0.5), // 淡橙色
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.orangeAccent.withOpacity(0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_circle,
                                size: 10,
                                color: AppColors.orangeAccent,
                              ),
                              SizedBox(width: 4),
                              Text(
                                '已邀请',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppColors.orangeAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(width: 12),
            // 邀请按钮
            Container(
              decoration: BoxDecoration(
                gradient: friend.isInvitedToGarden || !friend.isOnline
                    ? LinearGradient(
                        colors: [
                          AppColors.grayLight,
                          AppColors.grayDark,
                        ],
                      )
                    : LinearGradient(
                        colors: [
                          AppColors.pinkSoft, // 粉色
                          AppColors.macaronPurple, // 紫色
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  if (!friend.isInvitedToGarden && friend.isOnline)
                    BoxShadow(
                      color: AppColors.macaronPurple.withOpacity(0.3),
                      blurRadius: 8,
                      offset: Offset(0, 4),
                    ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: friend.isInvitedToGarden || !friend.isOnline
                      ? null
                      : () => _inviteFriend(friend),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: friend.isInvitedToGarden ? 16 : 20,
                      vertical: 10,
                    ),
                    child: Text(
                      friend.isInvitedToGarden ? '已邀请' : '邀请',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _inviteFriend(Friend friend) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.lavenderMist,
                AppColors.lavenderPale,
              ],
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.pinkCoral,
                        AppColors.macaronPurple,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.macaronPurple.withOpacity(0.3),
                        blurRadius: 12,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.home,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
                SizedBox(height: 20),
                Text(
                  '邀请${friend.name}',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.macaronPurple,
                  ),
                ),
                SizedBox(height: 12),
                Text(
                  '确定邀请${friend.name}到您的家园吗？',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF666666),
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  '演示邀请：仅在本次会话中显示，不会真正通知对方',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.lavenderText,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.lavenderMist,
                              AppColors.lavenderPale,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: AppColors.macaronPurple.withOpacity(0.3),
                          ),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap: () => Navigator.pop(context),
                            child: Container(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Center(
                                child: Text(
                                  '取消',
                                  style: TextStyle(
                                    color: AppColors.macaronPurple,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 16),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.pinkCoral,
                              AppColors.macaronPurple,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.macaronPurple.withOpacity(0.3),
                              blurRadius: 8,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap: () {
                              Navigator.pop(context);
                              _sendInvitation(friend);
                            },
                            child: Container(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Center(
                                child: Text(
                                  '发送邀请',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _sendInvitation(Friend friend) {
    widget.onInvite(friend);
    
    setState(() {
      friend.isInvitedToGarden = true;
    });
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '已向${friend.name}发送家园邀请（演示：仅本次会话有效）',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: AppColors.macaronPurple,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}