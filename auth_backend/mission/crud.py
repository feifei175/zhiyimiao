# D:\auth_backend\mission\crud.py
from sqlalchemy.orm import Session, joinedload
from sqlalchemy import func, desc, asc, and_, or_
from sqlalchemy.exc import IntegrityError
from typing import List, Optional, Dict, Any, Tuple
from datetime import datetime, date, timedelta
import json
import random

from . import models, schemas
import unified_currency

# ============== 工具函数 ==============
def get_current_date():
    """获取当前日期（去除时间部分）"""
    return date.today()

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

# ============== 用户钱包相关 ==============
def get_user_wallet(db: Session, user_id: int) -> Optional[schemas.WalletResponse]:
    """获取用户钱包信息（与广场小鱼干余额保持统一）"""
    wallet = unified_currency.ensure_aligned(db, user_id)

    return schemas.WalletResponse(
        id=wallet.id,
        user_id=wallet.user_id,
        balance=wallet.balance,
        total_earned=wallet.total_earned,
        total_spent=wallet.total_spent,
        created_at=wallet.created_at,
        updated_at=wallet.updated_at
    )

def update_wallet_balance(db: Session, user_id: int, amount: int, transaction_type: str, description: str = "", commit: bool = True) -> Optional[schemas.WalletResponse]:
    """更新钱包余额。commit=False 时只 flush，由调用方在同一事务内统一提交。"""
    wallet = unified_currency.ensure_aligned(db, user_id, commit=commit)

    # 更新余额（统一货币：小鱼干）
    new_balance = max(0, wallet.balance + amount)
    
    # 创建交易记录
    transaction = models.Transaction(
        user_id=user_id,
        amount=abs(amount),
        type="income" if amount > 0 else "expense",
        transaction_type=transaction_type,
        description=description,
        balance_before=wallet.balance,
        balance_after=new_balance
    )
    db.add(transaction)
    
    # 更新钱包统计
    wallet.balance = new_balance
    if amount > 0:
        wallet.total_earned += amount
    else:
        wallet.total_spent += abs(amount)
    
    wallet.updated_at = datetime.now()
    # 镜像到广场小鱼干余额，保证商城/任务/广场看到的是同一个数
    unified_currency.sync_from_mission(db, user_id, new_balance)
    if commit:
        db.commit()
        db.refresh(wallet)
    else:
        db.flush()

    return schemas.WalletResponse(
        id=wallet.id,
        user_id=wallet.user_id,
        balance=wallet.balance,
        total_earned=wallet.total_earned,
        total_spent=wallet.total_spent,
        created_at=wallet.created_at,
        updated_at=wallet.updated_at
    )

# ============== 每日任务相关 ==============
def check_daily_login_task(db: Session, user_id: int) -> schemas.DailyTaskResponse:
    """检查每日登录任务"""
    today = get_current_date()
    
    # 检查今天是否已经完成登录任务
    task = db.query(models.DailyTask).filter(
        models.DailyTask.user_id == user_id,
        models.DailyTask.task_type == "daily_login",
        models.DailyTask.completed_date == today
    ).first()
    
    if task:
        # 今天已经完成
        return schemas.DailyTaskResponse(
            task_type="daily_login",
            completed=True,
            progress=2,
            max_progress=2,
            reward_amount=2,
            description="每日登录",
            completed_date=task.completed_date
        )
    
    # 今天尚未完成
    return schemas.DailyTaskResponse(
        task_type="daily_login",
        completed=False,
        progress=0,
        max_progress=2,
        reward_amount=2,
        description="每日登录",
        completed_date=None
    )

def complete_daily_login_task(db: Session, user_id: int) -> Dict[str, Any]:
    """完成每日登录任务"""
    today = get_current_date()
    
    # 检查今天是否已经完成
    existing_task = db.query(models.DailyTask).filter(
        models.DailyTask.user_id == user_id,
        models.DailyTask.task_type == "daily_login",
        models.DailyTask.completed_date == today
    ).first()
    
    if existing_task:
        return {
            "success": False,
            "message": "今天已经完成登录任务",
            "reward": 0
        }
    
    # 创建任务记录
    task = models.DailyTask(
        user_id=user_id,
        task_type="daily_login",
        completed_date=today,
        reward_amount=2,
        progress=2,
        max_progress=2
    )
    db.add(task)
    
    # 更新钱包余额
    wallet_response = update_wallet_balance(
        db=db,
        user_id=user_id,
        amount=2,
        transaction_type="daily_login_reward",
        description="每日登录奖励"
    )
    
    db.commit()
    
    return {
        "success": True,
        "message": "登录任务完成，获得2小鱼干",
        "reward": 2,
        "wallet": wallet_response
    }

