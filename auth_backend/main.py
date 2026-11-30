"""知意喵陪伴应用 API 服务入口。

包含认证、个性设置、广场、好友、亲密、任务六大模块。
所有敏感配置来自环境变量，参见 .env.example。
"""
from fastapi import FastAPI, Depends, Header, HTTPException, status, Query, UploadFile, File, Body
from token_utils import get_token_from_request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from fastapi.responses import JSONResponse
from fastapi.encoders import jsonable_encoder
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session
from sqlalchemy import text
from typing import List, Optional, Dict, Any
from datetime import datetime, timedelta
import crud
import schemas
import llm_service
from database import get_db, engine
from config import settings
from models import Base, User, Token
import json
import os
import sys
import traceback

# 添加当前目录到系统路径
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

# 创建自定义的 UTF-8 JSONResponse 类
class UTF8JSONResponse(JSONResponse):
    """自定义JSON响应，确保UTF-8编码"""
    def render(self, content) -> bytes:
        encoded_content = jsonable_encoder(
            content,
            exclude_none=True
        )
        return json.dumps(
            encoded_content, 
            ensure_ascii=False,
            default=str
        ).encode("utf-8")

APP_VERSION = settings.APP_VERSION

app = FastAPI(
    title=settings.APP_NAME,
    description="用户认证、个性设置、广场、好友、亲密、任务模块 API",
    version=APP_VERSION,
    default_response_class=UTF8JSONResponse,
    # 不使用 DEBUG 作为 debug 参数：debug=True 会让 Starlette 把异常堆栈
    # 直接返回客户端（text/plain），绕过所有 exception_handler。
    # 堆栈只在服务端日志输出，由 EXPOSE_TRACEBACK 显式控制是否回显（默认关闭）。
    debug=settings.EXPOSE_TRACEBACK,
)

# 配置一致性检查：统一钱包模块在单个 Session 内跨 mission/square 两库读写，
# 要求它们指向同一个数据库。若按 .env.example 拆成不同库，会在运行时报
# "relation square_users does not exist"，这里提前给出明确告警。
def _check_unified_wallet_db_compat():
    urls = {
        "MISSION_DATABASE_URL": getattr(settings, "MISSION_DATABASE_URL", None),
        "SQUARE_DATABASE_URL": getattr(settings, "SQUARE_DATABASE_URL", None),
    }
    configured = {k: v for k, v in urls.items() if v}
    if not configured:
        return  # 都回退到主库，安全
    distinct = set(configured.values())
    if len(distinct) > 1:
        print("=" * 70)
        print("⚠️  配置警告：统一货币要求 mission 与 square 使用同一个数据库！")
        print("   当前检测到不同的数据库 URL：")
        for k, v in configured.items():
            print(f"     {k} = {v}")
        print("   拆库部署会导致登录/发奖/送礼时报 'square_users 不存在'。")
        print("   请将两者指向同库，或把 unified_currency 改为事件/API 同步。")
        print("=" * 70)

_check_unified_wallet_db_compat()

# CORS：按白名单放行，生产环境禁止 "*" 与 credentials 同时出现
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins_list,
    allow_credentials=True,
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type"],
)

# 上传图片静态目录：广场/亲密模块的 /uploads/<filename> URL 由这里提供访问。
# 必须在所有 API 路由挂载之前注册，避免被 /{id} 之类动态路由误匹配。
try:
    import upload_utils
    _upload_dir = upload_utils.ensure_upload_dir()
    app.mount("/uploads", StaticFiles(directory=str(_upload_dir)), name="uploads")
except Exception as _e:
    print(f"⚠️  上传目录挂载失败: {_e}")

# ============== 解决导入问题的方法 ==============

HAS_SQUARE_MODULE = False
HAS_FRIEND_MODULE = False
HAS_INTIMATE_MODULE = False
HAS_MISSION_MODULE = False
square_router = None
friend_router = None
mission_router = None
intimate_router = None

def init_square_module():
    """延迟初始化广场模块，避免导入冲突"""
    global HAS_SQUARE_MODULE, square_router
    
    try:
        # 方法1：使用绝对导入
        from square import routers
        
        # 创建新的路由器实例，而不是直接导入router
        square_router = routers.router
        
        HAS_SQUARE_MODULE = True
        print("✅ 广场模块导入成功")
        
        # 创建广场数据库表
        from square.database import Base as SquareBase, engine as square_engine
        SquareBase.metadata.create_all(bind=square_engine)
        print("✅ 广场数据库表创建完成")

        # create_all 不会给已存在的表补约束。这里幂等地补齐 favorites 的复合唯一约束，
        # 防止并发重复收藏（模型里已声明，但存量库需要这条迁移）。
        try:
            with square_engine.begin() as conn:
                from sqlalchemy import text as _text
                has_constraint = conn.execute(_text(
                    "SELECT 1 FROM pg_constraint WHERE conname = 'uq_favorite'"
                )).scalar() if square_engine.url.get_backend_name() == "postgresql" else True
                if not has_constraint:
                    conn.execute(_text(
                        "ALTER TABLE favorites ADD CONSTRAINT uq_favorite "
                        "UNIQUE (user_id, item_type, item_id)"
                    ))
                    print("✅ 补齐 favorites 唯一约束")
        except Exception as e:
            print(f"⚠️  补齐 favorites 约束失败（不影响启动）: {e}")

        return True
        
    except ImportError as e:
        print(f"⚠️  警告：无法导入广场模块: {e}")
        return False
    except Exception as e:
        print(f"⚠️  警告：导入广场模块时出错: {e}")
        import traceback
        traceback.print_exc()
        return False

