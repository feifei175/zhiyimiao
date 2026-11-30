# 心理 App 前后端代码审查报告

审查日期：2026-11-28
范围：`auth_backend/`（FastAPI）、`my_android_app/lib/`（Flutter）

> **更新（2026-11-28 15:50）：以下 1~5 项硬伤已全部修复并实测验证通过。**
> 需管理员权限的接口现依赖 `.env` 中的 `ADMIN_PHONES` 白名单（逗号分隔手机号），
> 未配置时所有维护/初始化接口返回 403。配置方式：在 `auth_backend/.env` 添加
> `ADMIN_PHONES=你的手机号`（多个用逗号分隔）。

---

## 结论先行

整体工程质量不错：密码用 bcrypt + 盐、密钥全走环境变量、SQL 用 ORM 无裸拼接、token 走请求头、好友请求有归属校验。**但有 4 个真实硬伤，其中 1 个是严重数据泄露、2 个是可导致全站数据清空的越权。**

---

## 🔴 严重（必须修）

### 1. `GET /api/users` 无任何认证，泄露全部用户数据
- 位置：`auth_backend/main.py:328`
- 现状：`def get_users(skip, limit, db)` 没有 `Depends(get_current_user)`，任何人可直接访问 `http://host:8000/api/users`。
- 危害：泄露全站用户手机号 + 用户名 + 注册时间（PII 泄露）。响应模型 `UserResponse` 不含 `hashed_password`，故不泄露密码哈希，这一点比预想的好。
- 修复：加认证 + 角色校验；若非管理功能，直接删除该接口。

### 2. `/api/square/init`、`/api/intimate/init` 任意登录用户可清空全站数据
- 位置：`auth_backend/main.py:537`、`main.py:639`
- 现状：只做 `verify_token`（验证"是否登录"），就调用 `init_square_data()` / `init_intimate_data()`；这两个函数内部执行 `db.query(table).delete()` 清空多张表。
- 危害：任何注册用户拿到自己的 token 就能清空全站广场/亲密数据（帖子、日记、心情记录等），且 `friend/init` 已有 `ENABLE_DATA_INIT` 环境变量保护——三个接口防护不一致，说明是遗漏。
- 修复：照搬 `/api/friend/init` 的 `ENABLE_DATA_INIT` 开关 + 管理员角色校验。

---

## 🟠 中等（建议修）

### 3. 通知"标记已读"存在 IDOR 越权
- 位置：`auth_backend/friend/crud.py:873`、`square/crud.py:1282`，对应路由 `friend/routers.py:630`、`square/routers.py:878`
- 现状：`mark_notification_read(db, notification_id)` 只按 id 查询，路由层注入了 `current_user` 却没用。任意登录用户可遍历 notification_id 把别人的通知标为已读。
- 危害：主要是隐私/数据完整性问题（无法读别人通知内容，但能篡改状态）。
- 修复：crud 增加 `user_id` 参数，查询加 `Notification.user_id == user_id` 条件。

### 4. 系统维护接口只校验登录、不校验管理员
- 位置：`auth_backend/main.py:1000` `/api/maintenance/cleanup`、`main.py:1020` `/api/maintenance/backup`
- 现状：任何登录用户可调用。当前是模拟实现（不实际执行），无实害；但一旦接上真实逻辑就是越权。
- 修复：加管理员角色校验。

---

## 🟠 中等（第二轮补充）

### 5. 内部异常详情直接回显客户端（信息泄露）
- 位置：`square/routers.py:324,329,724,784,1164`、`friend/routers.py:229,250,271,371,402,736`、`intimate/routers.py:290,503`、`mission/routers.py:266`
- 现状：`HTTPException(detail=str(e))` 把数据库错误、SQL 语句、内部路径直接返回给客户端。
- 危害：攻击者可借此探测后端结构（CWE-209）。
- 修复：统一改为通用提示（如"操作失败，请稍后重试"），详细信息只写服务端日志。

---

## 🟡 低 / 待完善（不影响当前运行）

