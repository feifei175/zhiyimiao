"""统一的 token 提取工具。

认证优先级：Authorization: Bearer <token> > X-Auth-Token > URL query token（兼容旧客户端）。
新代码一律通过请求头传递 token；query 仅作过渡兼容，不应再在新前端使用。
"""
from typing import Optional
from fastapi import Header, Query


def get_token_from_request(
    authorization: Optional[str] = Header(None, alias="Authorization"),
    x_auth_token: Optional[str] = Header(None, alias="X-Auth-Token"),
    legacy_token: Optional[str] = Query(None, alias="token", description="兼容旧客户端：URL 中的 token"),
) -> Optional[str]:
    """从请求头（优先）或 URL query（兼容）提取 token。"""
    if authorization:
        value = authorization.strip()
        if value.lower().startswith("bearer "):
            return value[7:].strip()
        return value
    if x_auth_token:
        return x_auth_token.strip()
    return legacy_token
