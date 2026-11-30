"""任务模块依赖注入。

与广场 / 好友 / 亲密模块保持一致的认证方式：
前端在 query 传 token -> 主库 verify_token -> 得到 user_id。
任务模块直接使用主库 user_id（无需镜像用户表）。
"""
import os
import sys
from typing import Optional

from fastapi import Depends, HTTPException, status, Request
from sqlalchemy.orm import Session

# 允许作为模块导入时找到项目根目录的 database / crud
sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from crud import verify_token  # noqa: E402
from database import get_db as get_main_db  # noqa: E402

from .database import get_db as get_mission_db  # noqa: E402
from . import crud as mission_crud  # noqa: E402
from . import schemas  # noqa: E402


def get_current_user_id(
    request: Request,
    token: Optional[str] = None,
    main_db: Session = Depends(get_main_db),
) -> int:
    """验证 token 并返回主库用户 ID。

    优先使用 query 的 token 参数（与现有客户端一致），
    同时兼容 Authorization: Bearer 请求头。
    """
    if not token:
        auth = request.headers.get("authorization", "")
        if auth.lower().startswith("bearer "):
            token = auth.split(None, 1)[1].strip()

    if not token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="未提供认证令牌",
        )

    user_id = verify_token(main_db, token)
    if not user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="认证令牌无效或已过期",
        )
    return user_id


def get_user_wallet(
    db: Session = Depends(get_mission_db),
    user_id: int = Depends(get_current_user_id),
) -> schemas.WalletResponse:
    """获取当前用户钱包信息。"""
    return mission_crud.get_user_wallet(db, user_id)


CurrentUserID = Depends(get_current_user_id)
CurrentWallet = Depends(get_user_wallet)
