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
  // 健身照片：每次进入登录页从列表随机展示一张，呼应"健身热量"主题
  @State fitnessPhoto: Resource = $r('app.media.photo_fitness_1')
  private fitnessPhotos: Resource[] = [
    $r('app.media.photo_fitness_1'),
    $r('app.media.photo_fitness_2'),
    $r('app.media.photo_fitness_3'),
    $r('app.media.photo_fitness_4')
  ]
  // 健身鼓励语：与照片一样，每次进入随机展示一条
  @State motto: string = '汗水不会辜负你'
  private mottos: string[] = [
    '今天流的汗，是明天的好身材',
    '自律给我自由',
    '坚持下来，你会感谢现在的自己',
    '没有奇迹，只有累积',
    '汗水不会辜负你',
    '练完再吃，吃得安心',
    '每一组都算数',
    '比昨天更强一点点',
    '动起来，就赢了一半',
    '身体是自己的，别糊弄它',
    '记录每一口，掌控每一天',
    '今天也是元气满满的一天'
  ]
  // 启动动画直接进来的（未登录冷启动）：路由栈里没有上一页，不显示返回（不做访客模式，必须登录），
  // 登录/注册成功 replaceUrl 进首页；点 AI 按钮进来的则是正常 push，可返回、成功 back
  private fromSplash: boolean = false

  aboutToAppear(): void {
    const raw = this.getUIContext().getRouter().getParams()
    this.fromSplash = raw !== undefined && raw !== null && (raw as Record<string, boolean>)['fromSplash'] === true
    // 随机取一张健身照片和一句鼓励语
    this.fitnessPhoto = this.fitnessPhotos[Math.floor(Math.random() * this.fitnessPhotos.length)]
    this.motto = this.mottos[Math.floor(Math.random() * this.mottos.length)]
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
    Stack() {
      // 背景层：延伸进状态栏/导航条避让区补色，消除上下露白（预览器不跑 EntryAbility，
      // setWindowBackgroundColor 不生效，须在页面层做；内容层不延伸，真机上不顶进状态栏）
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.bg_page'))
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      // 内容层：正常避让系统安全区
      Column() {
        // 顶部栏：仅返回（冷启动进来没有上一页可回，不显示）
        Row() {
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
        .padding({ left: 16, right: 8, top: 4, bottom: 0 })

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
            .margin({ top: 16 })

            // 健身照片：随机一张，填充表单卡片下方的空白；负边距抵消父容器 16 内边距，贴住屏幕两侧
            Image(this.fitnessPhoto)
              .width('100%')
              .height(260)
              .objectFit(ImageFit.Cover)
              .borderRadius(18)
              .margin({ left: -16, right: -16, top: 20 })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 8, bottom: 24 })
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
        .align(Alignment.Top)

        // 底部固定区：随机鼓励语 + 署名，不随内容滚动、始终可见
        Column({ space: 6 }) {
          Text(`「${this.motto}」`)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontStyle(FontStyle.Italic)
            .fontColor($r('app.color.accent'))
            .letterSpacing(2)
          Text('伍活豪、陈嘉浩作品')
            .fontSize(12)
            .fontColor($r('app.color.ink_tertiary'))
          Text('Version：1.1')
            .fontSize(12)
            .fontColor($r('app.color.ink_tertiary'))
        }
        .width('100%')
        .padding({ top: 10, bottom: 14 })
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }
}
