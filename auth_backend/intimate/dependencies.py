# D:\auth_backend\intimate\dependencies.py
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
    使用主系统的认证，创建或获取亲密用户
    """
    if not token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="未提供认证令牌"
        )
    
    try:
        # 验证主系统token
        user_id = verify_token(main_db, token)
        if not user_id:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="认证令牌无效或已过期"
            )
        
        # 使用亲密数据库
        intimate_db = IntimateSessionLocal()
        try:
            # 查找亲密用户
            user = intimate_crud.get_intimate_user_by_auth_id(intimate_db, user_id)
            
            if not user:
                # 从主系统获取用户信息
                main_user = get_user_by_id(main_db, user_id)
                username = main_user.username if main_user else f"用户{user_id}"
                
                # 创建亲密用户和猫咪
                user = intimate_crud.create_intimate_user(
                    db=intimate_db,
                    auth_user_id=user_id,
                    username=username,
                    intimacy_level=50
                )
            
            return user
        finally:
            intimate_db.close()
            
    except HTTPException as he:
        raise he
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"服务器内部错误: {str(e)}"
        )