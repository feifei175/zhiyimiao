# D:\auth_backend\mission\models.py
from sqlalchemy import Column, Integer, String, Boolean, DateTime, ForeignKey, Text, Date, Numeric, CheckConstraint, Index  # 添加 Index 导入
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from .database import Base
from datetime import datetime

# 钱包表
class Wallet(Base):
    __tablename__ = "mission_wallets"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, unique=True, index=True, nullable=False)  # 关联主认证系统的用户ID
    balance = Column(Integer, default=0, nullable=False)  # 当前余额（统一货币：小鱼干）
    total_earned = Column(Integer, default=0, nullable=False)  # 累计收入
    total_spent = Column(Integer, default=0, nullable=False)  # 累计支出
    created_at = Column(DateTime, server_default=func.now())
    updated_at = Column(DateTime, onupdate=func.now())
    
    # 关系
    daily_tasks = relationship("DailyTask", back_populates="wallet", cascade="all, delete-orphan")
    transactions = relationship("Transaction", back_populates="wallet", cascade="all, delete-orphan")
    
    # 检查约束：余额不能为负数
    __table_args__ = (
        CheckConstraint('balance >= 0', name='check_balance_non_negative'),
        CheckConstraint('total_earned >= 0', name='check_total_earned_non_negative'),
        CheckConstraint('total_spent >= 0', name='check_total_spent_non_negative'),
    )

# 每日任务表
class DailyTask(Base):
    __tablename__ = "daily_tasks"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("mission_wallets.user_id"), index=True, nullable=False)
    task_type = Column(String(50), nullable=False)  # 任务类型：daily_login, companion, chat, square_visit
    completed_date = Column(Date, nullable=False)  # 完成日期
    reward_amount = Column(Integer, default=0, nullable=False)  # 奖励金额
    progress = Column(Integer, default=0)  # 当前进度
    max_progress = Column(Integer, default=1)  # 最大进度
    created_at = Column(DateTime, server_default=func.now())
    updated_at = Column(DateTime, onupdate=func.now())
    
    # 唯一约束：每个用户每天每种任务只能有一条记录
    __table_args__ = (
        Index('idx_user_task_date', 'user_id', 'task_type', 'completed_date', unique=True),
    )
    
    # 关系
    wallet = relationship("Wallet", back_populates="daily_tasks")

# 交易记录表
class Transaction(Base):
    __tablename__ = "transactions"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("mission_wallets.user_id"), index=True, nullable=False)
    amount = Column(Integer, nullable=False)  # 交易金额（正数）
    type = Column(String(20), nullable=False)  # 类型：income（收入）, expense（支出）
    transaction_type = Column(String(50), nullable=False)  # 交易类型：daily_login_reward, companion_reward等
    description = Column(String(200))  # 交易描述
    balance_before = Column(Integer, nullable=False)  # 交易前余额
    balance_after = Column(Integer, nullable=False)  # 交易后余额
    created_at = Column(DateTime, server_default=func.now())
    
    # 关系
    wallet = relationship("Wallet", back_populates="transactions")
    
    # 检查约束：金额必须为正数
    __table_args__ = (
        CheckConstraint('amount > 0', name='check_amount_positive'),
        CheckConstraint('type IN (\'income\', \'expense\')', name='check_type_valid'),
    )