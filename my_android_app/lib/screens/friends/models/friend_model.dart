// C:\Users\35655\my_android_app\lib\screens\friends\models\friend_model.dart
// ID 约定：id 为好友系统内部 friend_users.id（int），userId 为主系统 auth_user_id（int）。
// 所有 ID 统一为 int，与后端 schema 保持一致，避免 String/int 混用导致解析失败。
int _asInt(dynamic value) =>
    value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

class Friend {
  int id;
  String name;
  String avatar;
  String status;
  int friendshipLevel;
  int likesReceived;
  bool isOnline;
  DateTime lastActive;
  bool isInvitedToGarden;
  
  // 新增字段
  int? userId; // 后端返回的 user_id
  int? friendshipPoints; // 亲密度点数
  int? friendshipLevelInt; // 整数亲密度等级
  String? note; // 好友备注
  DateTime? createdAt; // 创建时间
  
  Friend({
    required this.id,
    required this.name,
    required this.avatar,
    required this.status,
    this.friendshipLevel = 1,
    this.likesReceived = 0,
    this.isOnline = false,
    required this.lastActive,
    this.isInvitedToGarden = false,
    // 新增参数
    this.userId,
    this.friendshipPoints = 0,
    this.friendshipLevelInt,
    this.note,
    this.createdAt,
  });

  // 从JSON创建实例
  factory Friend.fromJson(Map<String, dynamic> json) {
    return Friend(
      id: _asInt(json['id']),
      userId: _asInt(json['user_id']),
      name: json['name'] ?? json['username'] ?? '',
      avatar: json['avatar'] ?? '👤',
      status: json['status'] ?? '',
      friendshipLevel: json['friendship_level'] ?? json['level'] ?? 1,
      friendshipPoints: json['friendship_points'] ?? 0,
      likesReceived: json['likes_received'] ?? 0,
      isOnline: json['is_online'] ?? false,
      lastActive: DateTime.parse(json['last_active'] ?? DateTime.now().toIso8601String()),
      isInvitedToGarden: json['is_invited_to_garden'] ?? false,
      note: json['note'],
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at']) : DateTime.now(),
    );
  }

  // 转换为JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId ?? id,
      'name': name,
      'avatar': avatar,
      'status': status,
      'friendship_level': friendshipLevel,
      'friendship_points': friendshipPoints,
      'likes_received': likesReceived,
      'is_online': isOnline,
      'last_active': lastActive.toIso8601String(),
      'is_invited_to_garden': isInvitedToGarden,
      'note': note,
      'created_at': createdAt?.toIso8601String(),
    };
  }

  // 获取整数亲密度等级
  int get levelInt => friendshipLevelInt ?? friendshipLevel;

  // 获取真实亲密度点数
  int get points => friendshipPoints ?? (friendshipLevel * 100);

  @override
  String toString() {
    return 'Friend{id: $id, name: $name, level: $friendshipLevel}';
  }
}

class FriendRequest {
  int id;
  int fromUserId;
  String fromUserName;
  String fromUserAvatar;
  String message;
  DateTime requestTime;
  
  // 新增字段
  String? status; // 申请状态：pending, accepted, rejected
  DateTime? processedAt; // 处理时间
  
  FriendRequest({
    required this.id,
    required this.fromUserId,
    required this.fromUserName,
    required this.fromUserAvatar,
    required this.message,
    required this.requestTime,
    // 新增参数
    this.status = 'pending',
    this.processedAt,
  });

  // 从JSON创建实例
  factory FriendRequest.fromJson(Map<String, dynamic> json) {
    return FriendRequest(
      id: _asInt(json['id']),
      fromUserId: _asInt(json['from_user_id']),
      fromUserName: json['from_user_name'] ?? '',
      fromUserAvatar: json['from_user_avatar'] ?? '👤',
      message: json['message'] ?? '',
      status: json['status'] ?? 'pending',
      requestTime: DateTime.parse(json['request_time'] ?? DateTime.now().toIso8601String()),
      processedAt: json['processed_at'] != null ? DateTime.parse(json['processed_at']) : null,
    );
  }

