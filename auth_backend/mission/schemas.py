# D:\auth_backend\mission\schemas.py
from pydantic import BaseModel, Field, validator, ConfigDict
from typing import Optional, List, Dict, Any, Union
from datetime import datetime, date
from enum import Enum

# ============== 基础模型 ==============

class BaseResponse(BaseModel):
    """基础响应模型"""
    success: bool = True
    message: Optional[str] = None
    data: Optional[Any] = None

# ============== 钱包相关 ==============

class WalletResponse(BaseModel):
    """钱包响应模型"""
    id: int
    user_id: int
    balance: int = Field(..., ge=0, description="当前余额")
    total_earned: int = Field(..., ge=0, description="累计收入")
    total_spent: int = Field(..., ge=0, description="累计支出")
    created_at: datetime
    updated_at: Optional[datetime] = None
    
    model_config = ConfigDict(from_attributes=True)

# ============== 每日任务相关 ==============

class DailyTaskResponse(BaseModel):
    """每日任务响应模型"""
    task_type: str
    completed: bool
    progress: int = Field(..., ge=0)
    max_progress: int = Field(..., ge=1)
    reward_amount: int = Field(..., ge=0)
    description: str
    completed_date: Optional[date] = None

class DailySummaryResponse(BaseModel):
    """每日汇总响应模型"""
    date: date
    total_tasks: int
    completed_tasks: int
    completion_rate: float = Field(..., ge=0, le=100)
    total_possible_rewards: int
    earned_today: int
    tasks: List[DailyTaskResponse]

# ============== 交易记录相关 ==============

class TransactionTypeEnum(str, Enum):
    """交易类型枚举"""
    DAILY_LOGIN_REWARD = "daily_login_reward"
    COMPANION_REWARD = "companion_reward"
    CHAT_REWARD = "chat_reward"
    SQUARE_VISIT_REWARD = "square_visit_reward"
    ITEM_PURCHASE = "item_purchase"
    OTHER = "other"

class TransactionResponse(BaseModel):
    """交易记录响应模型"""
    id: int
    user_id: int
    amount: int = Field(..., gt=0, description="交易金额（正数）")
    type: str = Field(..., description="类型：income/expense")
    transaction_type: str
    description: str
    balance_before: int
    balance_after: int
    created_at: datetime
    
    model_config = ConfigDict(from_attributes=True)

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
    wallet_balance: int
    total_earned: int
    total_spent: int
    consecutive_login_days: int
    monthly_completed_tasks: int
    total_completed_tasks: int
    first_join_date: date

# ============== 批量操作 ==============

class BatchUpdateRequest(BaseModel):
    """批量更新请求模型"""
    task_type: str
    action: str  # use, visit, complete

class BatchUpdateResponse(BaseModel):
    """批量更新响应模型"""
    success: bool
    results: List[Dict[str, Any]]

# ============== 错误响应 ==============

class ErrorResponse(BaseModel):
    """错误响应模型"""
    success: bool = False
    error: str
    detail: Optional[str] = None
    timestamp: datetime = Field(default_factory=datetime.now)