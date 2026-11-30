# D:\auth_backend\friend\dependencies.py - 完整修复版本
from fastapi import Depends, HTTPException, status
from token_utils import get_token_from_request
from sqlalchemy.orm import Session
from typing import Optional
import sys
import os

# 添加父目录到系统路径
current_dir = os.path.dirname(os.path.abspath(__file__))
project_root = os.path.dirname(os.path.dirname(current_dir))
sys.path.insert(0, project_root)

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

# token 提取统一复用 token_utils.get_token_from_request（顶部已导入），
# 不再在此重复定义，避免两个实现漂移。

def get_current_user(
    token: Optional[str] = Depends(get_token_from_request),
    main_db: Session = Depends(get_main_db)
):
    """
    获取当前用户 - 修复字段名问题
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
            print(f"❌ [Friend] Token验证失败")
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="认证令牌无效或已过期"
            )
        
        print(f"✅ [Friend] Token验证成功，用户ID: {user_id}")
        
        # 步骤2: 使用好友数据库
        friend_db = FriendSessionLocal()
        try:
            # 先尝试查找好友用户
            user = friend_crud.get_friend_user_by_auth_id(friend_db, user_id)
            
            if not user:
                print(f"🆕 [Friend] 用户{user_id}在好友系统中不存在，正在创建...")
                
                # 从主系统获取用户信息
                main_user = get_user_by_id(main_db, user_id)
                
                if main_user:
                    username = main_user.username if main_user.username else f"用户{user_id}"
                    avatar = None  # 主系统没有头像字段，设为None
                    
                    # 从主系统的UserProfile获取头像（如果存在）
                    if hasattr(main_user, 'profile') and main_user.profile:
                        profile = main_user.profile
                        if hasattr(profile, 'avatar_url') and profile.avatar_url:
                            avatar = profile.avatar_url
                    
                    print(f"📝 [Friend] 从主系统获取用户名: {username}")
                else:
                    username = f"用户{user_id}"
                    avatar = None
                    print(f"⚠️ [Friend] 主系统中找不到用户{user_id}，使用默认用户名")
                
                # 创建好友用户
                user = friend_crud.create_friend_user(
                    db=friend_db,
                    auth_user_id=user_id,
                    username=username,
                    avatar=avatar
                )
                print(f"✅ [Friend] 创建好友用户成功: {user.username} (ID: {user.id})")
            else:
                print(f"✅ [Friend] 找到现有好友用户: {user.username} (ID: {user.id})")
            
            return user
        finally:
            friend_db.close()
            
    except HTTPException as he:
        # 重新抛出HTTP异常
        print(f"🚫 [Friend] HTTP异常: {he.detail}")
        raise he
    except Exception as e:
        print(f"💥 [Friend] 认证处理异常: {str(e)}")
        import traceback
        traceback.print_exc()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"服务器内部错误: {str(e)}"
        )