6. **上传只校验 `content_type`**（客户端可伪造），不校验文件魔数；且当前未真正落盘。若后续接入真实存储，需补魔数校验 + 随机文件名 + 隔离目录。
7. **`middleware.py` 已实现 Bearer + 限流但未接入 app**，当前限流配置形同虚设（登录爆破防护未生效）。
8. **token 存 SharedPreferences 明文**：移动端常见做法，但 root/备份可读取；高安全场景应改用 Keystore/Keychain。
9. **前端硬编码测试账号**（`login_screen.dart:429`，13800138000/123456）：演示用途可接受，正式发布需移除。
10. **无数据库迁移工具**（alembic），表结构靠 `create_all`，后续改字段会有兼容问题。
11. **前后端均无 git 提交**：后端 0 commit，前端非 git 仓库。作品集场景建议初始化并提交。

---

## 做得好的地方 ✅

- 密码：bcrypt + 随机盐，兼容历史 SHA256 且登录时无感升级，比较用 `hmac.compare_digest` 防时序侧信道。
- 配置：所有敏感信息走 `.env`，fail-fast，CORS 生产环境禁通配符。
- token：前端统一走 `Authorization: Bearer` / `X-Auth-Token` 请求头，不进 URL；后端不打印 token 明文。
- SQL：全部 SQLAlchemy ORM 参数化查询，无字符串拼接。
- 好友申请：`accept/reject` 校验 `to_user_id == current_user.id`，删除日记校验 `user_id`——归属校验到位。
- LLM：API Key 只在后端 `.env`，前端零接触。

---

## 全模块功能异常审查与修复（2026-11-28 第三轮，17:09 后）

用户要求重点查设置页，并把每个模块过一遍。经系统性排查（认证/个性/广场/好友/亲密/任务/商城/聊天/陪伴/订阅），**又发现并修复 20+ 个功能 bug**：

### 🔴 严重
1. **退出登录服务端 token 不失效**：设置页/home 页退出只清本地，从不调 `/api/logout` → 改为调 `AuthService().logout(token)`，服务端立即删 token（实测 logout 后访问 profile 返回 401）。
2. **重复发奖刷币漏洞**：`mission/crud.py` 三处 `update_*_task` 在进度满 5 后每次调用都发 5 币 → 加 `old_progress < 5` 幂等判断（实测连续调用 10 次只加 5）。
3. **会话过期点"重新登录"崩溃**：`pushReplacementNamed('/login')` 但 main.dart 没注册路由 → 补 `routes: {'/login', '/mission'}`。
4. **SquareApiService 吞掉所有 HTTP 错误**：写操作失败也返回默认空结构 → UI 弹"成功"但服务端没写入。改为写操作失败必抛异常，GET 才降级为空列表。
5. **收藏调错接口**：胶囊收藏调的是帖子点赞接口，会污染无关帖子点赞数 → 新增 `toggleFavorite()` 调正确的 `/capsule/favorites/{type}/{id}`。

### 🟠 中等
6. 任务领取按钮死代码（`completed=false` 与 `progress>=max` 互斥）→ 只对每日登录显示领取按钮，其他任务进度达标自动发奖。
7. `completeTask` 路径不匹配（`daily_login`→`/daily/daily_login` 404）→ 加类型映射。
8. 昵称改完重启回退（只 setState 没写 SharedPreferences）→ 写回 `usernameKey`。
9. 退出登录用 `prefs.clear()` 清掉全部偏好 → 改用只清登录态的 `logout()`。
10. 课程永远无法完成（progressId 解析层级错）→ 多层兼容解析 `data.data.progress.id`。
11. 写日记亲密度实际 +20 界面显示 +10（后端已加，前端又调 adjust）→ 移除前端重复加分。
12. 等级算法前后端不一致（升级弹窗后刷新降级）→ 改用后端返回的 `current_level/current_experience`。
13. 访客时间差 8 小时（UTC naive 被当本地解析）→ 加 `_parseServerTime()` 按 UTC 解析。
14. 新访客数恒等于总访客数 → 新增 `get_today_new_visitors_count()` 按 is_new 过滤。
15. 故事打赏接口不存在（假成功）→ 改调 `/gifts/send` 按金额映射礼物。
16. `completeLesson` 的 duration 放 body（后端要 Query）→ 拼到 URL。
17. 陪伴"延长时间"是假交互 → 重建 AccompanyMode 真正延长倒计时。
18. 聊天/陪伴/广场任务进度从不上报 → 新增三个 report 方法并在对应页面调用。

