from pydantic import BaseModel, Field, field_validator, ConfigDict, AliasChoices
from typing import Optional, List, Dict, Any
from datetime import datetime
from enum import Enum

class UserBase(BaseModel):
    phone: str
    username: Optional[str] = None

class UserCreate(BaseModel):
    phone: str
    password: str
    username: Optional[str] = None
    
    @field_validator('phone')
    @classmethod
    def validate_phone(cls, v):
        if len(v) != 11:
            raise ValueError('手机号必须为11位')
        if not v.isdigit():
            raise ValueError('手机号必须为数字')
        if not v.startswith('1'):
            raise ValueError('手机号格式不正确')
        return v
    
    @field_validator('password')
    @classmethod
    def validate_password(cls, v):
        if len(v) < 6:
            raise ValueError('密码长度至少6位')
        return v

class UserLogin(BaseModel):
    phone: str
    password: str

class UserResponse(UserBase):
    id: int
    is_active: bool
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

class Token(BaseModel):
    access_token: str
    token_type: str = "bearer"
    phone: str
    username: Optional[str] = None
    user_id: Optional[int] = None

class TokenData(BaseModel):
    phone: Optional[str] = None

# 基础模型
class ProfileBase(BaseModel):
    nickname: Optional[str] = None
    title: Optional[str] = "萌新"
    bio: Optional[str] = None
    theme_color: Optional[str] = "#FF69B4"
    cat_name: Optional[str] = "小白"
    cat_nickname: Optional[str] = "宝宝"


# 请求模型
class ProfileUpdate(ProfileBase):
    pass

# 响应模型
class ProfileResponse(ProfileBase):
    id: int
    user_id: int
    level: int
    experience: int
    avatar_url: Optional[str] = None
    created_at: datetime
    updated_at: Optional[datetime] = None
    
    model_config = ConfigDict(from_attributes=True)

class VisitorRecordResponse(BaseModel):
    id: int
    visitor_id: int
    visitor_name: str
    visitor_avatar: Optional[str] = None
    visit_time: datetime
    duration: int
    is_new: bool
    
    model_config = ConfigDict(from_attributes=True)

class LevelRewardResponse(BaseModel):
    id: int
    level: int
    reward_type: str
    reward_value: str
    description: str
    icon_url: Optional[str] = None
    
    model_config = ConfigDict(from_attributes=True)

class TodayStatsResponse(BaseModel):
    total_visitors: int
    new_visitors: int
    level: int
    experience: int
    next_level_exp: int
    progress_percentage: float

class TitlesResponse(BaseModel):
    titles: List[str]
    current_title: str
    unlock_conditions: Dict[str, str]