# D:\auth_backend\intimate\crud.py
from sqlalchemy.orm import Session, joinedload
from sqlalchemy import func, desc, asc, and_, or_
from typing import List, Optional, Dict, Any, Tuple
from datetime import datetime, timedelta
import math
import json
import random

from . import models, schemas

# ============== 工具函数 ==============
def convert_to_response_model(db_obj, response_model_class, **extra_fields):
    """将SQLAlchemy对象转换为Pydantic响应模型"""
    if db_obj is None:
        return None
    
    # 提取数据库对象的字段
    data = {}
    for column in db_obj.__table__.columns:
        if hasattr(db_obj, column.name):
            value = getattr(db_obj, column.name)
            # 处理JSON字段
            if column.type.python_type.__name__ == 'JSONB' and isinstance(value, list):
                value = value
            data[column.name] = value
    
    # 添加额外字段
    data.update(extra_fields)
    
    # 创建响应模型实例
    return response_model_class(**data)

def convert_list_to_response(db_objs, response_model_class, **extra_fields):
    """将SQLAlchemy对象列表转换为Pydantic响应模型列表"""
    return [convert_to_response_model(obj, response_model_class, **extra_fields) for obj in db_objs]

# ============== 用户和猫咪相关 ==============
def get_intimate_user(db: Session, user_id: int) -> Optional[schemas.UserResponse]:
    """获取亲密用户 - 返回Pydantic模型"""
    user = db.query(models.IntimateUser).filter(
        models.IntimateUser.id == user_id
    ).first()
    
    if user:
        # 获取猫咪信息
        cat = db.query(models.Cat).filter(
            models.Cat.user_id == user_id
        ).first()
        
        cat_data = None
        if cat:
            cat_data = schemas.CatResponse(
                id=cat.id,
                user_id=cat.user_id,
                name=cat.name,
                nickname=cat.nickname,
                intimacy_level=cat.intimacy_level,
                last_interaction=cat.last_interaction,
                created_at=cat.created_at
            )
        
        return schemas.UserResponse(
            id=user.id,
            auth_user_id=user.auth_user_id,
            username=user.username,
            intimacy_level=user.intimacy_level,
            diary_count=user.diary_count,
            mood_record_count=user.mood_record_count,
            last_diary_date=user.last_diary_date,
            created_at=user.created_at,
            cat=cat_data
        )
    return None

def get_intimate_user_by_auth_id(db: Session, auth_user_id: int) -> Optional[schemas.UserResponse]:
    """通过认证ID获取亲密用户 - 返回Pydantic模型"""
    user = db.query(models.IntimateUser).filter(
        models.IntimateUser.auth_user_id == auth_user_id
    ).first()
    
    if user:
        # 获取猫咪信息
        cat = db.query(models.Cat).filter(
            models.Cat.user_id == user.id
        ).first()
        
        cat_data = None
        if cat:
            cat_data = schemas.CatResponse(
                id=cat.id,
                user_id=cat.user_id,
                name=cat.name,
                nickname=cat.nickname,
                intimacy_level=cat.intimacy_level,
                last_interaction=cat.last_interaction,
                created_at=cat.created_at
            )
        
        return schemas.UserResponse(
            id=user.id,
            auth_user_id=user.auth_user_id,
            username=user.username,
            intimacy_level=user.intimacy_level,
            diary_count=user.diary_count,
            mood_record_count=user.mood_record_count,
            last_diary_date=user.last_diary_date,
            created_at=user.created_at,
            cat=cat_data
        )
    return None

