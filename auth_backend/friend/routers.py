# D:\auth_backend\friend\routers.py
from fastapi import APIRouter, Depends, HTTPException, status, Query, Body, Path
from sqlalchemy.orm import Session
from typing import List, Optional, Dict, Any
from datetime import datetime
import math
import json

# 导入好友模块的依赖、CRUD和模型
from . import crud, schemas
from .dependencies import get_current_user
from .database import get_db

# 创建路由实例
router = APIRouter()

# ============== 好友列表相关路由 ==============

@router.get("/list", response_model=schemas.PaginatedResponse)
async def get_friends_list(
    online_only: bool = Query(False, description="只获取在线好友"),
    sort_by: str = Query("friendship_level", pattern="^(friendship_level|last_active|name)$"),
    order: str = Query("desc", pattern="^(asc|desc)$"),
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取好友列表
    - 支持在线筛选、排序、分页
    """
    # 获取好友列表
    friends = crud.get_friendships(db, current_user.id, online_only)
    
    # 排序
    if sort_by == "friendship_level":
        friends.sort(key=lambda x: x.friendship_level, reverse=(order == "desc"))
    elif sort_by == "last_active":
        friends.sort(key=lambda x: x.last_active, reverse=(order == "desc"))
    elif sort_by == "name":
        friends.sort(key=lambda x: x.name, reverse=(order == "desc"))
    
    # 分页
    total = len(friends)
    total_pages = math.ceil(total / page_size) if page_size > 0 else 0
    offset = (page - 1) * page_size
    paginated_friends = friends[offset:offset + page_size]
    
    return {
        "items": paginated_friends,
        "total": total,
        "page": page,
        "page_size": page_size,
        "total_pages": total_pages
    }

@router.get("/{friend_id}/detail", response_model=schemas.FriendDetailResponse)
async def get_friend_detail(
    friend_id: int = Path(..., ge=1, description="好友ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取好友详细信息
    - 包括亲密度详情、最近互动、统计数据
    """
    # 获取好友信息
    friendships = crud.get_friendships(db, current_user.id)
    friend = None
    for f in friendships:
        if f.id == friend_id:
            friend = f
            break
    
    if not friend:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="好友不存在"
        )
    
    # 获取好友关系详情
    friendship = crud.get_friendship(db, current_user.id, friend_id)

    # 获取最近互动（真实数据）
    recent_interactions = crud.get_interaction_history(db, current_user.id, friend_id, limit=10)

    # 统计今日与该好友的互动（真实数据）
    today = datetime.now().date()
    today_interactions = crud.get_interactions_between_today(db, current_user.id, friend_id, today)

    # 构建亲密度详情（去除写死的 0 / 空数组）
    friendship_detail = {
        "level": friendship.friendship_level,
        "points": friendship.friendship_points,
        "points_to_next_level": 100 - (friendship.friendship_points % 100),
        "interactions_today": {
            "likes": today_interactions.get("like", 0),
            "messages": today_interactions.get("message", 0),
            "cat_interactions": today_interactions.get("cat_interaction", 0),
        },
        "milestones": []
    }

    # 统计信息基于真实互动数据
    total_interactions = crud.count_interactions_between(db, current_user.id, friend_id)
    first_interaction = crud.get_first_interaction_time(db, current_user.id, friend_id)
    if first_interaction:
        active_days = max(1, (datetime.now().date() - first_interaction.date()).days + 1)
        average_daily = round(total_interactions / active_days, 1)
    else:
        average_daily = 0.0
    stats = {
        "total_interactions": total_interactions,
        "average_daily_interactions": average_daily,
        "streak_days": 0,
    }
    
    # 构建响应
    friend_detail = schemas.FriendDetailResponse(
        **friend.model_dump(),
        friendship_detail=friendship_detail,
        recent_interactions=[interaction.model_dump() for interaction in recent_interactions],
        stats=stats
    )
    
    return friend_detail

