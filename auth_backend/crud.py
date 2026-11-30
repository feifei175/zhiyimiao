from sqlalchemy.orm import Session
from sqlalchemy import or_, and_, desc, func
from sqlalchemy.orm.attributes import flag_modified
from models import User, Token, UserProfile, VisitorRecord, LevelReward
from schemas import UserCreate
from security import verify_password, get_password_hash, needs_rehash
from datetime import datetime, timedelta
import secrets
import hashlib
import json

# 密码哈希实现已迁移至 security.py：bcrypt + 历史 SHA256 平滑升级
# 以下重导出保持 main.py 通过 crud.* 调用的兼容写法
from security import needs_rehash  # noqa: F401

# ============== 用户相关操作 ==============

def get_user_by_phone(db: Session, phone: str):
    return db.query(User).filter(User.phone == phone).first()

def create_user(db: Session, user: UserCreate):
    hashed_password = get_password_hash(user.password)
    db_user = User(
        phone=user.phone,
        username=user.username or user.phone,
        hashed_password=hashed_password
    )
    db.add(db_user)
    db.commit()
    db.refresh(db_user)
    return db_user

def authenticate_user(db: Session, phone: str, password: str):
    user = get_user_by_phone(db, phone)
    if not user:
        return False
    if not verify_password(password, user.hashed_password):
        return False
    return user

# ============== Token相关操作 ==============

def create_access_token(db: Session, user_id: int, expires_days: int = 7):
    """签发 token，默认 7 天。"""
    token = secrets.token_urlsafe(32)
    expires_at = datetime.utcnow() + timedelta(days=expires_days)
    
    db_token = Token(
        user_id=user_id,
        token=token,
        expires_at=expires_at
    )
    db.add(db_token)
    db.commit()
    db.refresh(db_token)
    return token

def verify_token(db: Session, token: str):
    """验证token并返回用户ID"""
    try:
        # print(f"🔐 验证Token: {token[:20]}...")  # 调试时打开
        
        # 查询Token表
        token_record = db.query(Token).filter(
            Token.token == token,
            Token.expires_at > datetime.utcnow()  # 确保未过期
        ).first()
        
        if token_record:
            # print(f"✅ Token有效，用户ID: {token_record.user_id}")
            return token_record.user_id
        else:
            # print("❌ Token无效或已过期")
            return None
            
    except Exception as e:
        print(f"💥 验证Token时发生错误: {e}")
        return None

def upgrade_password_hash(db: Session, user_id: int, plain_password: str):
    """登录成功后把历史 SHA256 密码升级为 bcrypt（无感迁移）。"""
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        return False
    user.hashed_password = get_password_hash(plain_password)
    db.commit()
    return True


def get_user_by_id(db: Session, user_id: int):
    """根据ID获取用户"""
    return db.query(User).filter(User.id == user_id).first()

def get_user_by_token(db: Session, token: str):
    """根据token获取用户对象"""
    user_id = verify_token(db, token)
    if user_id:
        return get_user_by_id(db, user_id)
    return None

def delete_token(db: Session, token: str):
    """删除token（用于退出登录）"""
    token_record = db.query(Token).filter(Token.token == token).first()
    if token_record:
        db.delete(token_record)
        db.commit()
        return True
    return False

# ============== 个性设置相关操作 ==============

def get_user_profile(db: Session, user_id: int):
    """获取用户个人资料"""
    return db.query(UserProfile).filter(UserProfile.user_id == user_id).first()

def create_user_profile(db: Session, user_id: int):
    """创建用户个人资料"""
    profile = UserProfile(user_id=user_id)
    db.add(profile)
    db.commit()
    db.refresh(profile)
    return profile

def update_user_profile(db: Session, user_id: int, profile_data: dict):
    """更新用户个人资料"""
    profile = get_user_profile(db, user_id)
    if not profile:
        profile = create_user_profile(db, user_id)
    
    # 更新字段
    for key, value in profile_data.items():
        if hasattr(profile, key):
            setattr(profile, key, value)
    
    profile.updated_at = datetime.utcnow()
    db.commit()
    db.refresh(profile)
    return profile


def add_visitor_record(db: Session, visited_user_id: int, visitor_id: int):
    """添加访客记录"""
    # 检查今天是否已经访问过
    today = datetime.utcnow().date()
    existing = db.query(VisitorRecord).filter(
        VisitorRecord.visited_user_id == visited_user_id,
        VisitorRecord.visitor_id == visitor_id,
        func.date(VisitorRecord.visit_time) == today
    ).first()
    
    if existing:
        # 更新访问时长
        existing.duration += 60  # 假设每次访问增加60秒
        existing.is_new = False
        db.commit()
        db.refresh(existing)
        return existing
    
    # 创建新的访问记录
    record = VisitorRecord(
        visited_user_id=visited_user_id,
        visitor_id=visitor_id,
        visit_time=datetime.utcnow(),
        duration=60,
        is_new=True
    )
    
    db.add(record)
    db.commit()
    db.refresh(record)
    return record

def get_recent_visitors(db: Session, user_id: int, limit: int = 10):
    """获取最近访客"""
    return db.query(VisitorRecord).filter(
        VisitorRecord.visited_user_id == user_id
    ).order_by(desc(VisitorRecord.visit_time)).limit(limit).all()

def get_today_visitors_count(db: Session, user_id: int):
    """获取今日访客数量"""
    today = datetime.utcnow().date()
    return db.query(VisitorRecord).filter(
        VisitorRecord.visited_user_id == user_id,
        func.date(VisitorRecord.visit_time) == today
    ).count()


def get_today_new_visitors_count(db: Session, user_id: int):
    """获取今日新访客数量（仅当天首次来访 is_new=True）"""
    today = datetime.utcnow().date()
    return db.query(VisitorRecord).filter(
        VisitorRecord.visited_user_id == user_id,
        func.date(VisitorRecord.visit_time) == today,
        VisitorRecord.is_new == True
    ).count()


def get_level_rewards(db: Session, level: int = None):
    """获取等级奖励"""
    query = db.query(LevelReward)
    if level:
        query = query.filter(LevelReward.level == level)
    return query.order_by(LevelReward.level).all()

def increase_user_experience(db: Session, user_id: int, experience: int):
    """增加用户经验值"""
    profile = get_user_profile(db, user_id)
    if not profile:
        profile = create_user_profile(db, user_id)
    
    profile.experience += experience
    
    # 检查是否升级
    old_level = profile.level
    new_level = profile.experience // 100  # 假设每100经验升一级
    profile.level = max(1, min(new_level, 50))  # 限制1-50级
    
    db.commit()
    db.refresh(profile)
    
    # 返回是否升级
    upgraded = old_level < profile.level
    return profile, upgraded

def get_user_titles(db: Session):
    """获取所有称号（示例）"""
    # 这里可以是从数据库获取，或者固定列表
    return ["萌新", "达人", "大佬", "VIP", "管理员"]


