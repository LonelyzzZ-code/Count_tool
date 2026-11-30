# 接口测试 —— 不连真实模型、不写真实用户表：模型用假对象替换，用户表落到临时目录
# 运行：cd server && python3 -m pytest -q（依赖见 requirements-dev.txt）
import os
import secrets
import subprocess
import sys

# main.py 在导入时就读环境变量、构造模型客户端，这些必须先于导入设置好。
# 密钥与测试密码每次运行随机生成：只作用于本次的临时用户表，源码里不留任何固定凭据
os.environ["JWT_SECRET"] = secrets.token_hex(32)
os.environ["ZHIPU_API_KEY"] = secrets.token_hex(16)
os.environ["ENABLE_DOCS"] = "0"  # load_dotenv 不覆盖已存在的变量，保证 /docs 始终按关闭测试

import pytest  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import main  # noqa: E402

PASSWORD = secrets.token_urlsafe(12)
WRONG_PASSWORD = PASSWORD + "x"
SHORT_PASSWORD = PASSWORD[:5]  # 不足 6 位


@pytest.fixture(autouse=True)
def isolated_db(tmp_path, monkeypatch):
    # 每个用例一张新的用户表，并清掉分析结果缓存
    monkeypatch.setattr(main, "DB_PATH", tmp_path / "users.db")
    main.analyze_diet.cache_clear()


client = TestClient(main.app)

DIET = {"goalKcal": 1800, "recordsText": "2026-11-30 午餐 米饭 一碗(约150g) 174kcal"}


def register(username, password=None):
    return client.post("/api/auth/register", json={"username": username, "password": password or PASSWORD})


def login(username, password):
    return client.post("/api/auth/login", json={"username": username, "password": password})


def auth_header(username):
    register(username)  # 先确保账号存在（已注册返回 409 也不影响下面登录）
    resp = login(username, PASSWORD)
    assert resp.status_code == 200
    return {"Authorization": f"Bearer {resp.json()['accessToken']}"}


def test_register_then_login():
    resp = register("alice")
    assert resp.status_code == 200
    assert resp.json()["accessToken"]

    assert login("alice", WRONG_PASSWORD).status_code == 401
    ok = login("alice", PASSWORD)
    assert ok.status_code == 200
    assert ok.json()["accessToken"]


def test_register_duplicate_username_returns_409():
    assert register("bob").status_code == 200
    dup = register("bob")
    assert dup.status_code == 409
    assert dup.json()["detail"] == "用户名已被注册"


def test_auth_input_out_of_range_returns_422():
    assert register("carol", SHORT_PASSWORD).status_code == 422  # 密码不足 6 位，不进库


def test_ai_endpoints_require_valid_token():
    assert client.post("/api/ai/analyze", json=DIET).status_code == 401
    forged = {"Authorization": "Bearer not-a-jwt"}
    assert client.post("/api/ai/analyze", json=DIET, headers=forged).status_code == 401
    chat = {"question": "晚饭吃什么？", **DIET}
    assert client.post("/api/ai/chat", json=chat, headers=forged).status_code == 401


class FakeChain:
    """替代 with_structured_output 的分析链：统计调用次数，直接返回合法结构（或抛出指定异常）"""

    def __init__(self, effect=None):
        self.calls = 0
        self.effect = effect

    def invoke(self, prompt):
        self.calls += 1
        if self.effect is not None:
            raise self.effect
        return main.DietAnalysis(summary="总体均衡", advices=["多吃蔬菜", "少喝含糖饮料"], score=80)


def test_analyze_parses_model_output_and_caches(monkeypatch):
    chain = FakeChain()
    monkeypatch.setattr(main, "chain", chain)
    headers = auth_header("dave")

    first = client.post("/api/ai/analyze", json=DIET, headers=headers)
    second = client.post("/api/ai/analyze", json=DIET, headers=headers)

    assert first.status_code == 200
    expected = {"summary": "总体均衡", "advices": ["多吃蔬菜", "少喝含糖饮料"], "score": 80}
    assert first.json() == expected
    assert second.json() == expected
    assert chain.calls == 1  # 同样的目标 + 记录只打一次模型，连点结果一致


def test_analyze_model_failure_returns_502(monkeypatch):
    monkeypatch.setattr(main, "chain", FakeChain(effect=RuntimeError("boom")))
    resp = client.post("/api/ai/analyze", json=DIET, headers=auth_header("erin"))
    assert resp.status_code == 502
    assert resp.json()["detail"] == "模型调用失败，请重试"


def test_chat_sends_history_and_returns_answer(monkeypatch):
    seen = {}

    class FakeLlm:
        def invoke(self, messages):
            seen["messages"] = messages
            return main.AIMessage(content="可以来份清蒸鱼")

    monkeypatch.setattr(main, "llm", FakeLlm())
    body = {
        "question": "晚饭吃什么？",
        "history": [
            {"role": "user", "content": "我中午吃多了吗"},
            {"role": "assistant", "content": "还好"},
        ],
        **DIET,
    }
    resp = client.post("/api/ai/chat", json=body, headers=auth_header("frank"))

    assert resp.status_code == 200
    assert resp.json() == {"answer": "可以来份清蒸鱼"}
    kinds = [type(m).__name__ for m in seen["messages"]]
    # 系统提示（含饮食上下文）+ 2 轮历史 + 本次提问
    assert kinds == ["SystemMessage", "HumanMessage", "AIMessage", "HumanMessage"]
    assert "1800 kcal" in seen["messages"][0].content


def test_docs_are_closed_by_default():
    assert client.get("/docs").status_code == 404
    assert client.get("/openapi.json").status_code == 404


def test_short_jwt_secret_refuses_to_start():
    # 子进程里用短密钥导入 main.py：必须直接退出，并说明原因
    env = {**os.environ, "JWT_SECRET": "too-short"}
    result = subprocess.run(
        [sys.executable, "-c", "import main"],
        cwd=os.path.dirname(os.path.abspath(__file__)),
        env=env,
        capture_output=True,
        text=True,
        timeout=120,
    )
    assert result.returncode != 0
    assert "JWT_SECRET" in result.stderr