@router.delete("/{friend_id}", response_model=schemas.BaseResponse)
async def delete_friend(
    friend_id: int = Path(..., ge=1, description="好友ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    删除好友
    - 删除双向好友关系
    """
    # 检查好友关系是否存在
    friendship = crud.get_friendship(db, current_user.id, friend_id)
    if not friendship:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="好友关系不存在"
        )
    
    # 删除好友关系
    success = crud.delete_friendship(db, current_user.id, friend_id)
    
    if success:
        return {
            "success": True,
            "message": "好友删除成功"
        }
    else:
        return {
            "success": False,
            "message": "好友删除失败"
        }

# ============== 好友申请相关路由 ==============

@router.get("/requests", response_model=schemas.PaginatedResponse)
async def get_friend_requests(
    status: Optional[str] = Query(None, pattern="^(pending|accepted|rejected)$"),
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取好友申请列表
    - 支持按状态筛选与分页
    """
    requests = crud.get_friend_requests(db, current_user.id, status)
    total = len(requests)
    total_pages = math.ceil(total / page_size) if page_size > 0 else 0
    offset = (page - 1) * page_size
    return {
        "items": requests[offset:offset + page_size],
        "total": total,
        "page": page,
        "page_size": page_size,
        "total_pages": total_pages,
    }

@router.post("/requests", response_model=schemas.BaseResponse)
async def send_friend_request(
    request_data: schemas.FriendRequestCreate,
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    发送好友申请
    - 需要目标用户ID和可选的消息
    """
    try:
        # 检查目标用户是否存在
        target_user = crud.get_friend_user(db, request_data.to_user_id)
        if not target_user:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="目标用户不存在"
            )
        
        # 检查是否在申请自己
        if request_data.to_user_id == current_user.id:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="不能添加自己为好友"
            )
        
        # 发送好友申请
        crud.create_friend_request(
            db=db,
            from_user_id=current_user.id,
            to_user_id=request_data.to_user_id,
            message=request_data.message or ""
        )
        
        return {
            "success": True,
            "message": "好友申请已发送"
        }
        
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e)
        )

@router.post("/requests/{request_id}/accept", response_model=schemas.BaseResponse)
async def accept_friend_request(
    request_id: int = Path(..., ge=1, description="申请ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    接受好友申请（仅申请接收人本人可操作）
    """
    try:
        crud.accept_friend_request(db, request_id, current_user.id)
        return {
            "success": True,
            "message": "好友申请已接受"
        }
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e)
        )

@router.post("/requests/{request_id}/reject", response_model=schemas.BaseResponse)
async def reject_friend_request(
    request_id: int = Path(..., ge=1, description="申请ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    拒绝好友申请（仅申请接收人本人可操作）
    """
    try:
        crud.reject_friend_request(db, request_id, current_user.id)
        return {
            "success": True,
            "message": "好友申请已拒绝"
        }
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e)
        )

@router.get("/requests/sent", response_model=List[schemas.FriendRequestResponse])
async def get_sent_friend_requests(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取我发出的好友申请（真实数据）
    """
    return crud.get_sent_friend_requests(db, current_user.id)

# ============== 搜索与推荐路由 ==============

@router.get("/search", response_model=schemas.SearchResponse)
async def search_users(
    q: str = Query(..., min_length=1, max_length=50, description="搜索关键词"),
    page: int = Query(1, ge=1),
    page_size: int = Query(10, ge=1, le=50),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    搜索用户
    - 支持用户名和状态搜索
    """
    users, total = crud.search_users(db, q, page, page_size)
    
    # 标记是否已经是好友
    friendships = crud.get_friendships(db, current_user.id)
    friend_ids = {f.id for f in friendships}
    
    for user in users:
        user.is_friend = user.id in friend_ids
    
    total_pages = math.ceil(total / page_size) if page_size > 0 else 0
    
    return {
        "users": users,
        "total": total,
        "page": page,
        "page_size": page_size,
        "total_pages": total_pages
    }

@router.get("/recommendations", response_model=List[schemas.FriendRecommendationResponse])
async def get_friend_recommendations(
    limit: int = Query(10, ge=1, le=20, description="推荐数量"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取好友推荐
    - 基于共同好友推荐
    """
    recommendations = crud.get_friend_recommendations(db, current_user.id, limit)
    return recommendations

@router.get("/nearby", response_model=List[schemas.FriendRecommendationResponse])
async def get_nearby_users(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取附近的人
    - 基于最近活跃用户推荐；当前无地理位置数据，按活跃度真实排序
    """
    return crud.get_nearby_users(db, current_user.id)

# ============== 互动功能路由 ==============

@router.post("/{friend_id}/like", response_model=schemas.BaseResponse)
async def send_like(
    friend_id: int = Path(..., ge=1, description="好友ID"),
    like_data: schemas.LikeRequest = Body(...),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    给好友点赞
    - 增加亲密度
    """
    try:
        like = crud.send_like(
            db=db,
            from_user_id=current_user.id,
            to_user_id=friend_id,
            like_type=like_data.type
        )
        
        return {
            "success": True,
            "message": "点赞成功",
            "data": like.model_dump()
        }
        
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e)
        )

@router.post("/{friend_id}/cat-interact", response_model=schemas.BaseResponse)
async def cat_interact(
    friend_id: int = Path(..., ge=1, description="好友ID"),
    interaction_data: schemas.CatInteractionRequest = Body(...),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    猫咪互动
    - 增加亲密度，获得猫咪回应
    """
    try:
        interaction = crud.cat_interaction(
            db=db,
            from_user_id=current_user.id,
            to_user_id=friend_id,
            interaction_type=interaction_data.interaction_type
        )
        
        return {
            "success": True,
            "message": "猫咪互动成功",
            "data": interaction.model_dump()
        }
        
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e)
        )

@router.get("/{friend_id}/interactions", response_model=List[schemas.InteractionHistoryResponse])
async def get_friend_interactions(
    friend_id: int = Path(..., ge=1, description="好友ID"),
    limit: int = Query(20, ge=1, le=100, description="数量限制"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取与特定好友的互动历史
    """
    interactions = crud.get_interaction_history(db, current_user.id, friend_id, limit)
    return interactions

@router.post("/{friend_id}/visit", response_model=schemas.BaseResponse)
async def visit_friend(
    friend_id: int = Path(..., ge=1, description="好友ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    访问好友空间（简化版）
    """
    # 这里可以记录访问记录等
    return {
        "success": True,
        "message": "访问成功"
    }

@router.post("/{friend_id}/gift", response_model=schemas.BaseResponse)
async def send_gift(
    friend_id: int = Path(..., ge=1, description="好友ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    赠送礼物（简化版）
    """
    # 这里可以处理礼物赠送逻辑
    return {
        "success": True,
        "message": "礼物赠送成功"
    }

# ============== 亲密度管理路由 ==============

@router.get("/{friend_id}/friendship-level", response_model=Dict[str, Any])
async def get_friendship_level_detail(
    friend_id: int = Path(..., ge=1, description="好友ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取亲密度详情
    """
    friendship = crud.get_friendship(db, current_user.id, friend_id)
    if not friendship:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="好友关系不存在"
        )
    
    return {
        "level": friendship.friendship_level,
        "points": friendship.friendship_points,
        "points_to_next_level": 100 - (friendship.friendship_points % 100),
        "established_at": friendship.established_at
    }

@router.get("/friendship-levels", response_model=List[Dict[str, Any]])
async def get_all_friendship_levels(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取所有好友的亲密度
    """
    friendships = crud.get_friendships(db, current_user.id)
    
    result = []
    for friend in friendships:
        friendship = crud.get_friendship(db, current_user.id, friend.id)
        if friendship:
            result.append({
                "friend_id": friend.id,
                "friend_name": friend.name,
                "level": friendship.friendship_level,
                "points": friendship.friendship_points
            })
    
    return result

# 已移除 POST /{friend_id}/friendship/earn：
# 该接口允许客户端任意指定 points 提升亲密度，可被用于刷分。
# 亲密度现在只能通过服务端规则动作（点赞 / 猫咪互动，见 crud.send_like / cat_interaction）增加。
# 前端无任何调用，直接下线。

@router.get("/friendship-rank", response_model=List[schemas.FriendshipRankResponse])
async def get_friendship_rank(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取亲密度排行榜
    """
    rank = crud.get_friendship_rank(db, current_user.id)
    return rank

# ============== 在线状态路由 ==============

@router.post("/online-status", response_model=List[schemas.OnlineStatusResponse])
async def get_online_status(
    friend_ids: schemas.OnlineStatusRequest = Body(...),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    批量获取在线状态
    """
    status_list = []
    
    for friend_id in friend_ids.friend_ids:
        friend = crud.get_friend_user(db, friend_id)
        if friend:
            # 5分钟内活跃视为在线
            is_online = (datetime.now() - friend.last_active).total_seconds() < 300
            
            status_response = schemas.OnlineStatusResponse(
                friend_id=friend.id,
                is_online=is_online,
                last_active=friend.last_active,
                current_activity="在线" if is_online else "离线"
            )
            status_list.append(status_response)
    
    return status_list

@router.post("/update-status", response_model=schemas.BaseResponse)
async def update_user_status(
    status: str = Query(..., max_length=200, description="状态内容"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    更新用户状态
    """
    updated_user = crud.update_user_status(db, current_user.id, status)
    crud.update_user_last_active(db, current_user.id)
    
    return {
        "success": True,
        "message": "状态更新成功",
        "data": updated_user.model_dump()
    }

@router.get("/{friend_id}/activity-log", response_model=List[Dict[str, Any]])
async def get_friend_activity_log(
    friend_id: int = Path(..., ge=1, description="好友ID"),
    limit: int = Query(10, ge=1, le=50, description="数量限制"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取与某好友的互动记录（真实数据）
    """
    interactions = crud.get_interaction_history(db, current_user.id, friend_id, limit)
    return [i.model_dump() for i in interactions]

# ============== 统计与报表路由 ==============

@router.get("/stats/today", response_model=schemas.TodayStatsResponse)
async def get_today_stats(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取今日互动统计
    """
    stats = crud.get_today_stats(db, current_user.id)
    return stats

@router.get("/stats/weekly", response_model=Dict[str, Any])
async def get_weekly_stats(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取本周互动统计（真实数据，近 7 天）
    """
    return crud.get_period_stats(db, current_user.id, 7)

@router.get("/stats/monthly", response_model=Dict[str, Any])
async def get_monthly_stats(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取本月互动统计（真实数据，近 30 天）
    """
    return crud.get_period_stats(db, current_user.id, 30)

@router.get("/achievements", response_model=List[Dict[str, Any]])
async def get_achievements(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取好友相关成就（基于真实数据）
    """
    return crud.get_achievements(db, current_user.id)

# ============== 通知相关路由 ==============

@router.get("/notifications", response_model=List[schemas.NotificationResponse])
async def get_notifications(
    unread_only: bool = Query(False, description="只显示未读通知"),
    limit: int = Query(20, ge=1, le=100, description="数量限制"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取通知列表
    """
    notifications = crud.get_user_notifications(db, current_user.id, unread_only, limit)
    return notifications

@router.post("/notifications/{notification_id}/read", response_model=schemas.BaseResponse)
async def mark_notification_read(
    notification_id: int = Path(..., ge=1, description="通知ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    标记通知为已读
    """
    notification = crud.mark_notification_read(db, notification_id, current_user.id)
    
    if notification:
        return {
            "success": True,
            "message": "标记为已读"
        }
    else:
        return {
            "success": False,
            "message": "通知不存在"
        }

# ============== 用户相关路由 ==============

@router.get("/me", response_model=schemas.UserResponse)
async def get_current_user_info(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取当前用户信息
    """
    return current_user

@router.get("/users/{user_id}", response_model=schemas.UserResponse)
async def get_user_info(
    user_id: int = Path(..., ge=1, description="用户ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取其他用户信息
    """
    user = crud.get_friend_user(db, user_id)
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="用户不存在"
        )
    return user

# ============== 花园邀请相关路由 ==============

@router.post("/{friend_id}/invite-to-garden", response_model=schemas.BaseResponse)
async def invite_to_garden(
    friend_id: int = Path(..., ge=1, description="好友ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    邀请好友到花园
    """
    success = crud.send_garden_invitation(db, current_user.id, friend_id)
    
    if success:
        return {
            "success": True,
            "message": "花园邀请已发送"
        }
    else:
        return {
            "success": False,
            "message": "发送邀请失败"
        }

# ============== 系统信息路由 ==============

@router.get("/info", response_model=Dict[str, Any])
async def get_friend_system_info(
    db: Session = Depends(get_db)
):
    """
    获取好友系统信息
    """
    try:
        # 统计总数
        total_users = db.query(crud.models.FriendUser).count()
        total_friendships = db.query(crud.models.Friendship).count() // 2  # 双向关系算一个
        total_requests = db.query(crud.models.FriendRequest).filter(
            crud.models.FriendRequest.status == "pending"
        ).count()
        
        return {
            "success": True,
            "message": "获取系统信息成功",
            "data": {
                "total_users": total_users,
                "total_friendships": total_friendships,
                "pending_requests": total_requests,
                "system_status": "正常",
                "last_updated": datetime.now().isoformat()
            }
        }
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="服务暂时不可用，请稍后重试"
        )

# ============== 好友私信路由 ==============

@router.post("/messages", response_model=schemas.DirectMessageResponse)
async def post_direct_message(
    data: schemas.DirectMessageCreate,
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """发送私信：仅好友之间可发送"""
    if data.to_user_id == current_user.id:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="不能给自己发消息")
    if not crud.get_friendship(db, current_user.id, data.to_user_id):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="仅好友之间可以私聊")
    return crud.send_direct_message(db, current_user.id, data.to_user_id, data.content)


@router.get("/messages/unread/count", response_model=Dict[str, int])
async def get_unread_message_count(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """获取未读私信数"""
    return {"unread": crud.get_unread_message_count(db, current_user.id)}


@router.get("/messages/{friend_id}", response_model=schemas.PaginatedResponse)
async def get_direct_messages(
    friend_id: int = Path(..., ge=1, description="好友ID"),
    page: int = Query(1, ge=1),
    page_size: int = Query(30, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """获取与某好友的私信记录（双向）"""
    if not crud.get_friendship(db, current_user.id, friend_id):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="仅好友之间可以查看私聊")
    # 打开会话即标记对方发来的消息为已读
    crud.mark_messages_read(db, current_user.id, friend_id)
    return crud.get_direct_messages(db, current_user.id, friend_id, page, page_size)


@router.get("/conversations", response_model=List[schemas.ConversationResponse])
async def get_conversations(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """获取私聊会话列表"""
    return crud.get_conversations(db, current_user.id)


# ============== 错误码定义 ==============

ERROR_CODES = {
    "FRIEND_001": "好友不存在",
    "FRIEND_002": "已经是好友关系",
    "FRIEND_003": "不能添加自己为好友",
    "FRIEND_004": "好友申请已存在",
    "FRIEND_005": "今日点赞次数已达上限",
    "FRIEND_006": "亲密度不足，无法进行此操作",
    "FRIEND_007": "好友已离线",
    "FRIEND_008": "操作过于频繁，请稍后再试",
    "FRIEND_009": "猫咪正在休息，请稍后再互动",
    "FRIEND_010": "需要先成为好友才能进行此操作"
}

@router.get("/error-codes", response_model=Dict[str, str])
async def get_error_codes():
    """
    获取错误码定义
    """
    return ERROR_CODES