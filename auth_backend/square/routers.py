# D:\auth_backend\square\routers.py - 完整修复版本
from fastapi import APIRouter, Depends, HTTPException, status, Query, Body, UploadFile, File
from fastapi import Path  # 单独导入Path
from sqlalchemy.orm import Session
from typing import List, Optional, Dict, Any
from datetime import datetime, timedelta
import math
import json

# 导入广场模块的依赖、CRUD和模型
from . import crud, schemas
from .dependencies import get_current_user
from .database import get_db

# 创建路由实例
router = APIRouter()

# ============== 工具函数 ==============
def get_user_liked_posts(db: Session, user_id: int) -> List[int]:
    """获取用户点赞过的帖子ID列表"""
    likes = db.query(crud.models.PostLike).filter(
        crud.models.PostLike.user_id == user_id
    ).all()
    return [like.post_id for like in likes]

# ============== 共鸣广场相关路由 ==============

@router.get("/posts", response_model=schemas.PaginatedResponse)
async def get_posts(
    category: Optional[str] = Query(None, description="分类筛选"),
    keyword: Optional[str] = Query(None, description="搜索关键词"),
    tags: Optional[str] = Query(None, description="标签筛选，逗号分隔"),
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取帖子列表
    - 支持分类筛选、关键词搜索、标签筛选
    - 返回分页数据
    """
    # 解析标签参数
    tag_list = tags.split(",") if tags else None
    
    # 调用CRUD获取帖子数据（现在返回的是Pydantic模型列表）
    posts, total = crud.get_posts(
        db=db,
        category=category,
        keyword=keyword,
        tags=tag_list,
        page=page,
        page_size=page_size
    )
    
    # 获取用户点赞过的帖子ID列表
    liked_post_ids = get_user_liked_posts(db, current_user.id)
    
    # 更新帖子的点赞状态
    for post in posts:
        post.is_liked = post.id in liked_post_ids
    
    # 计算总页数
    total_pages = math.ceil(total / page_size) if page_size > 0 else 0
    
    # 返回分页响应（posts已经是Pydantic模型列表）
    return {
        "items": posts,
        "total": total,
        "page": page,
        "page_size": page_size,
        "total_pages": total_pages
    }

@router.get("/posts/{post_id}", response_model=schemas.PostResponse)
async def get_post_detail(
    post_id: int = Path(..., ge=1, description="帖子ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取帖子详情
    - 根据帖子ID获取单个帖子的详细信息
    - 会自动增加浏览量
    """
    # 调用CRUD获取帖子详情（返回Pydantic模型）
    post = crud.get_post(db, post_id)
    if not post:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="帖子不存在"
        )
    
    # 检查用户是否点赞过该帖子
    is_liked = db.query(crud.models.PostLike).filter(
        crud.models.PostLike.post_id == post_id,
        crud.models.PostLike.user_id == current_user.id
    ).first() is not None
    
    # 更新帖子的点赞状态
    post.is_liked = is_liked
    
    return post

@router.post("/posts", response_model=schemas.PostResponse)
async def create_post(
    post_data: schemas.PostCreate,
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    创建新帖子
    - 需要标题、内容等基本信息
    - 可以添加图片、标签和评分
    """
    # 调用CRUD创建帖子（返回Pydantic模型）
    post = crud.create_post(db, current_user.id, post_data)
    
    # 创建系统通知
    crud.create_notification(
        db=db,
        user_id=current_user.id,
        notification_type="system",
        title="帖子发布成功",
        content="您的帖子已发布，等待其他用户互动吧！",
        related_id=post.id
    )
    
    return post

@router.post("/posts/{post_id}/like", response_model=Dict[str, Any])
async def toggle_like_post(
    post_id: int = Path(..., ge=1, description="帖子ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    点赞/取消点赞帖子
    - 第一次调用点赞，再次调用取消点赞
    - 返回操作结果和当前状态
    """
    # 检查帖子是否存在
    post = db.query(crud.models.Post).filter(crud.models.Post.id == post_id).first()
    if not post:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="帖子不存在"
        )
    
    # 调用CRUD处理点赞逻辑
    liked = crud.like_post(db, post_id, current_user.id)
    
    # 如果点赞成功，创建通知
    if liked:
        # 如果不是给自己点赞，创建通知
        if post.user_id != current_user.id:
            crud.create_notification(
                db=db,
                user_id=post.user_id,
                notification_type="like",
                title="收到新点赞",
                content=f"{current_user.username} 点赞了您的帖子",
                related_id=post_id
            )
    
    return {
        "success": True,
        "liked": liked,
        "post_id": post_id,
        "message": "点赞成功" if liked else "取消点赞成功"
    }

