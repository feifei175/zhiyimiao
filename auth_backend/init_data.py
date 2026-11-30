# init_data.py - 用于初始化猫咪选项数据
import sys
sys.path.append('.')

from sqlalchemy.orm import Session
from database import SessionLocal, engine
from models import Base, LevelReward

def init_level_rewards(db: Session):
    """初始化等级奖励"""
    
    # 清除现有数据
    try:
        db.query(LevelReward).delete()
        db.commit()
    except Exception as e:
        print(f"清除现有数据时出错: {e}")
        db.rollback()
        raise
    
    # 等级奖励数据
    rewards = [
        (1, "title", "萌新", "新手称号", ""),
        (2, "feature", "解锁杏仁眼", "解锁新的眼睛样式", ""),
        (3, "feature", "解锁撇嘴表情", "解锁新的嘴巴样式", ""),
        (4, "feature", "解锁折耳", "解锁新的耳朵样式", ""),
        (5, "title", "达人", "达人称号", ""),
        (6, "feature", "解锁卷尾", "解锁新的尾巴样式", ""),
        (7, "feature", "解锁草帽", "解锁新的帽子", ""),
        (8, "feature", "解锁运动鞋", "解锁新的鞋子", ""),
        (9, "feature", "解锁T恤", "解锁新的衣服", ""),
        (10, "title", "大佬", "大佬称号", ""),
    ]
    
    for level, reward_type, reward_value, description, icon_url in rewards:
        db.add(LevelReward(
            level=level,
            reward_type=reward_type,
            reward_value=reward_value,
            description=description,
            icon_url=icon_url
        ))
    
    db.commit()
    print("等级奖励初始化完成")

def main():
    """主函数"""
    # 创建所有表
    Base.metadata.create_all(bind=engine)
    
    # 初始化数据
    db = SessionLocal()
    try:
        init_level_rewards(db)
        print("所有数据初始化完成！")
    except Exception as e:
        print(f"初始化失败: {e}")
        db.rollback()
    finally:
        db.close()

if __name__ == "__main__":
    main()