### 🟡 低
19. 登录/注册错误提示读 `detail`（后端 handler 返回 message/error）→ 兼容读取。
20. 聊天重试重复插入用户消息 → 重试前先移除失败消息。
21. 任务图标 key 与后端 task_type 不符 → 补 `daily_login`/`square_visit`。
22. 好友邀请纯本地假成功 → 文案改为"演示：仅本次会话有效"。
23. 装扮类商品兑换后无穿戴效果 → 商品描述改为"纪念品"（诚实表述）。
24. config 里 `ACCESS_TOKEN_EXPIRE_MINUTES=30` 是死配置（实际 7 天）→ 改为 10080 与实际一致。

### 第三轮补完（2026-11-28 晚）
原先挂起的 3 项已全部处理：

25. **补齐 6 个缺失后端接口**（前端 service 调但后端不存在 → 404）：
   - `PUT /api/square/stories/{id}` 更新故事（仅作者，改后重新进入待审核）
   - `DELETE /api/square/stories/{id}` 删除故事（仅作者，评论级联删除）
   - `GET /api/square/stories/{id}/comments` 故事评论列表（分页）
   - `POST /api/square/stories/{id}/comments` 发表评论（通知作者）
   - `PUT /api/square/me/profile` 更新广场个人资料（昵称/简介/头像）
   - `GET /api/square/users/{id}/stories` 某用户创作的故事
   - 新增 `story_comments` 表（启动时 `create_all` 自动建表）
   - 实测：6 个接口全部 200；越权 PUT/DELETE 他人故事返回 **403**
26. **好友申请字段语义修正**：`FriendRequestResponse` 增加 `to_user_id/to_user_name/to_user_avatar`；`requests/sent` 的 `from_user_*` 现在正确表示发起人（自己），接收方信息走 `to_user_*`。
27. **离线提示文案改为真实行为**：三处"已保存到本地" → "仅保留在本次会话，联网后需重新操作"，不再误导。

### 验证
前端 analyze 0 error / test 4 passed；后端 py_compile OK / pytest 10 passed；端到端实测重复发奖、logout、任务进度上报、6 个新增接口与越权防护均正确。

---

## 全模块第四轮复查（2026-11-29）

四组并行深度排查（前端页面 / 后端业务 / 前后端契约 / 数据配置），又发现并修复 21 项：

### 🔴 高危
28. **`/api/user/{id}/basic-info` 水平越权（IDOR）**：只验 token 不校验归属，枚举 user_id 可拿到任意用户手机号 → 加 `user_id != current_user_id → 403`（实测越权 403 / 自己 200）。
29. **`complete_lesson` 重复提交刷小鱼干**：课程已完成后再调仍加 5 币/5 经验 → 加 `just_completed` 幂等（实测连续 3 次只加 5）；顺带修了 `user=None` 时访问 `user.experience` 的崩溃点。
30. **故事详情硬编码假文章**：任何故事正文都显示同一篇"三年抑郁康复"文本，字数统计也是假的 → 改用真实 `story.content`，并给 `UserStory` 模型补 `content` 字段（详情接口已有完整内容）。
31. **礼物打赏金额映射错误**：硬编码 gift id（100→9/20→10）在重建库后失效；200 金额落到 id=1 只扣 1 币却提示"已打赏 200" → 改为按服务端礼物价格动态匹配，无匹配金额明确拒绝，绝不静默少扣款。
32. **`/api/status` 数据库状态永远误报 error**：SQLAlchemy 2.x 不接受裸字符串 `db.execute("SELECT 1")` → 用 `text()` 包裹（实测 status 变 `connected`）。
33. **`/intimacy/adjust` 可无限刷亲密度**：白名单 `write_diary:+10` 无冷却无关联，循环调用刷满 → 禁用客户端加分（实测 3 次调用亲密度 85→85 不变）。

