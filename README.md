# Count_tool

HarmonyOS（ArkTS + ArkUI）健身热量计算器：记录每日饮食、按目标热量实时计算剩余额度，并统计近 14 天的摄入趋势。配套 Python AI 后端，对近 7 天饮食做智能分析，并支持追问。

> **版本**：v1.1 ｜ **当前进度**：一期（记录 / 目标 / 查询 / 历史）已完成；二期 AI 饮食分析后端已上线并接入 App，接口已加 JWT 鉴权（账号注册 / 登录）；启动动画已完成；登录页增加随机健身图片与鼓励语。

## 功能

| 模块 | 说明 |
| --- | --- |
| 首页 | 今日剩余 / 已摄入 / 目标与进度条；饮食记录按早 / 午 / 晚 / 加餐分组；「常吃收藏」一键记录；收藏的一餐可整餐带入 |
| 记录 | 选择餐次 → 搜索或按分类筛选 → 点选食物记录；支持把收藏的一餐预填后整餐入库 |
| 目标 | 设置每日热量目标（800 ~ 5000 kcal，步进 50，默认 1800），支持档位快捷选择与恢复默认 |
| 查询 | 内置 150 种常见食物的热量查询，可直接记到今日（按当前时刻推断餐次） |
| 历史 | 近 14 天日均摄入、达标 / 超标天数；摄入趋势柱状图（橙色横线为每日目标）；按日展开明细并可删除 |
| AI 分析 | 首页、历史页右下角悬浮按钮打开 AI 助手：一键分析近 7 天饮食（总评、改进建议、健康评分），可继续追问；需要登录 |
| 账号 | 用户名 + 密码注册 / 登录（注册即登录）；App 须登录后使用，未登录时启动先进登录页（无访客模式）；token 保存在本机，7 天内免登录；AI 面板内可退出登录 |
| 启动动画 | 打开 App 先播放约 2 秒：一圈环形曲线以心跳节奏跳动、环绕苹果，结束后进入首页 |

## 技术栈

- **App**：ArkTS + ArkUI 声明式范式（Stage 模型），DevEco Studio 26.0.0，HarmonyOS SDK 26（API 26），最低兼容 6.1.1（API 24），支持 phone / tablet
- **本地存储**：RelationalStore（SQLite）、Preferences、rawfile JSON；无第三方运行时依赖
- **AI 后端**：Python 3.12 + FastAPI + LangChain（`langchain-openai`），模型为智谱 GLM-4-Flash
- **鉴权**：JWT（HS256，`PyJWT`），用户表为 SQLite 单文件，密码用标准库 scrypt 加盐哈希

## 目录结构

```
Count_tool/
├── AppScope/                         # 应用级配置：bundleName、版本号、应用名、图标
├── entry/src/main/
│   ├── ets/
│   │   ├── common/                   # Logger（hilog 封装）、DataEvents（数据变更总线）、EntryFlag（真机 / 预览器标记）、FoodVisuals（分类配图）、MockData（预览器内存数据 + 种子菜单）、SeedData（测试数据种子，仅 debug 包）、ServerConfig（后端地址，不入库）
│   │   ├── components/               # AiAssistant（AI 悬浮按钮 + 半模态面板）
│   │   ├── entryability/             # EntryAbility，应用入口
│   │   ├── model/Models.ets          # 统一类型定义
│   │   ├── pages/                    # Splash（启动动画）、Login（登录 / 注册）、Index（首页 + 全局 Tabs）、Record、GoalSetting、FoodQuery、History
│   │   └── service/                  # AuthService（鉴权 + 网络层）、AiService、FoodService / GoalService / RecordService / FavoriteService
│   ├── resources/rawfile/foods.json  # 内置食物热量库（150 条，8 个分类）
│   └── module.json5                  # 模块配置：设备类型、Ability
├── server/                           # AI 后端（FastAPI + LangChain）
│   ├── main.py                       # 接口与模型调用
│   ├── test_main.py                  # 接口测试（pytest，不连真实模型）
│   ├── requirements.txt              # 依赖（锁版本）
│   ├── requirements-dev.txt          # 跑测试额外需要的依赖
│   ├── .env.example                  # 环境变量模板
│   ├── nginx.conf.example            # nginx 反向代理 + 限流参考配置
│   └── count-tool-ai.service         # systemd 单元文件
├── build-profile.json5               # SDK 版本、构建模式
├── oh-package.json5                  # devDependencies（hypium、hamock）
└── hvigorfile.ts                     # Hvigor 构建脚本
```

## 架构

### 页面：启动动画 → 全局 Tabs