def init_friend_module():
    """延迟初始化好友模块"""
    global HAS_FRIEND_MODULE, friend_router
    
    try:
        # 尝试导入好友模块
        from friend import routers
        friend_router = routers.router
        
        HAS_FRIEND_MODULE = True
        print("✅ 好友模块导入成功")
        
        # 创建好友数据库表
        from friend.database import Base as FriendBase, engine as friend_engine
        FriendBase.metadata.create_all(bind=friend_engine)
        print("✅ 好友数据库表创建完成")
        
        return True
        
    except ImportError as e:
        print(f"⚠️  警告：无法导入好友模块: {e}")
        return False
    except Exception as e:
        print(f"⚠️  警告：导入好友模块时出错: {e}")
        import traceback
        traceback.print_exc()
        return False

def init_intimate_module():
    """延迟初始化亲密模块"""
    global HAS_INTIMATE_MODULE, intimate_router
    
    try:
        # 尝试导入亲密模块
        from intimate import routers
        intimate_router = routers.router
        
        HAS_INTIMATE_MODULE = True
        print("✅ 亲密模块导入成功")
        
        # 创建亲密数据库表
        from intimate.database import Base as IntimateBase, engine as intimate_engine
        IntimateBase.metadata.create_all(bind=intimate_engine)
        print("✅ 亲密数据库表创建完成")
        
        return True
        
    except ImportError as e:
        print(f"⚠️  警告：无法导入亲密模块: {e}")
        return False
    except Exception as e:
        print(f"⚠️  警告：导入亲密模块时出错: {e}")
        import traceback
        traceback.print_exc()
        return False

def init_mission_module():
    """延迟初始化任务模块"""
    global HAS_MISSION_MODULE, mission_router

    try:
        from mission import routers
        mission_router = routers.router
        HAS_MISSION_MODULE = True
        print("✅ 任务模块导入成功")

        from mission.database import Base as MissionBase, engine as mission_engine
        MissionBase.metadata.create_all(bind=mission_engine)
        print("✅ 任务数据库表创建完成")
        return True
    except ImportError as e:
        print(f"⚠️  警告：无法导入任务模块: {e}")
        return False
    except Exception as e:
        print(f"⚠️  警告：导入任务模块时出错: {e}")
        import traceback
        traceback.print_exc()
        return False

# 初始化模块
print("\n" + "="*60)
print("正在初始化模块...")
print("="*60)

# 初始化广场模块
if init_square_module():
    # 注册广场路由
    app.include_router(
        square_router,
        prefix="/api/square",
        tags=["广场模块"]
    )
    print("✅ 广场路由已注册")
else:
    print("⚠️  广场模块未启用")

# 初始化好友模块
if init_friend_module():
    # 注册好友路由
    app.include_router(
        friend_router,
        prefix="/api/friend",
        tags=["好友模块"]
    )
    print("✅ 好友路由已注册")
else:
    print("⚠️  好友模块未启用")

# 初始化亲密模块
if init_intimate_module():
    # 注册亲密路由
    app.include_router(
        intimate_router,
        prefix="/api/intimate",
        tags=["亲密模块"]
    )
    print("✅ 亲密路由已注册")

# 初始化任务模块
if init_mission_module():
    app.include_router(
        mission_router,
        prefix="/api/mission",
        tags=["任务模块"]
    )
    print("✅ 任务路由已注册")
else:
    print("⚠️  任务模块未启用")

# ============== 创建主数据库表 ==============

try:
    Base.metadata.create_all(bind=engine)
    print("✅ 主数据库表创建完成")
except Exception as e:
    print(f"❌ 创建主数据库表失败: {e}")

# 打印启动信息
print("\n" + "="*60)
print("知意喵陪伴应用API服务启动")
print("="*60)
print(f"服务地址: http://localhost:8000")
print(f"API文档: http://localhost:8000/docs")
print(f"ReDoc文档: http://localhost:8000/redoc")
print(f"广场模块: {'✅ 已启用' if HAS_SQUARE_MODULE else '⚠️  未启用'}")
print(f"好友模块: {'✅ 已启用' if HAS_FRIEND_MODULE else '⚠️  未启用'}")
print(f"亲密模块: {'✅ 已启用' if HAS_INTIMATE_MODULE else '⚠️  未启用'}")
print(f"任务模块: {'✅ 已启用' if HAS_MISSION_MODULE else '⚠️  未启用'}")
print("数据库: PostgreSQL")
print("="*60 + "\n")