def check_companion_task(db: Session, user_id: int) -> schemas.DailyTaskResponse:
    """检查陪伴功能任务"""
    today = get_current_date()
    
    # 获取今天的陪伴任务记录
    task = db.query(models.DailyTask).filter(
        models.DailyTask.user_id == user_id,
        models.DailyTask.task_type == "companion",
        models.DailyTask.completed_date == today
    ).first()
    
    if task:
        progress = task.progress or 0
        return schemas.DailyTaskResponse(
            task_type="companion",
            completed=progress >= 5,
            progress=progress,
            max_progress=5,
            reward_amount=5,
            description="使用陪伴功能",
            completed_date=task.completed_date
        )
    
    # 今天尚未开始
    return schemas.DailyTaskResponse(
        task_type="companion",
        completed=False,
        progress=0,
        max_progress=5,
        reward_amount=5,
        description="使用陪伴功能",
        completed_date=None
    )

def update_companion_task(db: Session, user_id: int, duration_minutes: int = 1) -> Dict[str, Any]:
    """更新陪伴功能任务进度"""
    today = get_current_date()
    old_progress = 0  # 新任务场景：本次从 0 开始计数
    
    # 获取今天的陪伴任务记录（行锁：并发上报串行化，避免重复发奖）
    task = db.query(models.DailyTask).filter(
        models.DailyTask.user_id == user_id,
        models.DailyTask.task_type == "companion",
        models.DailyTask.completed_date == today
    ).with_for_update().first()
    
    if not task:
        # 创建新任务记录（按实际上报的分钟数推进，最多 5）
        increment = max(1, min(duration_minutes, 5))
        task = models.DailyTask(
            user_id=user_id,
            task_type="companion",
            completed_date=today,
            reward_amount=5,
            progress=increment,
            max_progress=5
        )
        db.add(task)
        try:
            db.flush()
        except IntegrityError:
            # 并发首次创建：另一个请求已插入同样的 (user, type, date) 记录。
            # 回滚后重新读取它，按"已存在任务"路径推进，避免 500。
            db.rollback()
            task = db.query(models.DailyTask).filter(
                models.DailyTask.user_id == user_id,
                models.DailyTask.task_type == "companion",
                models.DailyTask.completed_date == today
            ).with_for_update().first()
            if task is None:
                raise
            old_progress = task.progress
            if task.progress < 5:
                increment = max(1, min(duration_minutes, 5))
                task.progress = min(task.progress + increment, 5)
                task.updated_at = datetime.now()
    else:
        # 更新现有任务进度（记录更新前进度用于幂等发奖）
        old_progress = task.progress
        if task.progress < 5:
            increment = max(1, min(duration_minutes, 5))
            task.progress = min(task.progress + increment, 5)
            task.updated_at = datetime.now()

    # 仅当本次调用"刚好达成"5 时发奖，避免满进度后重复领取刷币
    if old_progress < 5 and task.progress == 5:
        # 发放奖励
        try:
            wallet_response = update_wallet_balance(
                db=db,
                user_id=user_id,
                amount=5,
                transaction_type="companion_reward",
                description="陪伴功能完成奖励",
                commit=False,
            )
            # 任务进度与钱包发奖同一事务一次提交，避免中间失败导致重复领奖
            db.commit()
        except Exception:
            db.rollback()
            raise
        
        return {
            "success": True,
            "message": "陪伴任务完成，获得5小鱼干",
            "progress": task.progress,
            "max_progress": task.max_progress,
            "completed": True,
            "reward": 5 if task.progress == 5 else 0,
            "wallet": wallet_response if task.progress == 5 else None
        }
    else:
        db.commit()
        return {
            "success": True,
            "message": f"陪伴任务进度更新：{task.progress}/5",
            "progress": task.progress,
            "max_progress": task.max_progress,
            "completed": False,
            "reward": 0
        }

