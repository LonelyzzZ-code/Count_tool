// 登录/注册页 —— 账号密码换 JWT（AI 接口需要登录）
// 入口：① 冷启动未登录由 Splash replaceUrl 进来（必须登录，不做访客模式）；
//       ② 未登录时点 AI 悬浮按钮 push 进来；成功后 back 回到原页面
import { AuthService } from '../service/AuthService'
import { isRealEntry } from '../common/EntryFlag'

@Entry
@Component
struct Login {
  @State username: string = ''
  @State password: string = ''
  @State hint: string = '' // 校验或接口返回的错误提示
  @State busy: boolean = false // 请求进行中，按钮置灰防重复提交
  // 启动动画直接进来的（未登录冷启动）：路由栈里没有上一页，不显示返回（不做访客模式，必须登录），
  // 登录/注册成功 replaceUrl 进首页；点 AI 按钮进来的则是正常 push，可返回、成功 back
  private fromSplash: boolean = false

  aboutToAppear(): void {
    const raw = this.getUIContext().getRouter().getParams()
    this.fromSplash = raw !== undefined && raw !== null && (raw as Record<string, boolean>)['fromSplash'] === true
  }

  // register=true 走注册，否则登录；成功处理相同（后端都直接下发 token）
  private async submit(register: boolean): Promise<void> {
    if (!isRealEntry()) { // 预览器不可发请求，仅提示
      this.getUIContext().getPromptAction().showToast({ message: '预览器不支持登录，请在模拟器/真机上操作' })
      return
    }
    if (this.busy) {
      return
    }
    const name = this.username.trim()
    if (name.length < 3 || name.length > 20) {
      this.hint = '用户名需 3~20 个字符'
      return
    }
    if (this.password.length < 6 || this.password.length > 32) {
      this.hint = '密码需 6~32 位'
      return
    }
    this.busy = true
    this.hint = ''
    try {
      if (register) {
        await AuthService.register(name, this.password)
      } else {
        await AuthService.login(name, this.password)
      }
      if (this.fromSplash) { // 从启动页进来时栈里没有上一页，back 无效，直接替换进首页
        this.getUIContext().getRouter().replaceUrl({ url: 'pages/Index' })
      } else {
        this.getUIContext().getRouter().back()
      }
    } catch (e) {
      this.hint = (e as Error).message // 服务端的中文提示，如"用户名或密码错误"
    } finally {
      this.busy = false
    }
  }

  build() {
    Column() {
      // 顶部栏：标题 + 返回
      Row() {
        Text('账号登录').fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        Blank()
        if (!this.fromSplash) { // 冷启动进来没有上一页可回，且不做访客模式：不显示返回
          Text('返回').fontSize(14).fontColor($r('app.color.ink_secondary'))
            .padding({ top: 8, bottom: 8, left: 8 })
            .onClick(() => {
              if (!isRealEntry()) { // 预览器不支持页面路由，back 无效；给提示而不是静默没反应
                this.getUIContext().getPromptAction().showToast({ message: '预览器不支持返回，请在模拟器/真机上验证' })
                return
              }
              this.getUIContext().getRouter().back()
            })
        }
      }
      .width('100%')
      .padding({ left: 16, right: 8, top: 12, bottom: 8 })

      Scroll() {
        Column() {
          // 品牌区：首页同款苹果
          Image($r('app.media.photo_apple'))
            .width(72)
            .height(72)
            .borderRadius(36)
            .objectFit(ImageFit.Cover)
          Text('Count_tool')
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.ink'))
            .margin({ top: 10 })
          Text('登录后即可使用 AI 饮食分析')
            .fontSize(13)
            .fontColor($r('app.color.ink_secondary'))
            .margin({ top: 4 })

          // 表单卡片
          Column({ space: 12 }) {
            TextInput({ text: $$this.username, placeholder: '用户名（3~20 个字符）' })
              .width('100%')
              .height(46)
              .fontSize(15)
              .fontColor($r('app.color.ink'))
              .backgroundColor($r('app.color.surface_alt'))
              .borderRadius(14)
            TextInput({ text: $$this.password, placeholder: '密码（6~32 位）' })
              .type(InputType.Password)
              .width('100%')
              .height(46)
              .fontSize(15)
              .fontColor($r('app.color.ink'))
              .backgroundColor($r('app.color.surface_alt'))
              .borderRadius(14)
              .enterKeyType(EnterKeyType.Done)
              .onSubmit(() => {
                this.submit(false)
              })

            if (this.hint !== '') {
              Text(this.hint).fontSize(12).fontColor($r('app.color.danger')).width('100%')
            }

            Button('登录')
              .width('100%')
              .height(46)
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.on_dark'))
              .backgroundColor($r('app.color.accent'))
              .borderRadius(23)
              .enabled(!this.busy)
              .onClick(() => {
                this.submit(false)
              })
            Button('没有账号？注册')
              .width('100%')
              .height(46)
              .fontSize(14)
              .fontColor($r('app.color.ink_secondary'))
              .backgroundColor($r('app.color.surface'))
              .borderRadius(23)
              .border({ width: 1, color: $r('app.color.border') })
              .enabled(!this.busy)
              .onClick(() => {
                this.submit(true)
              })
          }
          .width('100%')
          .padding(16)
          .backgroundColor($r('app.color.surface'))
          .borderRadius(18)
          .margin({ top: 24 })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 36, bottom: 24 })
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_page'))
  }
}
