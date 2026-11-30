// AI 助手入口 —— 页面右下角悬浮按钮 + 底部半模态面板（一键分析近 7 天饮食 + 自由提问）
// 用法：放进 Stack({ alignContent: Alignment.BottomEnd })，与页面内容并列
import { common } from '@kit.AbilityKit'
import { GoalService } from '../service/GoalService'
import { RecordService } from '../service/RecordService'
import { AiService, ChatTurn } from '../service/AiService'
import { AuthService } from '../service/AuthService'
import { MockData } from '../common/MockData'
import { isRealEntry } from '../common/EntryFlag'

// 面板里的一条消息
interface ChatMessage {
  who: string // 'user' 提问 / 'analysis' 分析卡片 / 'ai' 回答 / 'error' 出错提示
  text: string // analysis 时为总评
  score: number // 仅 analysis 使用
  advices: string[] // 仅 analysis 使用
}

// 发给后端的历史文本：分析卡片把建议和评分一并带上，模型追问时才看得到
function historyText(m: ChatMessage): string {
  return m.who === 'analysis' ? `总评：${m.text}；建议：${m.advices.join('；')}；评分：${m.score}/100` : m.text
}

@Component
export struct AiAssistant {
  @State show: boolean = false // 面板是否展开
  @State loading: boolean = false // 请求进行中
  @State loadingTip: string = '' // 请求进行中的提示文字
  @State messages: ChatMessage[] = [] // 面板内的消息流（关闭再打开仍保留）
  @State input: string = '' // 输入框内容
  // 饮食上下文：每次打开面板时刷新。goalKcal 要显示在面板上，所以用 @State
  @State goalKcal: number = 0
  @State recordsText: string = ''
  private scroller: Scroller = new Scroller()
  private loginJumping: boolean = false // 跳登录页的去重标记（非 UI 状态，不用 @State）

  // 刷新饮食上下文：每日目标 + 近 7 天明细
  private refreshContext(): void {
    const host = this.getUIContext().getHostContext()
    if (!isRealEntry()) { // 预览器：用内存 mock
      this.goalKcal = MockData.goal()
      this.recordsText = AiService.contextText(MockData.records())
      return
    }
    const context = host as common.UIAbilityContext
    this.goalKcal = GoalService.get(context)
    this.recordsText = AiService.contextText(RecordService.getRecent7Days(context, RecordService.todayStr()))
  }

  // 新消息入列，并滚到底部
  private append(m: ChatMessage): void {
    this.messages = [...this.messages, m]
    setTimeout(() => {
      this.scroller.scrollEdge(Edge.Bottom)
    }, 100)
  }

  // 统一请求流程：加锁 → 调接口 → 成功或失败都作为一条消息入列
  private async request(tip: string, call: () => Promise<ChatMessage>): Promise<void> {
    if (this.loading) {
      return
    }
    this.loading = true
    this.loadingTip = tip
    try {
      this.append(await call())
    } catch (e) {
      this.append({ who: 'error', text: (e as Error).message, score: 0, advices: [] })
      if (isRealEntry() && !AuthService.isLoggedIn()) { // 接口 401 已清掉 token：关面板去登录，别让人困在面板里反复报错
        this.show = false
        this.jumpToLogin()
      }
    } finally {
      this.loading = false
    }
  }

  // 去登录页：悬浮按钮入口与 401 后的重登共用；loginJumping 防连点把 Login 压栈两次
  private jumpToLogin(): void {
    if (this.loginJumping) {
      return
    }
    this.loginJumping = true
    this.getUIContext().getRouter().pushUrl({ url: 'pages/Login' })
    setTimeout(() => { this.loginJumping = false }, 1000) // 登录页加载完即恢复可点
  }

  // 一键分析近 7 天饮食
  private analyze(): void {
    this.request('AI 正在分析…', async (): Promise<ChatMessage> => {
      const result = await AiService.analyze(this.goalKcal, this.recordsText)
      return { who: 'analysis', text: result.summary, score: result.score, advices: result.advices }
    })
  }

  // 自由提问：先取历史（不含本次提问），再把问题入列并发给后端
  private ask(): void {
    const question = this.input.trim()
    if (question === '' || this.loading) {
      return
    }
    const history: ChatTurn[] = this.messages
      .filter((m: ChatMessage) => m.who !== 'error')
      .slice(-10) // 与服务端一致：只带最近 10 条
      .map((m: ChatMessage): ChatTurn => {
        return { role: m.who === 'user' ? 'user' : 'assistant', content: historyText(m) }
      })
    this.input = ''
    this.append({ who: 'user', text: question, score: 0, advices: [] })
    this.request('AI 正在思考…', async (): Promise<ChatMessage> => {
      const answer = await AiService.ask(question, history, this.goalKcal, this.recordsText)
      return { who: 'ai', text: answer, score: 0, advices: [] }
    })
  }

  // 退出登录：清掉本地 token 并收起面板，下次点悬浮按钮重新登录
  private logout(): void {
    AuthService.clearToken()
    this.show = false
    this.getUIContext().getPromptAction().showToast({ message: '已退出登录' })
  }

