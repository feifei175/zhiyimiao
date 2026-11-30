# D:\auth_backend\friend\crud.py
from sqlalchemy.orm import Session, joinedload
from sqlalchemy import func, desc, asc, and_, or_
from typing import List, Optional, Dict, Any, Tuple
from datetime import datetime, timedelta
import math
import json

from . import models, schemas

# ============== 工具函数 ==============
def convert_to_response_model(db_obj, response_model_class, **extra_fields):
    """将SQLAlchemy对象转换为Pydantic响应模型"""
    if db_obj is None:
        return None
    
    # 提取数据库对象的字段
    data = {}
    for column in db_obj.__table__.columns:
        if hasattr(db_obj, column.name):
            value = getattr(db_obj, column.name)
            data[column.name] = value
    
    # 添加额外字段
    data.update(extra_fields)
    
    # 创建响应模型实例
    return response_model_class(**data)

def convert_list_to_response(db_objs, response_model_class, **extra_fields):
    """将SQLAlchemy对象列表转换为Pydantic响应模型列表"""
    return [convert_to_response_model(obj, response_model_class, **extra_fields) for obj in db_objs]

# ============== 用户相关 ==============
def get_friend_user(db: Session, user_id: int) -> Optional[schemas.UserResponse]:
    """获取好友用户"""
    user = db.query(models.FriendUser).filter(models.FriendUser.id == user_id).first()
    if user:
        return convert_to_response_model(user, schemas.UserResponse)
    return None

def get_friend_user_by_auth_id(db: Session, auth_user_id: int) -> Optional[schemas.UserResponse]:
    """通过认证ID获取好友用户"""
    user = db.query(models.FriendUser).filter(models.FriendUser.auth_user_id == auth_user_id).first()
    if user:
        return convert_to_response_model(user, schemas.UserResponse)
    return None

