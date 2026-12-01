// 目标设置页 —— 全局 Tab 页（原型 F2）：深色当前目标卡 / ±步进 / 档位快捷 chips / 恢复默认+保存
import { common } from '@kit.AbilityKit'
import { GoalService, DEFAULT_GOAL } from '../service/GoalService'
import { RecordService } from '../service/RecordService'
import { DailySummary } from '../model/Models'
import { MockData } from '../common/MockData'
import { isRealEntry } from '../common/EntryFlag'

const STEPS: number[] = [1200, 1400, 1650, 1800, 2000, 2200]
const MIN_GOAL = 800
const MAX_GOAL = 5000
const STEP_SIZE = 50

@Component
export struct GoalSetting {
  @State goalInput: string = ''
  @State hint: string = ''
  @State summary: DailySummary | null = null
  // 数据变更总线：改目标/加记录后刷新卡片上的今日摄入与剩余（保存自身也会经 bump 回调到此）
  @StorageLink('recordVersion') @Watch('onDataChange') recordVersion: number = 0

  aboutToAppear(): void {
    if (!isRealEntry()) { // 预览器：用内存 mock
      this.goalInput = `${MockData.goal()}`
      this.summary = MockData.summary(RecordService.todayStr())
      return
    }
    this.goalInput = `${GoalService.get(this.ctx())}`
    this.summary = RecordService.getTodaySummary(this.ctx(), RecordService.todayStr())
  }

  private ctx(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext
  }

  private onDataChange(): void {
    if (!isRealEntry()) { // 预览器：用内存 mock
      this.summary = MockData.summary(RecordService.todayStr())
      return
    }
    this.summary = RecordService.getTodaySummary(this.ctx(), RecordService.todayStr())
  }

  private current(): number {
    const v = parseInt(this.goalInput)
    return Number.isNaN(v) ? 0 : v
  }

  // ±步进，限制在 [MIN_GOAL, MAX_GOAL]
  private step(delta: number): void {
    const v = this.current()
    if (v === 0) {
      this.goalInput = `${DEFAULT_GOAL}`
      return
    }
    this.setGoal(Math.min(MAX_GOAL, Math.max(MIN_GOAL, v + delta)))
  }

  private setGoal(v: number): void {
    this.goalInput = `${v}`
    this.hint = ''
  }

  private save(): void {
    if (!isRealEntry()) { // 预览器不可写入，仅提示
      this.getUIContext().getPromptAction().showToast({ message: '预览器不支持写入，请在模拟器/真机上操作' })
      return
    }
    const v = this.current()
    if (v < MIN_GOAL || v > MAX_GOAL) {
      this.hint = `请输入 ${MIN_GOAL} ~ ${MAX_GOAL} 之间的数值`
      return
    }
    GoalService.set(this.ctx(), v)
    this.getUIContext().getPromptAction().showToast({ message: `目标已保存：${v} kcal` })
  }