def check_chat_task(db: Session, user_id: int) -> schemas.DailyTaskResponse:
    """检查聊天功能任务"""
    today = get_current_date()
    
    # 获取今天的聊天任务记录
    task = db.query(models.DailyTask).filter(
        models.DailyTask.user_id == user_id,
        models.DailyTask.task_type == "chat",
        models.DailyTask.completed_date == today
    ).first()
    
    if task:
        progress = task.progress or 0
        return schemas.DailyTaskResponse(
            task_type="chat",
            completed=progress >= 5,
            progress=progress,
            max_progress=5,
            reward_amount=5,
            description="使用聊天功能",
            completed_date=task.completed_date
        )
    
    # 今天尚未开始
    return schemas.DailyTaskResponse(
        task_type="chat",
        completed=False,
        progress=0,
        max_progress=5,
        reward_amount=5,
        description="使用聊天功能",
        completed_date=None
    )

def update_chat_task(db: Session, user_id: int, message_count: int = 1) -> Dict[str, Any]:
    """更新聊天功能任务进度"""
    today = get_current_date()
    old_progress = 0
    
    # 获取今天的聊天任务记录（行锁：并发上报串行化，避免重复发奖）
    task = db.query(models.DailyTask).filter(
        models.DailyTask.user_id == user_id,
        models.DailyTask.task_type == "chat",
        models.DailyTask.completed_date == today
    ).with_for_update().first()
    
    if not task:
        # 创建新任务记录（按实际上报的消息数推进，最多 5）
        increment = max(1, min(message_count, 5))
        task = models.DailyTask(
            user_id=user_id,
            task_type="chat",
            completed_date=today,
            reward_amount=5,
            progress=increment,
            max_progress=5
        )
        db.add(task)
        try:
            db.flush()
        except IntegrityError:
            # 并发首次创建：另一个请求已插入同样的 (user, type, date) 记录。
            # 回滚后重新读取它，按"已存在任务"路径推进，避免 500。
            db.rollback()
            task = db.query(models.DailyTask).filter(
                models.DailyTask.user_id == user_id,
                models.DailyTask.task_type == "chat",
                models.DailyTask.completed_date == today
            ).with_for_update().first()
            if task is None:
                raise
            old_progress = task.progress
            if task.progress < 5:
                increment = max(1, min(message_count, 5))
                task.progress = min(task.progress + increment, 5)
                task.updated_at = datetime.now()
    else:
        # 更新现有任务进度（记录更新前进度用于幂等发奖）
        old_progress = task.progress
        if task.progress < 5:
            increment = max(1, min(message_count, 5))
            task.progress = min(task.progress + increment, 5)
            task.updated_at = datetime.now()

    # 仅当本次调用"刚好达成"5 时发奖
    if old_progress < 5 and task.progress == 5:
        # 发放奖励
        try:
            wallet_response = update_wallet_balance(
                db=db,
                user_id=user_id,
                amount=5,
                transaction_type="chat_reward",
                description="聊天功能完成奖励",
                commit=False,
            )
            # 任务进度与钱包发奖同一事务一次提交，避免中间失败导致重复领奖
            db.commit()
        except Exception:
            db.rollback()
            raise
        
        return {
            "success": True,
            "message": "聊天任务完成，获得5小鱼干",
            "progress": task.progress,
            "max_progress": task.max_progress,
            "completed": True,
            "reward": 5 if task.progress == 5 else 0,
            "wallet": wallet_response if task.progress == 5 else None
        }
    else:
        db.commit()
        return {
            "success": True,
            "message": f"聊天任务进度更新：{task.progress}/5",
            "progress": task.progress,
            "max_progress": task.max_progress,
            "completed": False,
            "reward": 0
        }

def check_square_task(db: Session, user_id: int) -> schemas.DailyTaskResponse:
    """检查广场逛一逛任务"""
    today = get_current_date()
    
    # 获取今天的广场任务记录
    task = db.query(models.DailyTask).filter(
        models.DailyTask.user_id == user_id,
        models.DailyTask.task_type == "square_visit",
        models.DailyTask.completed_date == today
    ).first()
    
    if task:
        progress = task.progress or 0
        return schemas.DailyTaskResponse(
            task_type="square_visit",
            completed=progress >= 5,
            progress=progress,
            max_progress=5,
            reward_amount=5,
            description="逛一逛广场",
            completed_date=task.completed_date
        )
    
    # 今天尚未开始
    return schemas.DailyTaskResponse(
        task_type="square_visit",
        completed=False,
        progress=0,
        max_progress=5,
        reward_amount=5,
        description="逛一逛广场",
        completed_date=None
    )

