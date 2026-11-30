# 知意喵 · 猫咪情感陪伴应用后端 API

基于 **FastAPI + SQLAlchemy 2.0 + PostgreSQL** 的模块化后端服务，为 Flutter 客户端提供认证、个性设置、社区广场、好友关系、亲密记录与任务体系等能力。共 **118 个注册路由**，带交互式 API 文档。

> 配套前端：[知意喵 App（Flutter）](../my_android_app/README.md)

---

## 1. 技术栈

| 层次 | 技术 |
|---|---|
| Web 框架 | FastAPI 0.104 + Uvicorn |
| ORM / 数据库 | SQLAlchemy 2.0 + PostgreSQL（多库拆分，psycopg2） |
| 配置管理 | pydantic-settings + dotenv，敏感配置零默认值 |
| 认证 | 服务端不透明 Token（Token 表 + 过期校验） |
| AI 能力 | 硅基流动 LLM 代理（Qwen/Qwen3.5-4B），密钥仅存后端 |
| 密码安全 | bcrypt（带盐）+ 历史 SHA256 无感升级 |
| 测试 | pytest + httpx TestClient |

## 2. 目录结构

```
auth_backend/
├── main.py            # 应用入口：路由注册、认证、个性设置、系统接口、全局异常处理
├── config.py          # 配置中心（环境变量注入，fail-fast）
├── database.py        # 主库引擎 / 会话
├── security.py        # 密码哈希与校验（bcrypt + 历史兼容）
├── crud.py            # 主库数据访问层
├── models.py          # ORM 模型（用户 / Token / 资料 / 猫咪形象 / 访客…）
├── schemas.py         # Pydantic 请求 / 响应模型
├── middleware.py      # 认证中间件（预留，含限流与安全响应头）
├── square/            # 广场模块：帖子、评论、点赞、礼物、碎片胶囊、成长花园、故事
├── friend/            # 好友模块：申请、互动、亲密度、排行、统计
├── intimate/          # 亲密模块：日记、心情记录、猫咪亲密度
├── mission/           # 任务模块：喵喵币钱包、每日任务、交易流水
├── tests/             # 单元 / 配置测试（10 个用例）
├── .env.example       # 环境变量模板
└── requirements*.txt  # 依赖清单
```

每个业务模块都遵循 `database / models / schemas / crud / routers / init_data` 分层，通过 `include_router` 挂到统一前缀下。**跨模块用户身份联邦**：主库 Token 验证后，各模块按 `auth_user_id` 在自己的库中「查无则建」镜像用户，无需二次注册。

## 3. 快速开始

```bash
# 1) 创建虚拟环境
python -m venv venv
source venv/bin/activate          # Windows: venv\Scripts\activate

# 2) 安装依赖
pip install -r requirements-dev.txt

# 3) 配置环境变量（复制模板并填写真实数据库与密钥）
cp .env.example .env
# 生成密钥：python -c "import secrets;print(secrets.token_urlsafe(48))"

# 4) 启动
python main.py
# 或：uvicorn main:app --reload --port 8000
```

启动后：

- 交互文档：<http://localhost:8000/docs>
- ReDoc：<http://localhost:8000/redoc>
- 健康检查：`GET /api/health`
- 系统状态：`GET /api/status`

## 4. API 概览

| 前缀 | 模块 | 代表接口 |
|---|---|---|
| `/api` | 认证 / 用户 | `POST /register`、`POST /login`、`GET /verify`、`POST /logout` |
| `/api` | 个性设置 | `GET/PUT /profile`、`GET/PUT /cat/appearance`、`GET /stats/today` |
| `/api/square` | 广场 | 帖子流、评论点赞、礼物、碎片胶囊、成长花园、用户故事 |
| `/api/friend` | 好友 | 申请处理、互动、亲密度排行、周/月统计 |
| `/api/intimate` | 亲密 | 日记 CRUD、心情记录、猫咪亲密度、批量同步 |
| `/api/mission` | 任务 / 商城 | 钱包、每日任务、交易流水、统计、商品列表与喵喵币兑换 |
| `/api/chat` | AI 陪伴 | 代理调用硅基流动 Qwen3.5-4B，返回共情式回复 |

认证方式：登录成功后返回 `access_token`，后续请求携带 `?token=...`。Token 存入 `tokens` 表并带过期时间校验。

## 5. 工程要点（面试可讲）

1. **敏感配置零默认值**：数据库口令与签名密钥只从环境变量读取，缺失即启动失败，杜绝“弱密钥悄悄上线”。`.gitignore` 屏蔽 `.env`、`*.db`、`venv/`。
2. **密码平滑升级**：新注册用户走 bcrypt（随机盐）；历史无盐 SHA256 在登录验证通过后自动改写为 bcrypt，用户无感。校验使用常量时间比较防时序侧信道。
3. **模块化单体**：六大领域各自独立分层与数据库，统一入口挂载；`GET /api/status` 实时汇报各模块启用状态与数据库连通性。
4. **统一响应与异常**：自定义 UTF-8 JSONResponse 保证中文不乱码；404 / 400 / 401 / 500 全局处理器返回一致结构与排错建议。
5. **LLM 安全代理**：API Key 只存后端 `.env`，前端不接触密钥；后端限定模型为 Qwen3.5-4B、裁剪历史消息长度、设心理陪伴系统提示词，并做超时/错误分类处理。
6. **可测试性**：配置与密码逻辑脱离数据库，纯单元测试 10 项全部通过（`pytest tests/`）。

## 6. 测试

```bash
pytest tests/ -q
# 10 passed
```

## 7. 已知限制与后续规划

诚实说明，避免演示时踩坑：

- 认证 Token 采用「数据库不透明串 + query 传参」方案，`middleware.py` 中预留了 `Authorization: Bearer` 与限流实现但尚未接入；生产化建议迁移到 OAuth2/JWT 并通过请求头传递。
- ~~任务模块（`mission/`）尚未在主入口注册路由~~ **已修复**：任务模块 17 个路由（含商城）已注册并通过模拟器联调。
- 图片保存 / 分享 / 数据清理 / 备份等接口为演示返回，未接对象存储与定时任务。
- 缺少数据库迁移工具（alembic），表结构通过 `create_all` 创建；生产化应补迁移版本管理。
- 部分 Pydantic v1 写法（`@validator`、`.dict()`）待统一到 v2。

这些是明确的演进方向，不影响当前功能演示。
