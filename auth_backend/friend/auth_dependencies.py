# D:\auth_backend\friend\auth_dependencies.py
from fastapi import Depends, HTTPException, status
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
    
    # 导入好友模块的CRUD和数据库
    from . import crud as friend_crud
    from .database import SessionLocal as FriendSessionLocal
    
    print("✅ 好友依赖模块导入成功")
    
except ImportError as e:
    print(f"❌ 导入模块失败: {e}")
    import traceback
    traceback.print_exc()
    raise

def get_current_user(
    token: Optional[str] = None,
    main_db: Session = Depends(get_main_db)  # 使用主系统的数据库连接
):
    """
    获取当前用户 - 好友系统版本
    """
    if not token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="未提供认证令牌"
        )
    
    try:
        # 步骤1: 使用主系统的crud验证token
        user_id = verify_token(main_db, token)
        
        if not user_id:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="认证令牌无效或已过期"
            )
        
        # 步骤2: 使用好友数据库
        friend_db = FriendSessionLocal()
        try:
            # 查找好友用户
            user = friend_crud.get_friend_user_by_auth_id(friend_db, user_id)
            
            if not user:
                # 从主系统获取用户信息
                main_user = get_user_by_id(main_db, user_id)
                if main_user:
                    username = main_user.username if main_user.username else f"用户{user_id}"
                else:
                    username = f"用户{user_id}"
                
                # 创建好友用户
                user = friend_crud.create_friend_user(
                    db=friend_db,
                    auth_user_id=user_id,
                    username=username,
                    avatar=main_user.avatar_url if main_user and main_user.avatar_url else None
                )
            
            return user
        finally:
            friend_db.close()
            
    except HTTPException as he:
        raise he
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"服务器内部错误: {str(e)}"
        )