def update_square_task(db: Session, user_id: int, visit_count: int = 1) -> Dict[str, Any]:
    """更新广场逛一逛任务进度"""
    today = get_current_date()
    old_progress = 0
    
    # 获取今天的广场任务记录（行锁：并发上报串行化，避免重复发奖）
    task = db.query(models.DailyTask).filter(
        models.DailyTask.user_id == user_id,
        models.DailyTask.task_type == "square_visit",
        models.DailyTask.completed_date == today
    ).with_for_update().first()
    
    if not task:
        # 创建新任务记录（按实际上报的访问次数推进，最多 5）
        increment = max(1, min(visit_count, 5))
        task = models.DailyTask(
            user_id=user_id,
            task_type="square_visit",
            completed_date=today,
            reward_amount=5,
            progress=increment,
            max_progress=5
        )
        db.add(task)
        try:
            db.flush()
        except IntegrityError:
            # 并发首次创建：另一个请求已插入同样的 (user, type, date) 记录。
            # 回滚后重新读取它，按"已存在任务"路径推进，避免 500。
            db.rollback()
            task = db.query(models.DailyTask).filter(
                models.DailyTask.user_id == user_id,
                models.DailyTask.task_type == "square_visit",
                models.DailyTask.completed_date == today
            ).with_for_update().first()
            if task is None:
                raise
            old_progress = task.progress
            if task.progress < 5:
                increment = max(1, min(visit_count, 5))
                task.progress = min(task.progress + increment, 5)
                task.updated_at = datetime.now()
    else:
        # 更新现有任务进度（记录更新前进度用于幂等发奖）
        old_progress = task.progress
        if task.progress < 5:
            increment = max(1, min(visit_count, 5))
            task.progress = min(task.progress + increment, 5)
            task.updated_at = datetime.now()

    # 仅当本次调用"刚好达成"5 时发奖
    if old_progress < 5 and task.progress == 5:
        # 发放奖励
        try:
            wallet_response = update_wallet_balance(
                db=db,
                user_id=user_id,
                amount=5,
                transaction_type="square_visit_reward",
                description="广场逛一逛奖励",
                commit=False,
            )
            # 任务进度与钱包发奖同一事务一次提交，避免中间失败导致重复领奖
            db.commit()
        except Exception:
            db.rollback()
            raise
        
        return {
            "success": True,
            "message": "广场任务完成，获得5小鱼干",
            "progress": task.progress,
            "max_progress": task.max_progress,
            "completed": True,
            "reward": 5 if task.progress == 5 else 0,
            "wallet": wallet_response if task.progress == 5 else None
        }
    else:
        db.commit()
        return {
            "success": True,
            "message": f"广场任务进度更新：{task.progress}/5",
            "progress": task.progress,
            "max_progress": task.max_progress,
            "completed": False,
            "reward": 0
        }

# ============== 批量获取任务状态 ==============
def get_all_daily_tasks(db: Session, user_id: int) -> List[schemas.DailyTaskResponse]:
    """获取用户的所有每日任务状态"""
    today = get_current_date()
    
    tasks = []
    
    # 登录任务
    login_task = check_daily_login_task(db, user_id)
    tasks.append(login_task)
    
    # 陪伴任务
    companion_task = check_companion_task(db, user_id)
    tasks.append(companion_task)
    
    # 聊天任务
    chat_task = check_chat_task(db, user_id)
    tasks.append(chat_task)
    
    # 广场任务
    square_task = check_square_task(db, user_id)
    tasks.append(square_task)
    
    return tasks

def get_daily_summary(db: Session, user_id: int) -> schemas.DailySummaryResponse:
    """获取每日任务汇总"""
    today = get_current_date()
    
    # 获取所有任务
    tasks = get_all_daily_tasks(db, user_id)
    
    # 计算统计信息
    total_tasks = len(tasks)
    completed_tasks = sum(1 for task in tasks if task.completed)
    total_possible_rewards = sum(task.reward_amount for task in tasks)
    earned_today = 0
    
    # 获取今天的所有任务记录来计算实际获得奖励
    today_tasks = db.query(models.DailyTask).filter(
        models.DailyTask.user_id == user_id,
        models.DailyTask.completed_date == today
    ).all()
    
    for task in today_tasks:
        if task.progress >= task.max_progress:
            earned_today += task.reward_amount
    
    return schemas.DailySummaryResponse(
        date=today,
        total_tasks=total_tasks,
        completed_tasks=completed_tasks,
        completion_rate=round(completed_tasks / total_tasks * 100, 1) if total_tasks > 0 else 0,
        total_possible_rewards=total_possible_rewards,
        earned_today=earned_today,
        tasks=tasks
    )

