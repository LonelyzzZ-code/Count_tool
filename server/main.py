# Count_tool AI 后端 —— FastAPI 提供 HTTP 接口，LangChain 调大模型
# 启动：uvicorn main:app --host 0.0.0.0 --port 8000
import os

from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException
from langchain_openai import ChatOpenAI
from pydantic import BaseModel, Field

load_dotenv()

app = FastAPI(title="Count_tool AI 服务")


# ---------- 请求 / 响应模型（字段名与 ArkTS 侧 interface 一致）----------


class AnalyzeRequest(BaseModel):
    goalKcal: int
    recordsText: str


class DietAnalysis(BaseModel):
    summary: str = Field(description="一句话总评")
    advices: list[str] = Field(description="2~4 条改进建议")
    score: int = Field(description="饮食健康评分 0-100")


# ---------- 大模型 ----------

# 智谱兼容 OpenAI 协议，直接用 ChatOpenAI；出站地址固定为官方域名，不接受客户端传入 URL
llm = ChatOpenAI(
    model="glm-4-flash",
    api_key=os.environ["ZHIPU_API_KEY"],
    base_url="https://open.bigmodel.cn/api/paas/v4",
    temperature=0.3,
    timeout=30,  # App 端读超时 60s，服务端必须先于此返回
)
# 按 DietAnalysis 的 schema 约束模型输出，直接得到 Pydantic 对象
# method 显式用函数调用：默认的 json_schema 模式智谱不一定支持，function calling 最通用
chain = llm.with_structured_output(DietAnalysis, method="function_calling")


@app.post("/api/ai/analyze", response_model=DietAnalysis)
def analyze(req: AnalyzeRequest) -> DietAnalysis:
    prompt = (
        f"你是营养师。用户每日热量目标 {req.goalKcal} kcal，"
        f"近 7 天饮食记录如下（每行一条：日期 餐次 食物 分量 热量），请分析：\n{req.recordsText}"
    )
    try:
        result = chain.invoke(prompt)
    except Exception as e:
        raise HTTPException(status_code=502, detail=f"模型调用失败: {e}")
    if result is None:  # 模型没按 schema 返回时 LangChain 返回 None
        raise HTTPException(status_code=502, detail="模型未返回有效结构，请重试")
    return result