def create_intimate_user(db: Session, auth_user_id: int, username: str, intimacy_level: int = 50) -> schemas.UserResponse:
    """创建亲密用户和猫咪 - 返回Pydantic模型"""
    # 创建用户
    user = models.IntimateUser(
        auth_user_id=auth_user_id,
        username=username,
        intimacy_level=intimacy_level,
        diary_count=0,
        mood_record_count=0
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    
    # 创建猫咪（默认配置）
    cat_names = ["小白", "小黑", "小花", "小橘", "奶糖", "布丁", "奶茶", "咖啡", "雪球", "棉花糖"]
    cat_nicknames = ["宝宝", "宝贝", "崽崽", "咪咪", "主子", "小可爱", "毛球", "小淘气"]
    
    cat = models.Cat(
        user_id=user.id,
        name=random.choice(cat_names),
        nickname=random.choice(cat_nicknames),
        intimacy_level=intimacy_level,
        last_interaction=datetime.now()
    )
    db.add(cat)
    db.commit()
    
    # 返回响应模型
    return schemas.UserResponse(
        id=user.id,
        auth_user_id=user.auth_user_id,
        username=user.username,
        intimacy_level=user.intimacy_level,
        diary_count=user.diary_count,
        mood_record_count=user.mood_record_count,
        last_diary_date=user.last_diary_date,
        created_at=user.created_at,
        cat=schemas.CatResponse(
            id=cat.id,
            user_id=cat.user_id,
            name=cat.name,
            nickname=cat.nickname,
            intimacy_level=cat.intimacy_level,
            last_interaction=cat.last_interaction,
            created_at=cat.created_at
        )
    )

def update_intimacy_level(db: Session, user_id: int, points: int) -> Tuple[int, int]:
    """更新用户和猫咪的亲密度"""
    user = db.query(models.IntimateUser).filter(
        models.IntimateUser.id == user_id
    ).first()
    
    cat = db.query(models.Cat).filter(
        models.Cat.user_id == user_id
    ).first()
    
    if not user or not cat:
        return 0, 0
    
    old_user_level = user.intimacy_level
    old_cat_level = cat.intimacy_level
    
    # 更新用户亲密度
    user.intimacy_level = max(0, min(100, user.intimacy_level + points))
    user.intimacy_level = max(0, min(100, user.intimacy_level))
    
    # 更新猫咪亲密度
    cat.intimacy_level = max(0, min(100, cat.intimacy_level + points))
    cat.intimacy_level = max(0, min(100, cat.intimacy_level))
    cat.last_interaction = datetime.now()
    
    db.commit()
    
    return user.intimacy_level, cat.intimacy_level

def update_cat_info(db: Session, user_id: int, name: str = None, nickname: str = None) -> Optional[schemas.CatResponse]:
    """更新猫咪信息"""
    cat = db.query(models.Cat).filter(
        models.Cat.user_id == user_id
    ).first()
    
    if not cat:
        return None
    
    if name:
        cat.name = name
    if nickname:
        cat.nickname = nickname
    
    db.commit()
    db.refresh(cat)
    
    return schemas.CatResponse(
        id=cat.id,
        user_id=cat.user_id,
        name=cat.name,
        nickname=cat.nickname,
        intimacy_level=cat.intimacy_level,
        last_interaction=cat.last_interaction,
        created_at=cat.created_at
    )

# ============== 日记相关 ==============
def get_diary_entries(
    db: Session,
    user_id: int,
    page: int = 1,
    page_size: int = 20
) -> Tuple[List[schemas.DiaryEntryResponse], int]:
    """获取用户日记列表 - 返回Pydantic模型列表"""
    query = db.query(models.DiaryEntry).filter(
        models.DiaryEntry.user_id == user_id
    )
    
    # 计算总数
    total = query.count()
    
    # 分页
    offset = (page - 1) * page_size
    entries = query.order_by(desc(models.DiaryEntry.date)).offset(offset).limit(page_size).all()
    
    # 转换为响应模型
    entry_responses = []
    for entry in entries:
        entry_response = schemas.DiaryEntryResponse(
            id=entry.id,
            user_id=entry.user_id,
            date=entry.date,
            title=entry.title,
            content=entry.content,
            images=entry.images if entry.images else [],
            mood=entry.mood,
            intimacy_points=entry.intimacy_points,
            cat_reaction=entry.cat_reaction,
            created_at=entry.created_at
        )
        entry_responses.append(entry_response)
    
    return entry_responses, total

def get_diary_entry(db: Session, entry_id: int, user_id: int) -> Optional[schemas.DiaryEntryResponse]:
    """获取单个日记 - 返回Pydantic模型"""
    entry = db.query(models.DiaryEntry).filter(
        models.DiaryEntry.id == entry_id,
        models.DiaryEntry.user_id == user_id
    ).first()
    
    if not entry:
        return None
    
    return schemas.DiaryEntryResponse(
        id=entry.id,
        user_id=entry.user_id,
        date=entry.date,
        title=entry.title,
        content=entry.content,
        images=entry.images if entry.images else [],
        mood=entry.mood,
        intimacy_points=entry.intimacy_points,
        cat_reaction=entry.cat_reaction,
        created_at=entry.created_at
    )

def create_diary_entry(db: Session, user_id: int, entry_data: schemas.DiaryEntryCreate) -> schemas.DiaryEntryResponse:
    """创建日记 - 返回Pydantic模型"""
    # 获取猫咪信息
    cat = db.query(models.Cat).filter(
        models.Cat.user_id == user_id
    ).first()
    
    if not cat:
        cat = models.Cat(
            user_id=user_id,
            name="小猫",
            nickname="宝贝",
            intimacy_level=50,
            last_interaction=datetime.now()
        )
        db.add(cat)
        # 只 flush 让 cat 获得 id，与日记在同一事务内提交，避免孤儿猫咪
        db.flush()

    # 生成猫咪反应
    cat_reactions = [
        '小猫听到你的心声，轻轻蹭了蹭你的手~',
        '猫咪竖起耳朵，认真地倾听着你的话语~',
        '小猫摇摇尾巴，似乎在回应你的心情~',
        '猫咪依偎在你身边，给你温暖的陪伴~',
        '小猫眨眨眼睛，好像听懂了你的故事~',
    ]
    
    # 根据心情调整猫咪反应
    mood_to_reaction = {
        '开心': '小猫开心地围着你转圈圈~',
        '幸福': '猫咪幸福地发出呼噜声~',
        '平静': '小猫安静地趴在你身边~',
        '期待': '猫咪竖起耳朵期待地看着你~',
        '感动': '小猫轻轻蹭着你的手~',
        '放松': '猫咪懒洋洋地伸了个懒腰~',
        '兴奋': '小猫兴奋地跳来跳去~',
        '感恩': '猫咪温柔地注视着你~',
    }
    
    cat_reaction = mood_to_reaction.get(entry_data.mood, random.choice(cat_reactions))
    intimacy_points = 10  # 基础亲密度增加
    
    # 创建日记
    entry = models.DiaryEntry(
        user_id=user_id,
        date=datetime.now(),
        title=entry_data.title,
        content=entry_data.content,
        images=entry_data.images if entry_data.images else [],
        mood=entry_data.mood,
        intimacy_points=intimacy_points,
        cat_reaction=cat_reaction
    )
    db.add(entry)
    
    # 更新用户统计
    user = db.query(models.IntimateUser).filter(
        models.IntimateUser.id == user_id
    ).first()
    if user:
        user.diary_count += 1
        user.last_diary_date = datetime.now()
        # 更新亲密度
        user.intimacy_level = max(0, min(100, user.intimacy_level + intimacy_points))
    
    # 更新猫咪亲密度
    cat.intimacy_level = max(0, min(100, cat.intimacy_level + intimacy_points))
    cat.last_interaction = datetime.now()

    # 猫咪创建、日记写入、亲密度更新在同一事务内一次提交
    try:
        db.commit()
        db.refresh(entry)
    except Exception:
        db.rollback()
        raise

    return schemas.DiaryEntryResponse(
        id=entry.id,
        user_id=entry.user_id,
        date=entry.date,
        title=entry.title,
        content=entry.content,
        images=entry.images if entry.images else [],
        mood=entry.mood,
        intimacy_points=intimacy_points,
        cat_reaction=cat_reaction,
        created_at=entry.created_at
    )

def delete_diary_entry(db: Session, entry_id: int, user_id: int) -> bool:
    """删除日记"""
    entry = db.query(models.DiaryEntry).filter(
        models.DiaryEntry.id == entry_id,
        models.DiaryEntry.user_id == user_id
    ).first()
    
    if not entry:
        return False
    
    # 更新用户统计（可选：减少亲密度）
    user = db.query(models.IntimateUser).filter(
        models.IntimateUser.id == user_id
    ).first()
    if user and user.diary_count > 0:
        user.diary_count -= 1
    
    db.delete(entry)
    db.commit()
    
    return True

# ============== 心情记录相关 ==============
def get_mood_records(
    db: Session,
    user_id: int,
    page: int = 1,
    page_size: int = 50
) -> Tuple[List[schemas.MoodRecordResponse], int]:
    """获取用户心情记录 - 返回Pydantic模型列表"""
    query = db.query(models.MoodRecord).filter(
        models.MoodRecord.user_id == user_id
    )
    
    # 计算总数
    total = query.count()
    
    # 分页
    offset = (page - 1) * page_size
    records = query.order_by(desc(models.MoodRecord.date)).offset(offset).limit(page_size).all()
    
    # 转换为响应模型
    record_responses = []
    for record in records:
        record_response = schemas.MoodRecordResponse(
            id=record.id,
            user_id=record.user_id,
            date=record.date,
            mood=record.mood,
            note=record.note,
            score=record.score,
            created_at=record.created_at
        )
        record_responses.append(record_response)
    
    return record_responses, total

def create_mood_record(db: Session, user_id: int, record_data: schemas.MoodRecordCreate) -> schemas.MoodRecordResponse:
    """创建心情记录 - 返回Pydantic模型"""
    # 获取猫咪信息
    cat = db.query(models.Cat).filter(
        models.Cat.user_id == user_id
    ).first()
    
    if not cat:
        cat = models.Cat(
            user_id=user_id,
            name="小猫",
            nickname="宝贝",
            intimacy_level=50,
            last_interaction=datetime.now()
        )
        db.add(cat)
    
    # 根据心情分数计算亲密度增加
    intimacy_points = 0
    if record_data.score >= 4:
        intimacy_points = 5  # 开心时亲密度增加更多
    elif record_data.score >= 2:
        intimacy_points = 2  # 一般心情时少量增加
    else:
        intimacy_points = 1  # 负面心情时最少增加
    
    # 创建心情记录
    record = models.MoodRecord(
        user_id=user_id,
        date=datetime.now(),
        mood=record_data.mood,
        note=record_data.note,
        score=record_data.score
    )
    db.add(record)
    
    # 更新用户统计
    user = db.query(models.IntimateUser).filter(
        models.IntimateUser.id == user_id
    ).first()
    if user:
        user.mood_record_count += 1
        # 更新亲密度
        user.intimacy_level = max(0, min(100, user.intimacy_level + intimacy_points))
    
    # 更新猫咪亲密度
    cat.intimacy_level = max(0, min(100, cat.intimacy_level + intimacy_points))
    cat.last_interaction = datetime.now()
    
    db.commit()
    db.refresh(record)
    
    return schemas.MoodRecordResponse(
        id=record.id,
        user_id=record.user_id,
        date=record.date,
        mood=record.mood,
        note=record.note,
        score=record.score,
        created_at=record.created_at
    )

# 在 D:\auth_backend\intimate\crud.py 中找到 get_mood_stats 函数，修改如下：

def get_mood_stats(db: Session, user_id: int) -> schemas.MoodStatsResponse:
    """获取心情统计 - 返回Pydantic模型"""
    # 获取所有心情记录
    records = db.query(models.MoodRecord).filter(
        models.MoodRecord.user_id == user_id
    ).all()
    
    if not records:
        # 返回空的统计对象
        return schemas.MoodStatsResponse(
            average_score=0.0,
            mood_distribution={},
            recent_records=[],
            weekly_averages=[]
        )
    
    try:
        # 计算平均分
        total_score = sum(record.score for record in records)
        average_score = total_score / len(records)
        
        # 统计心情分布
        mood_distribution = {}
        for record in records:
            mood = record.mood
            mood_distribution[mood] = mood_distribution.get(mood, 0) + 1
        
        # 最近7天的记录
        week_ago = datetime.now() - timedelta(days=7)
        recent_records_list = []
        for record in records:
            if record.date and record.date >= week_ago:
                recent_records_list.append(
                    schemas.MoodRecordResponse(
                        id=record.id,
                        user_id=record.user_id,
                        date=record.date,
                        mood=record.mood,
                        note=record.note,
                        score=record.score,
                        created_at=record.created_at
                    )
                )
        
        # 限制最近记录数量
        recent_records_list = recent_records_list[:10]
        
        # 计算每周平均值（最近4周）
        weekly_averages_list = []
        for i in range(4):
            start_date = datetime.now() - timedelta(days=(i+1)*7)
            end_date = datetime.now() - timedelta(days=i*7)
            
            weekly_records = [
                record for record in records 
                if record.date and start_date <= record.date < end_date
            ]
            
            if weekly_records:
                weekly_avg = sum(r.score for r in weekly_records) / len(weekly_records)
                weekly_averages_list.append({
                    "week": f"第{i+1}周前",
                    "average_score": round(weekly_avg, 1)
                })
        
        return schemas.MoodStatsResponse(
            average_score=round(average_score, 1),
            mood_distribution=mood_distribution,
            recent_records=recent_records_list,
            weekly_averages=weekly_averages_list
        )
        
    except Exception as e:
        print(f"计算心情统计时出错: {e}")
        # 返回默认值
        return schemas.MoodStatsResponse(
            average_score=0.0,
            mood_distribution={},
            recent_records=[],
            weekly_averages=[]
        )
# ============== 资源相关 ==============
def get_warm_messages() -> List[str]:
    """获取暖心文案列表"""
    return [
        '每一次记录，都是与小猫咪心灵对话的时刻~',
        '你的陪伴，让小猫的世界充满阳光☀️',
        '小小的日常，大大的幸福，感谢你的分享❤️',
        '猫咪的耳朵会记住你的声音，心会记住你的温度',
        '今天也辛苦啦，来和小猫说说话吧~',
        '小猫在静静聆听你的心事~',
        '记录美好，温暖彼此的心~',
        '每一个字都是爱的印记~',
        '时间会记住，猫咪会守护~',
        '今天的心情，明天的回忆~'
    ]

def get_mood_tags() -> List[str]:
    """获取心情标签列表"""
    # 5 个心情标签，与 MoodRecord.score 的 1~5 范围一一对应。
    # 前端按标签下标 +1 生成 score，标签数必须与 score 上限一致，
    # 否则第 6 个及以后的标签会触发 score<=5 校验失败。
    return ['开心', '平静', '幸福', '期待', '感动']

def get_random_cat_reaction(mood: str = None) -> str:
    """随机获取猫咪反应"""
    reactions = [
        '小猫听到你的心声，轻轻蹭了蹭你的手~',
        '猫咪竖起耳朵，认真地倾听着你的话语~',
        '小猫摇摇尾巴，似乎在回应你的心情~',
        '猫咪依偎在你身边，给你温暖的陪伴~',
        '小猫眨眨眼睛，好像听懂了你的故事~',
        '猫咪开心地围着你转圈圈~',
        '小猫幸福地发出呼噜声~',
        '猫咪温柔地注视着你~',
        '小猫懒洋洋地伸了个懒腰~',
        '猫咪好奇地看着你~',
    ]
    
    if mood:
        mood_reactions = {
            '开心': '小猫开心地围着你转圈圈~',
            '幸福': '小猫幸福地发出呼噜声~',
            '平静': '小猫安静地趴在你身边~',
            '期待': '猫咪竖起耳朵期待地看着你~',
            '感动': '小猫轻轻蹭着你的手~',
            '放松': '猫咪懒洋洋地伸了个懒腰~',
            '兴奋': '小猫兴奋地跳来跳去~',
            '感恩': '猫咪温柔地注视着你~',
        }
        return mood_reactions.get(mood, random.choice(reactions))
    
    return random.choice(reactions)

# ============== 批量操作 ==============
def batch_sync_data(db: Session, user_id: int, sync_data: schemas.BatchSyncRequest) -> schemas.BatchSyncResponse:
    """批量同步数据"""
    synced_diaries = 0
    synced_moods = 0
    
    # 同步日记
    for diary_data in sync_data.diaries:
        existing = db.query(models.DiaryEntry).filter(
            models.DiaryEntry.user_id == user_id,
            models.DiaryEntry.id == diary_data.get("id")
        ).first()
        
        if not existing:
            entry = models.DiaryEntry(
                user_id=user_id,
                date=datetime.fromisoformat(diary_data["date"]) if isinstance(diary_data["date"], str) else diary_data["date"],
                title=diary_data["title"],
                content=diary_data["content"],
                images=diary_data.get("images", []),
                mood=diary_data["mood"],
                intimacy_points=diary_data.get("intimacy_points", 10),
                cat_reaction=diary_data.get("cat_reaction", get_random_cat_reaction(diary_data["mood"]))
            )
            db.add(entry)
            synced_diaries += 1
    
    # 同步心情记录
    for mood_data in sync_data.mood_records:
        existing = db.query(models.MoodRecord).filter(
            models.MoodRecord.user_id == user_id,
            models.MoodRecord.id == mood_data.get("id")
        ).first()
        
        if not existing:
            record = models.MoodRecord(
                user_id=user_id,
                date=datetime.fromisoformat(mood_data["date"]) if isinstance(mood_data["date"], str) else mood_data["date"],
                mood=mood_data["mood"],
                note=mood_data["note"],
                score=mood_data["score"]
            )
            db.add(record)
            synced_moods += 1
    
    db.commit()
    
    return schemas.BatchSyncResponse(
        synced_diaries=synced_diaries,
        synced_moods=synced_moods,
        message=f"同步完成：{synced_diaries}篇日记，{synced_moods}条心情记录"
    )