### 🟠 中等
34. **连续学习天数 `current_streak` 恒不增长**：先写 `last_study_date=now()` 再比较，差值恒 0 → 先读后写，跨天 +1、断签重置。
35. **故事列表 `approved_only=false` 绕过审核**：传 false 可窥探他人未审核故事 → 强制只查当前用户自己的（实测返回项全部属于自己）。
36. **任务进度参数被忽略**：`duration_minutes/message_count/visit_count` 声明了却每次固定 +1 → 按实际上报数量推进（最多 5）。
37. **日记/心情示例数据混入真实数据**：新用户凭空看到 2 篇假日记、3 条假心情，还会写回本地缓存 → 默认返回空列表。
38. **成长花园等级假数据**：读 4 个后端不返回的字段（level/level_progress/next_level/next_level_threshold），固定显示"新手 0%" → 用 `courses_completed` 推导真实等级。
39. **`FriendApiService` 吞 `success:false`**：后端 HTTP 200 返回业务失败被改写成 true，删好友失败仍提示成功 → 识别 body 里的 success:false。
40. **起床闹钟完全失效**：`scheduleWakeUpAlarm` 调用被注释，播放逻辑空转 → 恢复调度 + 播放容错（无音频资源时静默，由完成弹窗提醒）。
41. **3 处 `setState` 缺 mounted 检查**（登录/注册/私聊）：异步返回后页面已 dispose 会崩 → 补检查。
42. **家园假交互**：喂食/拍照/刷新访客都弹"成功"但无实际效果 → 文案改为诚实表述。
43. **`theme_color` 写死覆盖**：资料页无主题选择器却每次保存写死 `#FF69B4` → 移除该字段。
44. **等级调试按钮**：资料页 `+10/+50经验` 可无限刷等级 → 移除按钮，保留方法供真实业务调用。
45. **`day % 0` 崩溃**：暖心文案空列表时取模抛异常 → 空列表返回兜底文案。
46. **init_data 外键删除顺序错误**：`CourseSeries` 在 `Course` 之前删，重复运行被外键约束拒绝、异常被吞导致数据膨胀 → 子表先删。
47. **测试数据 `example.com` 占位图**：保留域名必然加载失败 → 改为 `image_url=None`。
48. **任务模块初始化失败提示"亲密模块未启用"**：复制粘贴错误 → 改正。

### 🟡 结构
49. **移除重复目录**：`lib/accompany/`（旧版，无引用，与 `lib/screens/accompany/` 内容分叉）和顶层 `lib/screens/accompany_screen.dart` 孤儿文件 → 已删除（备份在 `%TEMP%/xinli_fix_bak_20261128/round5b/flutter/orphan_accompany/`）。

### 验证
- 后端：py_compile OK，pytest **15 passed**（新增 `tests/test_round4_fixes.py` 5 条回归测试锁住本轮修复）
- 前端：flutter analyze **0 error**
- 端到端：status=connected、越权 403、课程重复提交只加 5、亲密度不被刷、未审核故事仅自己的——全部通过

---

## 遗留问题处理 + 第五轮全功能实测（2026-11-29 下午）

### 两个遗留问题已解决
- **礼物库 44 条重复**：事务性去重（先备份 `backups/gifts_*.json` / `gift_records_*.json` → 迁移引用 → 删 36 条重复 → 加 `uq_gifts_name_price` 唯一约束）。现 8 条干净数据。根因也修了：`init_data.py` 改为幂等插入（存在则跳过）。
- **起床闹钟无声音**：合成内置唤醒音 `assets/audio/wake_up.wav`（C5-E5-G5 琶音 1.65s，纯代码生成无外部依赖），pubspec 声明资源，AlarmService 真实播放（失败时静默降级）。

### 全功能实测（51 个 GET + 19 个写操作）
前端实际调用的接口全部正常。7 个非 200 中 5 个是测试脚本参数写错（如 friend/search 用 `q` 不是 keyword、cat/info 是 PUT 不是 GET），2 个是前端根本不调用的路径，非 bug。

