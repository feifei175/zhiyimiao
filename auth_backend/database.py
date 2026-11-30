"""主库连接配置：连接串来自环境变量，SQL 回显仅调试模式开启。"""
from sqlalchemy import create_engine
from sqlalchemy.orm import declarative_base, sessionmaker

from config import settings

engine = create_engine(
    settings.DATABASE_URL,
    pool_size=20,
    max_overflow=30,
    pool_pre_ping=True,   # 连接前探活，避免拿到已断开的连接
    pool_recycle=3600,
    echo=settings.DEBUG,  # 仅调试时打印 SQL，生产环境关闭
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
