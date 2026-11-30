# D:\auth_backend\friend\schemas.py
from pydantic import BaseModel, Field, validator, ConfigDict
from typing import Optional, List, Dict, Any
from datetime import datetime
from enum import Enum

# 基础响应
class BaseResponse(BaseModel):
    success: bool = True
    message: Optional[str] = None
    data: Optional[Any] = None

# 用户相关
class UserBase(BaseModel):
    username: str
    avatar: Optional[str] = None
    status: Optional[str] = None

class UserResponse(UserBase):
    id: int
    auth_user_id: int
    level: int = 1
    fish_coins: int = 0
    likes_received: int = 0
    last_active: datetime
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

class UserSearchResponse(BaseModel):
    id: int
    auth_user_id: int
    username: str
    avatar: Optional[str]
    status: str
    level: int
    last_active: datetime
    is_friend: bool = False
    
    model_config = ConfigDict(from_attributes=True)

# 好友相关
class FriendResponse(BaseModel):
    id: int
    user_id: int  # 主系统用户ID
    name: str
    avatar: str
    status: str
    friendship_level: int
    friendship_points: int
    likes_received: int
    is_online: bool
    last_active: datetime
    is_invited_to_garden: bool = False
    created_at: datetime
    note: Optional[str] = None
    
    model_config = ConfigDict(from_attributes=True)

class FriendDetailResponse(FriendResponse):
    friendship_detail: Optional[Dict[str, Any]] = None
    recent_interactions: List[Dict[str, Any]] = []
    stats: Optional[Dict[str, Any]] = None

# 好友申请
class FriendRequestCreate(BaseModel):
    to_user_id: int = Field(..., ge=1)
    message: Optional[str] = Field(None, max_length=500)

class FriendRequestResponse(BaseModel):
    id: int
    from_user_id: int
    from_user_name: str
    from_user_avatar:  Optional[str] = None  # 改为可选
    # 接收方信息：用于"我发出的申请"列表展示对方昵称
    to_user_id: Optional[int] = None
    to_user_name: Optional[str] = None
    to_user_avatar: Optional[str] = None
    message: str
    status: str
    request_time: datetime
    
    model_config = ConfigDict(from_attributes=True)

# 搜索
class SearchParams(BaseModel):
    keyword: str = Field(..., min_length=1, max_length=50)
    page: int = Field(1, ge=1)
    page_size: int = Field(20, ge=1, le=100)

class SearchResponse(BaseModel):
    users: List[UserSearchResponse]
    total: int
    page: int
    page_size: int
    total_pages: int

# 好友推荐
class FriendRecommendationResponse(BaseModel):
    user_id: int
    auth_user_id: int
    username: str
    avatar: Optional[str]
    status: str
    reason: str
    mutual_friends_count: int = 0
    
    model_config = ConfigDict(from_attributes=True)

# 互动功能
class LikeRequest(BaseModel):
    friend_id: int = Field(..., ge=1)
    type: str = Field("normal", pattern="^(normal|super|double)$")

class LikeResponse(BaseModel):
    id: int
    from_user_id: int
    to_user_id: int
    type: str
    subtype: str
    friendship_points: int
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

class CatInteractionRequest(BaseModel):
    friend_id: int = Field(..., ge=1)
    interaction_type: str = Field(..., pattern="^(play|feed|groom)$")
    cat_mood: Optional[str] = Field("happy", pattern="^(happy|sleepy|playful)$")
    duration: int = Field(30, ge=1, le=300)

class CatInteractionResponse(BaseModel):
    id: int
    from_user_id: int
    to_user_id: int
    type: str
    subtype: str
    friendship_points: int
    cat_response: str
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

class InteractionHistoryResponse(BaseModel):
    id: int
    friend_id: int
    friend_name: str
    friend_avatar: Optional[str]
    type: str
    subtype: str
    description: str
    direction: str  # sent or received
    friendship_points: int
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

# 统计相关
class TodayStatsResponse(BaseModel):
    date: str
    total_interactions: int
    likes_sent: int
    likes_received: int
    messages_sent: int
    messages_received: int
    cat_interactions_sent: int
    cat_interactions_received: int
    friendship_points_earned: int

class FriendshipRankResponse(BaseModel):
    rank: int
    friend_id: int
    friend_name: str
    friend_avatar: Optional[str]
    friendship_level: int
    friendship_points: int
    is_online: bool
    
    model_config = ConfigDict(from_attributes=True)

# 分页
class PaginationParams(BaseModel):
    page: int = Field(1, ge=1)
    page_size: int = Field(20, ge=1, le=100)

class PaginatedResponse(BaseModel):
    items: List[Any]
    total: int
    page: int
    page_size: int
    total_pages: int

# 在线状态
class OnlineStatusRequest(BaseModel):
    friend_ids: List[int]

class OnlineStatusResponse(BaseModel):
    friend_id: int
    is_online: bool
    last_active: datetime
    current_activity: Optional[str] = None
    
    model_config = ConfigDict(from_attributes=True)

# 好友私信
class DirectMessageCreate(BaseModel):
    to_user_id: int = Field(..., ge=1)
    content: str = Field(..., min_length=1, max_length=1000)

class DirectMessageResponse(BaseModel):
    id: int
    from_user_id: int
    to_user_id: int
    from_user_name: str
    from_user_avatar: Optional[str] = None
    content: str
    is_read: bool
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)

class ConversationResponse(BaseModel):
    friend_id: int
    friend_name: str
    friend_avatar: Optional[str] = None
    last_message: str
    last_message_at: datetime
    unread_count: int = 0

    model_config = ConfigDict(from_attributes=True)

# 通知
class NotificationResponse(BaseModel):
    id: int
    user_id: int
    type: str
    title: str
    content: str
    related_id: Optional[int]
    is_read: bool
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

# 花园邀请
class GardenInvitationResponse(BaseModel):
    id: int
    from_user_id: int
    from_user_name: str
    from_user_avatar: Optional[str]
    status: str
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

# 错误响应
class ErrorResponse(BaseModel):
    success: bool = False
    error_code: str
    message: str
    details: Optional[Dict[str, Any]] = None

# WebSocket消息
class WebSocketMessage(BaseModel):
    type: str
    data: Dict[str, Any]
    timestamp: datetime = Field(default_factory=datetime.now)