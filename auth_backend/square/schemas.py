# D:\auth_backend\square\schemas.py
from pydantic import BaseModel, Field, validator, ConfigDict
from typing import Optional, List, Dict, Any, Union
from datetime import datetime
from enum import Enum
import json

# 基础响应
class BaseResponse(BaseModel):
    success: bool = True
    message: Optional[str] = None
    data: Optional[Any] = None

# 用户相关
class UserBase(BaseModel):
    username: str
    avatar: Optional[str] = None
    bio: Optional[str] = None

class UserResponse(UserBase):
    id: int
    auth_user_id: int
    fish_coins: int = 0
    level: int = 1
    experience: int = 0
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

# 共鸣广场
class PostCreate(BaseModel):
    title: str = Field(..., min_length=1, max_length=200)
    content: str = Field(..., min_length=1, max_length=5000)
    category: str = "全部"
    image_url: Optional[str] = None
    tags: List[str] = []
    rating: float = Field(3.0, ge=1.0, le=5.0)

class PostResponse(BaseModel):
    id: int
    user_id: int
    username: str
    avatar: Optional[str]
    title: str
    content: str
    image_url: Optional[str]
    category: str
    tags: List[str]
    likes: int
    comments: int
    gifts: int
    rating: float
    is_featured: bool
    is_liked: bool = False
    view_count: int
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

class CommentCreate(BaseModel):
    content: str = Field(..., min_length=1, max_length=1000)

class CommentResponse(BaseModel):
    id: int
    user_id: int
    username: str
    avatar: Optional[str]
    content: str
    likes: int
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

class GiftSend(BaseModel):
    gift_id: int
    post_id: Optional[int] = None
    story_id: Optional[int] = None
    message: Optional[str] = Field(None, max_length=500)

class GiftResponse(BaseModel):
    id: int
    name: str
    icon: str
    price: int
    description: str
    is_active: bool
    
    model_config = ConfigDict(from_attributes=True)

class GiftRecordResponse(BaseModel):
    id: int
    gift_id: int
    from_user_id: int
    to_user_id: int
    post_id: Optional[int]
    message: Optional[str]
    created_at: datetime
    gift: Optional[GiftResponse] = None
    
    model_config = ConfigDict(from_attributes=True)

# 碎片胶囊
class QuickLessonCreate(BaseModel):
    title: str = Field(..., min_length=1, max_length=100)
    content: str = Field(..., min_length=1, max_length=1000)
    category: str
    duration: str = "30秒"
    difficulty: str = "简单"

class QuickLessonResponse(BaseModel):
    id: int
    title: str
    content: str
    duration: str
    category: str
    difficulty: str
    is_completed: bool = False
    image_url: Optional[str]
    is_featured: bool
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

class EmotionCardResponse(BaseModel):
    id: int
    emotion: str
    description: str
    color: str
    tips: List[str]
    icon: str
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

class CatInspirationResponse(BaseModel):
    id: int
    quote: str
    author: str
    category: str
    likes: int
    is_favorite: bool = False
    is_featured: bool
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

# 成长花园
class CourseSeriesResponse(BaseModel):
    id: int
    title: str
    description: str
    color: str
    progress: float
    total_courses: int
    completed_courses: int
    is_featured: bool
    order_index: int
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

class CourseResponse(BaseModel):
    id: int
    series_id: int
    title: str
    description: str
    content: Optional[str]
    duration: str
    difficulty: str
    reward: str
    reward_item: str
    unlock_level: int
    is_unlocked: bool = False
    is_completed: bool = False
    progress: float = 0.0
    order_index: int
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

class CourseProgressResponse(BaseModel):
    id: int
    user_id: int
    course_id: int
    started_at: datetime
    completed_at: Optional[datetime]
    progress: float
    quiz_score: Optional[float]
    is_completed: bool
    
    model_config = ConfigDict(from_attributes=True)

class RewardItemResponse(BaseModel):
    id: int
    name: str
    description: str
    type: str
    rarity: str
    image_url: Optional[str]
    icon: str
    is_unlocked: bool = False
    date_unlocked: Optional[datetime] = None
    unlock_condition: str
    unlock_level: int
    is_limited: bool
    available_until: Optional[datetime]
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

class UserRewardResponse(BaseModel):
    id: int
    user_id: int
    reward_id: int
    unlocked_at: datetime
    is_equipped: bool
    reward: Optional[RewardItemResponse] = None
    
    model_config = ConfigDict(from_attributes=True)

class UserStatsResponse(BaseModel):
    id: int
    user_id: int
    total_study_time: int
    courses_completed: int
    current_streak: int
    total_rewards: int
    weekly_goal: int
    weekly_progress: int
    progress_percentage: float
    last_study_date: Optional[datetime]
    updated_at: Optional[datetime]
    
    model_config = ConfigDict(from_attributes=True)

# 用户故事
class UserStoryCreate(BaseModel):
    title: str = Field(..., min_length=1, max_length=200)
    content: str = Field(..., min_length=1, max_length=10000)
    author: str = "匿名用户"
    tags: List[str] = []

class UserStoryResponse(BaseModel):
    id: int
    user_id: int
    title: str
    content: str
    excerpt: str
    author: str
    tags: List[str]
    read_count: int
    gift_count: int
    is_approved: bool
    is_featured: bool
    status: str
    submitted_at: datetime
    published_at: Optional[datetime]
    updated_at: Optional[datetime]
    
    model_config = ConfigDict(from_attributes=True)

# 故事更新（仅作者可改，改后重新进入审核）
class UserStoryUpdate(BaseModel):
    title: Optional[str] = Field(None, min_length=1, max_length=200)
    content: Optional[str] = Field(None, min_length=1, max_length=10000)
    tags: Optional[List[str]] = None

# 故事评论
class StoryCommentCreate(BaseModel):
    content: str = Field(..., min_length=1, max_length=1000)

class StoryCommentResponse(BaseModel):
    id: int
    story_id: int
    user_id: int
    username: str
    avatar: Optional[str] = None
    content: str
    created_at: datetime

# 广场个人资料更新
class SquareUserUpdate(BaseModel):
    username: Optional[str] = Field(None, min_length=1, max_length=50)
    bio: Optional[str] = Field(None, max_length=500)
    avatar: Optional[str] = Field(None, max_length=200)

# 通知相关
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

# 学习记录
class LessonRecordResponse(BaseModel):
    id: int
    user_id: int
    lesson_id: int
    completed: bool
    duration: Optional[int]
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

# 收藏
class FavoriteResponse(BaseModel):
    id: int
    user_id: int
    item_type: str
    item_id: int
    created_at: datetime
    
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

# 搜索
class SearchParams(BaseModel):
    keyword: Optional[str] = None
    category: Optional[str] = None
    tags: Optional[List[str]] = None
    page: int = 1
    page_size: int = 20

# 统计
class DailyStats(BaseModel):
    date: str
    posts_count: int
    comments_count: int
    gifts_count: int
    new_users: int

class PopularTagResponse(BaseModel):
    tag: str
    count: int

# 文件上传
class FileUploadResponse(BaseModel):
    filename: str
    url: str
    size: int
    mimetype: str