# ============== 主认证API ==============

@app.get("/", tags=["系统"])
def read_root():
    """根路径，显示系统状态"""
    modules = ["认证系统", "个性设置"]
    if HAS_SQUARE_MODULE:
        modules.append("广场模块")
    if HAS_FRIEND_MODULE:
        modules.append("好友模块")
    if HAS_INTIMATE_MODULE:
        modules.append("亲密模块")
    if HAS_MISSION_MODULE:
        modules.append("任务模块")

    return {
        "message": f"{settings.APP_NAME} API 服务运行中",
        "version": APP_VERSION,
        "modules": modules,
        "docs_url": "/docs",
        "redoc_url": "/redoc",
        "timestamp": datetime.now().isoformat()
    }

@app.post("/api/register", response_model=schemas.UserResponse, tags=["认证"])
def register(user: schemas.UserCreate, db: Session = Depends(get_db)):
    """用户注册"""
    db_user = crud.get_user_by_phone(db, phone=user.phone)
    if db_user:
        raise HTTPException(status_code=400, detail="该手机号已被注册")
    return crud.create_user(db=db, user=user)

@app.post("/api/login", response_model=schemas.Token, tags=["认证"])
def login(login_data: schemas.UserLogin, db: Session = Depends(get_db)):
    """用户登录"""
    user = crud.authenticate_user(db, login_data.phone, login_data.password)
    if not user:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="手机号或密码错误",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # 历史 SHA256 密码在验证通过后自动升级为 bcrypt，用户无感
    if crud.needs_rehash(user.hashed_password):
        crud.upgrade_password_hash(db, user.id, login_data.password)

    access_token = crud.create_access_token(db, user.id)
    
    return {
        "access_token": access_token,
        "token_type": "bearer",
        "phone": user.phone,
        "username": user.username,
        "user_id": user.id
    }

@app.get("/api/verify", tags=["认证"])
def verify_token_endpoint(token: str = Depends(get_token_from_request), db: Session = Depends(get_db)):
    """验证Token"""
    user_id = crud.verify_token(db, token)
    if not user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token无效或已过期"
        )
    return {"valid": True, "user_id": user_id}

@app.post("/api/logout", tags=["认证"])
def logout(token: str = Depends(get_token_from_request), db: Session = Depends(get_db)):
    """退出登录"""
    crud.delete_token(db, token)
    return {"message": "退出登录成功"}

@app.get("/api/users", response_model=List[schemas.UserResponse], tags=["用户"])
def get_users(
    skip: int = Query(0, ge=0, description="偏移量，不能为负"),
    limit: int = Query(100, ge=1, le=200, description="每页条数，1-200"),
    db: Session = Depends(get_db),
    token: str = Depends(get_token_from_request),
):
    """获取用户列表（需登录，仅返回脱敏公开字段）"""
    user_id = crud.verify_token(db, token)
    if not user_id:
        raise HTTPException(status_code=401, detail="Token无效或已过期")
    # UserResponse 不含 hashed_password，天然脱敏；仍要求登录避免 PII 泄露
    users = db.query(User).offset(skip).limit(limit).all()
    return users

@app.get("/api/health", tags=["系统"])
def health_check():
    """健康检查"""
    status_info = {
        "status": "ok", 
        "service": "auth_api", 
        "timestamp": datetime.now().isoformat(),
        "modules": {
            "authentication": "active",
            "personalization": "active",
            "square": "active" if HAS_SQUARE_MODULE else "inactive",
            "friend": "active" if HAS_FRIEND_MODULE else "inactive",
            "intimate": "active" if HAS_INTIMATE_MODULE else "inactive",
            "mission": "active" if HAS_MISSION_MODULE else "inactive"
        },
        "database": "PostgreSQL"
    }
    return status_info

# ============== 个性设置相关API ==============

@app.get("/api/profile", response_model=schemas.ProfileResponse, tags=["个性设置"])
def get_profile(
    db: Session = Depends(get_db),
    token: str = Depends(get_token_from_request)
):
    """获取用户个人资料"""
    user_id = crud.verify_token(db, token)
    if not user_id:
        raise HTTPException(status_code=401, detail="Token无效或已过期")
    
    profile = crud.get_user_profile(db, user_id)
    if not profile:
        profile = crud.create_user_profile(db, user_id)
    
    return profile

@app.put("/api/profile", response_model=schemas.ProfileResponse, tags=["个性设置"])
def update_profile(
    profile_data: schemas.ProfileUpdate,
    db: Session = Depends(get_db),
    token: str = Depends(get_token_from_request)
):
    """更新用户个人资料"""
    user_id = crud.verify_token(db, token)
    if not user_id:
        raise HTTPException(status_code=401, detail="Token无效或已过期")
    
    updated_profile = crud.update_user_profile(db, user_id, profile_data.dict(exclude_unset=True))
    return updated_profile