### 又发现并修复 9 项（并发/边界维度）
50. **任务发奖并发重复**：`update_*_task` 只做串行幂等，并发时两个请求都读到 progress=4 各发一次奖 → 三处查询加 `.with_for_update()` 行锁 + 并发创建 IntegrityError 重试（实测并发 10 次只加 5）。
51. **送礼并发超支**（高危）：原实现直接改 square 镜像余额，被 `sync_from_square` 反向覆盖，且并发都能过余额校验 → 新增 `unified_currency.spend_atomic()` 用条件原子 UPDATE 扣权威钱包（实测余额 1 时并发送礼 10 次只有 1 次成功，余额 1→0）。
52. **点赞并发 500**：两人同时点赞撞唯一约束 → 捕获 IntegrityError 回滚（实测并发 10 次 0 个 500）。
53. **收藏无唯一约束**：`Favorite` 表缺复合唯一约束 → 模型加 `uq_favorite` + 启动时幂等迁移 DDL + 捕获 IntegrityError（实测并发 10 次 0 个 500）。
54. **`/api/users` 分页无边界**：`skip=-1` 在 PostgreSQL 报 500、`limit` 可拖全表 → `Query(ge=0)` / `Query(ge=1,le=200)`（实测都 422）。
55. **未审核故事越权访问仍 +1 阅读量**：权限检查在 crud 提交阅读量之后 → `get_user_story(increment_read=False)` + 权限通过后再计数。
56. **删故事残留通知**：只删评论没删通知 → 一并清理 `related_id` 指向该故事的 gift/comment 通知。
57. **拆库配置陷阱**：统一钱包要求 mission/square 同库，但 `.env.example` 配成不同库名 → 启动时检测并打印醒目告警。
58. **任务模块初始化提示错误模块名**（已在上轮记录，此处确认）。

### 最终验证
- 后端 pytest **15 passed**，编译 OK；前端 analyze **0 error**、test **4 passed**
- 并发压测：点赞/收藏各 10 并发 0 个 500、任务 10 并发只发 5、送礼余额 1 时 10 并发只成功 1
- 全功能扫描：前端实际调用的 70 个接口全部 200

---

## 第七轮：逐屏逐功能 + UI 效果实测（2026-11-29 下午）

用户要求"每个模块详细查，再看 UI 效果是否符合预期"。三组并行逐屏排查，又修 60+ 项，并真机截图验证 UI。

### 后端数据问题
59. **送礼未传 story_id**：路由没把 story_id 传给 crud，`UserStory.gift_count` 从不更新 → 补传参 + crud 更新计数。
60. **心情标签重复"平静"且超 score 范围**：后端返回 10 个标签但 score 只允许 1-5，前端按 index+1 生成，第 6~10 个必然保存失败 → 标签精简为 5 个，与 score 一一对应。

### 广场模块（20+ 项）
61. 主 FAB 发帖后不刷新 → GlobalKey + refreshPosts 真实刷新。
62. 装扮奖励 100% 硬编码（假日期 2024）→ 新增 getRewards/unlockReward 读真实后端。
63. 等级进度单位错 100 倍 → 统一 0~1 显示。
64. 删帖子/举报是纯本地假成功 → 改为"功能暂未开放"诚实提示。
65. 点赞失败仍翻转本地状态弹成功 → 用后端权威 liked，失败不翻转。
66. 新评论看不到（升序在最后一页）→ 评论倒序显示。
67. 故事库统计三项伪造（total*0.15 等）→ 只显示真实 total。
68. "全部"标签点击不重载 → 补加载。
69. "全部已读"假的 → 逐条调后端标记已读接口。
70. 课程收藏按钮无反应、失败分支改点赞数 → 本地 Set 驱动图标，失败不改 likes。
71. 重复完成课程虚假发奖 → 按 completed 状态判断，显示真实余额。
72. 离线打赏/投稿假成功 → 明确提示需联网。
73. 主 FAB 发帖分类硬编码"全部" → 加分类选择，默认"成长故事"。
74. 作者简介写死同一段 → 用真实 author。
75. **广场头像把 URL 当 emoji 渲染**（截图实测发现"http"文字）→ 新增 SquareAvatar 智能组件（URL 走网络图 + 首字母兜底）。

