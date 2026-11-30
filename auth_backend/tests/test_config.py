"""配置加载测试：验证敏感信息不再有弱默认值。"""
import os
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from config import Settings  # noqa: E402


BASE_ENV = {
    "DATABASE_URL": "postgresql://u:p@localhost:5432/db",
    "SECRET_KEY": "a-very-long-test-secret-key-0123456789",
}


def test_settings_loads_from_env(monkeypatch):
    for key, value in BASE_ENV.items():
        monkeypatch.setenv(key, value)
    monkeypatch.setenv("CORS_ORIGINS", "http://a.com, http://b.com")
    s = Settings(_env_file=None)
    assert s.DATABASE_URL == BASE_ENV["DATABASE_URL"]
    assert s.cors_origins_list == ["http://a.com", "http://b.com"]


def test_secret_key_is_required(monkeypatch):
    monkeypatch.setenv("DATABASE_URL", BASE_ENV["DATABASE_URL"])
    monkeypatch.delenv("SECRET_KEY", raising=False)
    with pytest.raises(Exception):
        Settings(_env_file=None)


def test_weak_secret_key_is_rejected(monkeypatch):
    monkeypatch.setenv("DATABASE_URL", BASE_ENV["DATABASE_URL"])
    monkeypatch.setenv("SECRET_KEY", "short")
    with pytest.raises(Exception):
        Settings(_env_file=None)


def test_wildcard_cors_is_ignored_in_production(monkeypatch):
    monkeypatch.setenv("DATABASE_URL", BASE_ENV["DATABASE_URL"])
    monkeypatch.setenv("SECRET_KEY", BASE_ENV["SECRET_KEY"])
    monkeypatch.setenv("CORS_ORIGINS", "*")
    monkeypatch.setenv("DEBUG", "false")
    s = Settings(_env_file=None)
    assert "*" not in s.cors_origins_list
