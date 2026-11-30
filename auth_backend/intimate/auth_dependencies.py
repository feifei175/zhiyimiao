# D:\auth_backend\intimate\auth_dependencies.py
from fastapi import Depends, HTTPException, status
from token_utils import get_token_from_request
from sqlalchemy.orm import Session
from typing import Optional
import sys
import os

# 添加父目录到系统路径
sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

try:
    # 导入主系统的数据库和CRUD
    from database import get_db as get_main_db
    from crud import verify_token, get_user_by_id
    
    # 导入亲密模块的CRUD和数据库
    from . import crud as intimate_crud
    from .database import SessionLocal as IntimateSessionLocal
    
    print("✅ 亲密模块依赖导入成功")
    
except ImportError as e:
    print(f"❌ 导入模块失败: {e}")
    import traceback
    traceback.print_exc()
    raise
except AttributeError as e:
    print(f"❌ 函数未找到: {e}")
    raise

def get_current_user(
    token: Optional[str] = Depends(get_token_from_request),
    main_db: Session = Depends(get_main_db)
):
    """
    获取当前用户 - 亲密模块版本
    1. 使用主系统的verify_token验证token
    2. 在亲密数据库中查找或创建用户和猫咪
    """
    if not token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="未提供认证令牌"
        )
    
    try:
        # 步骤1: 使用主系统的crud验证token
        pass  # 不打印 token 明文（安全）
        user_id = verify_token(main_db, token)
        
        if not user_id:
            pass  # 不打印 token 明文（安全）
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="认证令牌无效或已过期"
            )
        
        print(f"✅ [Intimate] Token验证成功，用户ID: {user_id}")
        
        # 步骤2: 使用亲密数据库
        intimate_db = IntimateSessionLocal()
        try:
            # 先尝试查找亲密用户
            user = intimate_crud.get_intimate_user_by_auth_id(intimate_db, user_id)
            
            if not user:
                print(f"🆕 [Intimate] 用户{user_id}在亲密系统中不存在，正在创建...")
                
                # 从主系统获取用户信息
                main_user = get_user_by_id(main_db, user_id)
                if main_user:
                    username = main_user.username if main_user.username else f"用户{user_id}"
                    print(f"📝 [Intimate] 从主系统获取用户名: {username}")
                else:
                    username = f"用户{user_id}"
                    print(f"⚠️ [Intimate] 主系统中找不到用户{user_id}，使用默认用户名")
                
                # 创建亲密用户和猫咪
                user = intimate_crud.create_intimate_user(
                    db=intimate_db,
                    auth_user_id=user_id,
                    username=username,
                    intimacy_level=50  # 默认亲密度
                )
                print(f"✅ [Intimate] 创建亲密用户成功: {user.username} (ID: {user.id})")
            else:
                print(f"✅ [Intimate] 找到现有亲密用户: {user.username} (ID: {user.id})")
            
            return user
        finally:
            intimate_db.close()
            
    except HTTPException as he:
        # 重新抛出HTTP异常
        print(f"🚫 [Intimate] HTTP异常: {he.detail}")
        raise he
    except Exception as e:
        print(f"💥 [Intimate] 认证处理异常: {str(e)}")
        import traceback
        traceback.print_exc()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"服务器内部错误: {str(e)}"
        )