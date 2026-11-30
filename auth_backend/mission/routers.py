# mission/routers.py
from fastapi import APIRouter, Depends, HTTPException, status, Query, Body, Path, Request
from sqlalchemy.orm import Session
from typing import List, Optional, Dict, Any
from datetime import datetime, date, timedelta
import math

# 导入依赖
from .dependencies import get_current_user_id, get_user_wallet
from .database import get_db
from . import crud, schemas

router = APIRouter()

# ============== 钱包相关接口 ==============

@router.get("/wallet", response_model=schemas.WalletResponse, tags=["任务模块"])
async def get_wallet(
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id)
):
    """获取用户钱包信息"""
    wallet = crud.get_user_wallet(db, user_id)
    return wallet

# ============== 每日任务接口 ==============

@router.get("/tasks/daily", response_model=List[schemas.DailyTaskResponse], tags=["任务模块"])
async def get_daily_tasks(
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id)
):
    """获取所有每日任务状态"""
    tasks = crud.get_all_daily_tasks(db, user_id)
    return tasks

@router.get("/tasks/daily/login", response_model=schemas.DailyTaskResponse, tags=["任务模块"])
async def get_daily_login_task(
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id)
):
    """获取每日登录任务状态"""
    task = crud.check_daily_login_task(db, user_id)
    return task

@router.post("/tasks/daily/login", response_model=Dict[str, Any], tags=["任务模块"])
async def complete_daily_login_task(
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id)
):
    """完成每日登录任务（领取奖励）"""
    result = crud.complete_daily_login_task(db, user_id)
    return result

@router.get("/tasks/daily/companion", response_model=schemas.DailyTaskResponse, tags=["任务模块"])
async def get_companion_task(
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id)
):
    """获取陪伴功能任务状态"""
    task = crud.check_companion_task(db, user_id)
    return task

@router.post("/tasks/daily/companion", response_model=Dict[str, Any], tags=["任务模块"])
async def update_companion_task(
    duration_minutes: int = Query(1, ge=1, le=1440, description="使用陪伴功能的时长（分钟）"),
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id)
):
    """更新陪伴功能任务进度"""
    result = crud.update_companion_task(db, user_id, duration_minutes)
    return result

@router.get("/tasks/daily/chat", response_model=schemas.DailyTaskResponse, tags=["任务模块"])
async def get_chat_task(
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id)
):
    """获取聊天功能任务状态"""
    task = crud.check_chat_task(db, user_id)
    return task

@router.post("/tasks/daily/chat", response_model=Dict[str, Any], tags=["任务模块"])
async def update_chat_task(
    message_count: int = Query(1, ge=1, le=100, description="发送消息数量"),
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id)
):
    """更新聊天功能任务进度"""
    result = crud.update_chat_task(db, user_id, message_count)
    return result

@router.get("/tasks/daily/square", response_model=schemas.DailyTaskResponse, tags=["任务模块"])
async def get_square_task(
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id)
):
    """获取广场逛一逛任务状态"""
    task = crud.check_square_task(db, user_id)
    return task

@router.post("/tasks/daily/square", response_model=Dict[str, Any], tags=["任务模块"])
async def update_square_task(
    visit_count: int = Query(1, ge=1, le=100, description="逛广场次数"),
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id)
):
    """更新广场逛一逛任务进度"""
    result = crud.update_square_task(db, user_id, visit_count)
    return result

@router.get("/tasks/daily/summary", response_model=schemas.DailySummaryResponse, tags=["任务模块"])
async def get_daily_summary(
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id)
):
    """获取每日任务汇总"""
    summary = crud.get_daily_summary(db, user_id)
    return summary

# ============== 交易记录接口 ==============

@router.get("/transactions", response_model=schemas.PaginatedResponse, tags=["任务模块"])
async def get_transactions(
    page: int = Query(1, ge=1, description="页码"),
    page_size: int = Query(20, ge=1, le=100, description="每页数量"),
    transaction_type: Optional[str] = Query(None, description="交易类型：income/expense"),
    start_date: Optional[date] = Query(None, description="开始日期"),
    end_date: Optional[date] = Query(None, description="结束日期"),
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id)
):
    """获取交易记录"""
    transactions, total = crud.get_transactions(
        db=db,
        user_id=user_id,
        page=page,
        page_size=page_size,
        transaction_type=transaction_type,
        start_date=start_date,
        end_date=end_date
    )
    
    total_pages = math.ceil(total / page_size) if page_size > 0 else 0
    
    return {
        "items": transactions,
        "total": total,
        "page": page,
        "page_size": page_size,
        "total_pages": total_pages
    }

# ============== 统计信息接口 ==============

@router.get("/stats/summary", response_model=schemas.StatsSummaryResponse, tags=["任务模块"])
async def get_stats_summary(
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id)
):
    """获取统计摘要"""
    stats = crud.get_stats_summary(db, user_id)
    return stats

# ============== 批量操作接口 ==============

@router.post("/tasks/batch/update", response_model=Dict[str, Any], tags=["任务模块"])
async def batch_update_tasks(
    updates: List[Dict[str, Any]] = Body(..., description="批量更新数据"),
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id)
):
    """批量更新任务进度"""
    result = crud.batch_update_tasks(db, user_id, updates)
    return result

# ============== 系统信息接口 ==============

