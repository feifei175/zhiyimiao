# D:\auth_backend\friend\models.py
from sqlalchemy import Column, Integer, String, Boolean, DateTime, ForeignKey, Text, Float, Enum, UniqueConstraint
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from .database import Base
import enum
from datetime import datetime

# 枚举定义
class FriendRequestStatus(str, enum.Enum):
    PENDING = "pending"
    ACCEPTED = "accepted"
    REJECTED = "rejected"

class InteractionType(str, enum.Enum):
    LIKE = "like"
    CAT_INTERACTION = "cat_interaction"
    MESSAGE = "message"
    GIFT = "gift"

class GardenInvitationStatus(str, enum.Enum):
    PENDING = "pending"
    ACCEPTED = "accepted"
    REJECTED = "rejected"

# 好友用户表（关联到主认证系统）
class FriendUser(Base):
    __tablename__ = "friend_users"
    
    id = Column(Integer, primary_key=True, index=True)
    auth_user_id = Column(Integer, unique=True, index=True, nullable=False)  # 关联主认证系统的用户ID
    username = Column(String(50), nullable=False)
    avatar = Column(String(200))
    status = Column(String(200), default="今天心情很好~")
    level = Column(Integer, default=1)
    fish_coins = Column(Integer, default=100)  # 小鱼干数量
    likes_received = Column(Integer, default=0)  # 收到的点赞数
    last_active = Column(DateTime, server_default=func.now(), onupdate=func.now())  # 最后活跃时间
    created_at = Column(DateTime, server_default=func.now())
    
    # 关系
    friendships = relationship("Friendship", back_populates="user", foreign_keys="Friendship.user_id")
    friend_of = relationship("Friendship", back_populates="friend", foreign_keys="Friendship.friend_id")
    sent_requests = relationship("FriendRequest", back_populates="from_user", foreign_keys="FriendRequest.from_user_id")
    received_requests = relationship("FriendRequest", back_populates="to_user", foreign_keys="FriendRequest.to_user_id")
    sent_interactions = relationship("Interaction", back_populates="from_user", foreign_keys="Interaction.from_user_id")
    received_interactions = relationship("Interaction", back_populates="to_user", foreign_keys="Interaction.to_user_id")
    notifications = relationship("Notification", back_populates="user")

# 好友关系表
class Friendship(Base):
    __tablename__ = "friendships"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("friend_users.id"), nullable=False)
    friend_id = Column(Integer, ForeignKey("friend_users.id"), nullable=False)
    friendship_level = Column(Integer, default=1)  # 亲密度等级
    friendship_points = Column(Integer, default=0)  # 亲密度点数
    note = Column(String(200))  # 好友备注
    established_at = Column(DateTime, server_default=func.now())
    updated_at = Column(DateTime, onupdate=func.now())
    
    # 添加复合唯一约束，防止重复的好友关系
    __table_args__ = (
        UniqueConstraint('user_id', 'friend_id', name='uq_friendship'),
    )
    
    # 关系
    user = relationship("FriendUser", back_populates="friendships", foreign_keys=[user_id])
    friend = relationship("FriendUser", back_populates="friend_of", foreign_keys=[friend_id])

# 好友申请表
class FriendRequest(Base):
    __tablename__ = "friend_requests"
    
    id = Column(Integer, primary_key=True, index=True)
    from_user_id = Column(Integer, ForeignKey("friend_users.id"), nullable=False)
    to_user_id = Column(Integer, ForeignKey("friend_users.id"), nullable=False)
    message = Column(String(500), default="")  # 申请消息
    status = Column(Enum(FriendRequestStatus), default=FriendRequestStatus.PENDING)  # 申请状态
    created_at = Column(DateTime, server_default=func.now())
    processed_at = Column(DateTime)  # 处理时间
    
    # 关系
    from_user = relationship("FriendUser", back_populates="sent_requests", foreign_keys=[from_user_id])
    to_user = relationship("FriendUser", back_populates="received_requests", foreign_keys=[to_user_id])

# 互动记录表
class Interaction(Base):
    __tablename__ = "interactions"
    
    id = Column(Integer, primary_key=True, index=True)
    from_user_id = Column(Integer, ForeignKey("friend_users.id"), nullable=False)
    to_user_id = Column(Integer, ForeignKey("friend_users.id"), nullable=False)
    type = Column(Enum(InteractionType), nullable=False)  # 互动类型
    subtype = Column(String(50))  # 子类型（如like的类型，cat_interaction的类型）
    friendship_points = Column(Integer, default=0)  # 获得的亲密度点数
    created_at = Column(DateTime, server_default=func.now())
    
    # 关系
    from_user = relationship("FriendUser", back_populates="sent_interactions", foreign_keys=[from_user_id])
    to_user = relationship("FriendUser", back_populates="received_interactions", foreign_keys=[to_user_id])

# 花园邀请表
class GardenInvitation(Base):
    __tablename__ = "garden_invitations"
    
    id = Column(Integer, primary_key=True, index=True)
    from_user_id = Column(Integer, ForeignKey("friend_users.id"), nullable=False)
    to_user_id = Column(Integer, ForeignKey("friend_users.id"), nullable=False)
    status = Column(Enum(GardenInvitationStatus), default=GardenInvitationStatus.PENDING)
    created_at = Column(DateTime, server_default=func.now())
    responded_at = Column(DateTime)  # 回应时间
    
    # 关系
    from_user = relationship("FriendUser", foreign_keys=[from_user_id])
    to_user = relationship("FriendUser", foreign_keys=[to_user_id])

# 好友私信表
class DirectMessage(Base):
    __tablename__ = "direct_messages"

    id = Column(Integer, primary_key=True, index=True)
    from_user_id = Column(Integer, ForeignKey("friend_users.id"), nullable=False, index=True)
    to_user_id = Column(Integer, ForeignKey("friend_users.id"), nullable=False, index=True)
    content = Column(Text, nullable=False)
    is_read = Column(Boolean, default=False)
    created_at = Column(DateTime, server_default=func.now())

    from_user = relationship("FriendUser", foreign_keys=[from_user_id])
    to_user = relationship("FriendUser", foreign_keys=[to_user_id])


# 通知表
class Notification(Base):
    __tablename__ = "friend_notifications"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("friend_users.id"), nullable=False)
    type = Column(String(50), nullable=False)  # 通知类型：friend_request, like, cat_interaction等
    title = Column(String(200))
    content = Column(String(500))
    related_id = Column(Integer, nullable=True)  # 关联的ID
    is_read = Column(Boolean, default=False)
    created_at = Column(DateTime, server_default=func.now())
    
    # 关系
    user = relationship("FriendUser", back_populates="notifications")