  // 转换为JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'from_user_id': fromUserId,
      'from_user_name': fromUserName,
      'from_user_avatar': fromUserAvatar,
      'message': message,
      'status': status,
      'request_time': requestTime.toIso8601String(),
      'processed_at': processedAt?.toIso8601String(),
    };
  }

  // 判断状态的方法
  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isRejected => status == 'rejected';
}

class FriendInteraction {
  int id;
  int friendId;
  String type; // 'like', 'invite', 'cat_interaction', 'message'
  DateTime time;
  
  // 新增字段
  String? friendName;
  String? friendAvatar;
  String? subtype; // 子类型，如 'normal', 'super'
  String? description; // 互动描述
  String? direction; // sent or received
  int? friendshipPoints; // 获得的亲密度点数
  
  FriendInteraction({
    required this.id,
    required this.friendId,
    required this.type,
    required this.time,
    // 新增参数
    this.friendName,
    this.friendAvatar,
    this.subtype,
    this.description,
    this.direction = 'sent',
    this.friendshipPoints = 0,
  });

  // 从JSON创建实例
  factory FriendInteraction.fromJson(Map<String, dynamic> json) {
    return FriendInteraction(
      id: _asInt(json['id']),
      friendId: _asInt(json['friend_id']),
      friendName: json['friend_name'],
      friendAvatar: json['friend_avatar'],
      type: json['type'] ?? '',
      subtype: json['subtype'],
      description: json['description'],
      direction: json['direction'] ?? 'sent',
      friendshipPoints: json['friendship_points'] ?? 0,
      time: DateTime.parse(json['created_at'] ?? DateTime.now().toIso8601String()),
    );
  }

  // 转换为JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'friend_id': friendId,
      'friend_name': friendName,
      'friend_avatar': friendAvatar,
      'type': type,
      'subtype': subtype,
      'description': description,
      'direction': direction,
      'friendship_points': friendshipPoints,
      'created_at': time.toIso8601String(),
    };
  }

  // 获取图标
  String get icon {
    switch (type) {
      case 'like':
        return '❤️';
      case 'cat_interaction':
        return '😺';
      case 'message':
        return '💬';
      default:
        return '👍';
    }
  }

  // 获取默认描述
  String get defaultDescription {
    switch (type) {
      case 'like':
        return direction == 'sent' ? '你点赞了' : '给你点赞了';
      case 'cat_interaction':
        return direction == 'sent' ? '你和猫咪互动了' : '和猫咪互动了';
      case 'message':
        return direction == 'sent' ? '你发送了消息' : '发送了消息给你';
      default:
        return '进行了互动';
    }
  }
}

// ============== 新增辅助模型类 ==============

// 搜索用户结果
class SearchUser {
  int id;
  int authUserId;
  String username;
  String? avatar;
  String status;
  int level;
  DateTime lastActive;
  bool isFriend;
  
  SearchUser({
    required this.id,
    required this.authUserId,
    required this.username,
    this.avatar,
    required this.status,
    required this.level,
    required this.lastActive,
    this.isFriend = false,
  });

  factory SearchUser.fromJson(Map<String, dynamic> json) {
    return SearchUser(
      id: json['id'] ?? 0,
      authUserId: json['auth_user_id'] ?? 0,
      username: json['username'] ?? '',
      avatar: json['avatar'],
      status: json['status'] ?? '',
      level: json['level'] ?? 1,
      lastActive: DateTime.parse(json['last_active'] ?? DateTime.now().toIso8601String()),
      isFriend: json['is_friend'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'auth_user_id': authUserId,
      'username': username,
      'avatar': avatar,
      'status': status,
      'level': level,
      'last_active': lastActive.toIso8601String(),
      'is_friend': isFriend,
    };
  }

  // 转换为Friend对象
  Friend toFriend() {
    return Friend(
      id: id,
      userId: authUserId,
      name: username,
      avatar: avatar ?? '👤',
      status: status,
      friendshipLevel: level,
      isOnline: DateTime.now().difference(lastActive).inMinutes < 5,
      lastActive: lastActive,
      isInvitedToGarden: false,
    );
  }
}

// 今日统计
class TodayStats {
  String date;
  int totalInteractions;
  int likesSent;
  int likesReceived;
  int messagesSent;
  int messagesReceived;
  int catInteractionsSent;
  int catInteractionsReceived;
  int friendshipPointsEarned;
  