  // 顶部卡片：当前目标 + 今日摄入/剩余
  @Builder
  GoalCard() {
    Column({ space: 10 }) {
      Text('当前每日热量目标').fontSize(13).fontColor($r('app.color.on_dark_muted'))
      Row({ space: 6 }) {
        Text(this.goalInput === '0' ? '--' : this.goalInput)
          .fontSize(40).fontWeight(FontWeight.Bold).fontColor($r('app.color.on_dark'))
        Text('kcal').fontSize(15).fontColor($r('app.color.on_dark_muted')).margin({ bottom: 8 })
      }
      .alignItems(VerticalAlign.Bottom)
      .width('100%')

      if (this.summary !== null) {
        Text(this.summary.remainKcal >= 0
          ? `今日已摄入 ${this.summary.intakeKcal} kcal，剩余 ${this.summary.remainKcal} kcal`
          : `今日已摄入 ${this.summary.intakeKcal} kcal，已超出 ${-this.summary.remainKcal} kcal`)
          .fontSize(13).fontColor($r('app.color.on_dark'))
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(20)
    .borderRadius(20)
    .backgroundColor($r('app.color.ink'))
  }

  build() {
    Column() {
      // 顶部标题栏（Tab 页无返回键）
      Row() {
        Text('目标设置').fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        Blank()
        Text('每日热量目标').fontSize(12).fontColor($r('app.color.ink_tertiary'))
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

      Scroll() {
        Column({ space: 16 }) {
          this.GoalCard()

          Column({ space: 14 }) {
            Text('输入每日热量摄入目标')
              .fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
              .width('100%')
            Text(`可设 ${MIN_GOAL} ~ ${MAX_GOAL} kcal；建议不低于 1200 kcal，过低不利于健康。`)
              .fontSize(12).fontColor($r('app.color.ink_tertiary'))
              .width('100%')

            // 步进器：− / 输入 / ＋
            Row({ space: 12 }) {
              Row() {
                Image($r('app.media.ic_minus')).width(20).height(20)
              }
              .justifyContent(FlexAlign.Center)
              .width(52).height(52)
              .backgroundColor($r('app.color.surface_alt')).borderRadius(14)
              .onClick(() => this.step(-STEP_SIZE))

              TextInput({ text: this.goalInput })
                .type(InputType.Number)
                .textAlign(TextAlign.Center)
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.ink'))
                .height(52)
                .layoutWeight(1)
                .backgroundColor($r('app.color.surface_alt'))
                .borderRadius(14)
                .border({ width: 1.5, color: $r('app.color.accent') })
                .onChange((v: string) => {
                  this.goalInput = v
                  this.hint = ''
                })

              Row() {
                Image($r('app.media.ic_plus')).width(20).height(20)
              }
              .justifyContent(FlexAlign.Center)
              .width(52).height(52)
              .backgroundColor($r('app.color.surface_alt')).borderRadius(14)
              .onClick(() => this.step(STEP_SIZE))
            }
            .width('100%')

            Text('单位：kcal / 天').fontSize(12).fontColor($r('app.color.ink_tertiary'))
              .width('100%').textAlign(TextAlign.Center)

            // 快捷档位
            Row({ space: 8 }) {
              ForEach(STEPS, (s: number) => {
                Text(`${s}`)
                  .fontSize(13)
                  .fontColor(this.current() === s ? Color.White : $r('app.color.ink_secondary'))
                  .fontWeight(this.current() === s ? FontWeight.Bold : FontWeight.Normal)
                  .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                  .backgroundColor(this.current() === s ? $r('app.color.accent') : $r('app.color.surface'))
                  .borderRadius(12)
                  .border({ width: 1, color: this.current() === s ? $r('app.color.accent') : $r('app.color.border') })
                  .layoutWeight(1)
                  .textAlign(TextAlign.Center)
                  .onClick(() => this.setGoal(s))
              }, (s: number) => `${s}`)
            }
            .width('100%')

            // 换算提示
            Text(`按 ${this.goalInput} kcal 计算，今日已摄入 ${this.summary?.intakeKcal ?? 0} kcal，还可摄入 ${Math.max(0, this.current() - (this.summary?.intakeKcal ?? 0))} kcal。`)
              .fontSize(13)
              .fontColor($r('app.color.ink_secondary'))
              .padding(12)
              .backgroundColor($r('app.color.surface_alt'))
              .borderRadius(12)
              .width('100%')

            if (this.hint !== '') {
              Text(this.hint).fontSize(12).fontColor($r('app.color.danger')).width('100%')
            }

            // 恢复默认 + 保存
            Row({ space: 12 }) {
              Button('恢复默认')
                .layoutWeight(1).height(44)
                .fontSize(15).fontColor($r('app.color.ink_secondary'))
                .backgroundColor($r('app.color.surface'))
                .borderRadius(22)
                .border({ width: 1, color: $r('app.color.border') })
                .onClick(() => this.setGoal(DEFAULT_GOAL))

              Button('保存目标')
                .layoutWeight(1).height(44)
                .fontSize(15).fontWeight(FontWeight.Bold).fontColor(Color.White)
                .backgroundColor($r('app.color.accent'))
                .borderRadius(22)
                .onClick(() => this.save())
            }
            .width('100%')
          }
          .padding(16)
          .backgroundColor($r('app.color.surface'))
          .borderRadius(16)
          .alignItems(HorizontalAlign.Start)
          .width('100%')

          // 返回首页：只切 Tab，不保存输入框里的值（要保存请点上面的"保存目标"）
          Button('返回首页查看剩余额度')
            .width('100%').height(48)
            .fontSize(15).fontWeight(FontWeight.Bold).fontColor(Color.White)
            .backgroundColor($r('app.color.accent'))
            .borderRadius(24)
            .onClick(() => AppStorage.setOrCreate('activeTabIndex', 0))
        }
        .padding({ left: 16, right: 16, top: 12, bottom: 24 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_page'))
  }
}
