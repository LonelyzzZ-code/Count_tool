# Count_tool AI 后端 —— FastAPI 提供 HTTP 接口，LangChain 调大模型
# 启动：uvicorn main:app --host 0.0.0.0 --port 8000
import hashlib
import hmac
import logging
import os
import secrets
import sqlite3
import time
from functools import lru_cache
from pathlib import Path
from typing import Any, Callable, Literal

import jwt
from dotenv import load_dotenv
from fastapi import Depends, FastAPI, Header, HTTPException
from langchain_core.exceptions import OutputParserException
from langchain_core.messages import AIMessage, HumanMessage, SystemMessage
from langchain_openai import ChatOpenAI
from pydantic import BaseModel, Field

load_dotenv()

# /docs 与 /openapi.json 默认关闭（服务经 nginx 暴露在公网）；本地调试时在 .env 设 ENABLE_DOCS=1
SHOW_DOCS = os.environ.get("ENABLE_DOCS") == "1"
app = FastAPI(
    title="Count_tool AI 服务",
    docs_url="/docs" if SHOW_DOCS else None,
    redoc_url=None,
    openapi_url="/openapi.json" if SHOW_DOCS else None,
)
logger = logging.getLogger(__name__)


# ---------- 请求 / 响应模型（字段名与 ArkTS 侧 interface 一致）----------


class AnalyzeRequest(BaseModel):
    goalKcal: int = Field(ge=0, le=100000)
    recordsText: str = Field(max_length=20000)  # 近 7 天明细，每行约 40 字


class DietAnalysis(BaseModel):
    summary: str = Field(description="一句话总评")
    advices: list[str] = Field(description="2~4 条改进建议")
    score: int = Field(ge=0, le=100, description="饮食健康评分 0-100")


class ChatTurn(BaseModel):
    role: Literal["user", "assistant"]
    content: str = Field(min_length=1, max_length=5000)


class ChatRequest(BaseModel):
    question: str = Field(min_length=1, max_length=500)
    history: list[ChatTurn] = Field(default_factory=list, max_length=20)
    goalKcal: int = Field(ge=0, le=100000)
    recordsText: str = Field(max_length=20000)


class ChatAnswer(BaseModel):
    answer: str


class AuthRequest(BaseModel):
    username: str = Field(min_length=3, max_length=20)
    password: str = Field(min_length=6, max_length=32)


class TokenResponse(BaseModel):
    accessToken: str


# ---------- 账号与 JWT 鉴权 ----------

# 签名密钥只放在服务端 .env；解码时算法写死 HS256，不信任 token 头里的 alg
JWT_SECRET = os.environ["JWT_SECRET"]  # 缺失时 KeyError，直接启动失败
# 照着 .env.example 拷贝但没填时，空串/短串同样能签出 token（等于任何人都能伪造登录态），启动时直接拒绝
if len(JWT_SECRET) < 32:
    raise SystemExit("JWT_SECRET 未配置或过短：用 openssl rand -hex 32 生成后写入 .env")
TOKEN_TTL = 7 * 24 * 3600  # token 有效期 7 天，过期后 App 重新登录
DB_PATH = Path(__file__).parent / "data" / "users.db"  # 用户表：单文件 SQLite，不额外起进程
SCRYPT_N = 2 ** 14  # scrypt 计算量：单次约 16MB 内存、几十毫秒，提高撞库成本


# 每次操作新建连接：接口跑在线程池里，sqlite 连接不能跨线程复用
def open_db() -> sqlite3.Connection:
    DB_PATH.parent.mkdir(exist_ok=True)
    conn = sqlite3.connect(DB_PATH)
    conn.execute(
        "CREATE TABLE IF NOT EXISTS user ("
        "id INTEGER PRIMARY KEY, username TEXT UNIQUE NOT NULL, password_hash TEXT NOT NULL)"
    )
    return conn


# 密码用标准库 scrypt 加盐哈希（抗 GPU 撞库），落库格式 "盐$哈希"，均为十六进制
def scrypt_hex(password: str, salt: bytes) -> str:
    return hashlib.scrypt(password.encode(), salt=salt, n=SCRYPT_N, r=8, p=1).hex()


def create_user(username: str, password: str) -> int:
    # 返回新用户 id；用户名已存在则 409
    salt = secrets.token_bytes(16)
    conn = open_db()
    try:
        cur = conn.execute(
            "INSERT INTO user (username, password_hash) VALUES (?, ?)",
            (username, f"{salt.hex()}${scrypt_hex(password, salt)}"),
        )
        conn.commit()
        return cur.lastrowid
    except sqlite3.IntegrityError:
        raise HTTPException(status_code=409, detail="用户名已被注册")
    finally:
        conn.close()


def verify_password(password: str, stored: str) -> bool:
    salt_hex, _, digest_hex = stored.partition("$")
    return hmac.compare_digest(scrypt_hex(password, bytes.fromhex(salt_hex)), digest_hex)


def issue_token(user_id: int, username: str) -> TokenResponse:
    now = int(time.time())
    payload = {"sub": str(user_id), "name": username, "iat": now, "exp": now + TOKEN_TTL}
    return TokenResponse(accessToken=jwt.encode(payload, JWT_SECRET, algorithm="HS256"))


