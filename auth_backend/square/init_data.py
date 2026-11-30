# D:\auth_backend\square\init_data.py
import sys
sys.path.append('.')
sys.path.append('..')

from sqlalchemy.orm import Session
from .database import SessionLocal, engine
from .models import Base, SquareUser, Post, QuickLesson, EmotionCard, CatInspiration, Gift, CourseSeries, Course, RewardItem, PostLike, PostComment, LessonRecord, Favorite, CourseProgress, UserReward, UserStats, UserStory, Notification
from datetime import datetime, timedelta
import random

def init_square_data(db: Session):
    """初始化广场数据"""
    
    try:
        # 先清理所有表（按照依赖关系逆序）
        print("清理现有数据...")
        
        # 注意：先清理有外键关系的表
        # 根据您的models.py，需要先导入GiftRecord
        try:
            from .models import GiftRecord
        except ImportError:
            print("⚠️ GiftRecord模型不存在，跳过清理相关表")
            GiftRecord = None
        
        # 定义要清理的表（按照依赖关系逆序）
        tables_to_clear = []
        
        # 如果存在GiftRecord就添加
        if GiftRecord:
            tables_to_clear.append(GiftRecord)
        
        # 添加其他表
        other_tables = [
            Notification, UserStory, UserReward, UserStats, CourseProgress,
            Favorite, LessonRecord, PostComment, PostLike,
        ]
        
        tables_to_clear.extend(other_tables)
        
        # 检查并清理这些表
        for table in tables_to_clear:
            try:
                db.query(table).delete()
                print(f"已清理表: {table.__tablename__}")
            except Exception as e:
                print(f"清理表 {table.__tablename__} 时出错: {e}")
                # 继续清理其他表
        
        # 清理主表（不清理SquareUser，这样不会删除现有用户）
        # 注意顺序：有外键依赖的子表必须先删（Course 引用 CourseSeries），
        # 否则 PostgreSQL 的 NO ACTION 约束会拒绝删除父表，异常被吞掉后
        # 旧 series 残留、新 series id 漂移，重复运行会导致数据膨胀。
        main_tables = [
            Post, QuickLesson, EmotionCard, CatInspiration, Gift,
            Course, CourseSeries, RewardItem
            # 注意：移除了 SquareUser，不清理用户表
        ]
        
        for table in main_tables:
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
    
    # 创建测试用户 - 修改这部分
    print("创建测试用户...")
    test_users = []
    
    # 新建十个用户，auth_user_id从100开始
    for i in range(100, 110):  # 100到109，共10个用户
        # 检查是否已存在该auth_user_id的用户
        existing_user = db.query(SquareUser).filter(
            SquareUser.auth_user_id == i
        ).first()
        
        if existing_user:
            # 如果已存在，使用现有用户
            test_users.append(existing_user)
            print(f"使用现有用户: 用户{i} (auth_user_id={i})")
        else:
            # 创建新用户
            user = SquareUser(
                auth_user_id=i,
                username=f"测试用户{i}",
                avatar=f"avatar_{i}.jpg",
                bio=f"这是测试用户{i}的简介",
                fish_coins=random.randint(50, 500),
                level=random.randint(1, 20),
                experience=random.randint(0, 2000)
            )
            db.add(user)
            test_users.append(user)
            print(f"创建新用户: 测试用户{i} (auth_user_id={i})")
    
    db.commit()
    print(f"总共使用{len(test_users)}个用户")
    
    # 创建礼物
    print("创建礼物数据...")
    gifts = [
        Gift(name="小鱼干", icon="🐟", price=1, description="基础小鱼干", is_active=True),
        Gift(name="温暖抱抱", icon="🤗", price=5, description="温暖的拥抱", is_active=True),
        Gift(name="暖心花朵", icon="🌸", price=10, description="温暖心灵的鲜花", is_active=True),
        Gift(name="感恩勋章", icon="🏅", price=50, description="感恩的心", is_active=True),
        Gift(name="爱心礼盒", icon="🎁", price=100, description="装满爱心的礼盒", is_active=True),
        Gift(name="勇气之星", icon="⭐", price=20, description="勇气的象征", is_active=True),
        Gift(name="智慧之书", icon="📚", price=30, description="智慧的结晶", is_active=True),
        Gift(name="希望之光", icon="💡", price=15, description="希望的光芒", is_active=True),
    ]
    
    # 幂等插入：已存在同名同价的礼物就跳过，避免重复运行 init 造成数据膨胀。
    # 数据库已加 uq_gifts_name_price 唯一约束作为最后防线。
    created = 0
    for gift in gifts:
        exists = db.query(Gift).filter(
            Gift.name == gift.name, Gift.price == gift.price
        ).first()
        if exists is None:
            db.add(gift)
            created += 1

    db.commit()
    print(f"创建了{created}个礼物（跳过{len(gifts) - created}个已存在的）")
    
    # 创建帖子
    print("创建帖子数据...")
    post_categories = ["全部", "焦虑陪伴", "抑郁陪伴", "成长故事", "感恩日记", "冥想分享"]
    tags_lists = [
        ["焦虑", "冥想", "放松"],
        ["抑郁", "陪伴", "温暖"],
        ["成长", "改变", "希望"],
        ["感恩", "日记", "幸福"],
        ["冥想", "正念", "平静"],
        ["情绪", "管理", "技巧"]
    ]
    
    posts = []
    for i in range(1, 31):
        user = random.choice(test_users)
        category = random.choice(post_categories)
        tags = random.choice(tags_lists)
        
        post = Post(
            user_id=user.id,
            category=category,
            title=f"分享我的暖心经历 {i}",
            content=f"这是第{i}篇暖心分享...通过这段时间的学习和实践，我逐渐走出了低谷，找到了内心的平静。",
            # 不写不可加载的占位 URL：example.com 是保留域名，客户端必然加载失败。
            # 无图帖子由前端占位图处理。
            image_url=None,
            tags=tags,  # PostgreSQL的JSONB会自动处理列表
            likes=random.randint(0, 500),
            comments=random.randint(0, 100),
            gifts=random.randint(0, 50),
            rating=round(random.uniform(3.0, 5.0), 1),
            is_featured=random.choice([True, False]),
            is_approved=True,
            view_count=random.randint(50, 2000),
            created_at=datetime.now() - timedelta(days=random.randint(0, 30))
        )
        db.add(post)
        posts.append(post)
    
    db.commit()
    print(f"创建了{len(posts)}个帖子")
    
    # 创建30秒课堂
    print("创建30秒课堂数据...")
    lesson_categories = ["焦虑管理", "情绪调节", "正念练习", "自我关爱", "社交技巧"]
    
    quick_lessons = [
        QuickLesson(
            title="呼吸放松法",
            content="吸气4秒，屏气7秒，呼气8秒，重复5次，可有效缓解焦虑。",
            duration="30秒",
            category="焦虑管理",
            difficulty="简单",
            is_featured=True,
            is_approved=True,
            created_at=datetime.now() - timedelta(days=10)
        ),
        QuickLesson(
            title="感恩练习",
            content="每天写下3件感恩的事，提升幸福感指数。",
            duration="30秒",
            category="自我关爱",
            difficulty="简单",
            is_featured=True,
            is_approved=True,
            created_at=datetime.now() - timedelta(days=9)
        ),
        QuickLesson(
            title="正念观察",
            content="专注于当下的一件事，比如喝水的温度、味道。",
            duration="30秒",
            category="正念练习",
            difficulty="简单",
            is_featured=False,
            is_approved=True,
            created_at=datetime.now() - timedelta(days=8)
        ),
        QuickLesson(
            title="情绪命名",
            content="给当前情绪起个名字，能帮助大脑更好地处理情绪。",
            duration="30秒",
            category="情绪调节",
            difficulty="简单",
            is_featured=False,
            is_approved=True,
            created_at=datetime.now() - timedelta(days=7)
        ),
        QuickLesson(
            title="身体扫描",
            content="从头到脚扫描身体感受，缓解紧张情绪。",
            duration="30秒",
            category="正念练习",
            difficulty="简单",
            is_featured=True,
            is_approved=True,
            created_at=datetime.now() - timedelta(days=6)
        ),
        QuickLesson(
            title="积极自我对话",
            content="用积极的语言对自己说话，提升自信心。",
            duration="30秒",
            category="自我关爱",
            difficulty="简单",
            is_featured=False,
            is_approved=True,
            created_at=datetime.now() - timedelta(days=5)
        ),
    ]
    
    for lesson in quick_lessons:
        db.add(lesson)
    
    db.commit()
    print(f"创建了{len(quick_lessons)}个30秒课堂")
    
    # 创建情绪词卡
    print("创建情绪词卡数据...")
    emotion_cards = [
        EmotionCard(
            emotion="焦虑",
            description="对未来的担忧和不安感",
            color="#FF6B6B",
            tips=["深呼吸10次", "写下担忧清单", "尝试5-4-3-2-1感官法"],
            icon="😰"
        ),
        EmotionCard(
            emotion="抑郁",
            description="持续的情绪低落和兴趣丧失",
            color="#4ECDC4",
            tips=["接触阳光15分钟", "联系一个信任的人", "完成一个小目标"],
            icon="😔"
        ),
        EmotionCard(
            emotion="愤怒",
            description="强烈的生气和不满情绪",
            color="#FFD166",
            tips=["暂停10秒钟", "远离冲突场景", "进行剧烈运动"],
            icon="😠"
        ),
        EmotionCard(
            emotion="喜悦",
            description="开心和满足的感受",
            color="#06D6A0",
            tips=["分享给他人", "记录此刻感受", "表达感恩"],
            icon="😊"
        ),
        EmotionCard(
            emotion="悲伤",
            description="失去或失望带来的痛苦",
            color="#118AB2",
            tips=["允许自己哭泣", "写下感受", "寻求支持"],
            icon="😢"
        ),
        EmotionCard(
            emotion="恐惧",
            description="对威胁或危险的警觉",
            color="#073B4C",
            tips=["评估真实风险", "渐进式暴露", "使用安全锚"],
            icon="😨"
        ),
    ]
    
    for card in emotion_cards:
        db.add(card)
    
    db.commit()
    print(f"创建了{len(emotion_cards)}个情绪词卡")
    
    # 创建喵鸡汤
    print("创建喵鸡汤数据...")
    cat_inspirations = [
        CatInspiration(
            quote="喵~今天的你比昨天又进步了一点点",
            author="智慧老猫",
            category="鼓励",
            likes=random.randint(10, 500),
            is_featured=True
        ),
        CatInspiration(
            quote="休息不是偷懒，是为了走更远的路",
            author="慵懒猫咪",
            category="放松",
            likes=random.randint(10, 500),
            is_featured=True
        ),
        CatInspiration(
            quote="每只猫都有独特的步伐，你也是",
            author="个性猫仔",
            category="自信",
            likes=random.randint(10, 500),
            is_featured=False
        ),
        CatInspiration(
            quote="不开心的时候，记得还有小鱼干",
            author="吃货猫猫",
            category="安慰",
            likes=random.randint(10, 500),
            is_featured=False
        ),
        CatInspiration(
            quote="慢慢来，比较快",
            author="淡定猫爷",
            category="耐心",
            likes=random.randint(10, 500),
            is_featured=True
        ),
        CatInspiration(
            quote="今天的风很温柔，你也一样",
            author="诗意猫咪",
            category="温柔",
            likes=random.randint(10, 500),
            is_featured=False
        ),
        CatInspiration(
            quote="喵星人相信，每个明天都值得期待",
            author="乐观猫猫",
            category="希望",
            likes=random.randint(10, 500),
            is_featured=True
        ),
        CatInspiration(
            quote="做自己的太阳，无需凭借谁的光",
            author="独立猫咪",
            category="独立",
            likes=random.randint(10, 500),
            is_featured=False
        ),
    ]
    
    for insp in cat_inspirations:
        db.add(insp)
    
    db.commit()
    print(f"创建了{len(cat_inspirations)}条喵鸡汤")
    
    # 创建课程系列
    print("创建课程系列数据...")
    course_series = [
        CourseSeries(
            title="基础情绪管理",
            description="掌握情绪识别和调节的基本技巧",
            color="#4A69C0",
            total_courses=5,
            completed_courses=0,
            progress=0.0,
            is_featured=True,
            order_index=1
        ),
        CourseSeries(
            title="压力应对策略",
            description="学习应对各种压力的实用方法",
            color="#38B2AC",
            total_courses=6,
            completed_courses=0,
            progress=0.0,
            is_featured=True,
            order_index=2
        ),
        CourseSeries(
            title="社交关系建设",
            description="建立和维护健康的人际关系",
            color="#ED64A6",
            total_courses=4,
            completed_courses=0,
            progress=0.0,
            is_featured=False,
            order_index=3
        ),
        CourseSeries(
            title="正念冥想进阶",
            description="深入学习和实践正念冥想",
            color="#F6AD55",
            total_courses=8,
            completed_courses=0,
            progress=0.0,
            is_featured=False,
            order_index=4
        ),
    ]
    
    for series in course_series:
        db.add(series)
    
    db.commit()
    print(f"创建了{len(course_series)}个课程系列")
    
    # 创建课程
    print("创建课程数据...")
    courses = []
    
    # 基础情绪管理系列课程
    series1_courses = [
        Course(
            series_id=1,
            title="认识你的情绪",
            description="学习识别和命名各种情绪",
            content="情绪识别是情绪管理的第一步...",
            duration="15分钟",
            difficulty="初级",
            reward="基础心情徽章",
            reward_item="基础心情徽章",
            unlock_level=1,
            order_index=1
        ),
        Course(
            series_id=1,
            title="呼吸放松训练",
            description="掌握应对焦虑的呼吸技巧",
            content="正确的呼吸方法可以有效缓解焦虑...",
            duration="20分钟",
            difficulty="初级",
            reward="呼吸小猫服装",
            reward_item="呼吸小猫服装",
            unlock_level=1,
            order_index=2
        ),
        Course(
            series_id=1,
            title="情绪日记记录",
            description="学习记录和分析自己的情绪变化",
            content="情绪日记可以帮助你更好地了解自己的情绪模式...",
            duration="25分钟",
            difficulty="初级",
            reward="日记本装饰",
            reward_item="日记本装饰",
            unlock_level=2,
            order_index=3
        ),
        Course(
            series_id=1,
            title="正念冥想入门",
            description="基础的正念冥想练习方法",
            content="正念冥想是一种有效的情绪调节方法...",
            duration="30分钟",
            difficulty="初级",
            reward="冥想坐垫装扮",
            reward_item="冥想坐垫装扮",
            unlock_level=3,
            order_index=4
        ),
        Course(
            series_id=1,
            title="自我关怀练习",
            description="学习如何对自己更友善",
            content="自我关怀是心理健康的重要基础...",
            duration="35分钟",
            difficulty="初级",
            reward="温暖拥抱特效",
            reward_item="温暖拥抱特效",
            unlock_level=4,
            order_index=5
        ),
    ]
    
    # 压力应对策略系列课程
    series2_courses = [
        Course(
            series_id=2,
            title="压力源分析",
            description="识别和管理生活中的压力源",
            content="了解压力来源是管理压力的第一步...",
            duration="25分钟",
            difficulty="中级",
            reward="压力管理大师装饰",
            reward_item="压力管理大师装饰",
            unlock_level=3,
            order_index=1
        ),
        Course(
            series_id=2,
            title="时间管理技巧",
            description="合理安排时间，减轻压力",
            content="有效的时间管理可以显著减少压力...",
            duration="30分钟",
            difficulty="中级",
            reward="时间管理小猫",
            reward_item="时间管理小猫",
            unlock_level=4,
            order_index=2
        ),
        Course(
            series_id=2,
            title="放松技巧进阶",
            description="深度放松和减压方法",
            content="学习更深入的放松技巧...",
            duration="40分钟",
            difficulty="中级",
            reward="放松浴缸装扮",
            reward_item="放松浴缸装扮",
            unlock_level=5,
            order_index=3
        ),
    ]
    
    all_courses = series1_courses + series2_courses
    for course in all_courses:
        db.add(course)
    
    db.commit()
    print(f"创建了{len(all_courses)}个课程")
    
    # 创建奖励物品
    print("创建奖励物品数据...")
    reward_items = [
        RewardItem(
            name="呼吸小猫服装",
            description="基础情绪管理课程奖励",
            type="服装",
            rarity="普通",
            icon="🐱",
            unlock_condition="完成呼吸放松训练课程",
            unlock_level=1,
            is_limited=False
        ),
        RewardItem(
            name="基础心情徽章",
            description="完成认识情绪课程",
            type="徽章",
            rarity="普通",
            icon="🏅",
            unlock_condition="完成认识你的情绪课程",
            unlock_level=1,
            is_limited=False
        ),
        RewardItem(
            name="日记本装饰",
            description="完成情绪日记记录课程",
            type="家园装饰",
            rarity="普通",
            icon="📓",
            unlock_condition="完成情绪日记记录课程",
            unlock_level=2,
            is_limited=False
        ),
        RewardItem(
            name="压力管理大师装饰",
            description="完成压力源分析课程",
            type="徽章",
            rarity="稀有",
            icon="🎖️",
            unlock_condition="完成压力源分析课程",
            unlock_level=3,
            is_limited=False
        ),
        RewardItem(
            name="时间管理小猫",
            description="完成时间管理技巧课程",
            type="宠物皮肤",
            rarity="稀有",
            icon="⏰",
            unlock_condition="完成时间管理技巧课程",
            unlock_level=4,
            is_limited=False
        ),
        RewardItem(
            name="冥想坐垫装扮",
            description="完成正念冥想入门课程",
            type="家具",
            rarity="史诗",
            icon="🧘",
            unlock_condition="完成正念冥想入门课程",
            unlock_level=3,
            is_limited=False
        ),
        RewardItem(
            name="温暖拥抱特效",
            description="完成自我关怀练习课程",
            type="特效",
            rarity="史诗",
            icon="🤗",
            unlock_condition="完成自我关怀练习课程",
            unlock_level=4,
            is_limited=False
        ),
        RewardItem(
            name="放松浴缸装扮",
            description="完成放松技巧进阶课程",
            type="家具",
            rarity="传说",
            icon="🛁",
            unlock_condition="完成放松技巧进阶课程",
            unlock_level=5,
            is_limited=False
        ),
    ]
    
    for reward in reward_items:
        db.add(reward)
    
    db.commit()
    print(f"创建了{len(reward_items)}个奖励物品")
    
    # 为用户创建用户统计 - 修改这部分
    print("创建用户统计数据...")
    stats_created = 0
    stats_skipped = 0
    
    for user in test_users:
        # 检查是否已存在该用户的统计
        existing_stats = db.query(UserStats).filter(
            UserStats.user_id == user.id
        ).first()
        
        if existing_stats:
            # 如果已存在，跳过创建
            stats_skipped += 1
            print(f"用户 {user.id} ({user.username}) 已有统计，跳过创建")
            continue
        
        # 创建新统计
        stats = UserStats(
            user_id=user.id,
            total_study_time=random.randint(0, 1000),
            courses_completed=random.randint(0, 5),
            current_streak=random.randint(0, 30),
            total_rewards=random.randint(0, 10),
            weekly_goal=5,
            weekly_progress=random.randint(0, 5)
        )
        db.add(stats)
        stats_created += 1
        print(f"为用户 {user.id} ({user.username}) 创建统计记录")
    
    db.commit()
    print(f"统计记录：创建了{stats_created}个，跳过了{stats_skipped}个")
    
    print("✅ 广场数据初始化完成！")
    print(f"✅ 使用 {len(test_users)} 个用户 (auth_user_id从100开始)")
    print(f"✅ 创建了 {len(posts)} 个帖子")
    print(f"✅ 创建了 {len(quick_lessons)} 个30秒课堂")
    print(f"✅ 创建了 {len(emotion_cards)} 个情绪词卡")
    print(f"✅ 创建了 {len(cat_inspirations)} 条喵鸡汤")
    print(f"✅ 创建了 {len(course_series)} 个课程系列")
    print(f"✅ 创建了 {len(all_courses)} 个课程")
    print(f"✅ 创建了 {len(gifts)} 个礼物")
    print(f"✅ 创建了 {len(reward_items)} 个奖励物品")
    print(f"✅ 创建了 {stats_created} 个用户统计记录")

def main():
    """主函数"""
    try:
        # 创建所有表
        Base.metadata.create_all(bind=engine)
        print("数据库表创建完成")
        
        # 初始化数据
        db = SessionLocal()
        try:
            init_square_data(db)
            print("🎉 广场数据初始化成功！")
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