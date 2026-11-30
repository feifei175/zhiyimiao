from sqlalchemy import Column, Integer, String, Boolean, DateTime, ForeignKey, Text, Float, Enum, UniqueConstraint
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from .database import Base
import enum
from datetime import datetime

# 枚举定义
class PostCategory(str, enum.Enum):
    ALL = "全部"
    ANXIETY = "焦虑陪伴"
    DEPRESSION = "抑郁陪伴"
    GROWTH = "成长故事"
    GRATITUDE = "感恩日记"
    MEDITATION = "冥想分享"

class LessonCategory(str, enum.Enum):
    ANXIETY_MANAGEMENT = "焦虑管理"
    EMOTION_REGULATION = "情绪调节"
    MINDFULNESS = "正念练习"
    SELF_CARE = "自我关爱"
    SOCIAL_SKILLS = "社交技巧"

class CourseDifficulty(str, enum.Enum):
    BEGINNER = "初级"
    INTERMEDIATE = "中级"
    ADVANCED = "高级"

class RewardRarity(str, enum.Enum):
    COMMON = "普通"
    RARE = "稀有"
    EPIC = "史诗"
    LEGENDARY = "传说"

# 用户表（关联到主认证系统）
class SquareUser(Base):
    __tablename__ = "square_users"
    
    id = Column(Integer, primary_key=True, index=True)
    auth_user_id = Column(Integer, unique=True, index=True, nullable=False)  # 关联主认证系统的用户ID
    username = Column(String(50))
    avatar = Column(String(200))
    bio = Column(String(500))
    fish_coins = Column(Integer, default=100)  # 小鱼干数量，新用户送100
    level = Column(Integer, default=1)
    experience = Column(Integer, default=0)
    created_at = Column(DateTime, server_default=func.now())
    updated_at = Column(DateTime, onupdate=func.now())

# 共鸣广场 - 帖子表
class Post(Base):
    __tablename__ = "posts"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("square_users.id"))
    category = Column(Enum(PostCategory), default=PostCategory.ALL)
    title = Column(String(200), nullable=False)
    content = Column(Text, nullable=False)
    image_url = Column(String(500))
    tags = Column(JSONB, default=[])  # 标签列表
    likes = Column(Integer, default=0)
    comments = Column(Integer, default=0)
    gifts = Column(Integer, default=0)
    rating = Column(Float, default=3.0)
    is_featured = Column(Boolean, default=False)
    is_approved = Column(Boolean, default=True)
    view_count = Column(Integer, default=0)
    created_at = Column(DateTime, server_default=func.now())
    updated_at = Column(DateTime, onupdate=func.now())
    
    # 关系
    user = relationship("SquareUser", backref="posts")

# 帖子点赞表
class PostLike(Base):
    __tablename__ = "post_likes"
    
    id = Column(Integer, primary_key=True, index=True)
    post_id = Column(Integer, ForeignKey("posts.id"))
    user_id = Column(Integer, ForeignKey("square_users.id"))
    created_at = Column(DateTime, server_default=func.now())
    
    # 添加复合唯一约束，防止重复点赞
    __table_args__ = (
        UniqueConstraint('post_id', 'user_id', name='uq_post_like'),
    )

# 帖子评论表
class PostComment(Base):
    __tablename__ = "post_comments"
    
    id = Column(Integer, primary_key=True, index=True)
    post_id = Column(Integer, ForeignKey("posts.id"))
    user_id = Column(Integer, ForeignKey("square_users.id"))
    content = Column(Text, nullable=False)
    likes = Column(Integer, default=0)
    created_at = Column(DateTime, server_default=func.now())
    
    # 关系
    user = relationship("SquareUser")

# 礼物表
class Gift(Base):
    __tablename__ = "gifts"
    
    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(50), nullable=False)
    icon = Column(String(10))  # emoji或图标
    price = Column(Integer, default=0)  # 小鱼干价格
    description = Column(String(200))
    is_active = Column(Boolean, default=True)