@app.get("/api/visitors/recent", response_model=List[schemas.VisitorRecordResponse], tags=["个性设置"])
def get_recent_visitors(
    limit: int = Query(10, ge=1, le=50),
    db: Session = Depends(get_db),
    token: str = Depends(get_token_from_request)
):
    """获取最近访客"""
    user_id = crud.verify_token(db, token)
    if not user_id:
        raise HTTPException(status_code=401, detail="Token无效或已过期")
    
    visitors = crud.get_recent_visitors(db, user_id, limit)
    
    formatted_visitors = []
    for visitor in visitors:
        visitor_user = crud.get_user_by_id(db, visitor.visitor_id)
        formatted_visitors.append({
            "id": visitor.id,
            "visitor_id": visitor.visitor_id,
            "visitor_name": visitor_user.username if visitor_user else f"用户{visitor.visitor_id}",
            "visitor_avatar": None,
            "visit_time": visitor.visit_time,
            "duration": visitor.duration,
            "is_new": visitor.is_new
        })
    
    return formatted_visitors

@app.get("/api/stats/today", response_model=schemas.TodayStatsResponse, tags=["个性设置"])
def get_today_stats(
    db: Session = Depends(get_db),
    token: str = Depends(get_token_from_request)
):
    """获取今日统计"""
    user_id = crud.verify_token(db, token)
    if not user_id:
        raise HTTPException(status_code=401, detail="Token无效或已过期")
    
    total_visitors = crud.get_today_visitors_count(db, user_id)
    new_visitors = crud.get_today_new_visitors_count(db, user_id)
    profile = crud.get_user_profile(db, user_id)
    if not profile:
        profile = crud.create_user_profile(db, user_id)
    
    current_exp = profile.experience
    current_level = profile.level
    next_level_exp = current_level * 100
    progress = (current_exp % 100) / 100 * 100 if current_exp > 0 else 0
    
    return {
        "total_visitors": total_visitors,
        "new_visitors": new_visitors,
        "level": current_level,
        "experience": current_exp,
        "next_level_exp": next_level_exp,
        "progress_percentage": progress
    }

@app.get("/api/level/rewards", response_model=List[schemas.LevelRewardResponse], tags=["个性设置"])
def get_level_rewards(
    level: Optional[int] = None,
    db: Session = Depends(get_db)
):
    """获取等级奖励"""
    rewards = crud.get_level_rewards(db, level)
    return rewards

@app.get("/api/titles", response_model=schemas.TitlesResponse, tags=["个性设置"])
def get_titles(
    db: Session = Depends(get_db),
    token: str = Depends(get_token_from_request)
):
    """获取称号列表"""
    user_id = crud.verify_token(db, token)
    if not user_id:
        raise HTTPException(status_code=401, detail="Token无效或已过期")
    
    titles = crud.get_user_titles(db)
    profile = crud.get_user_profile(db, user_id)
    current_title = profile.title if profile else "萌新"
    
    unlock_conditions = {
        "萌新": "注册即可获得",
        "达人": "等级达到5级",
        "大佬": "等级达到10级",
        "VIP": "充值会员",
        "管理员": "系统授予"
    }
    
    return {
        "titles": titles,
        "current_title": current_title,
        "unlock_conditions": unlock_conditions
    }

@app.post("/api/experience/add", tags=["个性设置"])
def add_experience(
    amount: int = Query(..., ge=1, le=1000),
    db: Session = Depends(get_db),
    token: str = Depends(get_token_from_request)
):
    """增加经验值"""
    user_id = crud.verify_token(db, token)
    if not user_id:
        raise HTTPException(status_code=401, detail="Token无效或已过期")
    
    profile, upgraded = crud.increase_user_experience(db, user_id, amount)
    
    response = {
        "message": "经验值增加成功",
        "current_experience": profile.experience,
        "current_level": profile.level,
        "added_experience": amount
    }
    
    if upgraded:
        response["upgraded"] = True
        response["new_level"] = profile.level
        response["message"] = f"恭喜升级到{profile.level}级！"
    
    return response

@app.post("/api/visit/{user_id}", tags=["个性设置"])
def visit_user(
    user_id: int,
    db: Session = Depends(get_db),
    token: str = Depends(get_token_from_request)
):
    """访问用户"""
    visitor_id = crud.verify_token(db, token)
    if not visitor_id:
        raise HTTPException(status_code=401, detail="Token无效或已过期")
    
    if visitor_id == user_id:
        raise HTTPException(status_code=400, detail="不能访问自己")
    
    user = crud.get_user_by_id(db, user_id)
    if not user:
        raise HTTPException(status_code=404, detail="用户不存在")
    
    record = crud.add_visitor_record(db, user_id, visitor_id)
    
    return {
        "message": "访问成功",
        "visited_user_id": user_id,
        "visited_user_name": user.username,
        "visit_time": record.visit_time,
        "is_new_visitor": record.is_new
    }

# ============== 广场管理API ==============

