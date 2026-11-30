# 知意喵（zhiyimiao）

一款以猫咪陪伴为核心的情感陪伴移动应用。用户可以记录心情、与 AI 陪伴小猫对话、经营成长花园与四季家园、在共鸣广场分享故事，并通过好友系统与同好互动。

> **定位：陪伴，而非疗愈。**

## 项目结构

| 目录 | 说明 | 技术栈 |
|---|---|---|
| `my_android_app/` | Flutter 客户端 | Flutter / Dart |
| `auth_backend/` | 后端 API 服务 | FastAPI / SQLAlchemy / PostgreSQL |

## 主要功能

- **账号体系**：手机号注册登录、JWT 鉴权、用户资料
- **首页陪伴**：Q 版猫咪形象、梦幻花海、快捷功能入口
- **AI 陪伴聊天**：后端代理大模型（OpenAI 兼容接口），带思考态与失败重试
- **心情日记**：亲密日记、情绪记录
- **成长花园 / 共鸣广场**：碎片胶囊、用户故事、礼物与标签互动
- **四季家园**：春夏秋冬风景窗、温馨小屋装扮
- **好友系统**：搜索、申请、私聊、亲密度
- **心意商城 / 任务中心**：统一虚拟货币「小鱼干 🐟」

## 本地运行

### 后端

```bash
cd auth_backend
pip install -r requirements.txt
cp .env.example .env       # 然后填写数据库与 LLM 密钥
uvicorn main:app --reload --port 8000
```

`.env` 包含数据库密码、JWT 密钥与第三方 API Key，**已加入 `.gitignore`，切勿提交**。

### 前端

```bash
cd my_android_app
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000   # Android 模拟器
```

## 安全说明

- 所有第三方 API Key 仅存于后端 `.env`，前端不接触密钥。
- 仓库中不含任何真实密钥、数据库文件或软著申报材料。
- 认证采用 `Authorization: Bearer <token>` 请求头。