# 礼物记录表
class GiftRecord(Base):
    __tablename__ = "gift_records"
    
    id = Column(Integer, primary_key=True, index=True)
    gift_id = Column(Integer, ForeignKey("gifts.id"))
    from_user_id = Column(Integer, ForeignKey("square_users.id"))
    to_user_id = Column(Integer, ForeignKey("square_users.id"))
    post_id = Column(Integer, ForeignKey("posts.id"), nullable=True)
    message = Column(String(500))
    created_at = Column(DateTime, server_default=func.now())

# 碎片胶囊 - 30秒课堂表
class QuickLesson(Base):
    __tablename__ = "quick_lessons"
    
    id = Column(Integer, primary_key=True, index=True)
    title = Column(String(100), nullable=False)
    content = Column(Text, nullable=False)
    duration = Column(String(20), default="30秒")
    category = Column(String(50), nullable=False)
    difficulty = Column(String(20), default="简单")
    image_url = Column(String(500))
    is_featured = Column(Boolean, default=False)
    created_by = Column(Integer, ForeignKey("square_users.id"), nullable=True)
    is_approved = Column(Boolean, default=True)
    created_at = Column(DateTime, server_default=func.now())

# 学习记录表
class LessonRecord(Base):
    __tablename__ = "lesson_records"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("square_users.id"))
    lesson_id = Column(Integer, ForeignKey("quick_lessons.id"))
    completed = Column(Boolean, default=False)
    duration = Column(Integer)  # 实际学习时长(秒)
    created_at = Column(DateTime, server_default=func.now())

# 情绪词卡表
class EmotionCard(Base):
    __tablename__ = "emotion_cards"
    
    id = Column(Integer, primary_key=True, index=True)
    emotion = Column(String(50), nullable=False)
    description = Column(String(200))
    color = Column(String(20), default="#FF6B6B")
    tips = Column(JSONB, default=[])  # 建议列表
    icon = Column(String(10))  # emoji
    created_at = Column(DateTime, server_default=func.now())

# 喵鸡汤表
class CatInspiration(Base):
    __tablename__ = "cat_inspirations"
    
    id = Column(Integer, primary_key=True, index=True)
    quote = Column(Text, nullable=False)
    author = Column(String(50), default="智慧老猫")
    category = Column(String(50))
    likes = Column(Integer, default=0)
    is_featured = Column(Boolean, default=False)
    created_at = Column(DateTime, server_default=func.now())

# 收藏表
class Favorite(Base):
    __tablename__ = "favorites"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("square_users.id"))
    item_type = Column(String(50))  # 'lesson', 'inspiration', 'post', 'story'
    item_id = Column(Integer)
    created_at = Column(DateTime, server_default=func.now())

    # 防并发重复收藏：与 PostLike 一样加复合唯一约束
    __table_args__ = (
        UniqueConstraint('user_id', 'item_type', 'item_id', name='uq_favorite'),
    )

# 成长花园 - 课程系列表
class CourseSeries(Base):
    __tablename__ = "course_series"
    
    id = Column(Integer, primary_key=True, index=True)
    title = Column(String(100), nullable=False)
    description = Column(String(500))
    color = Column(String(20), default="#4A69C0")
    total_courses = Column(Integer, default=0)
    completed_courses = Column(Integer, default=0)
    progress = Column(Float, default=0.0)
    is_featured = Column(Boolean, default=False)
    order_index = Column(Integer, default=0)
    created_at = Column(DateTime, server_default=func.now())