if HAS_SQUARE_MODULE:
    @app.post("/api/square/init", tags=["系统管理"])
    def init_square_data_endpoint(
        token: str = Depends(get_token_from_request),
        db: Session = Depends(get_db)
    ):
        """初始化广场数据（危险操作：会清空全站数据，默认禁用）"""
        if os.getenv("ENABLE_DATA_INIT", "false").strip().lower() not in ("1", "true", "yes"):
            raise HTTPException(
                status_code=403,
                detail="数据初始化接口已禁用（如需启用，请在服务端设置 ENABLE_DATA_INIT=true）"
            )
        _require_admin(token, db)

        try:
            from square.database import SessionLocal as SquareSessionLocal
            from square.init_data import init_square_data
            
            square_db = SquareSessionLocal()
            init_square_data(square_db)
            square_db.close()
            return {"success": True, "message": "广场数据初始化成功"}
        except Exception as e:
            return {"success": False, "message": f"初始化失败: {str(e)}"}

# ============== 好友管理API ==============

if HAS_FRIEND_MODULE:
    @app.post("/api/friend/init", tags=["系统管理"])
    def init_friend_data_endpoint(
        authorization: Optional[str] = Header(None, alias="Authorization"),
        x_auth_token: Optional[str] = Header(None, alias="X-Auth-Token"),
        legacy_token: Optional[str] = Query(None, alias="token", description="兼容旧客户端"),
        db: Session = Depends(get_db)
    ):
        """初始化好友数据（危险操作：会清空全站好友关系/申请/互动/通知，默认禁用）"""
        # 安全：该接口会清空全站好友数据，默认禁止调用。
        # 仅当服务端显式设置环境变量 ENABLE_DATA_INIT=true 时才允许，用于本地开发/数据迁移。
        if os.getenv("ENABLE_DATA_INIT", "false").strip().lower() not in ("1", "true", "yes"):
            raise HTTPException(
                status_code=403,
                detail="数据初始化接口已禁用（如需启用，请在服务端设置 ENABLE_DATA_INIT=true）"
            )
        token = None
        if authorization:
            token = authorization[7:].strip() if authorization.lower().startswith("bearer ") else authorization.strip()
        elif x_auth_token:
            token = x_auth_token.strip()
        else:
            token = legacy_token
        if not token:
            raise HTTPException(status_code=401, detail="未提供认证令牌")
        _require_admin(token, db)

        try:
            from friend.database import SessionLocal as FriendSessionLocal
            from friend.init_data import init_friend_data
            
            friend_db = FriendSessionLocal()
            init_friend_data(friend_db)
            friend_db.close()
            return {"success": True, "message": "好友数据初始化成功"}
        except Exception as e:
            print(f"初始化好友数据失败: {e}")
            import traceback
            traceback.print_exc()
            return {"success": False, "message": f"初始化失败: {str(e)}"}

# ============== 亲密管理API ==============

if HAS_INTIMATE_MODULE:
    @app.post("/api/intimate/init", tags=["系统管理"])
    def init_intimate_data_endpoint(
        token: str = Depends(get_token_from_request),
        db: Session = Depends(get_db)
    ):
        """初始化亲密数据（危险操作：会清空全站数据，默认禁用）"""
        if os.getenv("ENABLE_DATA_INIT", "false").strip().lower() not in ("1", "true", "yes"):
            raise HTTPException(
                status_code=403,
                detail="数据初始化接口已禁用（如需启用，请在服务端设置 ENABLE_DATA_INIT=true）"
            )
        _require_admin(token, db)

        try:
            from intimate.database import SessionLocal as IntimateSessionLocal
            from intimate.init_data import init_intimate_data
            
            intimate_db = IntimateSessionLocal()
            init_intimate_data(intimate_db)
            intimate_db.close()
            return {"success": True, "message": "亲密数据初始化成功"}
        except Exception as e:
            print(f"初始化亲密数据失败: {e}")
            import traceback
            traceback.print_exc()
            return {"success": False, "message": f"初始化失败: {str(e)}"}

# ============== 通用API ==============

# ============== AI 陪伴聊天（后端代理硅基流动 LLM） ==============

class ChatRequest(BaseModel):
    message: str = Field(..., min_length=1, max_length=2000, description="用户消息")
    history: List[Dict[str, Any]] = Field(default_factory=list, description="最近对话历史")
    token: Optional[str] = Field(None, description="认证令牌（兼容 query 传参）")


@app.post("/api/chat", tags=["AI 陪伴"])
def ai_chat(
    request: ChatRequest,
    db: Session = Depends(get_db),
    token: Optional[str] = Depends(get_token_from_request),
):
    """AI 陪伴对话：后端持有 API Key 代理调用 LLM，前端不接触密钥。"""
    auth_token = request.token or token
    if not auth_token or not crud.verify_token(db, auth_token):
        raise HTTPException(status_code=401, detail="Token无效或已过期")

    try:
        reply = llm_service.chat_completion(request.message, request.history)
    except RuntimeError as exc:
        raise HTTPException(status_code=503, detail=str(exc))

    return {
        "reply": reply,
        "model": settings.LLM_MODEL,
        "timestamp": datetime.now().isoformat(),
    }