@router.get("/posts/{post_id}/comments", response_model=schemas.PaginatedResponse)
async def get_post_comments(
    post_id: int = Path(..., ge=1, description="帖子ID"),
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取帖子评论列表
    - 支持分页
    - 按时间升序排列（最早的评论在前）
    """
    # 检查帖子是否存在
    post = db.query(crud.models.Post).filter(crud.models.Post.id == post_id).first()
    if not post:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="帖子不存在"
        )
    
    # 调用CRUD获取评论列表（返回Pydantic模型列表）
    comments, total = crud.get_comments(db, post_id, page, page_size)
    
    # 计算总页数
    total_pages = math.ceil(total / page_size) if page_size > 0 else 0
    
    return {
        "items": comments,
        "total": total,
        "page": page,
        "page_size": page_size,
        "total_pages": total_pages
    }

@router.post("/posts/{post_id}/comments", response_model=schemas.CommentResponse)
async def add_comment(
    post_id: int = Path(..., ge=1, description="帖子ID"),
    comment_data: schemas.CommentCreate = Body(..., description="评论内容"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    添加评论
    - 需要评论内容
    - 会自动通知帖子作者（如果不是自己评论）
    """
    # 检查帖子是否存在
    post = db.query(crud.models.Post).filter(crud.models.Post.id == post_id).first()
    if not post:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="帖子不存在"
        )
    
    # 调用CRUD添加评论（返回Pydantic模型）
    comment = crud.add_comment(db, post_id, current_user.id, comment_data.content)
    
    # 通知帖子作者（如果不是自己评论的）
    if post.user_id != current_user.id:
        crud.create_notification(
            db=db,
            user_id=post.user_id,
            notification_type="comment",
            title="收到新评论",
            content=f"{current_user.username} 评论了您的帖子",
            related_id=post_id
        )
    
    return comment

@router.get("/gifts", response_model=List[schemas.GiftResponse])
async def get_gifts(
    active_only: bool = Query(True, description="只显示活跃礼物"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取礼物列表
    - 默认只显示活跃礼物
    - 按价格升序排列
    """
    # 调用CRUD获取礼物列表（返回Pydantic模型列表）
    gifts = crud.get_gifts(db, active_only)
    return gifts

@router.post("/gifts/send", response_model=Dict[str, Any])
async def send_gift(
    gift_data: schemas.GiftSend,
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    赠送礼物
    - 可以送给帖子或故事
    - 需要足够的小鱼干
    - 可以附带消息
    """
    try:
        # 确定接收者用户ID
        to_user_id = None
        if gift_data.post_id:
            # 如果是给帖子送礼物，获取帖子作者ID
            post = db.query(crud.models.Post).filter(
                crud.models.Post.id == gift_data.post_id
            ).first()
            if post:
                to_user_id = post.user_id
        elif gift_data.story_id:
            # 如果是给故事送礼物，获取故事作者ID
            story = db.query(crud.models.UserStory).filter(
                crud.models.UserStory.id == gift_data.story_id
            ).first()
            if story:
                to_user_id = story.user_id
        
        if not to_user_id:
            raise ValueError("未指定有效的接收者")
        
        # 不能给自己送礼物
        if to_user_id == current_user.id:
            raise ValueError("不能给自己送礼物")
        
        # 调用CRUD发送礼物（返回Pydantic模型）
        gift_record = crud.send_gift(
            db=db,
            from_user_id=current_user.id,
            to_user_id=to_user_id,
            gift_id=gift_data.gift_id,
            post_id=gift_data.post_id,
            story_id=gift_data.story_id,
            message=gift_data.message
        )
        
        # 通知接收者
        crud.create_notification(
            db=db,
            user_id=to_user_id,
            notification_type="gift",
            title="收到礼物",
            content=f"{current_user.username} 给您送了一个礼物",
            related_id=gift_data.post_id or gift_data.story_id
        )
        
        return {
            "success": True,
            "message": "礼物赠送成功",
            "data": gift_record
        }
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e)
        )
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="服务暂时不可用，请稍后重试"
        )