# 课程表
class Course(Base):
    __tablename__ = "courses"
    
    id = Column(Integer, primary_key=True, index=True)
    series_id = Column(Integer, ForeignKey("course_series.id"))
    title = Column(String(100), nullable=False)
    description = Column(String(500))
    content = Column(Text)
    duration = Column(String(20))  # "25分钟"
    difficulty = Column(String(20), default="初级")
    reward = Column(String(200))  # 奖励描述
    reward_item = Column(String(100))  # 奖励物品名称
    unlock_level = Column(Integer, default=1)
    order_index = Column(Integer, default=0)
    created_at = Column(DateTime, server_default=func.now())

# 用户课程进度表
class CourseProgress(Base):
    __tablename__ = "course_progress"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("square_users.id"))
    course_id = Column(Integer, ForeignKey("courses.id"))
    started_at = Column(DateTime, server_default=func.now())
    completed_at = Column(DateTime, nullable=True)
    progress = Column(Float, default=0.0)  # 0-100
    quiz_score = Column(Float, nullable=True)
    is_completed = Column(Boolean, default=False)

# 奖励物品表
class RewardItem(Base):
    __tablename__ = "reward_items"
    
    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(100), nullable=False)
    description = Column(String(500))
    type = Column(String(50))  # '服装', '徽章', '宠物皮肤', '家园装饰', '家具'
    rarity = Column(String(20), default="普通")
    image_url = Column(String(500))
    icon = Column(String(10))  # emoji
    unlock_condition = Column(String(200))
    unlock_level = Column(Integer, default=1)
    is_limited = Column(Boolean, default=False)
    available_until = Column(DateTime, nullable=True)
    created_at = Column(DateTime, server_default=func.now())

# 用户奖励表
class UserReward(Base):
    __tablename__ = "user_rewards"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("square_users.id"))
    reward_id = Column(Integer, ForeignKey("reward_items.id"))
    unlocked_at = Column(DateTime, server_default=func.now())
    is_equipped = Column(Boolean, default=False)

# 用户统计表
class UserStats(Base):
    __tablename__ = "user_stats"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("square_users.id"), unique=True)
    total_study_time = Column(Integer, default=0)  # 分钟
    courses_completed = Column(Integer, default=0)
    current_streak = Column(Integer, default=0)  # 连续学习天数
    total_rewards = Column(Integer, default=0)
    weekly_goal = Column(Integer, default=5)
    weekly_progress = Column(Integer, default=0)
    last_study_date = Column(DateTime, nullable=True)
    updated_at = Column(DateTime, onupdate=func.now())

# 用户故事表
class UserStory(Base):
    __tablename__ = "user_stories"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("square_users.id"))
    title = Column(String(200), nullable=False)
    content = Column(Text, nullable=False)
    excerpt = Column(String(500))    
    tags = Column(JSONB, default=[])
    read_count = Column(Integer, default=0)
    gift_count = Column(Integer, default=0)
    is_approved = Column(Boolean, default=False)
    is_featured = Column(Boolean, default=False)
    status = Column(String(20), default="pending")  # pending, approved, rejected
    submitted_at = Column(DateTime, server_default=func.now())
    published_at = Column(DateTime, nullable=True)
    updated_at = Column(DateTime, onupdate=func.now())
    
    # 关系
    user = relationship("SquareUser", backref="stories")

# 故事评论表
class StoryComment(Base):
    __tablename__ = "story_comments"

    id = Column(Integer, primary_key=True, index=True)
    story_id = Column(Integer, ForeignKey("user_stories.id"), index=True)
    user_id = Column(Integer, ForeignKey("square_users.id"))
    content = Column(Text, nullable=False)
    created_at = Column(DateTime, server_default=func.now())

    # 关系
    user = relationship("SquareUser")

# 系统通知表
class Notification(Base):
    __tablename__ = "notifications"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("square_users.id"))
    type = Column(String(50))  # 'like', 'comment', 'gift', 'level_up', 'reward'
    title = Column(String(200))
    content = Column(String(500))
    related_id = Column(Integer, nullable=True)  # 关联的帖子/故事ID
    is_read = Column(Boolean, default=False)
    created_at = Column(DateTime, server_default=func.now())