def _require_admin(token: str, db: Session) -> int:
    """校验管理员权限：token 有效且手机号在 ADMIN_PHONES 白名单中。"""
    user_id = crud.verify_token(db, token)
    if not user_id:
        raise HTTPException(status_code=401, detail="Token无效或已过期")
    admins = {p.strip() for p in settings.ADMIN_PHONES.split(",") if p.strip()}
    if not admins:
        raise HTTPException(status_code=403, detail="未配置管理员白名单")
    user = db.query(User).filter(User.id == user_id).first()
    if not user or user.phone not in admins:
        raise HTTPException(status_code=403, detail="需要管理员权限")
    return user_id


@app.get("/api/ping", tags=["系统"])
def ping():
    """心跳检测"""
    return {"message": "pong", "timestamp": datetime.now().isoformat()}

@app.get("/api/status", tags=["系统"])
def get_system_status():
    """获取系统状态"""
    modules_status = {
        "main": "active",
        "square": "active" if HAS_SQUARE_MODULE else "inactive",
        "friend": "active" if HAS_FRIEND_MODULE else "inactive",
        "intimate": "active" if HAS_INTIMATE_MODULE else "inactive"
    }
    
    # 获取各个模块的信息
    modules_info = []
    
    # 主系统信息
    modules_info.append({
        "name": "主系统",
        "status": "active",
        "endpoints": ["/api/register", "/api/login", "/api/profile"],
        "description": "用户认证和基础功能"
    })
    
    # 广场模块信息
    if HAS_SQUARE_MODULE:
        modules_info.append({
            "name": "广场模块",
            "status": "active",
            "endpoints": ["/api/square/posts", "/api/square/capsule", "/api/square/garden", "/api/square/stories"],
            "description": "社区交流和内容分享"
        })
    
    # 好友模块信息
    if HAS_FRIEND_MODULE:
        modules_info.append({
            "name": "好友模块",
            "status": "active",
            "endpoints": ["/api/friend/list", "/api/friend/requests", "/api/friend/search", "/api/friend/stats"],
            "description": "好友关系和社交互动"
        })
    
    # 亲密模块信息
    if HAS_INTIMATE_MODULE:
        modules_info.append({
            "name": "亲密模块",
            "status": "active",
            "endpoints": ["/api/intimate/diary", "/api/intimate/mood", "/api/intimate/intimacy", "/api/intimate/stats"],
            "description": "日记记录和心情管理"
        })
    
    # 检查数据库连接
    database_status = "unknown"
    try:
        db = next(get_db())
        # SQLAlchemy 2.x 要求裸 SQL 必须包在 text() 里，否则抛 ArgumentError
        db.execute(text("SELECT 1"))
        database_status = "connected"
        db.close()
    except Exception as e:
        database_status = f"error: {str(e)[:50]}"
    
    return {
        "system": settings.APP_NAME,
        "version": APP_VERSION,
        "status": "running",
        "modules": modules_status,
        "modules_info": modules_info,
        "database": {
            "type": "PostgreSQL",
            "status": database_status
        },
        "uptime": datetime.now().isoformat(),
        "timestamp": datetime.now().timestamp(),
        "docs": {
            "swagger": "/docs",
            "redoc": "/redoc"
        }
    }

# ============== 模块间集成API ==============

@app.get("/api/user/{user_id}/basic-info", tags=["集成"])
def get_user_basic_info(
    user_id: int,
    db: Session = Depends(get_db),
    token: str = Depends(get_token_from_request)
):
    """获取用户基本信息（用于模块间调用）"""
    # 验证token
    current_user_id = crud.verify_token(db, token)
    if not current_user_id:
        raise HTTPException(status_code=401, detail="Token无效或已过期")

    # 水平越权防护：该接口返回手机号等 PII，只允许查询自己的信息。
    # 模块间内部调用应走服务层，而不是暴露给任意登录用户枚举 user_id。
    if user_id != current_user_id:
        raise HTTPException(status_code=403, detail="无权查看其他用户的基本信息")

    # 获取用户信息
    user = crud.get_user_by_id(db, user_id)
    if not user:
        raise HTTPException(status_code=404, detail="用户不存在")
    
    # 获取个人资料
    profile = crud.get_user_profile(db, user_id)
    if not profile:
        profile = crud.create_user_profile(db, user_id)
    
    basic_info = {
        "id": user.id,
        "phone": user.phone,
        "username": user.username,
        "profile": {
            "nickname": profile.nickname,
            "title": profile.title,
            "level": profile.level,
            "experience": profile.experience,
            "avatar_url": profile.avatar_url,
            "bio": profile.bio,
            "cat_name": profile.cat_name,
            "cat_nickname": profile.cat_nickname
        }
    }
    
    # 尝试获取各个模块的附加信息
    try:
        # 获取广场用户信息
        if HAS_SQUARE_MODULE:
            from square.database import SessionLocal as SquareSessionLocal
            from square import crud as square_crud
            
            square_db = SquareSessionLocal()
            try:
                square_user = square_crud.get_square_user_by_auth_id(square_db, user_id)
                if square_user:
                    basic_info["square"] = {
                        "fish_coins": square_user.fish_coins,
                        "level": square_user.level,
                        "experience": square_user.experience
                    }
            finally:
                square_db.close()
    except Exception as e:
        print(f"获取广场用户信息失败: {e}")
    
    try:
        # 获取亲密用户信息
        if HAS_INTIMATE_MODULE:
            from intimate.database import SessionLocal as IntimateSessionLocal
            from intimate import crud as intimate_crud
            
            intimate_db = IntimateSessionLocal()
            try:
                intimate_user = intimate_crud.get_intimate_user(intimate_db, user_id)
                if intimate_user:
                    basic_info["intimate"] = {
                        "intimacy_level": intimate_user.intimacy_level,
                        "total_intimacy": intimate_user.total_intimacy
                    }
            finally:
                intimate_db.close()
    except Exception as e:
        print(f"获取亲密用户信息失败: {e}")
    
    return basic_info