# ============== 交易记录相关 ==============
def get_transactions(
    db: Session,
    user_id: int,
    page: int = 1,
    page_size: int = 20,
    transaction_type: Optional[str] = None,
    start_date: Optional[date] = None,
    end_date: Optional[date] = None
) -> Tuple[List[schemas.TransactionResponse], int]:
    """获取用户交易记录"""
    query = db.query(models.Transaction).filter(
        models.Transaction.user_id == user_id
    )
    
    # 应用筛选条件
    if transaction_type:
        query = query.filter(models.Transaction.type == transaction_type)
    
    if start_date:
        query = query.filter(models.Transaction.created_at >= start_date)
    
    if end_date:
        # 结束日期包含当天
        next_day = end_date + timedelta(days=1)
        query = query.filter(models.Transaction.created_at < next_day)
    
    # 计算总数
    total = query.count()
    
    # 分页
    offset = (page - 1) * page_size
    transactions = query.order_by(desc(models.Transaction.created_at)).offset(offset).limit(page_size).all()
    
    # 转换为响应模型
    transaction_responses = []
    for trans in transactions:
        trans_response = schemas.TransactionResponse(
            id=trans.id,
            user_id=trans.user_id,
            amount=trans.amount,
            type=trans.type,
            transaction_type=trans.transaction_type,
            description=trans.description,
            balance_before=trans.balance_before,
            balance_after=trans.balance_after,
            created_at=trans.created_at
        )
        transaction_responses.append(trans_response)
    
    return transaction_responses, total

# ============== 统计信息 ==============
def get_stats_summary(db: Session, user_id: int) -> schemas.StatsSummaryResponse:
    """获取统计摘要"""
    # 获取钱包信息
    wallet = get_user_wallet(db, user_id)
    
    # 计算连续登录天数
    today = get_current_date()
    consecutive_days = 0
    
    # 获取最近的登录任务记录
    login_tasks = db.query(models.DailyTask).filter(
        models.DailyTask.user_id == user_id,
        models.DailyTask.task_type == "daily_login"
    ).order_by(desc(models.DailyTask.completed_date)).all()
    
    current_date = today
    for task in login_tasks:
        if task.completed_date == current_date:
            consecutive_days += 1
            current_date = current_date - timedelta(days=1)
        else:
            break
    
    # 获取本月完成任务数量
    first_day_of_month = date(today.year, today.month, 1)
    monthly_tasks = db.query(models.DailyTask).filter(
        models.DailyTask.user_id == user_id,
        models.DailyTask.completed_date >= first_day_of_month,
        models.DailyTask.progress >= models.DailyTask.max_progress
    ).count()
    
    # 获取总完成任务数量
    total_tasks = db.query(models.DailyTask).filter(
        models.DailyTask.user_id == user_id,
        models.DailyTask.progress >= models.DailyTask.max_progress
    ).count()
    
    return schemas.StatsSummaryResponse(
        wallet_balance=wallet.balance,
        total_earned=wallet.total_earned,
        total_spent=wallet.total_spent,
        consecutive_login_days=consecutive_days,
        monthly_completed_tasks=monthly_tasks,
        total_completed_tasks=total_tasks,
        first_join_date=wallet.created_at.date()
    )

# ============== 批量操作 ==============
def batch_update_tasks(db: Session, user_id: int, updates: List[Dict[str, Any]]) -> Dict[str, Any]:
    """批量更新任务进度"""
    results = []
    
    for update in updates:
        task_type = update.get("task_type")
        action = update.get("action")
        
        try:
            if task_type == "companion" and action == "use":
                result = update_companion_task(db, user_id)
                results.append({
                    "task_type": task_type,
                    "success": result["success"],
                    "message": result["message"]
                })
            elif task_type == "chat" and action == "use":
                result = update_chat_task(db, user_id)
                results.append({
                    "task_type": task_type,
                    "success": result["success"],
                    "message": result["message"]
                })
            elif task_type == "square_visit" and action == "visit":
                result = update_square_task(db, user_id)
                results.append({
                    "task_type": task_type,
                    "success": result["success"],
                    "message": result["message"]
                })
            else:
                results.append({
                    "task_type": task_type,
                    "success": False,
                    "message": f"不支持的操作类型：{task_type} - {action}"
                })
        except Exception as e:
            results.append({
                "task_type": task_type,
                "success": False,
                "message": f"更新失败：{str(e)}"
            })
    
    return {
        "success": all(r["success"] for r in results),
        "results": results
    }