"""intimate 模块数据库连接。

专属库地址来自环境变量 INTIMATE_DATABASE_URL；未配置时回退到主库，便于本地单库运行。
"""
from sqlalchemy import create_engine
from sqlalchemy.orm import declarative_base, sessionmaker

from config import settings

INTIMATE_DATABASE_URL = getattr(settings, "INTIMATE_DATABASE_URL") or settings.DATABASE_URL

engine = create_engine(
    INTIMATE_DATABASE_URL,
    pool_size=10,
    max_overflow=20,
    pool_pre_ping=True,
    pool_recycle=3600,
    echo=settings.DEBUG,
)

SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

Base = declarative_base()


def get_db():
    """FastAPI 依赖：请求级会话，异常时自动回滚，结束必定关闭。"""
    db = SessionLocal()
    try:
        yield db
    except Exception:
        db.rollback()
        raise
    finally:
        db.close()
