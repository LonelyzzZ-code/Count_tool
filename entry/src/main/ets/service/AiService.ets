// AI 后端调用 —— Python(FastAPI + LangChain) 服务，App 只负责发数据、收 JSON
// 两个接口都需要登录：请求经 AuthService.post 发出，由它带上 token
import { FoodRecord } from '../model/Models'
import { AuthService } from './AuthService'

// 一轮历史对话（发给后端，role 为 'user' 或 'assistant'）
export interface ChatTurn {
  role: string
  content: string
}

// AI 分析结果，用于渲染建议卡片
export interface DietAnalysis {
  summary: string // 一句话总评
  advices: string[] // 2~4 条改进建议
  score: number // 饮食健康评分 0-100
}

// 请求体字段与 server 侧 Pydantic 模型一一对应
interface AnalyzeRequest {
  goalKcal: number
  recordsText: string
}

interface ChatRequest {
  question: string
  history: ChatTurn[]
  goalKcal: number
  recordsText: string
}

interface ChatResponse {
  answer: string
}

export class AiService {
  // 近 7 天明细压成纯文本行（日期 餐次 食物 分量 热量），省 token
  static contextText(records: FoodRecord[]): string {
    return records.map((r: FoodRecord) => `${r.date} ${r.meal} ${r.foodName} ${r.portion} ${r.kcal}kcal`).join('\n')
  }

  // F7 饮食智能分析：目标 + 近 7 天记录 → 结构化建议
  static async analyze(goalKcal: number, recordsText: string): Promise<DietAnalysis> {
    const body: AnalyzeRequest = { goalKcal: goalKcal, recordsText: recordsText }
    return JSON.parse(await AuthService.post('/api/ai/analyze', body)) as DietAnalysis
  }

  // F7 追问：带上同样的饮食上下文和历史对话
  static async ask(question: string, history: ChatTurn[], goalKcal: number, recordsText: string): Promise<string> {
    const body: ChatRequest = { question: question, history: history, goalKcal: goalKcal, recordsText: recordsText }
    return (JSON.parse(await AuthService.post('/api/ai/chat', body)) as ChatResponse).answer
  }
}
