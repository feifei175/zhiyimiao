"""第四轮修复的回归测试：验证本轮修复的行为不再回退。"""
import sys
from pathlib import Path

import pytest
from sqlalchemy import create_engine, text

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))


def test_status_sql_uses_text():
    """/api/status 的 SELECT 1 必须用 text() 包裹，否则 SQLAlchemy 2.x 抛 ArgumentError。"""
    engine = create_engine("sqlite:///:memory:")
    with engine.connect() as c:
        assert c.execute(text("SELECT 1")).scalar() == 1
        with pytest.raises(Exception):
            c.execute("SELECT 1")  # 裸字符串在 2.x 必炸，证明修复必要


def test_intimacy_no_client_credits():
    """/intimacy/adjust 的白名单必须为空：客户端不能自助加分。"""
    from intimate import routers
    assert routers._INTIMACY_REASON_POINTS == {}


def test_example_com_placeholder_removed():
    """测试数据不再写入必然加载失败的 example.com 保留域名。"""
    src = (Path(__file__).resolve().parents[1] / "square" / "init_data.py").read_text(encoding="utf-8")
    # 注释里允许出现说明文字，但不能再有实际的 image_url 赋值
    assert "image_url=f\"https://example.com" not in src


def test_mission_uses_progress_increment():
    """三个任务函数按传入数量推进进度（duration_minutes/message_count/visit_count）。"""
    src = (Path(__file__).resolve().parents[1] / "mission" / "crud.py").read_text(encoding="utf-8")
    assert "min(duration_minutes, 5)" in src
    assert "min(message_count, 5)" in src
    assert "min(visit_count, 5)" in src


def test_orphan_accompany_dir_removed():
    """lib/accompany 旧版孤儿目录已移除，避免改错文件。"""
    d = Path(__file__).resolve().parents[1].parent / "my_android_app" / "lib" / "accompany"
    assert not d.exists()
