"""密码安全单元测试：不依赖数据库，可直接运行。

运行：venv/Scripts/python.exe -m pytest tests/test_security.py -v
"""
import hashlib
import sys
from pathlib import Path

# 保证从项目根目录运行时可导入 config / security
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from security import (  # noqa: E402
    get_password_hash,
    verify_password,
    needs_rehash,
    is_bcrypt_hash,
)


def test_new_password_uses_bcrypt():
    hashed = get_password_hash("S3cure!pass")
    assert is_bcrypt_hash(hashed)
    assert hashed != "S3cure!pass"
    assert len(hashed) >= 60


def test_bcrypt_salt_is_random():
    """同一明文两次哈希必须不同（随机盐）。"""
    assert get_password_hash("same-pass") != get_password_hash("same-pass")


def test_verify_correct_and_wrong_password():
    hashed = get_password_hash("correct-horse")
    assert verify_password("correct-horse", hashed) is True
    assert verify_password("battery-staple", hashed) is False


def test_legacy_sha256_still_verifiable():
    """历史数据兼容：旧 hash 仍能登录。"""
    legacy = hashlib.sha256("legacy-pass".encode()).hexdigest()
    assert verify_password("legacy-pass", legacy) is True
    assert verify_password("wrong", legacy) is False


def test_needs_rehash_flags_only_legacy():
    assert needs_rehash(get_password_hash("x")) is False
    assert needs_rehash(hashlib.sha256("x".encode()).hexdigest()) is True


def test_empty_hash_is_rejected():
    assert verify_password("anything", "") is False
    assert verify_password("anything", None) is False
