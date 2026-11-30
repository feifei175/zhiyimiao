# debug_square_fixed.py
import sys
import os
sys.path.append('.')

from sqlalchemy.orm import Session
from square.database import SessionLocal, engine
from square.models import Base, UserStory, SquareUser
from square import crud, schemas
from datetime import datetime

def test_fixed():
    print("🔧 测试修复后的广场模块...")
    
    db = SessionLocal()
    try:
        # 1. 确保有测试用户
        test_user = db.query(SquareUser).filter(SquareUser.username == "测试用户").first()
        if not test_user:
            test_user = SquareUser(
                auth_user_id=999,
                username="测试用户",
                avatar="test.jpg",
                fish_coins=100,
                level=1,
                experience=0
            )
            db.add(test_user)
            db.commit()
            print(f"👤 创建测试用户: {test_user.username} (ID: {test_user.id})")
        
        # 2. 创建测试故事
        print("\n📝 创建测试故事...")
        story_data = schemas.UserStoryCreate(
            title="我的暖心故事",
            content="这是一个关于情感陪伴的测试故事内容...",
            author="匿名用户",  # 这个字段实际上不会存储到数据库
            tags=["测试", "暖心", "成长"]
        )
        
        story_response = crud.create_user_story(db, test_user.id, story_data)
        print(f"📖 创建故事成功: ID={story_response.id}, 标题={story_response.title}")
        print(f"   作者: {story_response.author}")  # 应该显示"测试用户"
        
        # 3. 测试获取故事列表
        print("\n🧪 测试获取故事列表...")
        stories, total = crud.get_user_stories(
            db=db,
            approved_only=False,  # 包括未审核的
            page=1,
            page_size=10
        )
        
        print(f"✅ 获取到 {len(stories)} 个故事，总计 {total} 条")
        
        for i, story in enumerate(stories):
            print(f"  {i+1}. ID={story.id}, 标题={story.title}, 作者={story.author}")
            
            # 测试转换为字典
            try:
                story_dict = story.model_dump()
                print(f"     可以序列化，{len(story_dict)} 个字段")
            except Exception as e:
                print(f"     ❌ 序列化失败: {e}")
        
        # 4. 测试获取单个故事
        if stories:
            print(f"\n🔍 测试获取单个故事 (ID: {stories[0].id})...")
            single_story = crud.get_user_story(db, stories[0].id)
            if single_story:
                print(f"✅ 获取成功: {single_story.title}")
                print(f"   作者: {single_story.author}")
                print(f"   阅读量: {single_story.read_count}")
        
        print("\n🎉 所有测试通过！")
        
    except Exception as e:
        print(f"❌ 测试失败: {e}")
        import traceback
        traceback.print_exc()
    finally:
        db.close()

if __name__ == "__main__":
    test_fixed()