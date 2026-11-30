# D:\auth_backend\intimate\schemas.py
from pydantic import BaseModel, Field, validator, ConfigDict
from typing import Optional, List, Dict, Any, Union
from datetime import datetime
from enum import Enum

# ============== 基础模型 ==============

class BaseResponse(BaseModel):
    """基础响应模型"""
    success: bool = True
    message: Optional[str] = None
    data: Optional[Any] = None

# ============== 用户和猫咪相关 ==============

class CatResponse(BaseModel):
    """猫咪响应模型"""
    id: int
    user_id: int
    name: str
    nickname: str
    intimacy_level: int
    last_interaction: datetime
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

class UserResponse(BaseModel):
    """用户响应模型"""
    id: int
    auth_user_id: int
    username: str
    intimacy_level: int
    diary_count: int
    mood_record_count: int
    last_diary_date: Optional[datetime] = None
    created_at: datetime
    cat: Optional[CatResponse] = None
    
    model_config = ConfigDict(from_attributes=True)

class CatUpdate(BaseModel):
    """猫咪更新模型"""
    name: Optional[str] = Field(None, min_length=1, max_length=50)
    nickname: Optional[str] = Field(None, min_length=1, max_length=50)

class IntimacyResponse(BaseModel):
    """亲密度响应模型"""
    user_intimacy: int = Field(..., ge=0, le=100)
    cat_intimacy: int = Field(..., ge=0, le=100)
    total_points: int
    next_level_points: int
    progress: float = Field(..., ge=0, le=1)

# ============== 日记相关 ==============

class DiaryEntryBase(BaseModel):
    """日记基础模型"""
    title: str = Field(..., min_length=1, max_length=200)
    content: str = Field(..., min_length=1, max_length=5000)
    images: Optional[List[str]] = []
    mood: str = Field(..., min_length=1, max_length=20)

class DiaryEntryCreate(DiaryEntryBase):
    """日记创建模型"""
    pass

class DiaryEntryResponse(DiaryEntryBase):
    """日记响应模型"""
    id: int
    user_id: int
    date: datetime
    intimacy_points: int = Field(default=10, ge=0, le=50)
    cat_reaction: str
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

# ============== 心情记录相关 ==============

class MoodRecordBase(BaseModel):
    """心情记录基础模型"""
    mood: str = Field(..., min_length=1, max_length=20)
    note: Optional[str] = Field(None, max_length=500)
    score: int = Field(..., ge=1, le=5)

class MoodRecordCreate(MoodRecordBase):
    """心情记录创建模型"""
    pass

class MoodRecordResponse(MoodRecordBase):
    """心情记录响应模型"""
    id: int
    user_id: int
    date: datetime
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

class MoodStatsResponse(BaseModel):
    """心情统计响应模型"""
    average_score: float = Field(..., ge=0, le=5)
    mood_distribution: Dict[str, int]
    recent_records: List[MoodRecordResponse]
    weekly_averages: List[Dict[str, Any]]

# ============== 资源相关 ==============

class WarmMessagesResponse(BaseModel):
    """暖心文案响应模型"""
    messages: List[str]

class MoodTagsResponse(BaseModel):
    """心情标签响应模型"""
    tags: List[str]

# ============== 分页和统计 ==============

class PaginatedResponse(BaseModel):
    """分页响应模型"""
    items: List[Any]
    total: int
    page: int
    page_size: int
    total_pages: int

class StatsSummaryResponse(BaseModel):
    """统计摘要响应模型"""
    total_diaries: int
    total_mood_records: int
    recent_diaries: int
    recent_mood_records: int
    intimacy_level: int
    last_active_date: Optional[datetime]
    cat_interaction_count: int

# ============== 批量操作 ==============

class DiarySyncData(BaseModel):
    """日记同步数据模型"""
    id: Optional[str] = None  # 本地ID，用于去重
    date: Union[str, datetime]
    title: str
    content: str
    images: Optional[List[str]] = []
    mood: str
    intimacy_points: Optional[int] = 10
    cat_reaction: Optional[str] = None

class MoodSyncData(BaseModel):
    """心情同步数据模型"""
    id: Optional[str] = None  # 本地ID，用于去重
    date: Union[str, datetime]
    mood: str
    note: Optional[str] = None
    score: int = Field(..., ge=1, le=5)

class BatchSyncRequest(BaseModel):
    """批量同步请求模型"""
    diaries: List[DiarySyncData] = []
    mood_records: List[MoodSyncData] = []

class BatchSyncResponse(BaseModel):
    """批量同步响应模型"""
    synced_diaries: int
    synced_moods: int
    message: str

# ============== 文件上传 ==============

class FileUploadResponse(BaseModel):
    """文件上传响应模型"""
    filename: str
    url: str
    size: int
    mimetype: str

# ============== 错误响应 ==============

class ErrorResponse(BaseModel):
    """错误响应模型"""
    success: bool = False
    error: str
    detail: Optional[str] = None
    timestamp: datetime = Field(default_factory=datetime.now)