# D:\auth_backend\mission\init_data.py
import sys
sys.path.append('.')
sys.path.append('..')

from sqlalchemy.orm import Session
from .database import SessionLocal, engine
from .models import Base, Wallet, DailyTask, Transaction
from datetime import datetime, timedelta, date
import random

def init_mission_data(db: Session):
    """初始化任务模块数据"""
    
    try:
        # 清理现有数据（按依赖关系逆序）
        print("清理现有数据...")
        
        tables_to_clear = [Transaction, DailyTask, Wallet]
        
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
    
    print("创建示例数据...")
    
    # 创建示例用户钱包
    test_users = []
    
    # 创建5个示例用户
    for user_id in range(1000, 1005):
        # 创建钱包
        wallet = Wallet(
            user_id=user_id,
            balance=random.randint(50, 200),
            total_earned=random.randint(100, 500),
            total_spent=random.randint(0, 100)
        )
        db.add(wallet)
        db.flush()  # 获取ID
        
        test_users.append({
            'user_id': user_id,
            'wallet': wallet
        })
    
    db.commit()
    print(f"创建了{len(test_users)}个用户钱包")
    
    # 创建示例每日任务记录
    print("创建示例每日任务记录...")
    
    today = date.today()
    task_types = ["daily_login", "companion", "chat", "square_visit"]
    task_descriptions = {
        "daily_login": "每日登录",
        "companion": "使用陪伴功能",
        "chat": "使用聊天功能", 
        "square_visit": "逛一逛广场"
    }
    
    tasks_created = 0
    for user_data in test_users:
        user_id = user_data['user_id']
        
        # 为每个用户创建最近7天的任务记录
        for i in range(7):
            task_date = today - timedelta(days=i)
            
            # 随机决定是否完成任务
            for task_type in task_types:
                if random.random() > 0.3:  # 70%的概率完成任务
                    max_progress = 2 if task_type == "daily_login" else 5
                    progress = max_progress if random.random() > 0.2 else random.randint(1, max_progress-1)
                    reward_amount = 2 if task_type == "daily_login" else 5
                    
                    task = DailyTask(
                        user_id=user_id,
                        task_type=task_type,
                        completed_date=task_date,
                        reward_amount=reward_amount,
                        progress=progress,
                        max_progress=max_progress
                    )
                    db.add(task)
                    tasks_created += 1
    
    db.commit()
    print(f"创建了{tasks_created}个示例任务记录")
    
    # 创建示例交易记录
    print("创建示例交易记录...")
    
    transaction_types = ["daily_login_reward", "companion_reward", "chat_reward", "square_visit_reward", "item_purchase"]
    type_descriptions = {
        "income": "收入",
        "expense": "支出"
    }
    descriptions = {
        "daily_login_reward": "每日登录奖励",
        "companion_reward": "陪伴功能奖励",
        "chat_reward": "聊天功能奖励",
        "square_visit_reward": "广场逛一逛奖励",
        "item_purchase": "购买道具"
    }
    
    transactions_created = 0
    for user_data in test_users:
        user_id = user_data['user_id']
        wallet = user_data['wallet']
        
        # 为每个用户创建10-20条交易记录
        num_transactions = random.randint(10, 20)
        balance = 0
        
        for i in range(num_transactions):
            # 随机选择交易类型
            transaction_type = random.choice(transaction_types)
            
            # 决定是收入还是支出
            if transaction_type == "item_purchase":
                trans_type = "expense"
                amount = random.randint(10, 50) * -1  # 支出为负数
            else:
                trans_type = "income"
                amount = random.randint(2, 10)
            
            # 计算余额
            balance_before = balance
            balance_after = balance_before + amount
            balance = balance_after
            
            transaction = Transaction(
                user_id=user_id,
                amount=abs(amount),
                type=trans_type,
                transaction_type=transaction_type,
                description=descriptions.get(transaction_type, "未知交易"),
                balance_before=balance_before,
                balance_after=balance_after,
                created_at=datetime.now() - timedelta(days=random.randint(0, 30))
            )
            db.add(transaction)
            transactions_created += 1
    
    db.commit()
    print(f"创建了{transactions_created}条示例交易记录")
    
    print("✅ 任务模块数据初始化完成！")
    print(f"✅ 创建了 {len(test_users)} 个用户钱包")
    print(f"✅ 创建了 {tasks_created} 个示例任务记录")
    print(f"✅ 创建了 {transactions_created} 条示例交易记录")

def main():
    """主函数"""
    try:
        # 创建所有表
        Base.metadata.create_all(bind=engine)
        print("数据库表创建完成")
        
        # 初始化数据
        db = SessionLocal()
        try:
            init_mission_data(db)
            print("🎉 任务模块数据初始化成功！")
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