# ============== 碎片胶囊相关路由 ==============

@router.get("/capsule/lessons", response_model=List[schemas.QuickLessonResponse])
async def get_quick_lessons(
    category: Optional[str] = Query(None, description="分类筛选"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取30秒课堂列表
    - 支持按分类筛选
    - 会标记用户是否已完成
    """
    # 调用CRUD获取课堂列表（返回Pydantic模型列表）
    lessons = crud.get_quick_lessons(db, category, current_user.id)
    return lessons

@router.post("/capsule/lessons", response_model=schemas.QuickLessonResponse)
async def create_quick_lesson(
    lesson_data: schemas.QuickLessonCreate,
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    创建30秒课堂
    - 需要标题、内容、分类等信息
    - 自动审核通过
    """
    # 调用CRUD创建课堂（返回Pydantic模型）
    lesson = crud.create_quick_lesson(db, current_user.id, lesson_data)
    return lesson

@router.post("/capsule/lessons/{lesson_id}/complete", response_model=Dict[str, Any])
async def complete_lesson(
    lesson_id: int = Path(..., ge=1, description="课堂ID"),
    duration: int = Query(30, ge=1, le=300, description="学习时长（秒）"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    完成学习
    - 记录学习时长
    - 奖励经验值和小鱼干
    - 更新学习统计
    """
    # 检查课堂是否存在
    lesson = db.query(crud.models.QuickLesson).filter(
        crud.models.QuickLesson.id == lesson_id
    ).first()
    if not lesson:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="课堂不存在"
        )
    
    # 调用CRUD完成学习（返回Pydantic模型）
    record = crud.complete_lesson(db, current_user.id, lesson_id, duration)
    
    # 检查是否升级
    user = db.query(crud.models.SquareUser).filter(
        crud.models.SquareUser.id == current_user.id
    ).first()
    
    response_data = {
        "success": True,
        "message": "学习完成！获得5点经验和5个小鱼干",
        "data": {
            "record": record,
            "user_experience": user.experience if user else 0,
            "user_level": user.level if user else 1,
            "fish_coins": user.fish_coins if user else 0
        }
    }
    
    # 如果升级了，添加通知
    if user and user.level > 1:
        crud.create_notification(
            db=db,
            user_id=current_user.id,
            notification_type="level_up",
            title="等级提升",
            content=f"恭喜您提升到{user.level}级！",
            related_id=lesson_id
        )
    
    return response_data

@router.get("/capsule/emotion-cards", response_model=List[schemas.EmotionCardResponse])
async def get_emotion_cards(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取情绪词卡
    - 包含情绪描述和建议
    - 用于情绪识别和管理
    """
    # 调用CRUD获取情绪词卡（返回Pydantic模型列表）
    cards = crud.get_emotion_cards(db)
    return cards

@router.get("/capsule/inspirations", response_model=List[schemas.CatInspirationResponse])
async def get_cat_inspirations(
    category: Optional[str] = Query(None, description="分类筛选"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取喵鸡汤
    - 励志语录和感悟
    - 支持按分类筛选
    - 会标记用户是否收藏
    """
    # 调用CRUD获取喵鸡汤（返回Pydantic模型列表）
    inspirations = crud.get_cat_inspirations(db, category, current_user.id)
    return inspirations

@router.post("/capsule/favorites/{item_type}/{item_id}", response_model=Dict[str, Any])
async def toggle_favorite(
    item_type: str = Path(..., regex="^(lesson|inspiration|post|story)$", description="收藏类型"),
    item_id: int = Path(..., ge=1, description="收藏项ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    收藏/取消收藏
    - 支持多种类型：课堂、喵鸡汤、帖子、故事
    - 第一次调用收藏，再次调用取消收藏
    """
    # 检查收藏项是否存在
    if item_type == "lesson":
        item = db.query(crud.models.QuickLesson).filter(
            crud.models.QuickLesson.id == item_id
        ).first()
    elif item_type == "inspiration":
        item = db.query(crud.models.CatInspiration).filter(
            crud.models.CatInspiration.id == item_id
        ).first()
    elif item_type == "post":
        item = db.query(crud.models.Post).filter(
            crud.models.Post.id == item_id
        ).first()
    elif item_type == "story":
        item = db.query(crud.models.UserStory).filter(
            crud.models.UserStory.id == item_id
        ).first()
    else:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="不支持的收藏类型"
        )
    
    if not item:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="收藏项不存在"
        )
    
    # 调用CRUD处理收藏逻辑
    favorited = crud.toggle_favorite(db, current_user.id, item_type, item_id)
    
    action = "收藏" if favorited else "取消收藏"
    return {
        "success": True,
        "message": f"{action}成功",
        "data": {
            "favorited": favorited,
            "item_type": item_type,
            "item_id": item_id
        }
    }

# ============== 成长花园相关路由 ==============

@router.get("/garden/series", response_model=List[schemas.CourseSeriesResponse])
async def get_course_series(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取课程系列列表
    - 显示所有课程系列
    - 计算用户在每个系列的进度
    """
    # 调用CRUD获取课程系列（返回Pydantic模型列表）
    series = crud.get_course_series(db, current_user.id)
    return series

@router.get("/garden/series/{series_id}/courses", response_model=List[schemas.CourseResponse])
async def get_courses_by_series(
    series_id: int = Path(..., ge=1, description="系列ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取系列下的课程列表
    - 按顺序排列
    - 检查用户解锁状态和完成状态
    """
    # 检查系列是否存在
    series = db.query(crud.models.CourseSeries).filter(
        crud.models.CourseSeries.id == series_id
    ).first()
    if not series:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="课程系列不存在"
        )
    
    # 调用CRUD获取课程列表（返回Pydantic模型列表）
    courses = crud.get_courses_by_series(db, series_id, current_user.id)
    return courses

@router.post("/garden/courses/{course_id}/start", response_model=Dict[str, Any])
async def start_course(
    course_id: int = Path(..., ge=1, description="课程ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    开始学习课程
    - 检查用户是否满足解锁条件
    - 创建学习进度记录
    """
    # 检查课程是否存在
    course = db.query(crud.models.Course).filter(
        crud.models.Course.id == course_id
    ).first()
    if not course:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="课程不存在"
        )
    
    # 检查用户等级是否足够
    user = db.query(crud.models.SquareUser).filter(
        crud.models.SquareUser.id == current_user.id
    ).first()
    if not user or user.level < course.unlock_level:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=f"需要等级{course.unlock_level}才能解锁此课程"
        )
    
    # 调用CRUD开始学习（返回Pydantic模型）
    progress = crud.start_course(db, current_user.id, course_id)
    
    return {
        "success": True,
        "message": "课程开始学习",
        "data": {
            "progress": progress,
            "course_title": course.title,
            "course_difficulty": course.difficulty
        }
    }

@router.put("/garden/progress/{progress_id}", response_model=Dict[str, Any])
async def update_progress(
    progress_id: int = Path(..., ge=1, description="进度记录ID"),
    progress_percentage: float = Body(..., ge=0, le=100, description="进度百分比"),
    quiz_score: Optional[float] = Body(None, ge=0, le=100, description="测验分数"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    更新学习进度
    - 更新进度百分比
    - 可以提交测验分数
    - 进度达到100%时自动完成课程
    """
    # 检查进度记录是否存在
    progress_record = db.query(crud.models.CourseProgress).filter(
        crud.models.CourseProgress.id == progress_id
    ).first()
    
    if not progress_record:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="学习进度不存在"
        )
    
    # 检查权限（只能更新自己的进度）
    if progress_record.user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="无权限更新此进度"
        )
    
    # 调用CRUD更新进度（返回Pydantic模型）
    progress = crud.update_course_progress(db, progress_id, progress_percentage, quiz_score)
    
    response_data = {
        "success": True,
        "message": "进度更新成功",
        "data": {
            "progress": progress
        }
    }
    
    # 如果课程完成，添加额外信息
    if progress.is_completed:
        # 获取课程信息
        course = db.query(crud.models.Course).filter(
            crud.models.Course.id == progress.course_id
        ).first()
        
        if course:
            response_data["data"]["course_completed"] = True
            response_data["data"]["course_reward"] = course.reward
            response_data["data"]["reward_item"] = course.reward_item
            
            # 创建完成通知
            crud.create_notification(
                db=db,
                user_id=current_user.id,
                notification_type="course_complete",
                title="课程完成",
                content=f"恭喜您完成了课程「{course.title}」！",
                related_id=course.id
            )
    
    return response_data

@router.get("/garden/stats", response_model=schemas.UserStatsResponse)
async def get_user_stats(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取用户统计信息
    - 学习时长、完成课程数、连续学习天数等
    - 每周目标和进度
    """
    # 调用CRUD获取用户统计（返回Pydantic模型）
    stats = crud.get_user_stats(db, current_user.id)
    if not stats:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="统计信息不存在"
        )
    return stats

@router.get("/garden/rewards", response_model=List[schemas.RewardItemResponse])
async def get_rewards(
    rarity: Optional[str] = Query(None, description="稀有度筛选"),
    type: Optional[str] = Query(None, description="类型筛选"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取奖励物品列表
    - 支持按稀有度和类型筛选
    - 会标记用户是否已解锁
    """
    # 调用CRUD获取奖励物品（返回Pydantic模型列表）
    rewards = crud.get_reward_items(db, current_user.id, rarity, type)
    return rewards

@router.post("/garden/rewards/{reward_id}/unlock", response_model=Dict[str, Any])
async def unlock_reward(
    reward_id: int = Path(..., ge=1, description="奖励ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    解锁奖励
    - 检查用户等级是否满足要求
    - 解锁成功后更新用户统计
    """
    try:
        # 调用CRUD解锁奖励（返回Pydantic模型）
        user_reward = crud.unlock_reward(db, current_user.id, reward_id)
        
        # 创建通知
        crud.create_notification(
            db=db,
            user_id=current_user.id,
            notification_type="reward_unlock",
            title="解锁新奖励",
            content="恭喜您解锁了新奖励！",
            related_id=reward_id
        )
        
        return {
            "success": True,
            "message": "奖励解锁成功",
            "data": user_reward
        }
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e)
        )

# ============== 用户故事相关路由 ==============

# 修改 square/routers.py 中的 get_user_stories 函数：

@router.get("/stories", response_model=schemas.PaginatedResponse)
async def get_user_stories(
    approved_only: bool = Query(True, description="只显示审核通过的故事"),
    featured_only: bool = Query(False, description="只显示精选故事"),
    keyword: Optional[str] = Query(None, description="搜索关键词"),
    tags: Optional[str] = Query(None, description="标签筛选，逗号分隔"),
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """获取用户故事列表"""
    try:
        print(f"🔍 开始获取用户故事...")
        
        tag_list = tags.split(",") if tags else None
        print(f"📋 参数: approved_only={approved_only}, featured_only={featured_only}, page={page}, page_size={page_size}")
        
        # 审核隔离：单篇详情限制"未审核故事只有作者可看"，列表也必须一致。
        # approved_only=false 时强制只查当前用户自己的故事，避免绕过审核窥探他人未发布内容。
        effective_user_id = None if approved_only else current_user.id

        # 调用CRUD获取故事列表（返回Pydantic模型列表）
        stories, total = crud.get_user_stories(
            db=db,
            approved_only=approved_only,
            featured_only=featured_only,
            user_id=effective_user_id,
            keyword=keyword,
            tags=tag_list,
            page=page,
            page_size=page_size
        )
        
        print(f"✅ 成功获取 {len(stories)} 个故事，总计 {total} 条")
        
        # 计算总页数
        total_pages = math.ceil(total / page_size) if page_size > 0 else 0
        
        # 调试：打印第一个故事的详细信息
        if stories and len(stories) > 0:
            print(f"📖 第一个故事: ID={stories[0].id}, 标题={stories[0].title}")
        
        # 返回分页响应
        return {
            "items": stories,
            "total": total,
            "page": page,
            "page_size": page_size,
            "total_pages": total_pages
        }
        
    except Exception as e:
        print(f"💥 获取用户故事时出错: {str(e)}")
        import traceback
        traceback.print_exc()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="服务暂时不可用，请稍后重试"
        )
    
@router.get("/stories/{story_id}", response_model=schemas.UserStoryResponse)
async def get_story_detail(
    story_id: int = Path(..., ge=1, description="故事ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取故事详情
    - 根据故事ID获取单个故事的详细信息
    - 会自动增加阅读量
    - 未审核的故事只有作者和管理员可以查看
    """
    # 先取详情但不增加阅读量；权限校验通过后再计数，避免越权请求篡改阅读量
    story = crud.get_user_story(db, story_id, increment_read=False)
    if not story:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="故事不存在"
        )

    # 检查权限（未审核的故事只有作者可以查看）
    if not story.is_approved:
        if story.user_id != current_user.id:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="无权限查看未审核的故事"
            )

    # 有权限才计入阅读量
    db.query(crud.models.UserStory).filter(
        crud.models.UserStory.id == story_id
    ).update(
        {crud.models.UserStory.read_count: crud.models.UserStory.read_count + 1},
        synchronize_session=False,
    )
    db.commit()

    return story

@router.post("/stories", response_model=schemas.UserStoryResponse)
async def create_story(
    story_data: schemas.UserStoryCreate,
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    创建用户故事
    - 需要标题、内容、作者等信息
    - 自动进入审核状态
    """
    # 调用CRUD创建故事（返回Pydantic模型）
    story = crud.create_user_story(db, current_user.id, story_data)
    
    # 通知用户
    crud.create_notification(
        db=db,
        user_id=current_user.id,
        notification_type="system",
        title="故事提交成功",
        content="您的故事已提交，正在审核中",
        related_id=story.id
    )
    
    return story

@router.put("/stories/{story_id}", response_model=schemas.UserStoryResponse)
async def update_story(
    story_data: schemas.UserStoryUpdate,
    story_id: int = Path(..., ge=1, description="故事ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    更新故事（仅作者本人）
    - 修改后重新进入待审核状态
    """
    try:
        return crud.update_user_story(db, current_user.id, story_id, story_data)
    except ValueError as e:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(e))
    except PermissionError as e:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=str(e))
    except Exception:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="服务暂时不可用，请稍后重试"
        )

@router.delete("/stories/{story_id}", response_model=Dict[str, Any])
async def delete_story(
    story_id: int = Path(..., ge=1, description="故事ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """删除故事（仅作者本人，评论一并删除）"""
    try:
        crud.delete_user_story(db, current_user.id, story_id)
        return {"success": True, "message": "故事已删除"}
    except ValueError as e:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(e))
    except PermissionError as e:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=str(e))
    except Exception:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="服务暂时不可用，请稍后重试"
        )

@router.get("/stories/{story_id}/comments", response_model=schemas.PaginatedResponse)
async def get_story_comments(
    story_id: int = Path(..., ge=1, description="故事ID"),
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """获取故事评论（按时间正序）"""
    try:
        items, total = crud.get_story_comments(db, story_id, page, page_size)
        total_pages = math.ceil(total / page_size) if page_size > 0 else 0
        return {
            "items": items,
            "total": total,
            "page": page,
            "page_size": page_size,
            "total_pages": total_pages,
        }
    except Exception:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="服务暂时不可用，请稍后重试"
        )

@router.post("/stories/{story_id}/comments", response_model=schemas.StoryCommentResponse)
async def create_story_comment(
    comment_data: schemas.StoryCommentCreate,
    story_id: int = Path(..., ge=1, description="故事ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """发表故事评论，并通知作者"""
    try:
        return crud.create_story_comment(db, current_user.id, story_id, comment_data.content)
    except ValueError as e:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(e))
    except Exception:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="服务暂时不可用，请稍后重试"
        )

# ============== 通知相关路由 ==============

@router.get("/notifications", response_model=schemas.PaginatedResponse)
async def get_notifications(
    unread_only: bool = Query(False, description="只显示未读通知"),
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取用户通知列表
    - 支持只查看未读通知
    - 返回分页数据
    """
    # 调用CRUD获取通知列表（返回Pydantic模型列表）
    notifications, total = crud.get_user_notifications(
        db=db,
        user_id=current_user.id,
        unread_only=unread_only,
        page=page,
        page_size=page_size
    )
    
    # 计算总页数
    total_pages = math.ceil(total / page_size) if page_size > 0 else 0
    
    return {
        "items": notifications,
        "total": total,
        "page": page,
        "page_size": page_size,
        "total_pages": total_pages
    }

@router.post("/notifications/{notification_id}/read", response_model=Dict[str, Any])
async def mark_notification_read(
    notification_id: int = Path(..., ge=1, description="通知ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    标记通知为已读
    - 只能标记自己的通知
    """
    # 检查通知是否存在
    notification = db.query(crud.models.Notification).filter(
        crud.models.Notification.id == notification_id
    ).first()
    
    if not notification:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="通知不存在"
        )
    
    # 检查权限（只能标记自己的通知）
    if notification.user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="无权限操作此通知"
        )
    
    # 调用CRUD标记已读（返回Pydantic模型）
    updated_notification = crud.mark_notification_read(db, notification_id, current_user.id)
    
    return {
        "success": True,
        "message": "标记为已读",
        "data": updated_notification
    }

# ============== 统计相关路由 ==============

@router.get("/stats/daily", response_model=schemas.DailyStats)
async def get_daily_stats(
    date: Optional[str] = Query(None, description="日期，格式：YYYY-MM-DD"),
    db: Session = Depends(get_db)
):
    """
    获取每日统计
    - 帖子数、评论数、礼物数、新用户数
    - 支持指定日期，默认为今天
    """
    date_obj = None
    if date:
        try:
            date_obj = datetime.strptime(date, "%Y-%m-%d")
        except ValueError:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="日期格式不正确，请使用YYYY-MM-DD格式"
            )
    
    # 调用CRUD获取每日统计（返回Pydantic模型）
    stats = crud.get_daily_stats(db, date_obj)
    return stats

@router.get("/stats/tags/popular", response_model=List[schemas.PopularTagResponse])
async def get_popular_tags(
    limit: int = Query(10, ge=1, le=50, description="返回数量限制"),
    db: Session = Depends(get_db)
):
    """
    获取热门标签
    - 按使用频率排序
    - 支持限制返回数量
    """
    # 调用CRUD获取热门标签（返回Pydantic模型列表）
    tags = crud.get_popular_tags(db, limit)
    return tags

# ============== 用户相关路由 ==============

@router.get("/me", response_model=schemas.UserResponse)
async def get_current_user_info(
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取当前用户信息
    - 用户名、头像、简介
    - 小鱼干数量、等级、经验值
    """
    # 直接从依赖返回用户信息（已经是Pydantic模型）
    return current_user

@router.put("/me/profile", response_model=schemas.UserResponse)
async def update_my_profile(
    profile_data: schemas.SquareUserUpdate,
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    更新当前用户的广场个人资料
    - 支持修改昵称（username）、简介（bio）、头像（avatar）
    """
    try:
        return crud.update_square_user(db, current_user.id, profile_data)
    except ValueError as e:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(e))
    except Exception:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="服务暂时不可用，请稍后重试"
        )

@router.get("/users/{user_id}/stories", response_model=schemas.PaginatedResponse)
async def get_user_authored_stories(
    user_id: int = Path(..., ge=1, description="用户ID"),
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """获取指定用户创作的故事（仅已审核通过的）"""
    try:
        stories, total = crud.get_user_stories(
            db=db,
            approved_only=True,
            user_id=user_id,
            page=page,
            page_size=page_size,
        )
        total_pages = math.ceil(total / page_size) if page_size > 0 else 0
        return {
            "items": stories,
            "total": total,
            "page": page,
            "page_size": page_size,
            "total_pages": total_pages,
        }
    except Exception:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="服务暂时不可用，请稍后重试"
        )

@router.get("/users/{user_id}", response_model=schemas.UserResponse)
async def get_user_info(
    user_id: int = Path(..., ge=1, description="用户ID"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    获取其他用户信息
    - 公开的用户信息
    """
    # 调用CRUD获取用户信息（返回Pydantic模型）
    user = crud.get_square_user(db, user_id)
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="用户不存在"
        )
    return user

# ============== 文件上传相关路由 ==============

@router.post("/upload/image", response_model=schemas.FileUploadResponse)
async def upload_image(
    file: UploadFile = File(..., description="图片文件"),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    上传图片
    - 支持常见的图片格式
    - 限制文件大小5MB
    - 返回文件URL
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
    
    # 在实际项目中，这里应该将图片保存到服务器或云存储
    # 例如：阿里云OSS、腾讯云COS、或本地存储
    # 这里返回模拟URL
    
    # 真实落盘并返回可访问的静态 URL
    import upload_utils
    try:
        filename, url, file_size = upload_utils.save_upload(
            content=content,
            prefix="square",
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

# ============== 搜索相关路由 ==============

@router.get("/search", response_model=Dict[str, Any])
async def search_content(
    keyword: str = Query(..., min_length=1, max_length=100, description="搜索关键词"),
    category: Optional[str] = Query(None, description="分类筛选"),
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user = Depends(get_current_user),
):
    """
    全局搜索
    - 搜索帖子、故事、课程
    - 返回分类搜索结果
    """
    # 搜索帖子
    posts, posts_total = crud.get_posts(
        db=db,
        keyword=keyword,
        category=category,
        page=page,
        page_size=page_size
    )
    
    # 获取用户点赞过的帖子ID列表
    liked_post_ids = get_user_liked_posts(db, current_user.id)
    for post in posts:
        post.is_liked = post.id in liked_post_ids
    
    # 搜索故事
    stories, stories_total = crud.get_user_stories(
        db=db,
        approved_only=True,
        keyword=keyword,
        page=page,
        page_size=page_size
    )
    
    # 搜索课程（这里简化实现）
    courses = []
    if keyword:
        # 在实际项目中应该实现课程搜索
        # 这里返回空列表
        pass
    
    return {
        "success": True,
        "message": "搜索完成",
        "data": {
            "posts": {
                "items": posts,
                "total": posts_total,
                "page": page,
                "page_size": page_size,
                "total_pages": math.ceil(posts_total / page_size) if page_size > 0 else 0
            },
            "stories": {
                "items": stories,
                "total": stories_total,
                "page": page,
                "page_size": page_size,
                "total_pages": math.ceil(stories_total / page_size) if page_size > 0 else 0
            },
            "courses": {
                "items": courses,
                "total": len(courses),
                "page": page,
                "page_size": page_size,
                "total_pages": math.ceil(len(courses) / page_size) if page_size > 0 else 0
            }
        }
    }

# ============== 系统信息路由 ==============

@router.get("/info", response_model=Dict[str, Any])
async def get_square_info(
    db: Session = Depends(get_db)
):
    """
    获取广场系统信息
    - 统计总数、活跃用户等
    """
    try:
        # 统计总数
        total_posts = db.query(crud.models.Post).count()
        total_stories = db.query(crud.models.UserStory).filter(
            crud.models.UserStory.is_approved == True
        ).count()
        total_users = db.query(crud.models.SquareUser).count()
        
        # 统计最近24小时活跃数据
        yesterday = datetime.now() - timedelta(days=1)
        recent_posts = db.query(crud.models.Post).filter(
            crud.models.Post.created_at >= yesterday
        ).count()
        recent_comments = db.query(crud.models.PostComment).filter(
            crud.models.PostComment.created_at >= yesterday
        ).count()
        
        return {
            "success": True,
            "message": "获取系统信息成功",
            "data": {
                "total_posts": total_posts,
                "total_stories": total_stories,
                "total_users": total_users,
                "recent_24h": {
                    "posts": recent_posts,
                    "comments": recent_comments
                },
                "system_status": "正常",
                "last_updated": datetime.now().isoformat()
            }
        }
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="服务暂时不可用，请稍后重试"
        )

# ============== 路由导出 ==============

# 注意：这里不再导出单个函数，而是导出整个router
# 在主应用中通过 include_router 使用