# D:\auth_backend\intimate\routers.py - 亲密模块路由
from fastapi import APIRouter, Depends, HTTPException, status, Query, Body, Path
from fastapi import File, UploadFile
from sqlalchemy.orm import Session
from typing import List, Optional, Dict, Any
from datetime import datetime, timedelta
import math
import json

# 导入亲密模块的依赖、CRUD和模型
from . import crud, schemas
from .dependencies import get_current_user
from .database import get_db

# 创建路由实例
router = APIRouter()

# ============== 用户和猫咪相关路由 ==============

@router.get("/me", response_model=schemas.UserResponse)
async def get_current_user_info(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取当前用户信息
    - 包含用户信息和猫咪信息
    """
    return current_user

@router.put("/cat/info", response_model=schemas.CatResponse)
async def update_cat_info(
    cat_info: schemas.CatUpdate = Body(...),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    更新猫咪信息
    - 修改猫咪名字或爱称
    """
    cat = crud.update_cat_info(
        db=db,
        user_id=current_user.id,
        name=cat_info.name,
        nickname=cat_info.nickname
    )
    
    if not cat:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="猫咪不存在"
        )
    
    return cat

@router.get("/intimacy", response_model=schemas.IntimacyResponse)
async def get_intimacy_level(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取亲密度信息
    - 用户和猫咪的当前亲密度
    - 进度条信息
    """
    # 从current_user中获取亲密度信息
    return schemas.IntimacyResponse(
        user_intimacy=current_user.intimacy_level,
        cat_intimacy=current_user.cat.intimacy_level if current_user.cat else 50,
        total_points=current_user.intimacy_level * 10,  # 模拟总点数
        next_level_points=100 if current_user.intimacy_level < 100 else 100,
        progress=current_user.intimacy_level / 100.0
    )

# 亲密度加分只能由服务端在业务事件内部触发（如 POST /diary），
# 不能开放给客户端按 reason 自助加分——否则循环调用即可把亲密度刷满。
# 该端点保留仅为兼容旧客户端，不再接受任何加分原因。
_INTIMACY_REASON_POINTS = {}

@router.post("/intimacy/adjust", response_model=Dict[str, Any])
async def adjust_intimacy(
    reason: str = Query("other", description="调整原因（已不再支持加分）"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    兼容旧端点：不再增加亲密度。
    亲密度变更统一由服务端业务接口内部触发（如写日记 POST /diary 自动 +10）。
    """
    points = 0

    user_intimacy, cat_intimacy = crud.update_intimacy_level(
        db=db,
        user_id=current_user.id,
        points=points
    )

    return {
        "success": True,
        "message": "亲密度由系统根据互动自动更新",
        "data": {
            "user_intimacy": user_intimacy,
            "cat_intimacy": cat_intimacy,
            "points": points,
            "reason": reason
        }
    }

# ============== 日记相关路由 ==============

@router.get("/diary", response_model=schemas.PaginatedResponse)
async def get_diary_entries(
    page: int = Query(1, ge=1, description="页码"),
    page_size: int = Query(20, ge=1, le=100, description="每页数量"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取日记列表
    - 分页获取用户的所有日记
    - 按日期倒序排列
    """
    entries, total = crud.get_diary_entries(
        db=db,
        user_id=current_user.id,
        page=page,
        page_size=page_size
    )
    
    total_pages = math.ceil(total / page_size) if page_size > 0 else 0
    
    return {
        "items": entries,
        "total": total,
        "page": page,
        "page_size": page_size,
        "total_pages": total_pages
    }

@router.get("/diary/{entry_id}", response_model=schemas.DiaryEntryResponse)
async def get_diary_entry(
    entry_id: int = Path(..., ge=1, description="日记ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取日记详情
    - 根据ID获取单篇日记
    """
    entry = crud.get_diary_entry(db, entry_id, current_user.id)
    if not entry:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="日记不存在"
        )
    
    return entry

@router.post("/diary", response_model=schemas.DiaryEntryResponse)
async def create_diary_entry(
    entry_data: schemas.DiaryEntryCreate,
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    创建新日记
    - 记录与小猫的互动和心情
    - 自动增加亲密度
    """
    entry = crud.create_diary_entry(
        db=db,
        user_id=current_user.id,
        entry_data=entry_data
    )
    
    return entry

@router.delete("/diary/{entry_id}", response_model=Dict[str, Any])
async def delete_diary_entry(
    entry_id: int = Path(..., ge=1, description="日记ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    删除日记
    - 只能删除自己的日记
    """
    success = crud.delete_diary_entry(db, entry_id, current_user.id)
    
    if not success:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="日记不存在或无权限删除"
        )
    
    return {
        "success": True,
        "message": "日记删除成功",
        "entry_id": entry_id
    }

# ============== 心情记录相关路由 ==============

@router.get("/mood/records", response_model=schemas.PaginatedResponse)
async def get_mood_records(
    page: int = Query(1, ge=1, description="页码"),
    page_size: int = Query(50, ge=1, le=100, description="每页数量"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取心情记录列表
    - 分页获取用户的心情记录
    - 按日期倒序排列
    """
    records, total = crud.get_mood_records(
        db=db,
        user_id=current_user.id,
        page=page,
        page_size=page_size
    )
    
    total_pages = math.ceil(total / page_size) if page_size > 0 else 0
    
    return {
        "items": records,
        "total": total,
        "page": page,
        "page_size": page_size,
        "total_pages": total_pages
    }

@router.post("/mood/records", response_model=schemas.MoodRecordResponse)
async def create_mood_record(
    record_data: schemas.MoodRecordCreate,
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    创建心情记录
    - 记录当前心情状态
    - 影响与小猫的亲密度
    """
    record = crud.create_mood_record(
        db=db,
        user_id=current_user.id,
        record_data=record_data
    )
    
    return record

# 在 D:\auth_backend\intimate\routers.py 中找到 get_mood_stats 函数，修改如下：

@router.get("/mood/stats", response_model=schemas.MoodStatsResponse)
async def get_mood_stats(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取心情统计
    - 平均心情分数
    - 心情分布情况
    - 最近心情记录
    - 周趋势数据
    """
    try:
        # 使用crud获取心情统计
        stats = crud.get_mood_stats(db, current_user.id)
        
        # 确保返回正确的数据结构
        if not stats.recent_records:
            stats.recent_records = []
        
        if not stats.weekly_averages:
            stats.weekly_averages = []
        
        if not stats.mood_distribution:
            stats.mood_distribution = {}
        
        return stats
        
    except Exception as e:
        print(f"💥 获取心情统计时出错: {str(e)}")
        import traceback
        traceback.print_exc()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="服务暂时不可用，请稍后重试"
        )

# ============== 资源相关路由 ==============

@router.get("/resources/warm-messages", response_model=schemas.WarmMessagesResponse)
async def get_warm_messages(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取暖心文案列表
    - 随机返回暖心文案
    """
    messages = crud.get_warm_messages()
    return schemas.WarmMessagesResponse(messages=messages)

@router.get("/resources/mood-tags", response_model=schemas.MoodTagsResponse)
async def get_mood_tags(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取心情标签列表
    - 所有可用的心情标签
    """
    tags = crud.get_mood_tags()
    return schemas.MoodTagsResponse(tags=tags)

@router.get("/resources/cat-reactions", response_model=Dict[str, Any])
async def get_cat_reactions(
    mood: Optional[str] = Query(None, description="根据心情获取猫咪反应"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取猫咪反应
    - 根据心情获取对应的猫咪反应
    """
    reaction = crud.get_random_cat_reaction(mood)
    return {
        "success": True,
        "data": {
            "reaction": reaction,
            "mood": mood if mood else "random"
        }
    }

# ============== 文件上传相关路由 ==============

@router.post("/upload/image", response_model=schemas.FileUploadResponse)
async def upload_image(
    file: UploadFile = File(..., description="图片文件"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    上传图片
    - 用于日记图片上传
    - 限制文件大小和类型
    """
    # 检查文件类型
    allowed_types = ["image/jpeg", "image/png", "image/gif", "image/webp"]
    if file.content_type not in allowed_types:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"不支持的文件类型，只支持: {', '.join(allowed_types)}"
        )
    
    # 检查文件大小（限制5MB）
    max_size = 5 * 1024 * 1024
    content = await file.read()
    if len(content) > max_size:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="图片大小不能超过5MB"
        )
    
    # 真实落盘并返回可访问的静态 URL
    import upload_utils
    try:
        filename, url, file_size = upload_utils.save_upload(
            content=content,
            prefix="intimate",
            user_id=current_user.id,
            content_type=file.content_type,
            original_filename=file.filename,
        )
    except ValueError as e:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(e))

    return schemas.FileUploadResponse(
        filename=filename,
        url=url,
        size=file_size,
        mimetype=file.content_type
    )

# ============== 批量操作相关路由 ==============

@router.post("/batch/sync", response_model=schemas.BatchSyncResponse)
async def batch_sync_data(
    sync_data: schemas.BatchSyncRequest,
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    批量同步数据
    - 用于离线数据同步
    - 同步日记和心情记录
    """
    result = crud.batch_sync_data(
        db=db,
        user_id=current_user.id,
        sync_data=sync_data
    )
    
    return result

# ============== 统计信息路由 ==============

@router.get("/stats/summary", response_model=schemas.StatsSummaryResponse)
async def get_stats_summary(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取统计摘要
    - 日记总数
    - 心情记录总数
    - 最近活跃时间
    - 亲密度变化趋势
    """
    # 获取用户信息
    user_info = current_user
    
    # 获取最近7天的日记数量
    recent_diaries = db.query(crud.models.DiaryEntry).filter(
        crud.models.DiaryEntry.user_id == current_user.id,
        crud.models.DiaryEntry.date >= datetime.now() - timedelta(days=7)
    ).count()
    
    # 获取最近7天的心情记录数量
    recent_moods = db.query(crud.models.MoodRecord).filter(
        crud.models.MoodRecord.user_id == current_user.id,
        crud.models.MoodRecord.date >= datetime.now() - timedelta(days=7)
    ).count()
    
    # 计算亲密度变化（最近7天 vs 之前）
    avg_intimacy = user_info.intimacy_level
    
    return schemas.StatsSummaryResponse(
        total_diaries=user_info.diary_count if hasattr(user_info, 'diary_count') else 0,
        total_mood_records=user_info.mood_record_count if hasattr(user_info, 'mood_record_count') else 0,
        recent_diaries=recent_diaries,
        recent_mood_records=recent_moods,
        intimacy_level=avg_intimacy,
        last_active_date=user_info.last_diary_date if hasattr(user_info, 'last_diary_date') else None,
        cat_interaction_count=0  # 可以根据需要添加猫咪互动次数统计
    )

# ============== 系统信息路由 ==============

@router.get("/info", response_model=Dict[str, Any])
async def get_intimate_info(
    db: Session = Depends(get_db)
):
    """
    获取亲密模块信息
    - 模块状态
    - 统计信息
    """
    try:
        # 统计总数
        total_users = db.query(crud.models.IntimateUser).count()
        total_diaries = db.query(crud.models.DiaryEntry).count()
        total_mood_records = db.query(crud.models.MoodRecord).count()
        
        # 统计最近24小时活跃数据
        yesterday = datetime.now() - timedelta(days=1)
        recent_diaries = db.query(crud.models.DiaryEntry).filter(
            crud.models.DiaryEntry.created_at >= yesterday
        ).count()
        recent_mood_records = db.query(crud.models.MoodRecord).filter(
            crud.models.MoodRecord.created_at >= yesterday
        ).count()
        
        return {
            "success": True,
            "message": "获取亲密模块信息成功",
            "data": {
                "module": "intimate",
                "status": "active",
                "version": "1.0.0",
                "statistics": {
                    "total_users": total_users,
                    "total_diaries": total_diaries,
                    "total_mood_records": total_mood_records,
                    "recent_24h": {
                        "diaries": recent_diaries,
                        "mood_records": recent_mood_records
                    }
                },
                "features": [
                    "diary_entries",
                    "mood_records", 
                    "intimacy_tracking",
                    "cat_interaction"
                ]
            }
        }
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="服务暂时不可用，请稍后重试"
        )