# ============== 数据导出API ==============

@app.get("/api/export/user-data", tags=["数据管理"])
def export_user_data(
    db: Session = Depends(get_db),
    token: str = Depends(get_token_from_request)
):
    """导出用户数据"""
    user_id = crud.verify_token(db, token)
    if not user_id:
        raise HTTPException(status_code=401, detail="Token无效或已过期")
    
    # 获取用户信息
    user = crud.get_user_by_id(db, user_id)
    profile = crud.get_user_profile(db, user_id)
    
    # 获取访客记录
    visitors = crud.get_recent_visitors(db, user_id, limit=50)
    
    # 构建导出数据
    export_data = {
        "user_info": {
            "id": user.id,
            "phone": user.phone,
            "username": user.username,
            "created_at": user.created_at.isoformat() if user.created_at else None
        },
        "profile": {
            "nickname": profile.nickname if profile else None,
            "title": profile.title if profile else None,
            "level": profile.level if profile else None,
            "experience": profile.experience if profile else None,
            "bio": profile.bio if profile else None,
            "cat_name": profile.cat_name if profile else None,
            "cat_nickname": profile.cat_nickname if profile else None
        } if profile else None,
        "visitors": [
            {
                "visitor_id": v.visitor_id,
                "visit_time": v.visit_time.isoformat() if v.visit_time else None,
                "duration": v.duration,
                "is_new": v.is_new
            }
            for v in visitors
        ] if visitors else [],
        "export_time": datetime.now().isoformat(),
        "export_version": "1.0"
    }
    
    # 尝试导出各个模块的数据
    try:
        # 导出广场数据
        if HAS_SQUARE_MODULE:
            from square.database import SessionLocal as SquareSessionLocal
            from square import crud as square_crud
            
            square_db = SquareSessionLocal()
            try:
                square_user = square_crud.get_square_user_by_auth_id(square_db, user_id)
                if square_user:
                    export_data["square"] = {
                        "fish_coins": square_user.fish_coins,
                        "level": square_user.level,
                        "experience": square_user.experience
                    }
            finally:
                square_db.close()
    except Exception as e:
        print(f"导出广场数据失败: {e}")
    
    try:
        # 导出亲密数据
        if HAS_INTIMATE_MODULE:
            from intimate.database import SessionLocal as IntimateSessionLocal
            from intimate import crud as intimate_crud
            
            intimate_db = IntimateSessionLocal()
            try:
                intimate_user = intimate_crud.get_intimate_user(intimate_db, user_id)
                if intimate_user:
                    export_data["intimate"] = {
                        "intimacy_level": intimate_user.intimacy_level,
                        "total_intimacy": intimate_user.total_intimacy
                    }
                    
                    # 获取日记数据
                    diaries, _ = intimate_crud.get_diary_entries(intimate_db, intimate_user.id, page=1, page_size=100)
                    export_data["diaries"] = [
                        {
                            "title": d.title,
                            "content": d.content[:100] + "..." if len(d.content) > 100 else d.content,
                            "mood": d.mood,
                            "created_at": d.created_at.isoformat() if d.created_at else None
                        }
                        for d in diaries
                    ]
                    
                    # 获取心情记录
                    moods, _ = intimate_crud.get_mood_records(intimate_db, intimate_user.id, page=1, page_size=100)
                    export_data["mood_records"] = [
                        {
                            "mood": m.mood,
                            "score": m.score,
                            "note": m.note,
                            "created_at": m.created_at.isoformat() if m.created_at else None
                        }
                        for m in moods
                    ]
            finally:
                intimate_db.close()
    except Exception as e:
        print(f"导出亲密数据失败: {e}")
    
    return export_data