  TodayStats({
    required this.date,
    this.totalInteractions = 0,
    this.likesSent = 0,
    this.likesReceived = 0,
    this.messagesSent = 0,
    this.messagesReceived = 0,
    this.catInteractionsSent = 0,
    this.catInteractionsReceived = 0,
    this.friendshipPointsEarned = 0,
  });

  factory TodayStats.fromJson(Map<String, dynamic> json) {
    return TodayStats(
      date: json['date'] ?? DateTime.now().toIso8601String(),
      totalInteractions: json['total_interactions'] ?? 0,
      likesSent: json['likes_sent'] ?? 0,
      likesReceived: json['likes_received'] ?? 0,
      messagesSent: json['messages_sent'] ?? 0,
      messagesReceived: json['messages_received'] ?? 0,
      catInteractionsSent: json['cat_interactions_sent'] ?? 0,
      catInteractionsReceived: json['cat_interactions_received'] ?? 0,
      friendshipPointsEarned: json['friendship_points_earned'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'date': date,
      'total_interactions': totalInteractions,
      'likes_sent': likesSent,
      'likes_received': likesReceived,
      'messages_sent': messagesSent,
      'messages_received': messagesReceived,
      'cat_interactions_sent': catInteractionsSent,
      'cat_interactions_received': catInteractionsReceived,
      'friendship_points_earned': friendshipPointsEarned,
    };
  }
}

// 好友推荐
class FriendRecommendation {
  int userId;
  int authUserId;
  String username;
  String? avatar;
  String status;
  String reason;
  int mutualFriendsCount;
  
  FriendRecommendation({
    required this.userId,
    required this.authUserId,
    required this.username,
    this.avatar,
    required this.status,
    required this.reason,
    this.mutualFriendsCount = 0,
  });

  factory FriendRecommendation.fromJson(Map<String, dynamic> json) {
    return FriendRecommendation(
      userId: json['user_id'] ?? 0,
      authUserId: json['auth_user_id'] ?? 0,
      username: json['username'] ?? '',
      avatar: json['avatar'],
      status: json['status'] ?? '',
      reason: json['reason'] ?? '',
      mutualFriendsCount: json['mutual_friends_count'] ?? 0,
    );
  }

  Friend toFriend() {
    return Friend(
      id: userId,
      userId: authUserId,
      name: username,
      avatar: avatar ?? '👤',
      status: status,
      friendshipLevel: 1,
      isOnline: false,
      lastActive: DateTime.now(),
      isInvitedToGarden: false,
    );
  }
}

// 在线状态
class OnlineStatus {
  int friendId;
  bool isOnline;
  DateTime lastActive;
  String? currentActivity;
  
  OnlineStatus({
    required this.friendId,
    required this.isOnline,
    required this.lastActive,
    this.currentActivity,
  });

  factory OnlineStatus.fromJson(Map<String, dynamic> json) {
    return OnlineStatus(
      friendId: json['friend_id'] ?? 0,
      isOnline: json['is_online'] ?? false,
      lastActive: DateTime.parse(json['last_active'] ?? DateTime.now().toIso8601String()),
      currentActivity: json['current_activity'],
    );
  }
}

// 好友详情扩展
class FriendDetail {
  Friend friend;
  Map<String, dynamic> friendshipDetail;
  List<Map<String, dynamic>> recentInteractions;
  Map<String, dynamic> stats;
  
  FriendDetail({
    required this.friend,
    required this.friendshipDetail,
    required this.recentInteractions,
    required this.stats,
  });

  factory FriendDetail.fromJson(Map<String, dynamic> json) {
    return FriendDetail(
      friend: Friend.fromJson(json),
      friendshipDetail: json['friendship_detail'] ?? {},
      recentInteractions: List<Map<String, dynamic>>.from(json['recent_interactions'] ?? []),
      stats: json['stats'] ?? {},
    );
  }
}