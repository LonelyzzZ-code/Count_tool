// 目标设置页 —— 全局 Tab 页（原型 F2）：橙渐变当前目标卡 / ±步进 / 档位快捷 chips / 恢复默认+保存
import { common } from '@kit.AbilityKit'
import { GoalService, DEFAULT_GOAL } from '../service/GoalService'
import { RecordService } from '../service/RecordService'
import { DailySummary } from '../model/Models'
import { promptAction } from '@kit.ArkUI'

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
    this.goalInput = `${GoalService.get(this.ctx())}`
    this.summary = RecordService.getTodaySummary(this.ctx(), RecordService.todayStr())
  }

  private ctx(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext
  }

  private onDataChange(): void {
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

  private save(backAfterSave: boolean): void {
    const v = this.current()
    if (v < MIN_GOAL || v > MAX_GOAL) {
      this.hint = `请输入 ${MIN_GOAL} ~ ${MAX_GOAL} 之间的数值`
      return
    }
    GoalService.set(this.ctx(), v)
    promptAction.showToast({ message: `目标已保存：${v} kcal` })
    if (backAfterSave) {
      AppStorage.setOrCreate('activeTabIndex', 0) // 切回首页查看剩余额度
    }
  }

  // 顶部橙渐变卡片：当前目标 + 今日摄入/剩余
  @Builder
  GoalCard() {
    Column({ space: 10 }) {
      Text('当前每日热量目标').fontSize(13).fontColor('#FFF3DC')
      Row({ space: 6 }) {
        Text(this.goalInput === '0' ? '--' : this.goalInput)
          .fontSize(40).fontWeight(FontWeight.Bold).fontColor(Color.White)
        Text('kcal').fontSize(15).fontColor('#FFF3DC').margin({ bottom: 8 })
      }
      .alignItems(VerticalAlign.Bottom)
      .width('100%')

      if (this.summary !== null) {
        Text(`今日已摄入 ${this.summary.intakeKcal} kcal，剩余 ${this.summary.remainKcal} kcal`)
          .fontSize(13).fontColor(Color.White)
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(20)
    .borderRadius(20)
    .linearGradient({ angle: 135, colors: [['#FFB13B', 0.0], ['#F78E1E', 1.0]] })
  }

  build() {
    Column() {
      // 顶部标题栏（Tab 页无返回键）
      Row() {
        Text('目标设置').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#1F2430')
        Blank()
        Text('每日热量目标').fontSize(12).fontColor('#9AA1AA')
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

      Scroll() {
        Column({ space: 16 }) {
          this.GoalCard()

          Column({ space: 14 }) {
            Text('输入每日热量摄入目标')
              .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#1F2430')
              .width('100%')
            Text('建议每日不低于 1200 kcal，过低不利于健康。')
              .fontSize(12).fontColor('#9AA1AA')
              .width('100%')

            // 步进器：− / 输入 / ＋
            Row({ space: 12 }) {
              Text('−')
                .fontSize(22).fontColor('#5A6472')
                .width(52).height(52).textAlign(TextAlign.Center)
                .backgroundColor('#F2F4F7').borderRadius(14)
                .onClick(() => this.step(-STEP_SIZE))

              TextInput({ text: this.goalInput })
                .type(InputType.Number)
                .textAlign(TextAlign.Center)
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .fontColor('#1F2430')
                .height(52)
                .layoutWeight(1)
                .backgroundColor('#FFFBF0')
                .borderRadius(14)
                .border({ width: 1.5, color: '#F5A623' })
                .onChange((v: string) => {
                  this.goalInput = v
                  this.hint = ''
                })

              Text('＋')
                .fontSize(22).fontColor('#5A6472')
                .width(52).height(52).textAlign(TextAlign.Center)
                .backgroundColor('#F2F4F7').borderRadius(14)
                .onClick(() => this.step(STEP_SIZE))
            }
            .width('100%')

            Text('单位：kcal / 天').fontSize(12).fontColor('#9AA1AA')
              .width('100%').textAlign(TextAlign.Center)

            // 快捷档位
            Row({ space: 8 }) {
              ForEach(STEPS, (s: number) => {
                Text(`${s}`)
                  .fontSize(13)
                  .fontColor(this.current() === s ? Color.White : '#5A6472')
                  .fontWeight(this.current() === s ? FontWeight.Bold : FontWeight.Normal)
                  .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                  .backgroundColor(this.current() === s ? '#1F2430' : Color.White)
                  .borderRadius(12)
                  .border({ width: 1, color: this.current() === s ? '#1F2430' : '#E4E8EE' })
                  .layoutWeight(1)
                  .textAlign(TextAlign.Center)
                  .onClick(() => this.setGoal(s))
              }, (s: string) => s)
            }
            .width('100%')

            // 换算提示
            Text(`按 ${this.goalInput} kcal 计算，今日已摄入 ${this.summary?.intakeKcal ?? 0} kcal，还可摄入 ${Math.max(0, this.current() - (this.summary?.intakeKcal ?? 0))} kcal。`)
              .fontSize(13)
              .fontColor('#5A6472')
              .padding(12)
              .backgroundColor('#F6F7F9')
              .borderRadius(12)
              .width('100%')

            if (this.hint !== '') {
              Text(this.hint).fontSize(12).fontColor('#E5484D').width('100%')
            }

            // 恢复默认 + 保存
            Row({ space: 12 }) {
              Button('恢复默认')
                .layoutWeight(1).height(44)
                .fontSize(15).fontColor('#5A6472')
                .backgroundColor(Color.White)
                .borderRadius(22)
                .border({ width: 1, color: '#E4E8EE' })
                .onClick(() => this.setGoal(DEFAULT_GOAL))

              Button('保存目标')
                .layoutWeight(1).height(44)
                .fontSize(15).fontWeight(FontWeight.Bold).fontColor(Color.White)
                .backgroundColor('#F5A623')
                .borderRadius(22)
                .onClick(() => this.save(false))
            }
            .width('100%')
          }
          .padding(16)
          .backgroundColor(Color.White)
          .borderRadius(16)
          .alignItems(HorizontalAlign.Start)
          .width('100%')

          // 返回首页
          Button('返回首页查看剩余额度 →')
            .width('100%').height(48)
            .fontSize(15).fontWeight(FontWeight.Bold).fontColor(Color.White)
            .backgroundColor('#1F2430')
            .borderRadius(24)
            .onClick(() => this.save(true))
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
    .backgroundColor('#F6F7F9')
  }
}
