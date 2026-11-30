# D:\auth_backend\square\crud.py
from sqlalchemy.orm import Session, joinedload
from sqlalchemy import func, desc, asc, and_, or_
from sqlalchemy.exc import IntegrityError
from typing import List, Optional, Dict, Any, Tuple
from datetime import datetime, timedelta
import math
import json

from . import models, schemas
import unified_currency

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

# ============== 用户相关 ==============
def get_square_user(db: Session, user_id: int) -> Optional[schemas.UserResponse]:
    """获取广场用户 - 返回Pydantic模型"""
    user = db.query(models.SquareUser).filter(models.SquareUser.id == user_id).first()
    if user:
        return convert_to_response_model(user, schemas.UserResponse)
    return None

def get_square_user_by_auth_id(db: Session, auth_user_id: int) -> Optional[schemas.UserResponse]:
    """通过认证ID获取广场用户 - 返回Pydantic模型"""
    user = db.query(models.SquareUser).filter(models.SquareUser.auth_user_id == auth_user_id).first()
    if user:
        return convert_to_response_model(user, schemas.UserResponse)
    return None

def create_square_user(db: Session, auth_user_id: int, username: str, avatar: str = None) -> schemas.UserResponse:
    """创建广场用户 - 返回Pydantic模型（初始小鱼干沿用任务钱包余额）"""
    user = models.SquareUser(
        auth_user_id=auth_user_id,
        username=username,
        avatar=avatar,
        fish_coins=unified_currency.suggest_initial_balance(db, auth_user_id),
        level=1,
        experience=0
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    
    # 创建用户统计
    stats = models.UserStats(user_id=user.id)
    db.add(stats)
    db.commit()
    
    return convert_to_response_model(user, schemas.UserResponse)

def update_user_fish_coins(db: Session, user_id: int, amount: int) -> schemas.UserResponse:
    """更新用户小鱼干 - 返回Pydantic模型（同步统一钱包）"""
    user = db.query(models.SquareUser).filter(models.SquareUser.id == user_id).first()
    if user:
        new_balance = max(0, user.fish_coins + amount)
        unified_currency.sync_from_square(db, user.auth_user_id, new_balance,
                                          'fish_adjust', '小鱼干调整')
        db.refresh(user)
        return convert_to_response_model(user, schemas.UserResponse)
    return None

def update_user_experience(db: Session, user_id: int, experience: int) -> Tuple[schemas.UserResponse, bool]:
    """更新用户经验值 - 返回Pydantic模型和升级状态"""
    user = db.query(models.SquareUser).filter(models.SquareUser.id == user_id).first()
    if not user:
        return None, False
    
    old_level = user.level
    user.experience += experience
    
    # 每100经验升一级
    new_level = user.experience // 100 + 1
    user.level = max(1, min(new_level, 50))
    
    upgraded = old_level < user.level
    db.commit()
    db.refresh(user)
    
    return convert_to_response_model(user, schemas.UserResponse), upgraded

# ============== 共鸣广场相关 ==============
def create_post(db: Session, user_id: int, post_data: schemas.PostCreate) -> schemas.PostResponse:
    """创建帖子 - 返回Pydantic模型"""
    # 获取用户信息
    user = db.query(models.SquareUser).filter(models.SquareUser.id == user_id).first()
    if not user:
        raise ValueError("用户不存在")
    
    post = models.Post(
        user_id=user_id,
        title=post_data.title,
        content=post_data.content,
        category=post_data.category,
        image_url=post_data.image_url,
        tags=post_data.tags,
        rating=post_data.rating,
        is_approved=True
    )
    db.add(post)
    db.commit()
    db.refresh(post)
    
    # 构建响应数据
    response_data = {
        "id": post.id,
        "user_id": post.user_id,
        "username": user.username,
        "avatar": user.avatar,
        "title": post.title,
        "content": post.content,
        "image_url": post.image_url,
        "category": post.category,
        "tags": post.tags,
        "likes": post.likes,
        "comments": post.comments,
        "gifts": post.gifts,
        "rating": post.rating,
        "is_featured": post.is_featured,
        "is_liked": False,  # 默认未点赞
        "view_count": post.view_count,
        "created_at": post.created_at
    }
    
    return schemas.PostResponse(**response_data)

def get_posts(
    db: Session,
    category: Optional[str] = None,
    user_id: Optional[int] = None,
    keyword: Optional[str] = None,
    tags: Optional[List[str]] = None,
    page: int = 1,
    page_size: int = 20
) -> Tuple[List[schemas.PostResponse], int]:
    """获取帖子列表 - 返回Pydantic模型列表"""
    # 基础查询
    query = db.query(models.Post).filter(models.Post.is_approved == True)
    
    if category and category != "全部":
        query = query.filter(models.Post.category == category)
    
    if user_id:
        query = query.filter(models.Post.user_id == user_id)
    
    if keyword:
        query = query.filter(
            or_(
                models.Post.title.contains(keyword),
                models.Post.content.contains(keyword)
            )
        )
    
    if tags:
        for tag in tags:
            query = query.filter(models.Post.tags.contains([tag]))
    
    # 计算总数
    total = query.count()
    
    # 分页
    offset = (page - 1) * page_size
    posts = query.order_by(desc(models.Post.created_at)).offset(offset).limit(page_size).all()
    
    # 转换为响应模型
    post_responses = []
    for post in posts:
        # 获取用户信息
        user = db.query(models.SquareUser).filter(models.SquareUser.id == post.user_id).first()
        username = user.username if user else "未知用户"
        avatar = user.avatar if user else None
        
        post_response = schemas.PostResponse(
            id=post.id,
            user_id=post.user_id,
            username=username,
            avatar=avatar,
            title=post.title,
            content=post.content,
            image_url=post.image_url,
            category=post.category,
            tags=post.tags,
            likes=post.likes,
            comments=post.comments,
            gifts=post.gifts,
            rating=post.rating,
            is_featured=post.is_featured,
            is_liked=False,  # 在路由层会更新这个值
            view_count=post.view_count,
            created_at=post.created_at
        )
        post_responses.append(post_response)
    
    return post_responses, total

def get_post(db: Session, post_id: int) -> Optional[schemas.PostResponse]:
    """获取单个帖子 - 返回Pydantic模型"""
    post = db.query(models.Post).filter(
        models.Post.id == post_id,
        models.Post.is_approved == True
    ).first()
    
    if not post:
        return None
    
    # 增加浏览量
    post.view_count += 1
    db.commit()
    
    # 获取用户信息
    user = db.query(models.SquareUser).filter(models.SquareUser.id == post.user_id).first()
    username = user.username if user else "未知用户"
    avatar = user.avatar if user else None
    
    return schemas.PostResponse(
        id=post.id,
        user_id=post.user_id,
        username=username,
        avatar=avatar,
        title=post.title,
        content=post.content,
        image_url=post.image_url,
        category=post.category,
        tags=post.tags,
        likes=post.likes,
        comments=post.comments,
        gifts=post.gifts,
        rating=post.rating,
        is_featured=post.is_featured,
        is_liked=False,  # 在路由层会更新这个值
        view_count=post.view_count,
        created_at=post.created_at
    )

def like_post(db: Session, post_id: int, user_id: int) -> bool:
    """点赞/取消点赞帖子"""
    # 检查是否已点赞
    like = db.query(models.PostLike).filter(
        models.PostLike.post_id == post_id,
        models.PostLike.user_id == user_id
    ).first()
    
    post = db.query(models.Post).filter(models.Post.id == post_id).first()
    if not post:
        return False
    
    if like:
        # 取消点赞
        db.delete(like)
        post.likes = max(0, post.likes - 1)
        result = False
    else:
        # 点赞：唯一约束 uq_post_like 防并发重复插入。
        # 并发两个请求都查到未点赞时，第二个 commit 会抛 IntegrityError，
        # 这里回滚并按"已点赞"处理，避免 500。
        like = models.PostLike(post_id=post_id, user_id=user_id)
        db.add(like)
        post.likes += 1
        result = True

    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        # 并发下另一个请求已点赞：返回当前实际状态（已点赞）
        existing = db.query(models.PostLike).filter(
            models.PostLike.post_id == post_id,
            models.PostLike.user_id == user_id
        ).first()
        return existing is not None

    return result

def add_comment(db: Session, post_id: int, user_id: int, content: str) -> schemas.CommentResponse:
    """添加评论 - 返回Pydantic模型"""
    # 检查帖子是否存在
    post = db.query(models.Post).filter(models.Post.id == post_id).first()
    if not post:
        raise ValueError("帖子不存在")
    
    # 获取用户信息
    user = db.query(models.SquareUser).filter(models.SquareUser.id == user_id).first()
    if not user:
        raise ValueError("用户不存在")
    
    # 创建评论
    comment = models.PostComment(
        post_id=post_id,
        user_id=user_id,
        content=content
    )
    db.add(comment)
    
    # 更新帖子评论数
    post.comments += 1
    db.commit()
    db.refresh(comment)
    
    # 返回响应模型
    return schemas.CommentResponse(
        id=comment.id,
        user_id=comment.user_id,
        username=user.username,
        avatar=user.avatar,
        content=comment.content,
        likes=comment.likes,
        created_at=comment.created_at
    )

def get_comments(db: Session, post_id: int, page: int = 1, page_size: int = 20) -> Tuple[List[schemas.CommentResponse], int]:
    """获取评论列表 - 返回Pydantic模型列表"""
    query = db.query(models.PostComment).filter(models.PostComment.post_id == post_id)
    
    total = query.count()
    offset = (page - 1) * page_size
    comments = query.order_by(asc(models.PostComment.created_at)).offset(offset).limit(page_size).all()
    
    # 转换为响应模型
    comment_responses = []
    for comment in comments:
        # 获取用户信息
        user = db.query(models.SquareUser).filter(models.SquareUser.id == comment.user_id).first()
        username = user.username if user else "未知用户"
        avatar = user.avatar if user else None
        
        comment_response = schemas.CommentResponse(
            id=comment.id,
            user_id=comment.user_id,
            username=username,
            avatar=avatar,
            content=comment.content,
            likes=comment.likes,
            created_at=comment.created_at
        )
        comment_responses.append(comment_response)
    
    return comment_responses, total

def get_gifts(db: Session, active_only: bool = True) -> List[schemas.GiftResponse]:
    """获取礼物列表 - 返回Pydantic模型列表"""
    query = db.query(models.Gift)
    if active_only:
        query = query.filter(models.Gift.is_active == True)
    
    gifts = query.order_by(models.Gift.price).all()
    return convert_list_to_response(gifts, schemas.GiftResponse)

def send_gift(db: Session, from_user_id: int, to_user_id: int, gift_id: int, 
              post_id: Optional[int] = None, story_id: Optional[int] = None,
              message: str = None) -> schemas.GiftRecordResponse:
    """赠送礼物 - 返回Pydantic模型"""
    # 获取礼物信息
    gift = db.query(models.Gift).filter(
        models.Gift.id == gift_id,
        models.Gift.is_active == True
    ).first()
    if not gift:
        raise ValueError("礼物不存在")
    
    # 余额权威在 mission_wallets，必须用 unified_currency.spend_atomic 做条件原子扣款。
    # 直接改 square_users.fish_coins 会被后续 sync_from_square 反向覆盖，
    # 且并发下多个请求都能通过"先查后改"的余额校验导致超支。
    from_user = db.query(models.SquareUser).filter(models.SquareUser.id == from_user_id).first()
    to_user = db.query(models.SquareUser).filter(models.SquareUser.id == to_user_id).first()
    if not from_user:
        raise ValueError("用户不存在")

    new_balance = unified_currency.spend_atomic(
        db, from_user.auth_user_id, gift.price,
        'gift_send', f'赠送：{gift.name}'
    )
    if new_balance is None:
        raise ValueError("小鱼干不足")

    # 接收方加款：走权威钱包的加款路径，自动镜像到广场余额
    if to_user and to_user_id != from_user_id:
        from mission import crud as mission_crud
        mission_crud.update_wallet_balance(
            db=db,
            user_id=to_user.auth_user_id,
            amount=gift.price,
            transaction_type="gift_receive",
            description=f"收到：{gift.name}",
        )
    
    # 创建礼物记录
    gift_record = models.GiftRecord(
        gift_id=gift_id,
        from_user_id=from_user_id,
        to_user_id=to_user_id,
        post_id=post_id,
        message=message
    )
    db.add(gift_record)
    
    # 如果是给帖子/故事送礼物，更新对应的礼物计数（otherwise UI 刷新后数字回退）
    if post_id:
        post = db.query(models.Post).filter(models.Post.id == post_id).first()
        if post:
            post.gifts += 1
    if story_id:
        story = db.query(models.UserStory).filter(models.UserStory.id == story_id).first()
        if story:
            story.gift_count = (story.gift_count or 0) + 1

    db.commit()
    db.refresh(gift_record)
    
    # 获取礼物信息
    gift_obj = db.query(models.Gift).filter(models.Gift.id == gift_id).first()
    gift_response = None
    if gift_obj:
        gift_response = schemas.GiftResponse(
            id=gift_obj.id,
            name=gift_obj.name,
            icon=gift_obj.icon,
            price=gift_obj.price,
            description=gift_obj.description,
            is_active=gift_obj.is_active
        )
    
    # 返回响应模型
    return schemas.GiftRecordResponse(
        id=gift_record.id,
        gift_id=gift_record.gift_id,
        from_user_id=gift_record.from_user_id,
        to_user_id=gift_record.to_user_id,
        post_id=gift_record.post_id,
        message=gift_record.message,
        created_at=gift_record.created_at,
        gift=gift_response
    )

# ============== 碎片胶囊相关 ==============
def get_quick_lessons(
    db: Session,
    category: Optional[str] = None,
    user_id: Optional[int] = None
) -> List[schemas.QuickLessonResponse]:
    """获取30秒课堂 - 返回Pydantic模型列表"""
    query = db.query(models.QuickLesson).filter(models.QuickLesson.is_approved == True)
    
    if category:
        query = query.filter(models.QuickLesson.category == category)
    
    lessons = query.order_by(models.QuickLesson.created_at).all()
    
    # 如果指定了用户，标记完成状态
    completed_ids = set()
    if user_id:
        completed_records = db.query(models.LessonRecord).filter(
            models.LessonRecord.user_id == user_id,
            models.LessonRecord.completed == True
        ).all()
        completed_ids = {record.lesson_id for record in completed_records}
    
    # 转换为响应模型
    lesson_responses = []
    for lesson in lessons:
        lesson_response = schemas.QuickLessonResponse(
            id=lesson.id,
            title=lesson.title,
            content=lesson.content,
            duration=lesson.duration,
            category=lesson.category,
            difficulty=lesson.difficulty,
            is_completed=lesson.id in completed_ids,
            image_url=lesson.image_url,
            is_featured=lesson.is_featured,
            created_at=lesson.created_at
        )
        lesson_responses.append(lesson_response)
    
    return lesson_responses

def create_quick_lesson(db: Session, user_id: int, lesson_data: schemas.QuickLessonCreate) -> schemas.QuickLessonResponse:
    """创建30秒课堂 - 返回Pydantic模型"""
    lesson = models.QuickLesson(
        title=lesson_data.title,
        content=lesson_data.content,
        category=lesson_data.category,
        duration=lesson_data.duration,
        difficulty=lesson_data.difficulty,
        created_by=user_id,
        is_approved=True
    )
    db.add(lesson)
    db.commit()
    db.refresh(lesson)
    
    return schemas.QuickLessonResponse(
        id=lesson.id,
        title=lesson.title,
        content=lesson.content,
        duration=lesson.duration,
        category=lesson.category,
        difficulty=lesson.difficulty,
        is_completed=False,
        image_url=lesson.image_url,
        is_featured=lesson.is_featured,
        created_at=lesson.created_at
    )

def complete_lesson(db: Session, user_id: int, lesson_id: int, duration: int = 30) -> schemas.LessonRecordResponse:
    """完成学习 - 返回Pydantic模型"""
    # 检查是否已学习过
    record = db.query(models.LessonRecord).filter(
        models.LessonRecord.user_id == user_id,
        models.LessonRecord.lesson_id == lesson_id
    ).first()

    # 幂等：只有"本次从未完成变成完成"才发奖，重复提交不再刷币/刷经验
    just_completed = False
    if record:
        if not record.completed:
            record.completed = True
            record.duration = duration
            just_completed = True
    else:
        record = models.LessonRecord(
            user_id=user_id,
            lesson_id=lesson_id,
            completed=True,
            duration=duration
        )
        db.add(record)
        just_completed = True

    # 增加经验值和小鱼干（仅首次完成）
    if just_completed:
        user = db.query(models.SquareUser).filter(models.SquareUser.id == user_id).first()
        if user:
            user.experience += 5
            user.fish_coins += 5
            unified_currency.sync_from_square(db, user.auth_user_id, user.fish_coins,
                                              'capsule_reward', '碎片胶囊奖励')

            # 检查是否升级（user 存在时才能访问其属性）
            new_level = user.experience // 100 + 1
            if new_level > user.level:
                user.level = min(new_level, 50)

        # 更新用户统计
        stats = db.query(models.UserStats).filter(models.UserStats.user_id == user_id).first()
        if stats:
            stats.total_study_time += duration // 60

            # 连续学习天数：必须先读取"上次学习日期"再更新为今天，
            # 否则差值恒为 0，current_streak 永远不会增长。
            today = datetime.now().date()
            last_date = stats.last_study_date.date() if stats.last_study_date else None
            if last_date is None:
                stats.current_streak = 1
            elif (today - last_date).days == 1:
                stats.current_streak += 1
            elif (today - last_date).days > 1:
                stats.current_streak = 1  # 断签重置
            stats.last_study_date = datetime.now()

            stats.weekly_progress = min(stats.weekly_goal, stats.weekly_progress + 1)
    
    db.commit()
    db.refresh(record)
    
    return schemas.LessonRecordResponse(
        id=record.id,
        user_id=record.user_id,
        lesson_id=record.lesson_id,
        completed=record.completed,
        duration=record.duration,
        created_at=record.created_at
    )

def get_emotion_cards(db: Session) -> List[schemas.EmotionCardResponse]:
    """获取情绪词卡 - 返回Pydantic模型列表"""
    cards = db.query(models.EmotionCard).all()
    return convert_list_to_response(cards, schemas.EmotionCardResponse)

def get_cat_inspirations(
    db: Session, 
    category: Optional[str] = None,
    user_id: Optional[int] = None
) -> List[schemas.CatInspirationResponse]:
    """获取喵鸡汤 - 返回Pydantic模型列表"""
    query = db.query(models.CatInspiration)
    if category:
        query = query.filter(models.CatInspiration.category == category)
    
    inspirations = query.order_by(models.CatInspiration.created_at).limit(20).all()
    
    # 如果指定了用户，获取收藏状态
    favorite_ids = set()
    if user_id:
        favorites = db.query(models.Favorite).filter(
            models.Favorite.user_id == user_id,
            models.Favorite.item_type == 'inspiration'
        ).all()
        favorite_ids = {fav.item_id for fav in favorites}
    
    # 转换为响应模型
    inspiration_responses = []
    for insp in inspirations:
        inspiration_response = schemas.CatInspirationResponse(
            id=insp.id,
            quote=insp.quote,
            author=insp.author,
            category=insp.category,
            likes=insp.likes,
            is_favorite=insp.id in favorite_ids,
            is_featured=insp.is_featured,
            created_at=insp.created_at
        )
        inspiration_responses.append(inspiration_response)
    
    return inspiration_responses

def toggle_favorite(db: Session, user_id: int, item_type: str, item_id: int) -> bool:
    """收藏/取消收藏"""
    favorite = db.query(models.Favorite).filter(
        models.Favorite.user_id == user_id,
        models.Favorite.item_type == item_type,
        models.Favorite.item_id == item_id
    ).first()
    
    if favorite:
        db.delete(favorite)
        result = False
    else:
        favorite = models.Favorite(
            user_id=user_id,
            item_type=item_type,
            item_id=item_id
        )
        db.add(favorite)
        result = True

    try:
        db.commit()
    except IntegrityError:
        # 并发重复收藏：uq_favorite 唯一约束拦住第二个插入，回滚后按"已收藏"处理
        db.rollback()
        return True

    return result

def get_favorites(db: Session, user_id: int, item_type: str) -> List[schemas.FavoriteResponse]:
    """获取用户收藏 - 返回Pydantic模型列表"""
    favorites = db.query(models.Favorite).filter(
        models.Favorite.user_id == user_id,
        models.Favorite.item_type == item_type
    ).all()
    return convert_list_to_response(favorites, schemas.FavoriteResponse)

# ============== 成长花园相关 ==============
def get_course_series(db: Session, user_id: Optional[int] = None) -> List[schemas.CourseSeriesResponse]:
    """获取课程系列 - 返回Pydantic模型列表"""
    series_list = db.query(models.CourseSeries).order_by(models.CourseSeries.order_index).all()
    
    # 转换为响应模型
    series_responses = []
    for series in series_list:
        # 获取系列下的所有课程
        courses = db.query(models.Course).filter(models.Course.series_id == series.id).all()
        
        total_courses = len(courses)
        completed_courses = 0
        
        # 如果指定了用户，计算完成情况
        if user_id:
            for course in courses:
                progress = db.query(models.CourseProgress).filter(
                    models.CourseProgress.user_id == user_id,
                    models.CourseProgress.course_id == course.id,
                    models.CourseProgress.is_completed == True
                ).first()
                if progress:
                    completed_courses += 1
        
        progress = (completed_courses / total_courses * 100) if total_courses > 0 else 0
        
        series_response = schemas.CourseSeriesResponse(
            id=series.id,
            title=series.title,
            description=series.description,
            color=series.color,
            progress=progress,
            total_courses=total_courses,
            completed_courses=completed_courses,
            is_featured=series.is_featured,
            order_index=series.order_index,
            created_at=series.created_at
        )
        series_responses.append(series_response)
    
    return series_responses

def get_courses_by_series(
    db: Session, 
    series_id: int, 
    user_id: Optional[int] = None
) -> List[schemas.CourseResponse]:
    """获取系列课程 - 返回Pydantic模型列表"""
    courses = db.query(models.Course).filter(
        models.Course.series_id == series_id
    ).order_by(models.Course.order_index).all()
    
    # 转换为响应模型
    course_responses = []
    for course in courses:
        # 检查用户解锁状态和完成状态
        is_unlocked = True
        is_completed = False
        progress = 0.0
        
        if user_id:
            # 检查用户等级
            user = db.query(models.SquareUser).filter(models.SquareUser.id == user_id).first()
            if user:
                is_unlocked = user.level >= course.unlock_level
            
            # 检查学习进度
            course_progress = db.query(models.CourseProgress).filter(
                models.CourseProgress.user_id == user_id,
                models.CourseProgress.course_id == course.id
            ).first()
            if course_progress:
                is_completed = course_progress.is_completed
                progress = course_progress.progress
        
        course_response = schemas.CourseResponse(
            id=course.id,
            series_id=course.series_id,
            title=course.title,
            description=course.description,
            content=course.content,
            duration=course.duration,
            difficulty=course.difficulty,
            reward=course.reward,
            reward_item=course.reward_item,
            unlock_level=course.unlock_level,
            is_unlocked=is_unlocked,
            is_completed=is_completed,
            progress=progress,
            order_index=course.order_index,
            created_at=course.created_at
        )
        course_responses.append(course_response)
    
    return course_responses

def start_course(db: Session, user_id: int, course_id: int) -> schemas.CourseProgressResponse:
    """开始学习课程 - 返回Pydantic模型"""
    # 检查是否已开始
    progress = db.query(models.CourseProgress).filter(
        models.CourseProgress.user_id == user_id,
        models.CourseProgress.course_id == course_id
    ).first()
    
    if not progress:
        progress = models.CourseProgress(
            user_id=user_id,
            course_id=course_id,
            started_at=datetime.now(),
            progress=0.0,
            is_completed=False
        )
        db.add(progress)
        db.commit()
        db.refresh(progress)
    
    return schemas.CourseProgressResponse(
        id=progress.id,
        user_id=progress.user_id,
        course_id=progress.course_id,
        started_at=progress.started_at,
        completed_at=progress.completed_at,
        progress=progress.progress,
        quiz_score=progress.quiz_score,
        is_completed=progress.is_completed
    )

def update_course_progress(
    db: Session, 
    progress_id: int, 
    progress_percentage: float,
    quiz_score: Optional[float] = None
) -> schemas.CourseProgressResponse:
    """更新课程进度 - 返回Pydantic模型"""
    progress = db.query(models.CourseProgress).filter(
        models.CourseProgress.id == progress_id
    ).first()
    
    if not progress:
        return None
    
    progress.progress = min(100.0, max(0.0, progress_percentage))
    
    if quiz_score is not None:
        progress.quiz_score = quiz_score
    
    if progress.progress >= 100.0 and not progress.is_completed:
        progress.is_completed = True
        progress.completed_at = datetime.now()
        
        # 奖励经验值和小鱼干
        user = db.query(models.SquareUser).filter(models.SquareUser.id == progress.user_id).first()
        if user:
            user.experience += 20
            user.fish_coins += 20
            unified_currency.sync_from_square(db, user.auth_user_id, user.fish_coins,
                                              'course_reward', '课程完成奖励')

            # 检查升级
            new_level = user.experience // 100 + 1
            if new_level > user.level:
                user.level = min(new_level, 50)
        
        # 更新用户统计
        stats = db.query(models.UserStats).filter(
            models.UserStats.user_id == progress.user_id
        ).first()
        if stats:
            stats.courses_completed += 1
            stats.total_rewards += 1
    
    db.commit()
    db.refresh(progress)
    
    return schemas.CourseProgressResponse(
        id=progress.id,
        user_id=progress.user_id,
        course_id=progress.course_id,
        started_at=progress.started_at,
        completed_at=progress.completed_at,
        progress=progress.progress,
        quiz_score=progress.quiz_score,
        is_completed=progress.is_completed
    )

def get_user_stats(db: Session, user_id: int) -> Optional[schemas.UserStatsResponse]:
    """获取用户统计 - 返回Pydantic模型"""
    stats = db.query(models.UserStats).filter(
        models.UserStats.user_id == user_id
    ).first()
    
    if not stats:
        return None
    
    # 计算周进度百分比
    progress_percentage = (stats.weekly_progress / stats.weekly_goal * 100) if stats.weekly_goal > 0 else 0
    
    return schemas.UserStatsResponse(
        id=stats.id,
        user_id=stats.user_id,
        total_study_time=stats.total_study_time,
        courses_completed=stats.courses_completed,
        current_streak=stats.current_streak,
        total_rewards=stats.total_rewards,
        weekly_goal=stats.weekly_goal,
        weekly_progress=stats.weekly_progress,
        progress_percentage=progress_percentage,
        last_study_date=stats.last_study_date,
        updated_at=stats.updated_at
    )

def get_reward_items(
    db: Session, 
    user_id: Optional[int] = None,
    rarity: Optional[str] = None,
    type: Optional[str] = None
) -> List[schemas.RewardItemResponse]:
    """获取奖励物品 - 返回Pydantic模型列表"""
    query = db.query(models.RewardItem)
    
    if rarity:
        query = query.filter(models.RewardItem.rarity == rarity)
    
    if type:
        query = query.filter(models.RewardItem.type == type)
    
    items = query.order_by(models.RewardItem.created_at).all()
    
    # 获取用户已解锁的奖励
    unlocked_ids = set()
    if user_id:
        user_rewards = db.query(models.UserReward).filter(
            models.UserReward.user_id == user_id
        ).all()
        unlocked_ids = {reward.reward_id for reward in user_rewards}
    
    # 转换为响应模型
    item_responses = []
    for item in items:
        # 获取解锁时间（如果已解锁）
        date_unlocked = None
        if item.id in unlocked_ids and user_id:
            user_reward = db.query(models.UserReward).filter(
                models.UserReward.user_id == user_id,
                models.UserReward.reward_id == item.id
            ).first()
            date_unlocked = user_reward.unlocked_at if user_reward else None
        
        item_response = schemas.RewardItemResponse(
            id=item.id,
            name=item.name,
            description=item.description,
            type=item.type,
            rarity=item.rarity,
            image_url=item.image_url,
            icon=item.icon,
            is_unlocked=item.id in unlocked_ids,
            date_unlocked=date_unlocked,
            unlock_condition=item.unlock_condition,
            unlock_level=item.unlock_level,
            is_limited=item.is_limited,
            available_until=item.available_until,
            created_at=item.created_at
        )
        item_responses.append(item_response)
    
    return item_responses

def unlock_reward(db: Session, user_id: int, reward_id: int) -> schemas.UserRewardResponse:
    """解锁奖励 - 返回Pydantic模型"""
    # 检查是否已解锁
    existing = db.query(models.UserReward).filter(
        models.UserReward.user_id == user_id,
        models.UserReward.reward_id == reward_id
    ).first()
    
    if existing:
        # 获取奖励信息
        reward = db.query(models.RewardItem).filter(models.RewardItem.id == reward_id).first()
        reward_response = None
        if reward:
            reward_response = schemas.RewardItemResponse(
                id=reward.id,
                name=reward.name,
                description=reward.description,
                type=reward.type,
                rarity=reward.rarity,
                image_url=reward.image_url,
                icon=reward.icon,
                is_unlocked=True,
                date_unlocked=existing.unlocked_at,
                unlock_condition=reward.unlock_condition,
                unlock_level=reward.unlock_level,
                is_limited=reward.is_limited,
                available_until=reward.available_until,
                created_at=reward.created_at
            )
        
        return schemas.UserRewardResponse(
            id=existing.id,
            user_id=existing.user_id,
            reward_id=existing.reward_id,
            unlocked_at=existing.unlocked_at,
            is_equipped=existing.is_equipped,
            reward=reward_response
        )
    
    # 检查奖励是否存在
    reward = db.query(models.RewardItem).filter(models.RewardItem.id == reward_id).first()
    if not reward:
        raise ValueError("奖励不存在")
    
    # 检查用户等级是否足够
    user = db.query(models.SquareUser).filter(models.SquareUser.id == user_id).first()
    if not user or user.level < reward.unlock_level:
        raise ValueError(f"需要等级{reward.unlock_level}才能解锁")
    
    # 解锁奖励
    user_reward = models.UserReward(
        user_id=user_id,
        reward_id=reward_id,
        unlocked_at=datetime.now(),
        is_equipped=False
    )
    db.add(user_reward)
    
    # 更新用户统计
    stats = db.query(models.UserStats).filter(models.UserStats.user_id == user_id).first()
    if stats:
        stats.total_rewards += 1
    
    db.commit()
    db.refresh(user_reward)
    
    # 构建奖励响应
    reward_response = schemas.RewardItemResponse(
        id=reward.id,
        name=reward.name,
        description=reward.description,
        type=reward.type,
        rarity=reward.rarity,
        image_url=reward.image_url,
        icon=reward.icon,
        is_unlocked=True,
        date_unlocked=user_reward.unlocked_at,
        unlock_condition=reward.unlock_condition,
        unlock_level=reward.unlock_level,
        is_limited=reward.is_limited,
        available_until=reward.available_until,
        created_at=reward.created_at
    )
    
    return schemas.UserRewardResponse(
        id=user_reward.id,
        user_id=user_reward.user_id,
        reward_id=user_reward.reward_id,
        unlocked_at=user_reward.unlocked_at,
        is_equipped=user_reward.is_equipped,
        reward=reward_response
    )

# ============== 用户故事相关 ==============
def create_user_story(db: Session, user_id: int, story_data: schemas.UserStoryCreate) -> schemas.UserStoryResponse:
    """创建用户故事 - 返回Pydantic模型"""
    # 获取用户信息
    user = db.query(models.SquareUser).filter(models.SquareUser.id == user_id).first()
    if not user:
        raise ValueError("用户不存在")
    
    # 生成摘要
    excerpt = story_data.content[:200] + "..." if len(story_data.content) > 200 else story_data.content
    
    # 创建故事记录
    story = models.UserStory(
        user_id=user_id,
        title=story_data.title,
        content=story_data.content,
        excerpt=excerpt,
        # 不需要存储 author，从用户关系获取
        tags=story_data.tags,
        is_approved=False,
        status="pending",
        submitted_at=datetime.now()
    )
    db.add(story)
    db.commit()
    db.refresh(story)
    
    # 返回响应模型
    return schemas.UserStoryResponse(
        id=story.id,
        user_id=story.user_id,
        title=story.title,
        content=story.content,
        excerpt=story.excerpt,
        author=user.username,  # 从用户信息获取作者名
        tags=story.tags,
        read_count=story.read_count,
        gift_count=story.gift_count,
        is_approved=story.is_approved,
        is_featured=story.is_featured,
        status=story.status,
        submitted_at=story.submitted_at,
        published_at=story.published_at,
        updated_at=story.updated_at
    )

def _build_story_response(db: Session, story: models.UserStory) -> schemas.UserStoryResponse:
    """由 ORM 对象构造故事响应（作者名从用户表取）"""
    user = db.query(models.SquareUser).filter(models.SquareUser.id == story.user_id).first()
    return schemas.UserStoryResponse(
        id=story.id,
        user_id=story.user_id,
        title=story.title,
        content=story.content,
        excerpt=story.excerpt or "",
        author=user.username if user else "匿名用户",
        tags=story.tags or [],
        read_count=story.read_count or 0,
        gift_count=story.gift_count or 0,
        is_approved=bool(story.is_approved),
        is_featured=bool(story.is_featured),
        status=story.status,
        submitted_at=story.submitted_at,
        published_at=story.published_at,
        updated_at=story.updated_at,
    )


def update_user_story(
    db: Session, user_id: int, story_id: int, story_data: schemas.UserStoryUpdate
) -> schemas.UserStoryResponse:
    """更新故事内容。只有作者本人可以修改，修改后重新进入待审核状态。"""
    story = db.query(models.UserStory).filter(models.UserStory.id == story_id).first()
    if not story:
        raise ValueError("故事不存在")
    if story.user_id != user_id:
        raise PermissionError("只能修改自己发布的故事")

    if story_data.title is not None:
        story.title = story_data.title
    if story_data.content is not None:
        story.content = story_data.content
        story.excerpt = (
            story_data.content[:200] + "..."
            if len(story_data.content) > 200
            else story_data.content
        )
    if story_data.tags is not None:
        story.tags = story_data.tags

    # 内容有变更则重新审核，避免已审核内容被改成违规内容
    story.is_approved = False
    story.is_featured = False
    story.status = "pending"
    story.updated_at = datetime.now()

    db.commit()
    db.refresh(story)
    return _build_story_response(db, story)


def delete_user_story(db: Session, user_id: int, story_id: int) -> None:
    """删除故事。只有作者本人可以删除，评论一并删除。"""
    story = db.query(models.UserStory).filter(models.UserStory.id == story_id).first()
    if not story:
        raise ValueError("故事不存在")
    if story.user_id != user_id:
        raise PermissionError("只能删除自己发布的故事")

    db.query(models.StoryComment).filter(models.StoryComment.story_id == story_id).delete(
        synchronize_session=False
    )
    # 清理指向该故事的通知，避免通知列表里留下点击后 404 的脏引用
    db.query(models.Notification).filter(
        models.Notification.related_id == story_id,
        models.Notification.type.in_(["gift", "comment"]),
    ).delete(synchronize_session=False)
    db.delete(story)
    db.commit()


def get_story_comments(
    db: Session, story_id: int, page: int = 1, page_size: int = 20
) -> Tuple[List[schemas.StoryCommentResponse], int]:
    """获取故事评论（按时间正序）"""
    query = db.query(models.StoryComment, models.SquareUser).outerjoin(
        models.SquareUser, models.StoryComment.user_id == models.SquareUser.id
    ).filter(models.StoryComment.story_id == story_id)

    total = query.count()
    rows = (
        query.order_by(models.StoryComment.created_at.asc())
        .offset((page - 1) * page_size)
        .limit(page_size)
        .all()
    )

    items = [
        schemas.StoryCommentResponse(
            id=comment.id,
            story_id=comment.story_id,
            user_id=comment.user_id,
            username=user.username if user else "匿名用户",
            avatar=user.avatar if user else None,
            content=comment.content,
            created_at=comment.created_at,
        )
        for comment, user in rows
    ]
    return items, total


def create_story_comment(
    db: Session, user_id: int, story_id: int, content: str
) -> schemas.StoryCommentResponse:
    """发表故事评论，并通知作者"""
    story = db.query(models.UserStory).filter(models.UserStory.id == story_id).first()
    if not story:
        raise ValueError("故事不存在")

    comment = models.StoryComment(story_id=story_id, user_id=user_id, content=content)
    db.add(comment)
    db.commit()
    db.refresh(comment)

    user = db.query(models.SquareUser).filter(models.SquareUser.id == user_id).first()

    # 通知作者（自己评论自己不通知）
    if story.user_id and story.user_id != user_id:
        create_notification(
            db=db,
            user_id=story.user_id,
            notification_type="comment",
            title="你的故事有新评论",
            content=f"{(user.username if user else '有人')} 评论了你的故事《{story.title}》",
            related_id=story_id,
        )

    return schemas.StoryCommentResponse(
        id=comment.id,
        story_id=comment.story_id,
        user_id=comment.user_id,
        username=user.username if user else "匿名用户",
        avatar=user.avatar if user else None,
        content=comment.content,
        created_at=comment.created_at,
    )


def update_square_user(
    db: Session, user_id: int, data: schemas.SquareUserUpdate
) -> schemas.UserResponse:
    """更新广场个人资料（昵称/简介/头像）"""
    user = db.query(models.SquareUser).filter(models.SquareUser.id == user_id).first()
    if not user:
        raise ValueError("用户不存在")

    if data.username is not None:
        user.username = data.username
    if data.bio is not None:
        user.bio = data.bio
    if data.avatar is not None:
        user.avatar = data.avatar

    db.commit()
    db.refresh(user)
    return schemas.UserResponse.model_validate(user)


# 在 square/crud.py 中找到 get_user_stories 函数，修改如下：
def get_user_stories(
    db: Session,
    approved_only: bool = True,
    featured_only: bool = False,
    user_id: Optional[int] = None,
    keyword: Optional[str] = None,
    tags: Optional[List[str]] = None,
    page: int = 1,
    page_size: int = 20
) -> Tuple[List[schemas.UserStoryResponse], int]:
    """获取用户故事 - 返回Pydantic模型列表"""
    # 使用 join 加载用户关系
    query = db.query(models.UserStory).join(
        models.SquareUser, models.UserStory.user_id == models.SquareUser.id
    )
    
    if approved_only:
        query = query.filter(models.UserStory.is_approved == True)
    
    if featured_only:
        query = query.filter(models.UserStory.is_featured == True)
    
    if user_id:
        query = query.filter(models.UserStory.user_id == user_id)
    
    if keyword:
        query = query.filter(
            or_(
                models.UserStory.title.contains(keyword),
                models.UserStory.content.contains(keyword)
                # 去掉 author 的过滤，因为数据库中没有这个字段
            )
        )
    
    if tags:
        for tag in tags:
            query = query.filter(models.UserStory.tags.contains([tag]))
    
    # 计算总数
    total = query.count()
    
    # 分页
    offset = (page - 1) * page_size
    stories = query.order_by(desc(models.UserStory.submitted_at)).offset(offset).limit(page_size).all()
    
    # 转换为响应模型
    story_responses = []
    for story in stories:
        try:
            # 从用户关系获取作者名
            author_name = "匿名用户"
            if hasattr(story, 'user') and story.user:
                author_name = story.user.username
            
            story_response = schemas.UserStoryResponse(
                id=story.id,
                user_id=story.user_id,
                title=story.title if story.title else "",
                content=story.content if story.content else "",
                excerpt=story.excerpt if story.excerpt else "",
                author=author_name,  # 使用用户名作为作者
                tags=story.tags if story.tags else [],
                read_count=story.read_count if story.read_count is not None else 0,
                gift_count=story.gift_count if story.gift_count is not None else 0,
                is_approved=story.is_approved if story.is_approved is not None else False,
                is_featured=story.is_featured if story.is_featured is not None else False,
                status=story.status if story.status else "pending",
                submitted_at=story.submitted_at if story.submitted_at else datetime.now(),
                published_at=story.published_at,
                updated_at=story.updated_at
            )
            story_responses.append(story_response)
        except Exception as e:
            print(f"⚠️ 转换故事 {story.id} 时出错: {e}")
            import traceback
            traceback.print_exc()
            continue
    
    return story_responses, total
def get_user_story(db: Session, story_id: int, increment_read: bool = True) -> Optional[schemas.UserStoryResponse]:
    """获取单个用户故事 - 返回Pydantic模型

    increment_read=False 用于路由层先做权限检查：未审核故事无权访问时
    不应把阅读量 +1（否则越权请求也能篡改他人数据）。
    """
    story = db.query(models.UserStory).filter(models.UserStory.id == story_id).first()

    if not story:
        return None

    # 增加阅读量（由路由在权限校验通过后显式调用）
    if increment_read:
        story.read_count += 1
        db.commit()

    # 获取用户信息
    user = db.query(models.SquareUser).filter(models.SquareUser.id == story.user_id).first()
    author_name = user.username if user else "匿名用户"
    
    return schemas.UserStoryResponse(
        id=story.id,
        user_id=story.user_id,
        title=story.title,
        content=story.content,
        excerpt=story.excerpt,
        author=author_name,  # 从用户信息获取作者名
        tags=story.tags,
        read_count=story.read_count,
        gift_count=story.gift_count,
        is_approved=story.is_approved,
        is_featured=story.is_featured,
        status=story.status,
        submitted_at=story.submitted_at,
        published_at=story.published_at,
        updated_at=story.updated_at
    )

def approve_user_story(db: Session, story_id: int) -> schemas.UserStoryResponse:
    """审核通过用户故事 - 返回Pydantic模型"""
    story = db.query(models.UserStory).filter(models.UserStory.id == story_id).first()
    if not story:
        return None
    
    story.is_approved = True
    story.status = "approved"
    story.published_at = datetime.now()
    db.commit()
    db.refresh(story)
    
    return schemas.UserStoryResponse(
        id=story.id,
        user_id=story.user_id,
        title=story.title,
        content=story.content,
        excerpt=story.excerpt,
        author=story.author,
        tags=story.tags,
        read_count=story.read_count,
        gift_count=story.gift_count,
        is_approved=story.is_approved,
        is_featured=story.is_featured,
        status=story.status,
        submitted_at=story.submitted_at,
        published_at=story.published_at,
        updated_at=story.updated_at
    )

def feature_user_story(db: Session, story_id: int) -> schemas.UserStoryResponse:
    """设为精选故事 - 返回Pydantic模型"""
    story = db.query(models.UserStory).filter(models.UserStory.id == story_id).first()
    if not story or not story.is_approved:
        return None
    
    story.is_featured = True
    db.commit()
    db.refresh(story)
    
    return schemas.UserStoryResponse(
        id=story.id,
        user_id=story.user_id,
        title=story.title,
        content=story.content,
        excerpt=story.excerpt,
        author=story.author,
        tags=story.tags,
        read_count=story.read_count,
        gift_count=story.gift_count,
        is_approved=story.is_approved,
        is_featured=story.is_featured,
        status=story.status,
        submitted_at=story.submitted_at,
        published_at=story.published_at,
        updated_at=story.updated_at
    )

# ============== 通知相关 ==============
def create_notification(
    db: Session,
    user_id: int,
    notification_type: str,
    title: str,
    content: str,
    related_id: Optional[int] = None
) -> schemas.NotificationResponse:
    """创建通知 - 返回Pydantic模型"""
    notification = models.Notification(
        user_id=user_id,
        type=notification_type,
        title=title,
        content=content,
        related_id=related_id,
        is_read=False,
        created_at=datetime.now()
    )
    db.add(notification)
    db.commit()
    db.refresh(notification)
    
    return schemas.NotificationResponse(
        id=notification.id,
        user_id=notification.user_id,
        type=notification.type,
        title=notification.title,
        content=notification.content,
        related_id=notification.related_id,
        is_read=notification.is_read,
        created_at=notification.created_at
    )

def get_user_notifications(
    db: Session,
    user_id: int,
    unread_only: bool = False,
    page: int = 1,
    page_size: int = 20
) -> Tuple[List[schemas.NotificationResponse], int]:
    """获取用户通知 - 返回Pydantic模型列表"""
    query = db.query(models.Notification).filter(models.Notification.user_id == user_id)
    
    if unread_only:
        query = query.filter(models.Notification.is_read == False)
    
    total = query.count()
    offset = (page - 1) * page_size
    notifications = query.order_by(desc(models.Notification.created_at)).offset(offset).limit(page_size).all()
    
    # 转换为响应模型
    notification_responses = []
    for notification in notifications:
        notification_response = schemas.NotificationResponse(
            id=notification.id,
            user_id=notification.user_id,
            type=notification.type,
            title=notification.title,
            content=notification.content,
            related_id=notification.related_id,
            is_read=notification.is_read,
            created_at=notification.created_at
        )
        notification_responses.append(notification_response)
    
    return notification_responses, total

def mark_notification_read(db: Session, notification_id: int, user_id: int) -> schemas.NotificationResponse:
    """标记通知为已读（仅本人通知）- 返回Pydantic模型"""
    notification = db.query(models.Notification).filter(
        models.Notification.id == notification_id,
        models.Notification.user_id == user_id,
    ).first()
    if not notification:
        return None
    
    notification.is_read = True
    db.commit()
    db.refresh(notification)
    
    return schemas.NotificationResponse(
        id=notification.id,
        user_id=notification.user_id,
        type=notification.type,
        title=notification.title,
        content=notification.content,
        related_id=notification.related_id,
        is_read=notification.is_read,
        created_at=notification.created_at
    )

# ============== 统计相关 ==============
def get_daily_stats(db: Session, date: datetime = None) -> schemas.DailyStats:
    """获取每日统计 - 返回Pydantic模型"""
    if not date:
        date = datetime.now()
    
    date_str = date.strftime("%Y-%m-%d")
    
    # 帖子数量
    posts_count = db.query(models.Post).filter(
        func.date(models.Post.created_at) == date_str
    ).count()
    
    # 评论数量
    comments_count = db.query(models.PostComment).filter(
        func.date(models.PostComment.created_at) == date_str
    ).count()
    
    # 礼物数量
    gifts_count = db.query(models.GiftRecord).filter(
        func.date(models.GiftRecord.created_at) == date_str
    ).count()
    
    # 新用户数量
    new_users = db.query(models.SquareUser).filter(
        func.date(models.SquareUser.created_at) == date_str
    ).count()
    
    return schemas.DailyStats(
        date=date_str,
        posts_count=posts_count,
        comments_count=comments_count,
        gifts_count=gifts_count,
        new_users=new_users
    )

def get_popular_tags(db: Session, limit: int = 10) -> List[schemas.PopularTagResponse]:
    """获取热门标签 - 返回Pydantic模型列表"""
    # 这里简化实现，实际应该从所有帖子中提取标签并统计
    # 由于SQLite的JSON支持有限，这里返回示例数据
    return [
        schemas.PopularTagResponse(tag="焦虑", count=128),
        schemas.PopularTagResponse(tag="抑郁", count=95),
        schemas.PopularTagResponse(tag="成长", count=87),
        schemas.PopularTagResponse(tag="感恩", count=76),
        schemas.PopularTagResponse(tag="冥想", count=65),
        schemas.PopularTagResponse(tag="自我关爱", count=54),
        schemas.PopularTagResponse(tag="情绪管理", count=48),
        schemas.PopularTagResponse(tag="心理健康", count=42),
        schemas.PopularTagResponse(tag="压力", count=38),
        schemas.PopularTagResponse(tag="暖心", count=35)
    ]