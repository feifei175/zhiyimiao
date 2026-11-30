# 知意喵 · 猫咪情感陪伴社区 App（Flutter 客户端）

一款面向情感陪伴场景的移动应用前端，采用 Flutter 单代码库构建。以「猫咪陪伴 + 心情记录 + 暖心社区」为主线，包含 **登录注册、好友社交、共鸣广场、亲密日记、个性装扮、专注陪伴** 六大模块，与配套 FastAPI 后端联调。

> 配套后端：[知意喵后端 API](../auth_backend/README.md)

---

## 1. 技术栈

| 层次 | 选型 |
|---|---|
| UI 框架 | Flutter 3.38 / Dart 3.10，Material 3 |
| 网络层 | Dio + http（分模块 Service 封装） |
| 本地存储 | SharedPreferences（Token、登录态、日记/心情离线队列） |
| 交互反馈 | flutter_easyloading、flutter_rating_bar、audioplayers |
| 测试 | flutter_test（配置单测 + 启动冒烟） |

## 2. 功能与页面结构

```
lib/
├── main.dart                    # 应用入口与全局主题
├── utils/constants.dart         # 统一配置（API 地址可由 dart-define 注入）
├── services/                    # 网络服务层
│   ├── auth_service.dart        # 登录/注册/Token 持久化
│   ├── square_api_service.dart  # 广场（帖子、胶囊、花园、故事）
│   ├── friend_api_service.dart  # 好友关系与互动
│   ├── intimate_api_service.dart# 亲密模块 API
│   └── personality_service.dart # 个性设置与猫咪形象
└── screens/
    ├── login_screen.dart / register_screen.dart   # 认证
    ├── home_screen.dart                            # 导航中心
    ├── square/        # 共鸣广场：帖子流、评论点赞、礼物、碎片胶囊、成长花园、用户故事
    ├── friends/       # 好友：列表、申请、资料、搜索、互动统计
    ├── intimate/      # 亲密：心情记录、日记（本地优先 + 增量同步队列）
    ├── personality/   # 个性：个人资料、猫咪装扮、访客、等级称号
    ├── accompany/     # 陪伴：学习/工作/睡眠四模式计时与闹钟
    ├── homegarden/    # 家园：装饰摆放、访客、3D 全屏场景
    ├── chat_screen.dart / mission_screen.dart / mall_screen.dart ...
```

**设计亮点（面试可讲）**

1. **离线优先同步**：`screens/intimate/services/diary_service.dart` 与 `mood_service.dart` 将日记/心情先写本地，未同步数据入队，`syncAllData()` 在网络恢复后增量提交——体现数据一致性设计意识。
2. **模块化网络层**：每个业务域独立 Service，统一从 `AppConstants` 读取地址；登录态由 `AuthService` 集中管理。
3. **复杂列表交互**：广场帖子流含分类、搜索、点赞、评论、打赏等完整交互，`SearchDelegate` 好友搜索。
4. **可配置环境**：后端地址通过 `--dart-define=API_BASE_URL=...` 注入，便于真机/模拟器/部署环境切换。

## 3. 运行

```bash
flutter pub get

# 连接后端（Android 模拟器访问宿主机用 10.0.2.2，真机用电脑局域网 IP）
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000

# 测试
flutter test test/app_test.dart
```

登录页提供测试账号一键填充，便于演示。

## 4. 测试

```bash
flutter test test/app_test.dart
# 4 passed：配置常量 3 项 + 应用启动冒烟 1 项
```

## 5. 演示注意（诚实说明）

- 功能真实且已联调：登录注册、好友、广场、亲密日记/心情、个性资料与猫咪装扮、陪伴计时。
- **真实功能**：任务中心（钱包余额、每日任务进度、领取奖励）、心意商城（喵喵币兑换商品，与钱包实时联动）、设置页（偏好开关持久化、退出登录）、换装入口（跳转猫咪装扮）、会员权益展示。
- **AI 陪伴聊天**：已接入真实大模型（硅基流动 Qwen3.5-4B），由后端代理调用——API Key 只存在后端 `.env`，App 不接触密钥；带"思考中"状态与失败重试。
- **首页动画**：猫咪呼吸缩放 + 上下浮动 + 漂浮爱心 + 光晕呼吸，纯 Flutter Animation 实现。
- **占位/演示部分**：会员订阅为展示页（未接支付）；3D 花园为 Flutter 变换模拟场景，Unity WebGL 资源已打包但未接线。
- 网络层目前 dio/http 并存，token 通过 query 参数传递；后续可统一为 Dio 单例 + 拦截器 + 请求头传递。

这些限制不影响核心流程演示，也明确了后续演进方向。