- `main_pages.json` 注册三个页面：`pages/Splash`（启动动画，`onPageShow` 里延时后用 `keyframeAnimateTo` 驱动环形曲线按心跳节奏缩放，跳 3 拍后按登录态 `replaceUrl` 进首页或登录页）、`pages/Index`、`pages/Login`。
- 其余四个页面是 `@Component`，作为 `Tabs` 的 `TabContent` 由首页承载，共享底部导航栏。
- 页面间不做 push 跳转，切页即修改 `AppStorage` 中的 `activeTabIndex`（各页面通过 `@StorageLink` 双向绑定）；例外是登录页，有两个入口：① 未登录冷启动时由启动页 `replaceUrl` 进入（必须登录，无访客模式），登录 / 注册成功后 `replaceUrl` 进首页；② 在首页退出登录（面板内主动退出，或 token 过期被清除）后点 AI 悬浮按钮 `pushUrl` 进入，成功后 `back` 返回。

### 数据层：三存储分工

| 数据 | 存储 | 说明 |
| --- | --- | --- |
| 饮食记录 | RelationalStore（SQLite，`count_tool.db`） | `food_record` 表，一次进食一行 |
| 每日目标、收藏的一餐 | Preferences（`count_tool_prefs`） | 目标只存「当前值」，不存历史；收藏以 JSON 数组存储，上限 20 条 |
| 食物库 | `rawfile/foods.json` | 只读，首次读取后缓存于内存 |

设计要点：

- **汇总不落库**：已摄入 / 剩余 / 过剩由明细查询时实时 `SUM` 得到，避免派生字段与明细不一致。
- **目标不快照**：历史日的「剩余」一律按当前最新目标计算。
- **参数绑定**：查询统一走 `RdbPredicates`，不拼接 SQL。
- **UI 与存储解耦**：Service 为静态类，页面只依赖 Service 接口。

### 跨页刷新：数据变更总线

- Service 每次写操作后调用 `DataEvents.bump()`，使 `AppStorage` 中的 `recordVersion` 自增。
- 页面通过 `@StorageLink('recordVersion') @Watch(...)` 监听版本号并重新加载。
- 原因：`TabContent` 懒加载，`aboutToAppear` 只在首次进入该 Tab 时执行一次，切回不会重新执行。

### AI 后端

- 分析接口用 LangChain `with_structured_output(method="json_mode")`：提示词写明 JSON 字段，模型以 JSON 模式输出后解析为 `{ summary, advices, score }`（GLM-4-Flash 上比函数调用稳定）。
- 追问接口无状态：历史对话由客户端每次随请求带上，服务端只取最近 10 条。
- 模型调用全部在服务端完成，API Key 只存在于服务端 `.env`，不下发到 App。

### 鉴权：JWT

- 注册 / 登录成功后服务端签发 JWT（HS256，有效期 7 天），App 存入 Preferences，之后每个请求带 `Authorization: Bearer <token>`。
- AI 接口通过 FastAPI 依赖 `current_user` 校验 token：缺失、过期、签名不对一律返回 401；App 收到 401 会清掉本地 token，下次点 AI 入口重新登录。
- 解码时算法写死 HS256，不信任 token 头里的 `alg`；签名密钥 `JWT_SECRET` 只在服务端 `.env`。
- 用户表是 SQLite 单文件（`server/data/users.db`，启动时自动建表）；密码用 `hashlib.scrypt` 加盐哈希后落库，不存明文。
- App 必须登录后使用（无访客模式）：未登录冷启动时先进登录页，登录 / 注册成功后才进入首页。本地功能（记录 / 目标 / 查询 / 历史）本身不请求后端，鉴权只作用于 AI 接口。
- 所有 HTTP 请求统一经 `AuthService.post` 发出，登录态对 `AiService` 透明。

## 快速开始

### 运行 App

1. 用 DevEco Studio 打开工程根目录，等待同步完成。
2. 配置服务器地址：`cp entry/src/main/ets/common/ServerConfig.ets.example entry/src/main/ets/common/ServerConfig.ets`，把 `BASE_URL` 填成你的后端地址。该文件含真实 IP，被 `.gitignore` 排除，只提交模板。
3. 运行到模拟器；真机运行需先在 `File > Project Structure > Signing Configs` 勾选 Automatically generate signature。debug 包在近 7 天无记录时会自动灌入一周测试数据（`common/SeedData.ets`），release 包不会。
4. 也可以用命令行构建（macOS 示例，路径按本机 DevEco Studio 安装位置调整）：

```bash
DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk \
/Applications/DevEco-Studio.app/Contents/tools/node/bin/node \
/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw.js \
assembleHap --mode module -p product=default --no-daemon
```

产物为 `entry/build/default/outputs/default/entry-default-unsigned.hap`（未签名）。`local.properties` 不纳入版本控制，因此命令行构建需显式指定 `DEVECO_SDK_HOME`。