def create_friend_user(db: Session, auth_user_id: int, username: str, avatar: str = None) -> schemas.UserResponse:
    """创建好友用户"""
    user = models.FriendUser(
        auth_user_id=auth_user_id,
        username=username,
        avatar=avatar,
        status="今天心情很好~",
        level=1,
        fish_coins=100
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    
    return convert_to_response_model(user, schemas.UserResponse)

def update_user_status(db: Session, user_id: int, status: str) -> schemas.UserResponse:
    """更新用户状态"""
    user = db.query(models.FriendUser).filter(models.FriendUser.id == user_id).first()
    if user:
        user.status = status
        user.last_active = datetime.now()
        db.commit()
        db.refresh(user)
        return convert_to_response_model(user, schemas.UserResponse)
    return None

def update_user_last_active(db: Session, user_id: int) -> None:
    """更新用户最后活跃时间"""
    user = db.query(models.FriendUser).filter(models.FriendUser.id == user_id).first()
    if user:
        user.last_active = datetime.now()
        db.commit()

# ============== 好友关系相关 ==============
def create_friendship(db: Session, user1_id: int, user2_id: int, commit: bool = True) -> models.Friendship:
    """创建好友关系。commit=False 时由调用方统一提交，保证多步操作原子性。"""
    # 创建双向好友关系
    friendship1 = models.Friendship(
        user_id=user1_id,
        friend_id=user2_id,
        friendship_level=1,
        friendship_points=0,
        established_at=datetime.now()
    )
    
    friendship2 = models.Friendship(
        user_id=user2_id,
        friend_id=user1_id,
        friendship_level=1,
        friendship_points=0,
        established_at=datetime.now()
    )
    
    db.add_all([friendship1, friendship2])
    if commit:
        db.commit()
    else:
        db.flush()
    return friendship1

def get_friendships(db: Session, user_id: int, online_only: bool = False) -> List[schemas.FriendResponse]:
    """获取用户的好友列表"""
    query = db.query(models.Friendship).filter(models.Friendship.user_id == user_id)
    
    if online_only:
        # 获取在线好友
        recent_time = datetime.now() - timedelta(minutes=5)
        query = query.join(
            models.FriendUser,
            models.Friendship.friend_id == models.FriendUser.id
        ).filter(models.FriendUser.last_active > recent_time)
    
    friendships = query.all()
    
    # 构建响应数据
    friend_responses = []
    for friendship in friendships:
        friend = db.query(models.FriendUser).filter(models.FriendUser.id == friendship.friend_id).first()
        if friend:
            # 计算在线状态（5分钟内活跃视为在线）
            is_online = (datetime.now() - friend.last_active).total_seconds() < 300
            
            friend_response = schemas.FriendResponse(
                id=friend.id,
                user_id=friend.auth_user_id,
                name=friend.username,
                avatar=friend.avatar or "👤",
                status=friend.status,
                friendship_level=friendship.friendship_level,
                friendship_points=friendship.friendship_points,
                likes_received=friend.likes_received,
                is_online=is_online,
                last_active=friend.last_active,
                is_invited_to_garden=False,
                created_at=friendship.established_at,
                note=friendship.note
            )
            friend_responses.append(friend_response)
    
    return friend_responses

def get_friendship(db: Session, user_id: int, friend_id: int) -> Optional[models.Friendship]:
    """获取特定好友关系"""
    return db.query(models.Friendship).filter(
        models.Friendship.user_id == user_id,
        models.Friendship.friend_id == friend_id
    ).first()

def delete_friendship(db: Session, user_id: int, friend_id: int) -> bool:
    """删除好友关系（双向删除）"""
    # 删除双向关系
    result1 = db.query(models.Friendship).filter(
        models.Friendship.user_id == user_id,
        models.Friendship.friend_id == friend_id
    ).delete()
    
    result2 = db.query(models.Friendship).filter(
        models.Friendship.user_id == friend_id,
        models.Friendship.friend_id == user_id
    ).delete()
    
    db.commit()
    return result1 > 0 and result2 > 0

def update_friendship_level(db: Session, friendship_id: int, points: int) -> models.Friendship:
    """更新好友亲密度"""
    friendship = db.query(models.Friendship).filter(models.Friendship.id == friendship_id).first()
    if friendship:
        friendship.friendship_points += points
        
        # 每100点升一级
        new_level = friendship.friendship_points // 100 + 1
        old_level = friendship.friendship_level
        friendship.friendship_level = new_level
        
        db.commit()
        db.refresh(friendship)
        
        # 如果升级了，创建通知
        if new_level > old_level:
            create_notification(
                db=db,
                user_id=friendship.user_id,
                notification_type="friendship_level_up",
                title="亲密度升级",
                content=f"与{friendship.friend.username}的亲密度提升到Lv.{new_level}！",
                related_id=friendship.friend_id
            )
    
    return friendship

# ============== 好友申请相关 ==============
def create_friend_request(db: Session, from_user_id: int, to_user_id: int, message: str = "") -> models.FriendRequest:
    """创建好友申请"""
    # 检查是否已经是好友
    existing_friendship = get_friendship(db, from_user_id, to_user_id)
    if existing_friendship:
        raise ValueError("已经是好友关系")
    
    # 检查是否已有未处理的申请
    existing_request = db.query(models.FriendRequest).filter(
        models.FriendRequest.from_user_id == from_user_id,
        models.FriendRequest.to_user_id == to_user_id,
        models.FriendRequest.status == "pending"
    ).first()
    
    if existing_request:
        raise ValueError("已发送过好友申请")
    
    # 创建申请
    request = models.FriendRequest(
        from_user_id=from_user_id,
        to_user_id=to_user_id,
        message=message,
        status="pending",
        created_at=datetime.now()
    )
    
    db.add(request)
    db.commit()
    db.refresh(request)
    
    # 创建通知
    create_notification(
        db=db,
        user_id=to_user_id,
        notification_type="friend_request",
        title="收到好友申请",
        content=f"{request.from_user.username}想加你为好友",
        related_id=request.id
    )
    
    return request

def get_friend_requests(db: Session, user_id: int, status: str = None) -> List[schemas.FriendRequestResponse]:
    """获取好友申请列表"""
    query = db.query(models.FriendRequest).filter(models.FriendRequest.to_user_id == user_id)
    
    if status:
        query = query.filter(models.FriendRequest.status == status)
    
    requests = query.order_by(desc(models.FriendRequest.created_at)).all()
    
    # 转换为响应模型
    request_responses = []
    for request in requests:
        from_user = db.query(models.FriendUser).filter(models.FriendUser.id == request.from_user_id).first()
        to_user = db.query(models.FriendUser).filter(models.FriendUser.id == request.to_user_id).first()
        
        request_response = schemas.FriendRequestResponse(
            id=request.id,
            from_user_id=request.from_user_id,
            from_user_name=from_user.username if from_user else "未知用户",
            from_user_avatar=from_user.avatar if from_user else "👤",
            to_user_id=request.to_user_id,
            to_user_name=to_user.username if to_user else "未知用户",
            to_user_avatar=to_user.avatar if to_user else "👤",
            message=request.message,
            status=request.status,
            request_time=request.created_at
        )
        request_responses.append(request_response)
    
    return request_responses

def accept_friend_request(db: Session, request_id: int, to_user_id: int) -> models.Friendship:
    """接受好友申请（仅申请接收人本人可操作）"""
    request = db.query(models.FriendRequest).filter(
        models.FriendRequest.id == request_id,
        models.FriendRequest.to_user_id == to_user_id,
    ).first()
    if not request:
        raise ValueError("好友申请不存在或无权处理")
    
    if request.status != "pending":
        raise ValueError("该申请已处理")
    
    # 单事务：创建双向好友关系 + 更新申请状态 + 通知，全部成功才提交
    try:
        friendship = create_friendship(
            db, request.from_user_id, request.to_user_id, commit=False
        )
        request.status = "accepted"
        request.processed_at = datetime.now()
        create_notification(
            db=db,
            user_id=request.from_user_id,
            notification_type="friend_request_accepted",
            title="好友申请已通过",
            content=f"{request.to_user.username}接受了你的好友申请",
            related_id=request.to_user_id,
            commit=False,
        )
        db.commit()
        return friendship
    except Exception:
        db.rollback()
        raise

def reject_friend_request(db: Session, request_id: int, to_user_id: int) -> None:
    """拒绝好友申请（仅申请接收人本人可操作）"""
    request = db.query(models.FriendRequest).filter(
        models.FriendRequest.id == request_id,
        models.FriendRequest.to_user_id == to_user_id,
    ).first()
    if not request:
        raise ValueError("好友申请不存在或无权处理")
    
    if request.status != "pending":
        raise ValueError("该申请已处理")
    
    # 单事务：更新申请状态 + 通知
    try:
        request.status = "rejected"
        request.processed_at = datetime.now()
        create_notification(
            db=db,
            user_id=request.from_user_id,
            notification_type="friend_request_rejected",
            title="好友申请被拒绝",
            content=f"{request.to_user.username}拒绝了你的好友申请",
            related_id=request.to_user_id,
            commit=False,
        )
        db.commit()
    except Exception:
        db.rollback()
        raise

def get_sent_friend_requests(db: Session, user_id: int) -> List[schemas.FriendRequestResponse]:
    """获取当前用户发出的好友申请（真实数据）"""
    rows = db.query(models.FriendRequest).filter(
        models.FriendRequest.from_user_id == user_id
    ).order_by(desc(models.FriendRequest.created_at)).all()
    result = []
    for req in rows:
        to_user = db.query(models.FriendUser).filter(models.FriendUser.id == req.to_user_id).first()
        from_user = db.query(models.FriendUser).filter(models.FriendUser.id == req.from_user_id).first()
        result.append(schemas.FriendRequestResponse(
            id=req.id,
            from_user_id=req.from_user_id,
            # 字段语义修正：from_user_* 表示发起人（即当前用户本人），to_user_* 表示接收方
            from_user_name=from_user.username if from_user else "未知用户",
            from_user_avatar=(from_user.avatar if from_user else None) or "👤",
            to_user_id=req.to_user_id,
            to_user_name=to_user.username if to_user else "未知用户",
            to_user_avatar=(to_user.avatar if to_user else None) or "👤",
            message=req.message or "",
            status=getattr(req.status, "value", req.status),
            request_time=req.created_at,
        ))
    return result

# ============== 搜索与推荐 ==============
def search_users(db: Session, keyword: str, page: int = 1, page_size: int = 20) -> Tuple[List[schemas.UserSearchResponse], int]:
    """搜索用户"""
    query = db.query(models.FriendUser).filter(
        or_(
            models.FriendUser.username.contains(keyword),
            models.FriendUser.status.contains(keyword)
        )
    )
    
    total = query.count()
    offset = (page - 1) * page_size
    users = query.offset(offset).limit(page_size).all()
    
    # 转换为响应模型
    user_responses = []
    for user in users:
        user_response = schemas.UserSearchResponse(
            id=user.id,
            auth_user_id=user.auth_user_id,
            username=user.username,
            avatar=user.avatar or "👤",
            status=user.status,
            level=user.level,
            last_active=user.last_active,
            is_friend=False  # 在路由层会更新这个值
        )
        user_responses.append(user_response)
    
    return user_responses, total

def get_nearby_users(db: Session, user_id: int, limit: int = 10) -> List[schemas.FriendRecommendationResponse]:
    """获取附近的人：按最近活跃排序，排除自己与已是好友的用户（真实数据）"""
    friend_ids = [r[0] for r in db.query(models.Friendship.friend_id).filter(
        models.Friendship.user_id == user_id
    ).all()]
    query = db.query(models.FriendUser).filter(models.FriendUser.id != user_id)
    if friend_ids:
        query = query.filter(~models.FriendUser.id.in_(friend_ids))
    users = query.order_by(desc(models.FriendUser.last_active)).limit(limit).all()
    result = []
    for u in users:
        result.append(schemas.FriendRecommendationResponse(
            user_id=u.id,
            auth_user_id=u.auth_user_id,
            username=u.username,
            avatar=u.avatar or "👤",
            status=u.status or "",
            reason="最近活跃",
            mutual_friends_count=0,
        ))
    return result

def get_friend_recommendations(db: Session, user_id: int, limit: int = 10) -> List[schemas.FriendRecommendationResponse]:
    """获取好友推荐（简化版）"""
    # 获取用户的好友的好友（二度人脉）
    user_friends = db.query(models.Friendship.friend_id).filter(models.Friendship.user_id == user_id).all()
    friend_ids = [f[0] for f in user_friends]
    
    if not friend_ids:
        return []
    
    # 获取好友的好友（排除已经是好友的）
    friend_of_friends = db.query(models.Friendship.friend_id).filter(
        models.Friendship.user_id.in_(friend_ids),
        models.Friendship.friend_id != user_id,
        ~models.Friendship.friend_id.in_(friend_ids)
    ).distinct().limit(limit).all()
    
    recommended_ids = [f[0] for f in friend_of_friends]
    
    # 获取推荐用户信息
    recommendations = []
    for rec_id in recommended_ids:
        user = db.query(models.FriendUser).filter(models.FriendUser.id == rec_id).first()
        if user:
            # 计算共同好友数
            mutual_friends_count = db.query(models.Friendship).filter(
                models.Friendship.user_id == rec_id,
                models.Friendship.friend_id.in_(friend_ids)
            ).count()
            
            recommendation = schemas.FriendRecommendationResponse(
                user_id=user.id,
                auth_user_id=user.auth_user_id,
                username=user.username,
                avatar=user.avatar or "👤",
                status=user.status,
                reason=f"{mutual_friends_count}个共同好友",
                mutual_friends_count=mutual_friends_count
            )
            recommendations.append(recommendation)
    
    return recommendations

# ============== 互动功能 ==============
def send_like(db: Session, from_user_id: int, to_user_id: int, like_type: str = "normal") -> schemas.LikeResponse:
    """发送点赞"""
    # 检查是否已经是好友
    friendship = get_friendship(db, from_user_id, to_user_id)
    if not friendship:
        raise ValueError("需要先成为好友")
    
    # 检查是否在冷却期（同一好友每天只能点赞一次）
    today = datetime.now().date()
    existing_like = db.query(models.Interaction).filter(
        models.Interaction.from_user_id == from_user_id,
        models.Interaction.to_user_id == to_user_id,
        models.Interaction.type == "like",
        func.date(models.Interaction.created_at) == today
    ).first()
    
    if existing_like:
        raise ValueError("今天已经给这位好友点过赞了")
    
    # 创建点赞记录
    like = models.Interaction(
        from_user_id=from_user_id,
        to_user_id=to_user_id,
        type="like",
        subtype=like_type,
        friendship_points=10,  # 点赞获得10点亲密度
        created_at=datetime.now()
    )
    
    db.add(like)
    
    # 更新接收者的点赞数
    to_user = db.query(models.FriendUser).filter(models.FriendUser.id == to_user_id).first()
    if to_user:
        to_user.likes_received += 1
    
    # 更新亲密度
    update_friendship_level(db, friendship.id, 10)
    
    db.commit()
    db.refresh(like)
    
    # 创建通知
    create_notification(
        db=db,
        user_id=to_user_id,
        notification_type="like_received",
        title="收到点赞",
        content=f"{like.from_user.username}给你点了个赞",
        related_id=from_user_id
    )
    
    # 构建响应
    return schemas.LikeResponse(
        id=like.id,
        from_user_id=like.from_user_id,
        to_user_id=like.to_user_id,
        type=like.type,
        subtype=like.subtype,
        friendship_points=like.friendship_points,
        created_at=like.created_at
    )

def cat_interaction(db: Session, from_user_id: int, to_user_id: int, interaction_type: str) -> schemas.CatInteractionResponse:
    """猫咪互动"""
    # 检查是否已经是好友
    friendship = get_friendship(db, from_user_id, to_user_id)
    if not friendship:
        raise ValueError("需要先成为好友")
    
    # 检查冷却期（同一好友每小时只能互动一次）
    one_hour_ago = datetime.now() - timedelta(hours=1)
    existing_interaction = db.query(models.Interaction).filter(
        models.Interaction.from_user_id == from_user_id,
        models.Interaction.to_user_id == to_user_id,
        models.Interaction.type == "cat_interaction",
        models.Interaction.created_at > one_hour_ago
    ).first()
    
    if existing_interaction:
        raise ValueError("请稍后再进行互动")
    
    # 计算亲密度点数（不同类型的互动点数不同）
    points_map = {
        "play": 25,
        "feed": 20,
        "groom": 15
    }
    points = points_map.get(interaction_type, 15)
    
    # 创建互动记录
    interaction = models.Interaction(
        from_user_id=from_user_id,
        to_user_id=to_user_id,
        type="cat_interaction",
        subtype=interaction_type,
        friendship_points=points,
        created_at=datetime.now()
    )
    
    db.add(interaction)
    
    # 更新亲密度
    update_friendship_level(db, friendship.id, points)
    
    db.commit()
    db.refresh(interaction)
    
    # 猫咪回应（根据互动类型）
    cat_responses = {
        "play": "猫咪开心地玩耍！",
        "feed": "猫咪享受美食！",
        "groom": "猫咪舒服地打呼噜！"
    }
    
    # 创建通知
    create_notification(
        db=db,
        user_id=to_user_id,
        notification_type="cat_interaction",
        title="猫咪互动",
        content=f"{interaction.from_user.username}和你的猫咪{interaction_type}了",
        related_id=from_user_id
    )
    
    return schemas.CatInteractionResponse(
        id=interaction.id,
        from_user_id=interaction.from_user_id,
        to_user_id=interaction.to_user_id,
        type=interaction.type,
        subtype=interaction.subtype,
        friendship_points=interaction.friendship_points,
        cat_response=cat_responses.get(interaction_type, "猫咪很开心！"),
        created_at=interaction.created_at
    )

def get_interaction_history(db: Session, user_id: int, friend_id: int = None, limit: int = 20) -> List[schemas.InteractionHistoryResponse]:
    """获取互动历史"""
    query = db.query(models.Interaction).filter(
        or_(
            models.Interaction.from_user_id == user_id,
            models.Interaction.to_user_id == user_id
        )
    )
    
    if friend_id:
        query = query.filter(
            or_(
                and_(models.Interaction.from_user_id == user_id, models.Interaction.to_user_id == friend_id),
                and_(models.Interaction.from_user_id == friend_id, models.Interaction.to_user_id == user_id)
            )
        )
    
    interactions = query.order_by(desc(models.Interaction.created_at)).limit(limit).all()

    # 一次性批量取出所有涉及的用户，避免逐条查询造成 N+1
    user_ids = set()
    for it in interactions:
        user_ids.add(it.from_user_id)
        user_ids.add(it.to_user_id)
    users_by_id = {}
    if user_ids:
        users_by_id = {
            u.id: u for u in db.query(models.FriendUser)
            .filter(models.FriendUser.id.in_(user_ids)).all()
        }

    # 转换为响应模型
    history_responses = []
    for interaction in interactions:
        direction = "sent" if interaction.from_user_id == user_id else "received"
        other_id = interaction.from_user_id if direction == "received" else interaction.to_user_id
        other = users_by_id.get(other_id)

        descriptions = {
            "like": {"sent": "你点了个赞", "received": "给你点了个赞"},
            "cat_interaction": {"sent": "和猫咪互动了", "received": "和猫咪互动了"}
        }
        description = descriptions.get(interaction.type, {}).get(direction, "互动了")

        # 兼容 Enum 与字符串两种 type 表示
        itype = getattr(interaction.type, "value", interaction.type)

        history_response = schemas.InteractionHistoryResponse(
            id=interaction.id,
            friend_id=other_id,
            friend_name=other.username if other else "未知用户",
            friend_avatar=(other.avatar if other else None) or "👤",
            type=itype,
            subtype=interaction.subtype,
            description=description,
            direction=direction,
            friendship_points=interaction.friendship_points or 0,
            created_at=interaction.created_at
        )
        history_responses.append(history_response)

    return history_responses

# ============== 互动统计辅助（供好友详情使用） ==============
def get_interactions_between_today(db: Session, user_id: int, friend_id: int, today) -> Dict[str, int]:
    """统计今天与某好友之间的互动，按类型分组（双向）"""
    from datetime import datetime as _dt, timedelta as _td
    day_start = _dt.combine(today, _dt.min.time())
    day_end = day_start + _td(days=1)
    rows = db.query(models.Interaction.type, func.count(models.Interaction.id)).filter(
        or_(
            and_(models.Interaction.from_user_id == user_id, models.Interaction.to_user_id == friend_id),
            and_(models.Interaction.from_user_id == friend_id, models.Interaction.to_user_id == user_id),
        ),
        models.Interaction.created_at >= day_start,
        models.Interaction.created_at < day_end,
    ).group_by(models.Interaction.type).all()
    result = {}
    for itype, count in rows:
        key = getattr(itype, "value", itype)
        result[key] = count
    return result

def count_interactions_between(db: Session, user_id: int, friend_id: int) -> int:
    """统计与某好友之间的互动总数（双向）"""
    return db.query(models.Interaction).filter(
        or_(
            and_(models.Interaction.from_user_id == user_id, models.Interaction.to_user_id == friend_id),
            and_(models.Interaction.from_user_id == friend_id, models.Interaction.to_user_id == user_id),
        )
    ).count()

def get_first_interaction_time(db: Session, user_id: int, friend_id: int):
    """获取与某好友的首次互动时间（返回 datetime 或 None）"""
    first = db.query(models.Interaction).filter(
        or_(
            and_(models.Interaction.from_user_id == user_id, models.Interaction.to_user_id == friend_id),
            and_(models.Interaction.from_user_id == friend_id, models.Interaction.to_user_id == user_id),
        )
    ).order_by(asc(models.Interaction.created_at)).first()
    return first.created_at if first else None

# ============== 统计相关 ==============
def get_today_stats(db: Session, user_id: int) -> schemas.TodayStatsResponse:
    """获取今日互动统计"""
    today = datetime.now().date()
    
    # 点赞统计
    likes_sent = db.query(models.Interaction).filter(
        models.Interaction.from_user_id == user_id,
        models.Interaction.type == "like",
        func.date(models.Interaction.created_at) == today
    ).count()
    
    likes_received = db.query(models.Interaction).filter(
        models.Interaction.to_user_id == user_id,
        models.Interaction.type == "like",
        func.date(models.Interaction.created_at) == today
    ).count()
    
    # 消息统计（简化）
    messages_count = 0
    
    # 猫咪互动统计
    cat_interactions_sent = db.query(models.Interaction).filter(
        models.Interaction.from_user_id == user_id,
        models.Interaction.type == "cat_interaction",
        func.date(models.Interaction.created_at) == today
    ).count()
    
    cat_interactions_received = db.query(models.Interaction).filter(
        models.Interaction.to_user_id == user_id,
        models.Interaction.type == "cat_interaction",
        func.date(models.Interaction.created_at) == today
    ).count()
    
    return schemas.TodayStatsResponse(
        date=today.strftime("%Y-%m-%d"),
        total_interactions=likes_sent + likes_received + cat_interactions_sent + cat_interactions_received + messages_count,
        likes_sent=likes_sent,
        likes_received=likes_received,
        messages_sent=0,
        messages_received=0,
        cat_interactions_sent=cat_interactions_sent,
        cat_interactions_received=cat_interactions_received,
        friendship_points_earned=(likes_sent + cat_interactions_sent) * 10  # 简化计算
    )

def get_period_stats(db: Session, user_id: int, days: int) -> Dict[str, int]:
    """按真实互动数据统计指定天数内的好友互动情况"""
    since = datetime.now() - timedelta(days=days)
    base = db.query(models.Interaction).filter(
        models.Interaction.from_user_id == user_id,
        models.Interaction.created_at >= since,
    )
    likes_sent = base.filter(models.Interaction.type == "like").count()
    cat_sent = base.filter(models.Interaction.type == "cat_interaction").count()
    likes_received = db.query(models.Interaction).filter(
        models.Interaction.to_user_id == user_id,
        models.Interaction.type == "like",
        models.Interaction.created_at >= since,
    ).count()
    points = db.query(func.coalesce(func.sum(models.Interaction.friendship_points), 0)).filter(
        models.Interaction.from_user_id == user_id,
        models.Interaction.created_at >= since,
    ).scalar() or 0
    new_friends = db.query(models.Friendship).filter(
        models.Friendship.user_id == user_id,
        models.Friendship.established_at >= since,
    ).count()
    return {
        "likes_sent": likes_sent,
        "likes_received": likes_received,
        "cat_interactions": cat_sent,
        "friendship_points_earned": int(points),
        "new_friends": new_friends,
    }

def get_achievements(db: Session, user_id: int) -> List[Dict[str, Any]]:
    """基于真实数据计算好友相关成就"""
    friend_count = db.query(models.Friendship).filter(
        models.Friendship.user_id == user_id
    ).count()
    likes_sent = db.query(models.Interaction).filter(
        models.Interaction.from_user_id == user_id,
        models.Interaction.type == "like",
    ).count()
    max_level = db.query(func.max(models.Friendship.friendship_level)).filter(
        models.Friendship.user_id == user_id
    ).scalar() or 0

    return [
        {
            "id": "achievement_1",
            "name": "第一个好友",
            "description": "添加第一位好友",
            "icon": "👥",
            "unlocked": friend_count >= 1,
            "progress": min(friend_count, 1),
            "total": 1,
        },
        {
            "id": "achievement_2",
            "name": "点赞达人",
            "description": "给好友点赞100次",
            "icon": "❤️",
            "unlocked": likes_sent >= 100,
            "progress": min(likes_sent, 100),
            "total": 100,
        },
        {
            "id": "achievement_3",
            "name": "亲密无间",
            "description": "与一位好友亲密度达到10级",
            "icon": "💞",
            "unlocked": max_level >= 10,
            "progress": min(max_level, 10),
            "total": 10,
        },
    ]

def get_friendship_rank(db: Session, user_id: int) -> List[schemas.FriendshipRankResponse]:
    """获取亲密度排行榜"""
    friendships = db.query(models.Friendship).filter(
        models.Friendship.user_id == user_id
    ).order_by(desc(models.Friendship.friendship_level), desc(models.Friendship.friendship_points)).limit(10).all()
    
    rank_responses = []
    for i, friendship in enumerate(friendships, 1):
        friend = db.query(models.FriendUser).filter(models.FriendUser.id == friendship.friend_id).first()
        if friend:
            rank_response = schemas.FriendshipRankResponse(
                rank=i,
                friend_id=friend.id,
                friend_name=friend.username,
                friend_avatar=friend.avatar or "👤",
                friendship_level=friendship.friendship_level,
                friendship_points=friendship.friendship_points,
                is_online=(datetime.now() - friend.last_active).total_seconds() < 300
            )
            rank_responses.append(rank_response)
    
    return rank_responses

# ============== 通知相关 ==============
def create_notification(
    db: Session,
    user_id: int,
    notification_type: str,
    title: str,
    content: str,
    related_id: Optional[int] = None,
    commit: bool = True,
) -> models.Notification:
    """创建通知。commit=False 时由调用方统一提交，保证多步操作原子性。"""
    notification = models.Notification(
        user_id=user_id,
        type=notification_type,
        title=title,
        content=content,
        related_id=related_id,
        is_read=False,
        created_at=datetime.now()
    )
    db.add(notification)
    if commit:
        db.commit()
        db.refresh(notification)
    else:
        db.flush()
    return notification

def get_user_notifications(
    db: Session,
    user_id: int,
    unread_only: bool = False,
    limit: int = 20
) -> List[models.Notification]:
    """获取用户通知"""
    query = db.query(models.Notification).filter(models.Notification.user_id == user_id)
    
    if unread_only:
        query = query.filter(models.Notification.is_read == False)
    
    notifications = query.order_by(desc(models.Notification.created_at)).limit(limit).all()
    return notifications

def mark_notification_read(db: Session, notification_id: int, user_id: int) -> models.Notification:
    """标记通知为已读（仅本人通知）"""
    notification = db.query(models.Notification).filter(
        models.Notification.id == notification_id,
        models.Notification.user_id == user_id,
    ).first()
    if notification:
        notification.is_read = True
        db.commit()
        db.refresh(notification)
    return notification

# ============== 花园邀请相关 ==============
def send_garden_invitation(db: Session, from_user_id: int, to_user_id: int) -> bool:
    """发送花园邀请"""
    # 检查是否已经是好友
    friendship = get_friendship(db, from_user_id, to_user_id)
    if not friendship:
        return False
    
    # 创建邀请记录
    invitation = models.GardenInvitation(
        from_user_id=from_user_id,
        to_user_id=to_user_id,
        status="pending",
        created_at=datetime.now()
    )
    
    db.add(invitation)
    db.commit()
    
    # 创建通知
    create_notification(
        db=db,
        user_id=to_user_id,
        notification_type="garden_invitation",
        title="花园邀请",
        content=f"{invitation.from_user.username}邀请你去花园",
        related_id=from_user_id
    )
    
    return True

def get_garden_invitations(db: Session, user_id: int) -> List[models.GardenInvitation]:
    """获取花园邀请"""
    return db.query(models.GardenInvitation).filter(
        models.GardenInvitation.to_user_id == user_id,
        models.GardenInvitation.status == "pending"
    ).order_by(desc(models.GardenInvitation.created_at)).all()
# ============== 好友私信 ==============
def send_direct_message(db: Session, from_user_id: int, to_user_id: int, content: str) -> schemas.DirectMessageResponse:
    """发送私信（调用方需确保双方是好友）"""
    msg = models.DirectMessage(
        from_user_id=from_user_id,
        to_user_id=to_user_id,
        content=content.strip(),
        is_read=False,
        created_at=datetime.now(),
    )
    db.add(msg)
    try:
        db.commit()
        db.refresh(msg)
    except Exception:
        db.rollback()
        raise
    return _dm_to_response(db, msg)


def _dm_to_response(db: Session, msg: models.DirectMessage) -> schemas.DirectMessageResponse:
    from_user = db.query(models.FriendUser).filter(models.FriendUser.id == msg.from_user_id).first()
    return schemas.DirectMessageResponse(
        id=msg.id,
        from_user_id=msg.from_user_id,
        to_user_id=msg.to_user_id,
        from_user_name=from_user.username if from_user else "",
        from_user_avatar=from_user.avatar if from_user else None,
        content=msg.content,
        is_read=bool(msg.is_read),
        created_at=msg.created_at,
    )


def get_direct_messages(db: Session, user_id: int, friend_id: int, page: int = 1, page_size: int = 30) -> Dict[str, Any]:
    """获取与某好友的私信记录（双向），按时间倒序分页"""
    q = db.query(models.DirectMessage).filter(
        or_(
            and_(models.DirectMessage.from_user_id == user_id, models.DirectMessage.to_user_id == friend_id),
            and_(models.DirectMessage.from_user_id == friend_id, models.DirectMessage.to_user_id == user_id),
        )
    )
    total = q.count()
    rows = q.order_by(desc(models.DirectMessage.created_at)).offset((page - 1) * page_size).limit(page_size).all()
    items = [_dm_to_response(db, m) for m in rows]
    return {
        "items": items,
        "total": total,
        "page": page,
        "page_size": page_size,
        "total_pages": math.ceil(total / page_size) if page_size else 0,
    }


def mark_messages_read(db: Session, user_id: int, friend_id: int) -> int:
    """把某好友发来的未读消息标记为已读，返回更新条数"""
    msgs = db.query(models.DirectMessage).filter(
        models.DirectMessage.from_user_id == friend_id,
        models.DirectMessage.to_user_id == user_id,
        models.DirectMessage.is_read == False,
    ).all()
    for m in msgs:
        m.is_read = True
    if msgs:
        try:
            db.commit()
        except Exception:
            db.rollback()
            raise
    return len(msgs)


def get_unread_message_count(db: Session, user_id: int) -> int:
    """当前用户未读私信总数"""
    return db.query(models.DirectMessage).filter(
        models.DirectMessage.to_user_id == user_id,
        models.DirectMessage.is_read == False,
    ).count()


def get_conversations(db: Session, user_id: int) -> List[schemas.ConversationResponse]:
    """会话列表：每个好友的最后一条消息 + 未读数"""
    # 所有与当前用户有过私信的好友 id
    friend_ids = set()
    for row in db.query(models.DirectMessage.from_user_id, models.DirectMessage.to_user_id).filter(
        or_(
            models.DirectMessage.from_user_id == user_id,
            models.DirectMessage.to_user_id == user_id,
        )
    ).all():
        friend_ids.add(row.to_user_id if row.from_user_id == user_id else row.from_user_id)

    result = []
    for fid in friend_ids:
        last = db.query(models.DirectMessage).filter(
            or_(
                and_(models.DirectMessage.from_user_id == user_id, models.DirectMessage.to_user_id == fid),
                and_(models.DirectMessage.from_user_id == fid, models.DirectMessage.to_user_id == user_id),
            )
        ).order_by(desc(models.DirectMessage.created_at)).first()
        if not last:
            continue
        friend = db.query(models.FriendUser).filter(models.FriendUser.id == fid).first()
        unread = db.query(models.DirectMessage).filter(
            models.DirectMessage.from_user_id == fid,
            models.DirectMessage.to_user_id == user_id,
            models.DirectMessage.is_read == False,
        ).count()
        result.append(schemas.ConversationResponse(
            friend_id=fid,
            friend_name=friend.username if friend else "",
            friend_avatar=friend.avatar if friend else None,
            last_message=last.content,
            last_message_at=last.created_at,
            unread_count=unread,
        ))
    result.sort(key=lambda x: x.last_message_at, reverse=True)
    return result
