// 账号鉴权 —— 注册/登录调后端换 JWT；token 存 Preferences，之后的接口请求头带上 Authorization
// 同时是后端的统一网络层：AiService 的接口都经这里的 post 发出
import { http } from '@kit.NetworkKit'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { BASE_URL } from '../common/ServerConfig'

const PREF_NAME = 'count_tool_prefs'
const KEY_TOKEN = 'access_token'

// 请求体字段与 server 侧 Pydantic 模型一一对应
interface AuthBody {
  username: string
  password: string
}

interface TokenResponse {
  accessToken: string
}

// FastAPI 出错时返回 {"detail": "..."}，detail 可能是字符串或对象数组
interface ErrorBody {
  detail?: string
}

export class AuthService {
  // 当前 token 的内存副本：空串 = 未登录。EntryAbility 启动时 init() 从 Preferences 恢复
  static token: string = ''
  private static context: common.Context | null = null

  // App 启动时调用一次：记住 context，并恢复上次登录的 token
  static init(context: common.Context): void {
    AuthService.context = context
    AuthService.token = AuthService.store().getSync(KEY_TOKEN, '') as string
  }

  static isLoggedIn(): boolean {
    return AuthService.token !== ''
  }

  // 注册成功即登录（后端直接下发 token）
  static async register(username: string, password: string): Promise<void> {
    AuthService.token = await AuthService.auth('/api/auth/register', username, password)
    AuthService.persist()
  }

  static async login(username: string, password: string): Promise<void> {
    AuthService.token = await AuthService.auth('/api/auth/login', username, password)
    AuthService.persist()
  }

  // 退出登录，或接口返回 401（token 过期/无效）时调用
  static clearToken(): void {
    AuthService.token = ''
    AuthService.persist()
  }

  // 业务接口统一 POST（自动带 token）：返回响应文本；网络异常、非 200 都转成给用户看的中文提示
  static async post(path: string, body: Object): Promise<string> {
    return AuthService.send(path, body, true)
  }

  // 登录/注册接口：返回 token；失败时抛出服务端给的中文提示
  private static async auth(path: string, username: string, password: string): Promise<string> {
    const body: AuthBody = { username: username, password: password }
    const resp = JSON.parse(await AuthService.send(path, body, false)) as TokenResponse
    return resp.accessToken
  }

  // 底层请求。auth=false：登录/注册，不带 token，401 就是账号密码错误；
  // auth=true：业务接口，带 token，401 视为登录失效
  private static async send(path: string, body: Object, auth: boolean): Promise<string> {
    const header: Record<string, string> = { 'Content-Type': 'application/json' }
    if (auth) {
      header['Authorization'] = `Bearer ${AuthService.token}`
    }
    const client = http.createHttp()
    let resp: http.HttpResponse | null = null
    try {
      resp = await client.request(`${BASE_URL}${path}`, {
        method: http.RequestMethod.POST,
        header: header,
        extraData: JSON.stringify(body),
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 10000,
        readTimeout: auth ? 60000 : 15000 // 业务接口要等大模型，读超时要放大
      })
    } catch (e) {
      throw new Error('网络连接失败，请检查网络后重试')
    } finally {
      client.destroy() // 每次请求一个 client，用完必须销毁
    }
    if (resp !== null && resp.responseCode === 401 && auth) {
      AuthService.clearToken() // 清掉本地登录态，下次点 AI 入口重新登录
      throw new Error('登录已过期，请重新登录')
    }
    if (resp !== null && resp.responseCode === 429) {
      throw new Error('请求过于频繁，请稍后再试') // nginx 限流（见 server/nginx.conf.example）时返回 429
    }
    if (resp === null || resp.responseCode !== 200) {
      throw new Error(resp === null ? '接口无响应' : AuthService.errorMessage(resp))
    }
    return resp.result as string
  }

  // 优先用服务端返回的中文提示，取不到（如网关错误页）就用状态码
  private static errorMessage(resp: http.HttpResponse): string {
    try {
      const body = JSON.parse(resp.result as string) as ErrorBody
      if (typeof body.detail === 'string') {
        return body.detail
      }
    } catch (e) {
      // 响应不是 JSON，走默认提示
    }
    return `请求失败: HTTP ${resp.responseCode}`
  }

  private static store(): preferences.Preferences {
    return preferences.getPreferencesSync(AuthService.context as common.Context, { name: PREF_NAME })
  }

  private static persist(): void {
    const store = AuthService.store()
    store.putSync(KEY_TOKEN, AuthService.token) // 存空串即未登录
    store.flush()
  }
}
