# D:\auth_backend\square\dependencies.py - 完整修复版本
from fastapi import Depends, HTTPException, status
from token_utils import get_token_from_request
from sqlalchemy.orm import Session
from typing import Optional
import sys
import os

# 添加父目录到系统路径，以便导入主系统模块
sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

try:
    # 导入主系统的数据库和CRUD
    from database import get_db as get_main_db
    from crud import verify_token, get_user_by_id
    
    # 导入广场模块的CRUD和数据库
    from . import crud as square_crud
    from .database import SessionLocal as SquareSessionLocal
    
    print("✅ 广场依赖模块导入成功")
    
    # 检查关键函数是否存在
    if not hasattr(verify_token, '__call__'):
        raise ImportError("verify_token函数未找到")
    if not hasattr(get_user_by_id, '__call__'):
        raise ImportError("get_user_by_id函数未找到")
        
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
    main_db: Session = Depends(get_main_db)  # 使用主系统的数据库连接
):
    """
    获取当前用户 - 修复版本
    1. 使用主系统的verify_token验证token
    2. 在广场数据库中查找或创建用户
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
        
        print(f"✅ [Square] Token验证成功，用户ID: {user_id}")
        
        # 步骤2: 使用广场数据库
        square_db = SquareSessionLocal()
        try:
            # 先尝试查找广场用户
            user = square_crud.get_square_user_by_auth_id(square_db, user_id)
            
            if not user:
                print(f"🆕 [Square] 用户{user_id}在广场系统中不存在，正在创建...")
                
                # 从主系统获取用户信息
                main_user = get_user_by_id(main_db, user_id)
                if main_user:
                    username = main_user.username if main_user.username else f"用户{user_id}"
                    print(f"📝 [Square] 从主系统获取用户名: {username}")
                else:
                    username = f"用户{user_id}"
                    print(f"⚠️ [Square] 主系统中找不到用户{user_id}，使用默认用户名")
                
                # 创建广场用户
                user = square_crud.create_square_user(
                    db=square_db,
                    auth_user_id=user_id,
                    username=username,
                    avatar=None
                )
                print(f"✅ [Square] 创建广场用户成功: {user.username} (ID: {user.id})")
            else:
                print(f"✅ [Square] 找到现有广场用户: {user.username} (ID: {user.id})")
            
            return user
        finally:
            square_db.close()
            
    except HTTPException as he:
        # 重新抛出HTTP异常
        print(f"🚫 [Square] HTTP异常: {he.detail}")
        raise he
    except Exception as e:
        print(f"💥 [Square] 认证处理异常: {str(e)}")
        import traceback
        traceback.print_exc()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"服务器内部错误: {str(e)}"
        )