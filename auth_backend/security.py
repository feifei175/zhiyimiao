"""密码哈希与校验。

策略：
- 新密码统一使用 bcrypt（带随机盐，抗彩虹表 / GPU 爆破）；
- 兼容历史无盐 SHA256：校验通过后在登录链路中自动升级为 bcrypt，
  实现"无感迁移"，避免老用户被迫重置密码。
"""
import hashlib
import hmac

import bcrypt

_BCRYPT_PREFIXES = ("$2a$", "$2b$", "$2y$")


def is_bcrypt_hash(hashed_password: str) -> bool:
    return isinstance(hashed_password, str) and hashed_password.startswith(_BCRYPT_PREFIXES)


def get_password_hash(password: str) -> str:
    """生成 bcrypt 哈希。注意 bcrypt 只取前 72 字节。"""
    return bcrypt.hashpw(password.encode("utf-8")[:72], bcrypt.gensalt()).decode("utf-8")


def verify_password(plain_password: str, hashed_password: str) -> bool:
    """校验密码，同时兼容 bcrypt 与历史 SHA256 两种格式。"""
    if not hashed_password:
        return False

    if is_bcrypt_hash(hashed_password):
        try:
            return bcrypt.checkpw(
                plain_password.encode("utf-8")[:72], hashed_password.encode("utf-8")
            )
        except (ValueError, TypeError):
            return False

    # 历史数据：无盐 SHA256，使用常量时间比较避免时序侧信道
    legacy = hashlib.sha256(plain_password.encode("utf-8")).hexdigest()
    return hmac.compare_digest(legacy, hashed_password)


def needs_rehash(hashed_password: str) -> bool:
    """判断是否为需要升级的历史哈希。"""
    return not is_bcrypt_hash(hashed_password)