  // 单条消息：用户气泡 / 分析卡片 / AI 回答或出错提示
  @Builder
  Bubble(m: ChatMessage) {
    if (m.who === 'user') {
      Row() {
        Blank()
        Text(m.text)
          .fontSize(15)
          .fontColor(Color.White)
          .padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .backgroundColor($r('app.color.accent'))
          .borderRadius({ topLeft: 16, topRight: 16, bottomLeft: 16, bottomRight: 4 })
          .constraintSize({ maxWidth: '80%' })
      }
      .width('100%')
    } else if (m.who === 'analysis') {
      Column({ space: 8 }) {
        Row({ space: 6 }) {
          Text('近 7 天饮食分析').fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
          Blank()
          Text(`${m.score} 分`)
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(m.score >= 60 ? $r('app.color.success') : $r('app.color.danger'))
        }
        .width('100%')

        Text(m.text).fontSize(14).fontColor($r('app.color.ink')).width('100%')

        ForEach(m.advices, (a: string, i: number) => {
          Text(`${i + 1}. ${a}`).fontSize(13).fontColor($r('app.color.ink_secondary')).width('100%')
        }, (a: string, i: number) => `${i}`)
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding(14)
      .backgroundColor($r('app.color.surface'))
      .borderRadius(16)
      .border({ width: 1, color: $r('app.color.border') })
    } else {
      Column({ space: 4 }) {
        Text(m.who === 'error' ? '出错了' : 'AI').fontSize(11).fontColor($r('app.color.ink_tertiary'))
        Text(m.text)
          .fontSize(15)
          .fontColor(m.who === 'error' ? $r('app.color.danger') : $r('app.color.ink'))
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding(12)
      .backgroundColor(m.who === 'error' ? $r('app.color.danger_soft') : $r('app.color.surface'))
      .borderRadius({ topLeft: 4, topRight: 16, bottomLeft: 16, bottomRight: 16 })
    }
  }

  // 底部面板：一键分析按钮 + 消息流 + 输入栏
  @Builder
  Panel() {
    Column() {
      Row() {
        Button('一键分析近 7 天')
          .height(32)
          .fontSize(13)
          .fontColor($r('app.color.on_dark'))
          .backgroundColor($r('app.color.accent_vivid'))
          .borderRadius(16)
          .enabled(!this.loading)
          .onClick(() => {
            this.analyze()
          })
        Blank()
        Text(`目标 ${this.goalKcal} kcal/天`).fontSize(11).fontColor($r('app.color.ink_tertiary'))
        if (isRealEntry()) { // 预览器没有登录态，不显示
          Text('退出登录')
            .fontSize(11)
            .fontColor($r('app.color.ink_tertiary'))
            .margin({ left: 10 })
            .onClick(() => {
              this.logout()
            })
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 6, bottom: 6 })

      if (this.messages.length === 0) {
        Column({ space: 10 }) {
          Image($r('app.media.photo_apple'))
            .width(64)
            .height(64)
            .borderRadius(32)
            .objectFit(ImageFit.Cover)
          Text('可以直接提问，或点上方按钮一键分析')
            .fontSize(14)
            .fontColor($r('app.color.ink_tertiary'))
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10, scroller: this.scroller }) {
          ForEach(this.messages, (m: ChatMessage) => {
            ListItem() {
              this.Bubble(m)
            }
          }, (m: ChatMessage, index: number) => `${index}_${m.who}_${m.text}`)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16, top: 6, bottom: 6 })
        .scrollBar(BarState.Off)
      }

      if (this.loading) {
        Row({ space: 8 }) {
          LoadingProgress().width(20).height(20).color($r('app.color.accent'))
          Text(this.loadingTip).fontSize(13).fontColor($r('app.color.ink_tertiary'))
        }
        .width('100%')
        .padding({ left: 16, top: 4, bottom: 4 })
      }

      // 输入栏
      Row({ space: 8 }) {
        TextInput({ text: $$this.input, placeholder: '问问 AI，例如：晚饭吃什么好？' })
          .layoutWeight(1)
          .height(42)
          .fontSize(14)
          .backgroundColor($r('app.color.surface'))
          .borderRadius(21)
          .enabled(!this.loading)
          .maxLength(500) // 与服务端 question 上限一致
          .enterKeyType(EnterKeyType.Send)
          .onSubmit(() => {
            this.ask()
          })
        Button('发送')
          .height(42)
          .fontSize(14)
          .backgroundColor($r('app.color.accent'))
          .enabled(!this.loading && this.input.trim() !== '')
          .onClick(() => {
            this.ask()
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 16 })
    }
    .width('100%')
    .height('100%')
  }

  build() {
    // 右下角悬浮按钮
    Row() {
      Image($r('app.media.ic_sparkle')).width(24).height(24)
    }
    .justifyContent(FlexAlign.Center)
    .width(56)
    .height(56)
    .borderRadius(28)
    .backgroundColor($r('app.color.accent'))
    .shadow({ radius: 12, color: 'rgba(163, 74, 56, 0.3)', offsetY: 4 })
    .margin({ right: 20, bottom: 20 })
    .onClick(() => {
      if (isRealEntry() && !AuthService.isLoggedIn()) { // AI 接口需要登录：先去登录页，成功后自动回来
        this.jumpToLogin()
        return
      }
      this.refreshContext()
      this.show = true
    })
    .bindSheet($$this.show, this.Panel(), {
      height: SheetSize.LARGE,
      title: { title: 'AI 饮食助手' },
      backgroundColor: $r('app.color.bg_page')
    })
  }
}
