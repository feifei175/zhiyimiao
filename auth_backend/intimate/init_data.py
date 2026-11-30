# D:\auth_backend\intimate\init_data.py
import sys
sys.path.append('.')
sys.path.append('..')

from sqlalchemy.orm import Session
from .database import SessionLocal, engine
from .models import Base, IntimateUser, Cat, DiaryEntry, MoodRecord
from datetime import datetime, timedelta
import random

def init_intimate_data(db: Session):
    """初始化亲密模块数据"""
    
    try:
        # 清理现有数据（按依赖关系逆序）
        print("清理现有数据...")
        
        tables_to_clear = [MoodRecord, DiaryEntry, Cat, IntimateUser]
        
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
    
    # 创建示例用户（关联到主系统的auth_user_id）
    print("创建示例数据...")
    
    # 创建亲密用户和猫咪
    test_users = []
    cat_names = ["小白", "小黑", "小花", "小橘", "奶糖", "布丁", "奶茶", "咖啡", "雪球", "棉花糖"]
    cat_nicknames = ["宝宝", "宝贝", "崽崽", "咪咪", "主子", "小可爱", "毛球", "小淘气"]
    
    # 创建3个示例用户
    for i in range(1000, 1003):  # auth_user_id 从1000开始
        # 创建用户
        user = IntimateUser(
            auth_user_id=i,
            username=f"亲密用户{i}",
            intimacy_level=random.randint(50, 80),
            diary_count=random.randint(3, 10),
            mood_record_count=random.randint(5, 20),
            last_diary_date=datetime.now() - timedelta(days=random.randint(0, 3))
        )
        db.add(user)
        db.flush()  # 获取ID
        
        # 创建猫咪
        cat = Cat(
            user_id=user.id,
            name=random.choice(cat_names),
            nickname=random.choice(cat_nicknames),
            intimacy_level=user.intimacy_level,
            last_interaction=datetime.now() - timedelta(hours=random.randint(1, 24))
        )
        db.add(cat)
        
        test_users.append({
            'user': user,
            'cat': cat
        })
    
    db.commit()
    print(f"创建了{len(test_users)}个亲密用户和猫咪")
    
    # 创建示例日记
    print("创建示例日记...")
    moods = ['开心', '幸福', '平静', '期待', '感动', '放松', '兴奋', '感恩']
    diary_titles = [
        '和小猫的美好时光',
        '第一次遇见',
        '温暖的陪伴',
        '暖心的一天',
        '雨中的温暖',
        '阳光下的猫咪',
        '深夜的对话',
        '早晨的惊喜',
        '周末的慵懒',
        '小小的幸福'
    ]
    
    diary_contents = [
        '今天和小猫一起晒太阳，它在我腿上睡着了，呼噜声很暖心。',
        '第一次见到我的小猫，它躲在角落里，眼神里充满好奇。',
        '小猫静静地陪着我工作，偶尔抬头看我一眼。',
        '不开心的时候，小猫好像能感觉到，会主动过来蹭我。',
        '下雨天在家和小猫玩耍，时间过得特别快。',
        '小猫学会了新技能，会握手了，真是太聪明了！',
        '给小猫买了新玩具，它玩得特别开心。',
        '小猫今天特别粘人，一直跟着我走来走去。',
        '记录和小猫的点点滴滴，都是珍贵的回忆。',
        '小猫今天表现特别好，奖励了小鱼干。'
    ]
    
    cat_reactions = [
        '小猫听到你的心声，轻轻蹭了蹭你的手~',
        '猫咪竖起耳朵，认真地倾听着你的话语~',
        '小猫摇摇尾巴，似乎在回应你的心情~',
        '猫咪依偎在你身边，给你温暖的陪伴~',
        '小猫眨眨眼睛，好像听懂了你的故事~',
        '小猫开心地围着你转圈圈~',
        '小猫幸福地发出呼噜声~',
        '猫咪温柔地注视着你~',
    ]
    
    diaries_created = 0
    for user_data in test_users:
        user = user_data['user']
        
        # 为每个用户创建3-8篇日记
        num_diaries = random.randint(3, 8)
        for i in range(num_diaries):
            diary_date = datetime.now() - timedelta(days=random.randint(0, 30))
            
            diary = DiaryEntry(
                user_id=user.id,
                date=diary_date,
                title=random.choice(diary_titles),
                content=random.choice(diary_contents),
                images=[f"assets/cat_{random.randint(1,5)}.png"] if random.random() > 0.7 else [],
                mood=random.choice(moods),
                intimacy_points=random.randint(8, 15),
                cat_reaction=random.choice(cat_reactions)
            )
            db.add(diary)
            diaries_created += 1
    
    db.commit()
    print(f"创建了{diaries_created}篇示例日记")
    
    # 创建示例心情记录
    print("创建示例心情记录...")
    mood_notes = [
        '今天工作很顺利',
        '周末休息得很好',
        '和小猫玩得很开心',
        '天气不错心情好',
        '读了一本好书',
        '见了老朋友',
        '完成了健身目标',
        '吃了喜欢的食物',
        '看了好看的电影',
        '和家人视频通话'
    ]
    
    moods_created = 0
    for user_data in test_users:
        user = user_data['user']
        
        # 为每个用户创建5-15条心情记录
        num_moods = random.randint(5, 15)
        for i in range(num_moods):
            mood_date = datetime.now() - timedelta(days=random.randint(0, 60))
            
            mood_record = MoodRecord(
                user_id=user.id,
                date=mood_date,
                mood=random.choice(moods),
                note=random.choice(mood_notes),
                score=random.randint(2, 5)
            )
            db.add(mood_record)
            moods_created += 1
    
    db.commit()
    print(f"创建了{moods_created}条示例心情记录")
    
    print("✅ 亲密模块数据初始化完成！")
    print(f"✅ 创建了 {len(test_users)} 个亲密用户和猫咪")
    print(f"✅ 创建了 {diaries_created} 篇示例日记")
    print(f"✅ 创建了 {moods_created} 条示例心情记录")

def main():
    """主函数"""
    try:
        # 创建所有表
        Base.metadata.create_all(bind=engine)
        print("数据库表创建完成")
        
        # 初始化数据
        db = SessionLocal()
        try:
            init_intimate_data(db)
            print("🎉 亲密模块数据初始化成功！")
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