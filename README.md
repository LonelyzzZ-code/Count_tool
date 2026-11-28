# Count_tool

HarmonyOS（ArkTS + ArkUI）健身热量计算器：记录每日饮食、按目标热量实时计算剩余额度，并统计近 14 天的摄入趋势。配套 Python AI 后端，对近 7 天饮食做智能分析。

> **当前进度**：一期（记录 / 目标 / 查询 / 历史）已完成；二期 AI 饮食分析的后端已上线，App 端接入开发中。

## 功能

| 模块 | 说明 |
| --- | --- |
| 首页 | 今日剩余 / 已摄入 / 目标与进度条；饮食记录按早 / 午 / 晚 / 加餐分组；「常吃收藏」一键记录；收藏的一餐可整餐带入 |
| 记录 | 选择餐次 → 搜索或按分类筛选 → 点选食物记录；支持把收藏的一餐预填后整餐入库 |
| 目标 | 设置每日热量目标（800 ~ 5000 kcal，步进 50，默认 1800），支持档位快捷选择与恢复默认 |
| 查询 | 内置 150 种常见食物的热量查询，可直接记到今日（按当前时刻推断餐次） |
| 历史 | 近 14 天日均摄入、达标 / 超标天数；摄入趋势柱状图（橙色横线为每日目标）；按日展开明细并可删除 |
| AI 分析 | 后端接口已上线：传入热量目标与近 7 天记录，返回总评、改进建议和健康评分（App 端待接入） |

## 技术栈

- **App**：ArkTS + ArkUI 声明式范式（Stage 模型），DevEco Studio 26.0.0，HarmonyOS SDK 26（API 26），最低兼容 6.1.0（API 23），支持 phone / tablet
- **本地存储**：RelationalStore（SQLite）、Preferences、rawfile JSON；无第三方运行时依赖
- **AI 后端**：Python 3.12 + FastAPI + LangChain（`langchain-openai`），模型为智谱 GLM-4-Flash

## 目录结构

```
Count_tool/
├── AppScope/                         # 应用级配置：bundleName、版本号、应用名、图标
├── entry/src/main/
│   ├── ets/
│   │   ├── common/                   # Logger（hilog 封装）、DataEvents（数据变更总线）
│   │   ├── entryability/             # EntryAbility，应用入口
│   │   ├── model/Models.ets          # 统一类型定义
│   │   ├── pages/                    # Index（首页 + 全局 Tabs）、Record、GoalSetting、FoodQuery、History
│   │   └── service/                  # 数据层：FoodService / GoalService / RecordService / FavoriteService
│   ├── resources/rawfile/foods.json  # 内置食物热量库（150 条，8 个分类）
│   └── module.json5                  # 模块配置：设备类型、Ability
├── server/                           # AI 后端（FastAPI + LangChain）
│   ├── main.py                       # 接口与模型调用
│   ├── requirements.txt              # 依赖（锁版本）
│   ├── .env.example                  # 环境变量模板
│   └── count-tool-ai.service         # systemd 单元文件
├── build-profile.json5               # SDK 版本、构建模式
├── oh-package.json5                  # devDependencies（hypium、hamock）
└── hvigorfile.ts                     # Hvigor 构建脚本
```

## 架构

### 页面：Navigation + 全局 Tabs

- 只有 `pages/Index` 注册为页面（`main_pages.json`），其余四个页面是 `@Component`，作为 `Tabs` 的 `TabContent` 由首页承载，共享底部导航栏。
- 页面间不做 push 跳转，切页即修改 `AppStorage` 中的 `activeTabIndex`（各页面通过 `@StorageLink` 双向绑定）。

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

- LangChain `with_structured_output` 按响应模型约束输出，直接得到 `{ summary, advices, score }` 结构。
- 模型调用全部在服务端完成，API Key 只存在于服务端 `.env`，不下发到 App。

## 快速开始

### 运行 App

1. 用 DevEco Studio 打开工程根目录，等待同步完成。
2. 运行到模拟器；真机运行需先在 `File > Project Structure > Signing Configs` 勾选 Automatically generate signature。
3. 也可以用命令行构建（macOS 示例，路径按本机 DevEco Studio 安装位置调整）：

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
cp .env.example .env    # 填入 ZHIPU_API_KEY
uvicorn main:app --host 0.0.0.0 --port 8000
```

启动后访问 `http://127.0.0.1:8000/docs` 查看接口文档。

### 部署（Linux + systemd）

1. 把 `server/` 放到 `/opt/count_tool/server`（与单元文件中的 `WorkingDirectory` 一致），在该目录创建 `.venv`、安装依赖，并把 `.env` 放在同目录。
2. 按需修改 `count-tool-ai.service` 中的运行用户与路径，然后：

```bash
cp count-tool-ai.service /etc/systemd/system/
systemctl daemon-reload && systemctl enable --now count-tool-ai
```

3. 服务监听 `127.0.0.1:8000`，由 nginx 反向代理对外暴露。

## 接口

```
POST /api/ai/analyze
Content-Type: application/json
```

请求体（`recordsText` 每行一条记录：`日期 餐次 食物 分量 热量`）：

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
| 422 | 请求体字段缺失或类型错误 |
| 502 | 模型调用失败，或未返回有效结构 |

## 路线图

- [x] 一期：记录 / 目标 / 查询 / 历史，数据层与跨页刷新
- [x] AI 饮食分析后端
- [ ] App 端接入 AI 分析：网络权限、调用层、首页 AI 卡片
- [ ] AI 拍照识别录入
- [ ] 账号登录与云端同步、接口鉴权

## 说明

- AI 接口目前未做鉴权，且为 HTTP 明文传输。自行部署时请勿直接暴露到公网，或先在网关层加鉴权。
- `bundleName`（`cn.edu.myapplication`）仍是 DevEco 模板默认值，发布前需修改。
