// 启动动画页 —— App 点开先进这里：一圈环形曲线以心跳节奏跳动，围着首页同款苹果，跳 3 拍后进首页
// 背景与首页同为 bg_page，且和系统启动窗口（start_window_background）同色，衔接不闪变
import { isRealEntry } from '../common/EntryFlag'
import { AuthService } from '../service/AuthService'

const BEATS = 3 // 心跳拍数，每次启动固定播这么多拍
const PERIOD = 700 // 一拍时长（ms），与下方 4 个关键帧 duration 之和一致
const SAFE_EXIT = BEATS * PERIOD + 500 // 兜底跳转时刻（ms）
const START_DELAY = 50 // 等首帧上屏的延时（ms），见 onPageShow 注释

@Entry
@Component
struct Splash {
  @State beat: number = 1 // 环形曲线的缩放倍数，心跳靠它驱动
  private started: boolean = false // onPageShow 可能多次触发，动画只启动一次
  private entered: boolean = false // 动画完成回调与兜底定时器只放行一个
  private fallback: number = -1 // 兜底定时器 id，页面销毁时清掉

  // keyframeAnimateTo 必须在页面渲染完成后调用：放在 aboutToAppear（构建前）动画整个不生效，
  // 实测一次都不跳。onPageShow 在页面显示后触发，再延时 50ms 等首帧上屏，保证每一拍都真实播放
  onPageShow(): void {
    if (this.started) {
      return
    }
    this.started = true
    setTimeout(() => {
      // 心跳节奏「咚-哒—」：快扩 → 回落 → 小扩 → 缓慢归位；拍数固定，每次进 App 表现一致
      this.getUIContext().keyframeAnimateTo({
        iterations: BEATS,
        onFinish: () => {
          this.enter()
        }
      }, [
        { duration: 120, curve: Curve.EaseOut, event: () => { this.beat = 1.15 } },
        { duration: 110, curve: Curve.EaseIn, event: () => { this.beat = 1 } },
        { duration: 100, curve: Curve.EaseOut, event: () => { this.beat = 1.08 } },
        { duration: 370, curve: Curve.EaseInOut, event: () => { this.beat = 1 } }
      ])
      if (isRealEntry()) {
        // 兜底：动画被系统中断而没回调时，到点也进首页，避免卡在启动页（预览器不跳转）
        this.fallback = setTimeout(() => {
          this.enter()
        }, SAFE_EXIT)
      }
    }, START_DELAY)
  }

  aboutToDisappear(): void {
    clearTimeout(this.fallback)
  }

  // 进入下一页：replaceUrl 不把启动页留在路由栈里，返回键回不到它
  // 已登录直接进首页；未登录进登录页（带 fromSplash 标记：登录页不显示返回、成功后 replaceUrl 进首页）
  private enter(): void {
    if (this.entered) {
      return
    }
    this.entered = true
    if (AuthService.isLoggedIn()) {
      this.getUIContext().getRouter().replaceUrl({ url: 'pages/Index' })
    } else {
      const params: Record<string, boolean> = { 'fromSplash': true }
      this.getUIContext().getRouter().replaceUrl({ url: 'pages/Login', params: params })
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 背景层：延伸进状态栏/导航条避让区补色，消除上下露白（预览器不跑 EntryAbility，
      // setWindowBackgroundColor 不生效，须在页面层做；动画内容不延伸，不顶进状态栏）
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.bg_page'))
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      // 环形曲线：圆形边框画成的空环，随 beat 一起放大缩小
      Column()
        .width(136)
        .height(136)
        .borderRadius(68)
        .border({ width: 3, color: $r('app.color.accent') })
        .scale({ x: this.beat, y: this.beat })

      // 首页同款苹果
      Image($r('app.media.photo_apple'))
        .width(96)
        .height(96)
        .borderRadius(48)
        .objectFit(ImageFit.Cover)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_page'))
  }
}
