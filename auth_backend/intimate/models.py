# D:\auth_backend\intimate\models.py
from sqlalchemy import Column, Integer, String, Boolean, DateTime, ForeignKey, Text, Float
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from .database import Base
from datetime import datetime

# 亲密用户表（关联到主认证系统）
class IntimateUser(Base):
    __tablename__ = "intimate_users"
    
    id = Column(Integer, primary_key=True, index=True)
    auth_user_id = Column(Integer, unique=True, index=True, nullable=False)  # 关联主认证系统的用户ID
    username = Column(String(50))
    intimacy_level = Column(Integer, default=50)  # 用户与小猫的亲密度（0-100）
    diary_count = Column(Integer, default=0)  # 日记数量
    mood_record_count = Column(Integer, default=0)  # 心情记录数量
    last_diary_date = Column(DateTime, nullable=True)  # 最后写日记日期
    created_at = Column(DateTime, server_default=func.now())
    updated_at = Column(DateTime, onupdate=func.now())
    
    # 关系
    cat = relationship("Cat", back_populates="user", uselist=False)
    diary_entries = relationship("DiaryEntry", back_populates="user", cascade="all, delete-orphan")
    mood_records = relationship("MoodRecord", back_populates="user", cascade="all, delete-orphan")

# 猫咪表（每个用户有一只小猫）
class Cat(Base):
    __tablename__ = "cats"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("intimate_users.id"), unique=True, index=True, nullable=False)
    name = Column(String(50), default="小猫")  # 猫咪名字
    nickname = Column(String(50), default="宝贝")  # 猫咪爱称
    intimacy_level = Column(Integer, default=50)  # 猫咪与用户的亲密度（0-100）
    last_interaction = Column(DateTime, server_default=func.now())  # 最后互动时间
    created_at = Column(DateTime, server_default=func.now())
    
    # 关系
    user = relationship("IntimateUser", back_populates="cat")

# 日记表
class DiaryEntry(Base):
    __tablename__ = "diary_entries"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("intimate_users.id"), index=True, nullable=False)
    date = Column(DateTime, nullable=False)  # 日记日期
    title = Column(String(200), nullable=False)  # 日记标题
    content = Column(Text, nullable=False)  # 日记内容
    images = Column(JSONB, default=[])  # 图片路径列表
    mood = Column(String(20), nullable=False)  # 心情标签
    intimacy_points = Column(Integer, default=10)  # 增加的亲密度
    cat_reaction = Column(Text)  # 小猫的反应文案
    created_at = Column(DateTime, server_default=func.now())
    
    # 关系
    user = relationship("IntimateUser", back_populates="diary_entries")

# 心情记录表
class MoodRecord(Base):
    __tablename__ = "mood_records"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("intimate_users.id"), index=True, nullable=False)
    date = Column(DateTime, nullable=False)  # 记录日期
    mood = Column(String(20), nullable=False)  # 心情标签
    note = Column(Text)  # 备注
    score = Column(Integer, default=3)  # 1-5分
    created_at = Column(DateTime, server_default=func.now())
    
    # 关系
    user = relationship("IntimateUser", back_populates="mood_records")