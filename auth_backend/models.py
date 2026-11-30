from sqlalchemy import Column, Integer, String, Boolean, DateTime, ForeignKey, Text, Enum
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from database import Base
import enum

class User(Base):
    __tablename__ = "users"
    
    id = Column(Integer, primary_key=True, index=True)
    phone = Column(String(11), unique=True, index=True, nullable=False)
    username = Column(String(50))
    hashed_password = Column(String(255), nullable=False)
    is_active = Column(Boolean, default=True)
    created_at = Column(DateTime, server_default=func.now())
    updated_at = Column(DateTime, onupdate=func.now())
    
    # 添加关系
    profile = relationship("UserProfile", back_populates="user", uselist=False)
    visitors = relationship("VisitorRecord", foreign_keys="VisitorRecord.visited_user_id", back_populates="visited_user")
    tokens = relationship("Token", back_populates="user")

class Token(Base):
    __tablename__ = "tokens"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), index=True)
    token = Column(String(500), unique=True, index=True)
    expires_at = Column(DateTime)
    created_at = Column(DateTime, server_default=func.now())
    
    # 添加关系
    user = relationship("User", back_populates="tokens")

class UserProfile(Base):
    """用户个人资料表"""
    __tablename__ = "user_profiles"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), unique=True, index=True, nullable=False)
    nickname = Column(String(50))  # 爱称
    title = Column(String(50), default="萌新")  # 称号
    level = Column(Integer, default=1)  # 等级
    experience = Column(Integer, default=0)  # 经验值
    avatar_url = Column(String(500))  # 头像URL
    bio = Column(String(500))  # 个性签名
    theme_color = Column(String(20), default="#FF69B4")  # 主题颜色
    
    # 猫咪相关
    cat_name = Column(String(50), default="小白")  # 猫咪名字
    cat_nickname = Column(String(50), default="宝宝")  # 猫咪爱称
    
    created_at = Column(DateTime, server_default=func.now())
    updated_at = Column(DateTime, onupdate=func.now())
    
    # 关系
    user = relationship("User", back_populates="profile")

class VisitorRecord(Base):
    """访客记录表"""
    __tablename__ = "visitor_records"
    
    id = Column(Integer, primary_key=True, index=True)
    visited_user_id = Column(Integer, ForeignKey("users.id"), index=True, nullable=False)  # 被访问的用户
    visitor_id = Column(Integer, ForeignKey("users.id"), index=True, nullable=False)  # 访问者
    visit_time = Column(DateTime, server_default=func.now())
    duration = Column(Integer, default=0)  # 访问时长（秒）
    is_new = Column(Boolean, default=True)  # 是否是新访客
    
    # 关系
    visited_user = relationship("User", foreign_keys=[visited_user_id], back_populates="visitors")
    visitor = relationship("User", foreign_keys=[visitor_id])

class LevelReward(Base):
    """等级奖励表"""
    __tablename__ = "level_rewards"
    
    id = Column(Integer, primary_key=True, index=True)
    level = Column(Integer, unique=True, index=True, nullable=False)
    reward_type = Column(String(50))  # 奖励类型（title, item, feature）
    reward_value = Column(String(200))  # 奖励值
    description = Column(String(200))  # 奖励描述
    icon_url = Column(String(500))  # 奖励图标
    
    created_at = Column(DateTime, server_default=func.now())