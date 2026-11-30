"""
应用配置
--------------------------------
所有敏感信息（数据库密码、签名密钥）必须从环境变量 / .env 注入，
代码中不再保留任何默认值。缺少必填配置时启动即失败（fail-fast），
避免"悄悄用弱密钥上线"这类事故。

参考 .env.example 获取完整变量清单。
"""
import os
from typing import Dict, Any, Optional

from pydantic import ConfigDict, Field
from pydantic_settings import BaseSettings
from dotenv import load_dotenv

load_dotenv()


class Settings(BaseSettings):
    """应用设置：仅从环境变量读取，不设敏感信息默认值。"""

    # ---------- 数据库（必填，不含任何硬编码口令） ----------
    DATABASE_URL: str = Field(..., description="主库连接串")
    SQUARE_DATABASE_URL: Optional[str] = None
    FRIEND_DATABASE_URL: Optional[str] = None
    INTIMATE_DATABASE_URL: Optional[str] = None
    MISSION_DATABASE_URL: Optional[str] = None

    # ---------- 安全 ----------
    SECRET_KEY: str = Field(..., min_length=16, description="JWT / token 签名密钥，至少 16 位")
    ALGORITHM: str = "HS256"
    # 说明：当前 crud.create_access_token 按 7 天签发（无刷新机制），
    # 此值仅作文档/未来 JWT 迁移参考，与实际有效期保持一致避免误导。
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 10080  # 7 天

    # ---------- 应用信息 ----------
    APP_NAME: str = "知意喵陪伴应用"
    APP_VERSION: str = "5.0.0"
    DEBUG: bool = False
    # 是否向客户端暴露异常堆栈：默认关闭，防止信息泄露。
    # DEBUG 只控制日志详细度，不再让 FastAPI 自动返回 traceback。
    EXPOSE_TRACEBACK: bool = False

    # ---------- 速率限制 ----------
    RATE_LIMIT_ENABLED: bool = True
    RATE_LIMITS: Dict[str, Dict[str, int]] = {
        "login": {"limit": 5, "window": 60},       # 每分钟 5 次
        "register": {"limit": 3, "window": 300},   # 每 5 分钟 3 次
        "default": {"limit": 100, "window": 60},   # 每分钟 100 次
    }

    # ---------- Redis（可选） ----------
    REDIS_ENABLED: bool = False
    REDIS_HOST: str = "localhost"
    REDIS_PORT: int = 6379
    REDIS_DB: int = 0

    # ---------- CORS ----------
    # 逗号分隔字符串，避免 pydantic-settings 对 list 的 JSON 解析歧义。
    # 生产环境请显式列出前端域名，不要填 *。
    CORS_ORIGINS: str = "http://localhost:8000,http://127.0.0.1:8000"

    # ---------- API ----------
    API_V1_PREFIX: str = "/api/v1"
    PAGE_SIZE_DEFAULT: int = 20
    PAGE_SIZE_MAX: int = 100

    # ---------- 文件上传 ----------
    UPLOAD_DIR: str = "uploads"
    MAX_UPLOAD_SIZE: int = 10 * 1024 * 1024  # 10MB

    REQUIRE_HTTPS: bool = False

    # ---------- 管理员白名单（逗号分隔手机号） ----------
    ADMIN_PHONES: str = ""

    # ---------- LLM（硅基流动，后端代理调用） ----------
    SILICONFLOW_API_KEY: Optional[str] = None
    SILICONFLOW_BASE_URL: str = "https://api.siliconflow.cn/v1"
    LLM_MODEL: str = "Qwen/Qwen3.5-4B"

    model_config = ConfigDict(env_file=".env", extra="allow", case_sensitive=False)

    @property
    def cors_origins_list(self) -> list[str]:
        """解析为 Origin 列表；生产环境禁止通配符 + 凭证组合。"""
        origins = [o.strip() for o in self.CORS_ORIGINS.split(",") if o.strip()]
        if self.DEBUG:
            return origins
        safe = [o for o in origins if o != "*"]
        if len(safe) != len(origins):
            # 生产环境忽略 *，避免 CORS 通配符与 allow_credentials 冲突
            return safe or ["http://localhost:8000"]
        return origins


# 单一配置实例
settings = Settings()


# ---------- 派生配置（保持原有导出名，兼容既有 import） ----------
PAGINATION_CONFIG = {
    "page_size_default": settings.PAGE_SIZE_DEFAULT,
    "page_size_max": settings.PAGE_SIZE_MAX,
    "page_param": "page",
    "page_size_param": "page_size",
}

API_CONFIG = {
    "v1_prefix": settings.API_V1_PREFIX,
    "current_version": "v1",
}

RESOURCE_NAMING = {
    "users": "users",
    "posts": "posts",
    "stories": "stories",
    "diaries": "diaries",
    "friends": "friends",
    "visitors": "visitors",
    "profile": "profile",
    "appearance": "appearance",
}

ERROR_MESSAGES = {
    "auth_failed": "认证失败",
    "rate_limit_exceeded": "请求过于频繁，请稍后再试",
    "resource_not_found": "请求的资源不存在",
    "validation_error": "请求参数验证失败",
    "internal_error": "服务器内部错误",
}