### 运行 AI 后端

```bash
cd server
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env    # 填入 ZHIPU_API_KEY 和 JWT_SECRET（openssl rand -hex 32，不足 32 字符服务会拒绝启动）
uvicorn main:app --host 0.0.0.0 --port 8000
```

接口文档 `/docs` 默认关闭（服务会暴露在公网）；本地调试时在 `.env` 里设 `ENABLE_DOCS=1`，启动后访问 `http://127.0.0.1:8000/docs`。用户表会自动建在 `server/data/users.db`，目录需对运行用户可写。

### 运行接口测试

```bash
cd server
pip install -r requirements-dev.txt
python3 -m pytest -q
```

测试不连真实模型、不写真实用户表：模型调用用假对象替换，用户表落在临时目录。

### 部署（Linux + systemd）

1. 把 `server/` 放到 `/opt/count_tool/server`（与单元文件中的 `WorkingDirectory` 一致），在该目录创建 `.venv`、安装依赖，并把 `.env` 放在同目录；再建一个对运行用户可写的 `data/` 目录存放用户表。
2. 按需修改 `count-tool-ai.service` 中的运行用户与路径，然后：

```bash
cp count-tool-ai.service /etc/systemd/system/
systemctl daemon-reload && systemctl enable --now count-tool-ai
```

3. 服务监听 `127.0.0.1:8000`，由 nginx 反向代理对外暴露。反向代理与按 IP 限流的参考配置见 `server/nginx.conf.example`（复制到 `/etc/nginx/conf.d/` 后执行 `nginx -t` 并 reload；不启用也能正常使用，只是没有限流）。

## 接口

### 账号（公开）

```
POST /api/auth/register    用户名不存在则创建账号并登录；已存在返回 409
POST /api/auth/login       账号或密码错误返回 401
Content-Type: application/json
```

请求体（`username` 3~20 个字符，`password` 6~32 位）：

```json
{ "username": "alice", "password": "secret123" }
```

响应体：

```json
{ "accessToken": "eyJhbGciOiJIUzI1NiIs..." }
```

### AI（需要登录）

请求头带 `Authorization: Bearer <accessToken>`，缺失或无效返回 401。

```
POST /api/ai/analyze
Content-Type: application/json
```

请求体（`goalKcal` 取 0~100000，`recordsText` 最多 20000 字，每行一条记录：`日期 餐次 食物 分量 热量`）：

```json
{
  "goalKcal": 1800,
  "recordsText": "2026-11-28 早餐 米饭 一碗(约150g) 174kcal\n2026-11-28 午餐 …"
}
```

响应体：

```json
{
  "summary": "一句话总评",
  "advices": ["改进建议 1", "改进建议 2"],
  "score": 80
}
```

| 状态码 | 含义 |
| --- | --- |
| 200 | 成功 |
| 401 | 未带 token，或 token 过期 / 无效 |
| 422 | 请求体字段缺失、类型错误或超出长度限制 |
| 502 | 模型调用失败，或未返回有效结构 |

```
POST /api/ai/chat
Content-Type: application/json
```

请求体（`goalKcal`、`recordsText` 与分析接口相同；`question` 1~500 字；`history` 为历史对话，最多 20 条，`role` 取 `user` 或 `assistant`）：

```json
{
  "question": "早餐换成什么更好？",
  "history": [
    { "role": "user", "content": "我早餐是不是吃太多了？" },
    { "role": "assistant", "content": "……" }
  ],
  "goalKcal": 1800,
  "recordsText": "2026-11-28 早餐 米饭 一碗(约150g) 174kcal\n2026-11-28 午餐 …"
}
```

响应体：

```json
{ "answer": "可以换成……" }
```

状态码含义同分析接口。

## 路线图

- [x] 一期：记录 / 目标 / 查询 / 历史，数据层与跨页刷新
- [x] AI 饮食分析后端
- [x] App 端接入 AI 分析：网络权限、调用层、AI 悬浮入口
- [x] 账号注册 / 登录与接口 JWT 鉴权
- [x] 启动动画
- [ ] AI 拍照识别录入
- [ ] 云端同步（账号体系已就位）

## 说明

- 接口已加 JWT 鉴权，但仍为 HTTP 明文传输（token 可能被中途截获），对外正式使用前需要配 HTTPS。
- 登录是进入 App 的前置条件：后端不可用（服务停止或地址变更）时，未登录或 token 已过期的用户无法进入首页。
- 登录接口本身没有限流与验证码；可在 nginx 层按 IP 限流，参考 `server/nginx.conf.example`。
- `bundleName`（`cn.edu.myapplication`）仍是 DevEco 模板默认值，发布前需修改。