# ============== 系统维护API ==============
# 说明：原先的 /api/maintenance/cleanup 与 /api/maintenance/backup 是空壳模拟接口
# （GET 声称执行清理/备份但无任何实际逻辑，前端也未调用），已移除以免误导。
# 真实的数据清理与备份应作为后台任务实现，并通过 POST 触发。

# ============== 错误处理 ==============

@app.exception_handler(404)
async def not_found_handler(request, exc):
    """处理404错误"""
    return JSONResponse(
        status_code=404,
        content={
            "success": False,
            "error": "资源未找到",
            "path": request.url.path,
            "message": "请求的资源不存在，请检查URL是否正确",
            "suggestions": [
                "检查API端点是否正确",
                "确认资源ID是否存在",
                "查看API文档获取正确端点"
            ],
            "available_modules": {
                "main": "/api/*",
                "square": "/api/square/*" if HAS_SQUARE_MODULE else "未启用",
                "friend": "/api/friend/*" if HAS_FRIEND_MODULE else "未启用",
                "intimate": "/api/intimate/*" if HAS_INTIMATE_MODULE else "未启用"
            }
        }
    )

@app.exception_handler(400)
async def bad_request_handler(request, exc):
    """处理400错误"""
    return JSONResponse(
        status_code=400,
        content={
            "success": False,
            "error": "请求参数错误",
            "path": request.url.path,
            "message": str(exc.detail) if hasattr(exc, 'detail') else "请求参数不正确",
            "suggestions": [
                "检查请求参数是否符合要求",
                "查看API文档了解参数格式",
                "确认参数类型是否正确"
            ]
        }
    )

@app.exception_handler(401)
async def unauthorized_handler(request, exc):
    """处理401错误"""
    return JSONResponse(
        status_code=401,
        content={
            "success": False,
            "error": "未授权访问",
            "path": request.url.path,
            "message": str(exc.detail) if hasattr(exc, 'detail') else "需要有效的认证令牌",
            "suggestions": [
                "请先登录获取有效token",
                "检查token是否已过期",
                "确认token是否在请求头或参数中"
            ],
            "login_endpoint": "/api/login",
            "register_endpoint": "/api/register"
        }
    )

@app.exception_handler(500)
async def internal_error_handler(request, exc):
    """处理500错误"""
    import traceback
    error_traceback = traceback.format_exc() if settings.EXPOSE_TRACEBACK else "详细错误信息已隐藏"
    
    return JSONResponse(
        status_code=500,
        content={
            "success": False,
            "error": "服务器内部错误",
            "path": request.url.path,
            "message": "服务器遇到意外错误，请稍后重试",
            "timestamp": datetime.now().isoformat(),
            "error_id": f"ERR_{int(datetime.now().timestamp())}",
            "support": {
                "email": "support@zhiyimiao.com",
                "docs": "/docs",
                "status_page": "/api/status"
            }
        }
    )

@app.exception_handler(Exception)
async def unhandled_exception_handler(request, exc):
    """兜底所有未捕获异常：服务端记日志，客户端只收通用提示（防信息泄露）。"""
    import traceback
    # 详细堆栈只写服务端日志，不返回客户端
    print(f"[Unhandled] {request.method} {request.url.path}: {type(exc).__name__}: {exc}")
    traceback.print_exc()
    return JSONResponse(
        status_code=500,
        content={
            "success": False,
            "error": "服务器内部错误",
            "path": request.url.path,
            "message": "服务暂时不可用，请稍后重试",
            "timestamp": datetime.now().isoformat(),
        },
    )

# ============== 启动服务 ==============

if __name__ == "__main__":
    import uvicorn
    
    # 确保工作目录正确
    os.chdir(os.path.dirname(os.path.abspath(__file__)))
    
    # 检查必要的目录
    print("\n检查系统状态...")
    print(f"当前工作目录: {os.getcwd()}")
    print(f"Python路径: {sys.path[:3]}")
    
    # 检查模块目录是否存在
    module_dirs = ["square", "friend", "intimate"]
    for module_dir in module_dirs:
        module_path = os.path.join(os.getcwd(), module_dir)
        if os.path.exists(module_path):
            print(f"✅ {module_dir}模块目录存在")
        else:
            print(f"⚠️  {module_dir}模块目录不存在")
    
    # 启动服务器
    print("\n启动服务器...")
    print("="*60)
    print("服务正在启动，请稍候...")
    print("="*60)
    
    try:
        uvicorn.run(
            app, 
            host="0.0.0.0", 
            port=8000,
            log_level="info",
            reload=False,
            access_log=True
        )
    except Exception as e:
        print(f"\n❌ 服务器启动失败: {e}")
        print("可能的原因:")
        print("1. 端口8000已被占用")
        print("2. 数据库连接失败")
        print("3. 模块导入错误")
        print("\n请检查:")
        print("- 数据库是否可达（检查 .env 中的 DATABASE_URL）")
        print("- 各业务库连接串是否已按 .env.example 配置")
        print("- 确保所有模块目录存在")
        import traceback
        traceback.print_exc()