# 受保护接口的依赖：校验 Authorization: Bearer <token>，缺失/过期/伪造一律 401
def current_user(authorization: str | None = Header(default=None)) -> str:
    token = authorization.removeprefix("Bearer ") if authorization else ""
    try:
        payload = jwt.decode(token, JWT_SECRET, algorithms=["HS256"])
    except jwt.PyJWTError:
        raise HTTPException(status_code=401, detail="登录已过期，请重新登录",
                            headers={"WWW-Authenticate": "Bearer"})
    return payload["name"]


@app.post("/api/auth/register", response_model=TokenResponse)
def register(req: AuthRequest) -> TokenResponse:
    # 注册成功即登录，直接下发 token
    user_id = create_user(req.username, req.password)
    return issue_token(user_id, req.username)


@app.post("/api/auth/login", response_model=TokenResponse)
def login(req: AuthRequest) -> TokenResponse:
    conn = open_db()
    try:
        user = conn.execute(
            "SELECT id, password_hash FROM user WHERE username = ?", (req.username,)
        ).fetchone()
    finally:
        conn.close()
    if user is None or not verify_password(req.password, user[1]):
        raise HTTPException(status_code=401, detail="用户名或密码错误")
    return issue_token(user[0], req.username)


# ---------- 大模型 ----------

# 智谱兼容 OpenAI 协议，直接用 ChatOpenAI；出站地址固定为官方域名，不接受客户端传入 URL
llm = ChatOpenAI(
    model="glm-4-flash",
    api_key=os.environ["ZHIPU_API_KEY"],
    base_url="https://open.bigmodel.cn/api/paas/v4",
    temperature=0.3,  # 追问用，回答更自然；一键分析在 chain 上单独压低
    timeout=30,  # App 端读超时 60s，服务端必须先于此返回
    max_retries=0,  # SDK 默认重试 2 次，最坏 30s×3 会超过 App 端 60s
)
# 按 DietAnalysis 的 schema 解析模型输出，直接得到 Pydantic 对象
# method 用 json_mode：glm-4-flash 上实测 4/4 稳定；function calling 时灵时不灵（3/4、偶尔不调工具）
# 分析把温度压到接近贪心解码：0.3 时同一份数据连点三次会得到 60/65/75 三种评分
chain = llm.with_structured_output(DietAnalysis, method="json_mode", temperature=0.01)


# 饮食上下文：每日目标 + 近 7 天记录；记录为空时明确说明，避免模型凭空推断
def diet_context(goal_kcal: int, records_text: str) -> str:
    records = records_text.strip() or "（近 7 天暂无饮食记录）"
    return (
        f"用户每日热量目标 {goal_kcal} kcal，"
        f"近 7 天饮食记录如下（每行一条：日期 餐次 食物 分量 热量）：\n{records}"
    )


SYSTEM_PROMPT = (
    "你是饮食记录 App「Count_tool」的营养师助手。{context}。"
    "请结合这些信息回答用户的问题：用简体中文，口语化，给出具体可执行的建议，"
    "控制在 150 字以内，必要时分点；记录里没有的信息不要编造。"
)


# 统一兜底：解析失败给可重试提示；其余异常只写日志，原文不回给客户端
def call_llm(action: str, fn: Callable[[], Any]) -> Any:
    try:
        return fn()
    except OutputParserException:
        raise HTTPException(status_code=502, detail="模型未返回有效结构，请重试")
    except Exception:
        logger.exception("%s 模型调用失败", action)
        raise HTTPException(status_code=502, detail="模型调用失败，请重试")


# 同样的目标 + 记录直接复用上次结果：低温只是让模型"基本"稳定，逐字一致要靠缓存
@lru_cache(maxsize=32)
def analyze_diet(goal_kcal: int, records_text: str) -> DietAnalysis:
    # json_mode 不强制字段结构，所以提示词里要把字段逐个写清楚
    prompt = (
        f"你是营养师。{diet_context(goal_kcal, records_text)}\n"
        "请评估用户的饮食结构，并以 JSON 对象输出分析结果，字段："
        "summary（一句话总评，字符串）、advices（2~4 条具体可执行的改进建议，字符串数组）、"
        "score（0-100 的整数评分）。"
    )
    return call_llm("analyze", lambda: chain.invoke(prompt))


# AI 接口都需要登录：请求头带 Authorization: Bearer <token>
@app.post("/api/ai/analyze", response_model=DietAnalysis)
def analyze(req: AnalyzeRequest, _user: str = Depends(current_user)) -> DietAnalysis:
    return analyze_diet(req.goalKcal, req.recordsText)


# 追问：无状态，历史对话由 App 每次随请求带上
@app.post("/api/ai/chat", response_model=ChatAnswer)
def chat(req: ChatRequest, _user: str = Depends(current_user)) -> ChatAnswer:
    messages = [SystemMessage(content=SYSTEM_PROMPT.format(
        context=diet_context(req.goalKcal, req.recordsText)))]
    for turn in req.history[-10:]:  # 只带最近 10 条，控制 token
        if turn.role == "user":
            messages.append(HumanMessage(content=turn.content))
        else:
            messages.append(AIMessage(content=turn.content))
    messages.append(HumanMessage(content=req.question))
    reply = call_llm("chat", lambda: llm.invoke(messages))
    answer = reply.content if isinstance(reply.content, str) else ""
    if not answer:
        raise HTTPException(status_code=502, detail="模型未返回内容，请重试")
    return ChatAnswer(answer=answer)