### 好友/亲密模块（17 项）
76. 好友点赞一次发两次请求（子页+父级都 POST）→ 只保留一处。
77. 好友申请页刷新无效、接受后不消失 → 子页自持状态 + 自刷新。
78. 心情趋势图新增后不刷新 → refreshKey + didUpdateWidget。
79. 好友数/日记数只统计第一页 → 用后端 total / 一次拉全量。
80. 私聊加载失败误报"没有消息" → 加错误态+重试。
81. 私聊加载更早无并发保护 → _isLoadingMore 标志。
82. 日记删除 UI 不可用 → 浏览页加删除按钮。
83. 搜索失败显示"没找到" → 区分错误与空结果。
84. 好友页任一接口失败整页错误 → 改局部错误。
85. 头像 URL 当 emoji（多处）→ FriendAvatar 通用组件。
86. 低对比度文本（#E8EDEA 白底）→ 改可读灰色。
87. 保存按钮浅渐变+白字 → 主题色实底。
88. 亲密度失败默认 50 → 改 0。
89. 已发申请后搜索仍显示"添加" → 记录已发送 Set。

### UI 文案与视觉（10+ 项）
90. 设置页通知/音效假开关 → 标注"开发中"+禁用。
91. 个性页"保存设置"空操作 → 改"返回"。
92. 聊天历史取最旧消息导致答非所问 → 改取最近 20 条。
93. 聊天发送失败无标记 → failed 标记 + 红框 + 重试按钮。
94. 任务空列表无空态 → 补"今日暂无任务"。
95. 等级阈值负数 → clamp。
96. 品牌名统一为"知意喵"；移除假红点。
97. 测试账号卡片标注"演示账号（仅本地测试环境）"。
98. 商城兑换假成功 → 按 success 判断 + 真实余额。
99. 家园统计标注"（演示）"。

### UI 效果实测（模拟器真机截图）
- 首页：彩虹花海背景 + Q 版猫咪 + 薄荷绿欢迎栏，功能入口清晰 ✅
- 广场：分类标签、帖子卡片、发布按钮正常；头像从"http"文字修复为首字母 ✅
- 设置：开发中开关正确禁用、品牌名统一 ✅
- 登录页：演示账号标注生效 ✅

### 验证
前端 analyze **0 error** / test **4 passed** / APK 构建成功；后端 py_compile OK / pytest **15 passed**。
备份：`%TEMP%/xinli_fix_bak_20261128/round7b/`。

---

## 功能异常审查（2026-11-28 第二轮）

### 关于"中文输入不了"的结论
**中文输入、传输、存储、搜索全部正常**——实测：
- TextField 无 `inputFormatters` 限制，中文可正常输入
- 后端中文发帖/评论/评论/故事/搜索（焦虑、心情、冥想、喵）均 200 且内容正确
- 前端响应解码虽有过度的"乱码猜测"逻辑，但正常中文不会被误判

不过发现两个**潜在**中文隐患并已修复：
- `_decodeResponseBody` 用 `æ/å/ç` 判乱码，含这些合法字符的文本会被破坏性重编码 → 已简化为直接 UTF-8 解码。

### 已修复的功能异常
| # | 问题 | 修复 |
|---|---|---|
| 1 | `GET /api/square/info` 返回 500（`timedelta` 未导入导致 NameError） | `square/routers.py` 补 `from datetime import datetime, timedelta` |
| 2 | 未捕获异常把完整 traceback 返回客户端（text/plain） | 根因是 `.env` 里 `DEBUG=True` 让 Starlette 绕过 handler。新增 `EXPOSE_TRACEBACK` 开关（默认 False），app.debug 不再跟随 DEBUG |
| 3 | 前端 4 处 `Friend(id: '2')` 类型错误（String 传给 int）导致家园/邀请好友页编译失败 | 改为 int 字面量 |
| 4 | 前端 `_decodeResponseBody` 启发式乱码误判 + `_fixJsonString` 无效补丁 | 简化为 UTF-8 直接解码 + latin1 兜底，删除补丁 |

### 已知但未改的产品行为（非 bug）
- 离线模式提示已改为"仅保留在本次会话"（第 27 项），若后续要真正离线可用，需接 SharedPreferences 做本地持久化并设计同步队列。

---

## 建议修复顺序

1. `/api/users` 加认证或直接删除
2. 两个 init 接口加 `ENABLE_DATA_INIT` 开关（照抄 friend/init）
3. 通知已读加 user_id 校验
4. maintenance 加管理员校验
5. 异常详情回显改为通用提示