@router.get("/info", response_model=Dict[str, Any], tags=["任务模块"])
async def get_mission_info(
    db: Session = Depends(get_db)
):
    """获取任务模块信息"""
    try:
        from .models import Wallet, DailyTask, Transaction
        
        # 统计总数
        total_wallets = db.query(Wallet).count()
        total_tasks = db.query(DailyTask).count()
        total_transactions = db.query(Transaction).count()
        
        # 统计最近24小时活跃数据
        yesterday = datetime.now() - timedelta(days=1)
        recent_tasks = db.query(DailyTask).filter(
            DailyTask.created_at >= yesterday
        ).count()
        recent_transactions = db.query(Transaction).filter(
            Transaction.created_at >= yesterday
        ).count()
        
        # 获取今天的数据
        today = date.today()
        today_tasks = db.query(DailyTask).filter(
            DailyTask.completed_date == today
        ).count()
        today_rewards = db.query(DailyTask).filter(
            DailyTask.completed_date == today,
            DailyTask.progress >= DailyTask.max_progress
        ).count()
        
        return {
            "success": True,
            "message": "获取任务模块信息成功",
            "data": {
                "module": "mission",
                "status": "active",
                "version": "1.0.0",
                "endpoints": {
                    "wallet": "/api/mission/wallet",
                    "tasks": "/api/mission/tasks/*",
                    "transactions": "/api/mission/transactions",
                    "stats": "/api/mission/stats/*",
                    "batch": "/api/mission/batch/*"
                },
                "features": [
                    "小鱼干钱包系统",
                    "每日任务系统",
                    "登录奖励：每天2小鱼干，上限2个",
                    "陪伴功能奖励：每天5小鱼干，上限5个",
                    "聊天功能奖励：每天5小鱼干，上限5个",
                    "广场逛一逛奖励：每天5小鱼干，上限5个",
                    "交易记录查询",
                    "统计信息"
                ],
                "rules": {
                    "currency_name": "小鱼干",
                    "daily_login_reward": "每日登录获得2小鱼干，上限2个",
                    "companion_reward": "使用陪伴功能获得5小鱼干，上限5个",
                    "chat_reward": "使用聊天功能获得5小鱼干，上限5个",
                    "square_reward": "逛一逛广场获得5小鱼干，上限5个",
                    "no_reset": "小鱼干每日不重置，永久累积",
                    "no_transfer": "小鱼干不可赠送，仅限本人使用"
                },
                "statistics": {
                    "total_users": total_wallets,
                    "total_tasks": total_tasks,
                    "total_transactions": total_transactions,
                    "today": {
                        "tasks": today_tasks,
                        "completed_tasks": today_rewards
                    },
                    "recent_24h": {
                        "tasks": recent_tasks,
                        "transactions": recent_transactions
                    }
                },
                "pagination": {
                    "default_page_size": 20,
                    "max_page_size": 100
                }
            }
        }
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="服务暂时不可用，请稍后重试"
        )
# ============== 商城接口（小鱼干兑换） ==============

# 商品目录：静态配置，避免为演示数据单独建表
# 注意：货币本身叫"小鱼干"，商品不能重名，故原"小鱼干"商品改名为"猫粮大礼包"
SHOP_ITEMS = [
    {"id": "fish", "name": "猫粮大礼包", "description": "猫咪最爱的零食礼盒，喂饱它吧～", "price": 50,
     "icon": "🎁", "category": "food", "color": "#FFB74D"},
    {"id": "milk", "name": "热牛奶", "description": "睡前一杯，安心入眠", "price": 30,
     "icon": "🥛", "category": "food", "color": "#90CAF9"},
    {"id": "hat", "name": "蝴蝶结", "description": "猫咪专属纪念品，兑换记录会保存在流水里", "price": 120,
     "icon": "🎀", "category": "dress", "color": "#F49FB1"},
    {"id": "scarf", "name": "小围巾", "description": "温暖可爱的纪念收藏（兑换后记入流水）", "price": 150,
     "icon": "🧣", "category": "dress", "color": "#CE93D8"},
    {"id": "ball", "name": "毛线球", "description": "陪猫咪玩一整天", "price": 80,
     "icon": "🧶", "category": "toy", "color": "#A5D6A7"},
    {"id": "house", "name": "猫咪小屋", "description": "给猫咪一个温暖的家", "price": 500,
     "icon": "🏠", "category": "furniture", "color": "#FFCC80"},
]


@router.get("/shop/items", response_model=Dict[str, Any], tags=["商城模块"])
async def get_shop_items():
    """获取商城商品列表"""
    return {
        "success": True,
        "items": SHOP_ITEMS,
        "count": len(SHOP_ITEMS),
    }


@router.post("/shop/exchange", response_model=Dict[str, Any], tags=["商城模块"])
async def exchange_item(
    item_id: str = Body(..., embed=True),
    db: Session = Depends(get_db),
    user_id: int = Depends(get_current_user_id),
):
    """用小鱼干兑换商品：校验余额 -> 扣款 -> 写交易流水"""
    item = next((i for i in SHOP_ITEMS if i["id"] == item_id), None)
    if not item:
        raise HTTPException(status_code=404, detail="商品不存在")

    wallet = crud.get_user_wallet(db, user_id)
    if wallet.balance < item["price"]:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"小鱼干不足，还差 {item['price'] - wallet.balance} 枚",
        )

    updated = crud.update_wallet_balance(
        db, user_id, -item["price"], "shop_exchange", f"兑换：{item['name']}"
    )
    return {
        "success": True,
        "message": f"成功兑换 {item['name']}！",
        "item": item,
        "wallet": {
            "balance": updated.balance,
            "total_earned": updated.total_earned,
            "total_spent": updated.total_spent,
        },
    }
