# D:\auth_backend\auth_dependencies.py
from fastapi import Depends, HTTPException, status
from sqlalchemy.orm import Session
from typing import Optional
from datetime import datetime

from .database import get_db
from . import crud

def verify_main_token(token: str, db: Session) -> Optional[int]:
    """
    验证主系统的token，返回用户ID
    """
    return crud.verify_token(db, token)

def get_current_user(
    db: Session = Depends(get_db),
    token: Optional[str] = None
):
    """
    获取当前用户（主系统）
    """
    if not token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="未提供认证令牌"
        )
    
    auth_user_id = verify_main_token(token, db)
    if not auth_user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="认证令牌无效或已过期"
        )
    
    return crud.get_user_by_id(db, auth_user_id)