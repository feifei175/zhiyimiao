# D:\auth_backend\friend\init_data.py
import sys
sys.path.append('.')
sys.path.append('..')

from sqlalchemy.orm import Session
from .database import SessionLocal, engine
from .models import Base, FriendUser, Friendship, FriendRequest, Interaction, GardenInvitation, Notification
from datetime import datetime, timedelta
import random

def init_friend_data(db: Session):
    """初始化好友数据"""
    
    try:
        # 先清理所有表（按照依赖关系逆序）
        print("清理现有数据...")
        
        # 定义要清理的表（按照依赖关系逆序）
        tables_to_clear = [
            Notification, GardenInvitation, Interaction, 
            FriendRequest, Friendship
            # 注意：不清理FriendUser表，以保持与现有用户的关联
        ]
        
        for table in tables_to_clear:
            try:
                db.query(table).delete()
                print(f"已清理表: {table.__tablename__}")
            except Exception as e:
                print(f"清理表 {table.__tablename__} 时出错: {e}")
        
        db.commit()
        print("数据清理完成")
        
    except Exception as e:
        db.rollback()
        print(f"清理数据时发生错误: {e}")
        import traceback
        traceback.print_exc()
        raise
    
    # 创建测试用户
    print("创建测试用户...")
    test_users = []
    
    # 创建一些测试用户（模拟从主系统同步过来的用户）
    for i in range(200, 210):  # 从200开始，避免与现有用户冲突
        # 检查是否已存在该auth_user_id的用户
        existing_user = db.query(FriendUser).filter(
            FriendUser.auth_user_id == i
        ).first()
        
        if existing_user:
            # 如果已存在，使用现有用户
            test_users.append(existing_user)
            print(f"使用现有用户: 用户{i} (auth_user_id={i})")
        else:
            # 创建新用户
            user = FriendUser(
                auth_user_id=i,
                username=f"测试用户{i}",
                avatar=f"avatar_{i}.jpg",
                status=f"这是测试用户{i}的签名",
                level=random.randint(1, 20),
                fish_coins=random.randint(50, 500),
                likes_received=random.randint(0, 100),
                last_active=datetime.now() - timedelta(hours=random.randint(0, 48))
            )
            db.add(user)
            test_users.append(user)
            print(f"创建新用户: 测试用户{i} (auth_user_id={i})")
    
    db.commit()
    print(f"总共使用{len(test_users)}个用户")
    
    # 创建好友关系
    print("创建好友关系...")
    friendships_created = 0
    
    # 为每个用户随机创建一些好友关系
    for user in test_users:
        # 随机选择3-5个其他用户作为好友
        possible_friends = [u for u in test_users if u.id != user.id]
        num_friends = random.randint(3, min(5, len(possible_friends)))
        friends = random.sample(possible_friends, num_friends)
        
        for friend in friends:
            # 检查是否已经是好友（双向关系）
            existing_friendship = db.query(Friendship).filter(
                Friendship.user_id == user.id,
                Friendship.friend_id == friend.id
            ).first()
            
            if not existing_friendship:
                # 创建双向好友关系
                friendship1 = Friendship(
                    user_id=user.id,
                    friend_id=friend.id,
                    friendship_level=random.randint(1, 10),
                    friendship_points=random.randint(0, 950),
                    note=f"这是好友{friend.username}的备注",
                    established_at=datetime.now() - timedelta(days=random.randint(1, 30))
                )
                
                friendship2 = Friendship(
                    user_id=friend.id,
                    friend_id=user.id,
                    friendship_level=friendship1.friendship_level,
                    friendship_points=friendship1.friendship_points,
                    note=f"这是好友{user.username}的备注",
                    established_at=friendship1.established_at
                )
                
                db.add_all([friendship1, friendship2])
                friendships_created += 1
                print(f"创建好友关系: {user.username} <-> {friend.username}")
    
    db.commit()
    print(f"创建了{friendships_created}个好友关系")
    
    # 创建好友申请（模拟）
    print("创建好友申请...")
    applications_created = 0
    
    for i in range(5):
        # 随机选择申请人和接收人
        applicant = random.choice(test_users)
        receiver = random.choice([u for u in test_users if u.id != applicant.id])
        
        # 检查是否已经是好友
        existing_friendship = db.query(Friendship).filter(
            Friendship.user_id == applicant.id,
            Friendship.friend_id == receiver.id
        ).first()
        
        if not existing_friendship:
            # 创建好友申请
            application = FriendRequest(
                from_user_id=applicant.id,
                to_user_id=receiver.id,
                message=f"你好，我是{applicant.username}，想和你成为好友！",
                status="pending",
                created_at=datetime.now() - timedelta(hours=random.randint(1, 48))
            )
            
            db.add(application)
            applications_created += 1
            print(f"创建好友申请: {applicant.username} -> {receiver.username}")
    
    db.commit()
    print(f"创建了{applications_created}个好友申请")
    
    # 创建互动记录
    print("创建互动记录...")
    interactions_created = 0
    
    # 获取所有好友关系
    all_friendships = db.query(Friendship).all()
    
    for friendship in all_friendships[:20]:  # 为前20个好友关系创建互动
        # 创建一些点赞记录
        for _ in range(random.randint(1, 5)):
            like = Interaction(
                from_user_id=friendship.user_id,
                to_user_id=friendship.friend_id,
                type="like",
                subtype=random.choice(["normal", "super"]),
                friendship_points=10,
                created_at=datetime.now() - timedelta(days=random.randint(0, 7))
            )
            db.add(like)
            interactions_created += 1
        
        # 创建一些猫咪互动记录
        for _ in range(random.randint(0, 3)):
            cat_interaction = Interaction(
                from_user_id=friendship.user_id,
                to_user_id=friendship.friend_id,
                type="cat_interaction",
                subtype=random.choice(["play", "feed", "groom"]),
                friendship_points=random.choice([15, 20, 25]),
                created_at=datetime.now() - timedelta(days=random.randint(0, 14))
            )
            db.add(cat_interaction)
            interactions_created += 1
    
    db.commit()
    print(f"创建了{interactions_created}个互动记录")
    
    # 创建通知
    print("创建通知...")
    notifications_created = 0
    
    for user in test_users[:5]:  # 为前5个用户创建通知
        # 点赞通知
        like_notification = Notification(
            user_id=user.id,
            type="like_received",
            title="收到点赞",
            content=f"有人给你点了个赞",
            related_id=user.id,
            is_read=random.choice([True, False]),
            created_at=datetime.now() - timedelta(hours=random.randint(1, 24))
        )
        db.add(like_notification)
        notifications_created += 1
        
        # 好友申请通知
        friend_request_notification = Notification(
            user_id=user.id,
            type="friend_request",
            title="收到好友申请",
            content=f"有人想加你为好友",
            related_id=user.id,
            is_read=random.choice([True, False]),
            created_at=datetime.now() - timedelta(hours=random.randint(1, 48))
        )
        db.add(friend_request_notification)
        notifications_created += 1
    
    db.commit()
    print(f"创建了{notifications_created}个通知")
    
    print("✅ 好友数据初始化完成！")
    print(f"✅ 创建了 {len(test_users)} 个用户")
    print(f"✅ 创建了 {friendships_created} 个好友关系")
    print(f"✅ 创建了 {applications_created} 个好友申请")
    print(f"✅ 创建了 {interactions_created} 个互动记录")
    print(f"✅ 创建了 {notifications_created} 个通知")

def main():
    """主函数"""
    try:
        # 创建所有表
        Base.metadata.create_all(bind=engine)
        print("数据库表创建完成")
        
        # 初始化数据
        db = SessionLocal()
        try:
            init_friend_data(db)
            print("🎉 好友数据初始化成功！")
        except Exception as e:
            print(f"初始化失败: {e}")
            db.rollback()
            import traceback
            traceback.print_exc()
            raise
        finally:
            db.close()
            
    except Exception as e:
        print(f"程序执行失败: {e}")
        import traceback
        traceback.print_exc()

if __name__ == "__main__":
    main()