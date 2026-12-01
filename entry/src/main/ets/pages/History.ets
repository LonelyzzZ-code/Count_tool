// 历史记录页 —— 全局 Tab 页（原型 F5）：三统计卡 / 两周摄入趋势柱状图 / 14 天明细列表（点击展开+删除）
import { common } from '@kit.AbilityKit'
import { FoodRecord, DayStat } from '../model/Models'
import { RecordService } from '../service/RecordService'
import { GoalService } from '../service/GoalService'
import { MockData } from '../common/MockData'
import { isRealEntry } from '../common/EntryFlag'

const DAYS = 14
const WEEK_NAMES: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六']
const BAR_AREA_H = 160 // 柱状图绘图区总高度
const LABEL_AREA = 18 // 柱子下方日期标签+间距的预留高度（目标线对齐与防溢出都要扣掉）

@Component
export struct History {
  @State days: DayStat[] = [] // 升序（旧→新），柱状图用
  @State dailyAvg: number = 0
  @State okDays: number = 0 // 达标天数
  @State overDays: number = 0 // 超标天数
  @State recordDays: number = 0 // 有记录的天数
  @State goalKcal: number = 0
  @State expandedDate: string = '' // 当前展开的日期
  // 数据变更总线：其他页写入记录/改目标后自动重载（TabContent 懒加载，aboutToAppear 只执行一次）
  @StorageLink('recordVersion') @Watch('load') recordVersion: number = 0
  private maxScale: number = 1 // 柱高归一化分母：max(最大日摄入, 目标)

  aboutToAppear(): void {
    this.load()
  }

  private ctx(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext
  }

  private load(): void {
    const host = this.getUIContext().getHostContext()
    const isPreview = !isRealEntry() // 预览器走 FakeUIAbility（空生命周期），用内存 mock
    const context = host as common.UIAbilityContext
    const today = RecordService.todayStr()
    const startD = new Date(`${today}T00:00:00`)
    startD.setDate(startD.getDate() - (DAYS - 1))
    const startDate = RecordService.dateStr(startD)
    this.goalKcal = isPreview ? MockData.goal() : GoalService.get(context)

    const records = isPreview ? MockData.records() : RecordService.getRange(context, startDate, today)
    const list: DayStat[] = []
    let total = 0
    let ok = 0
    let over = 0
    let recordDays = 0
    let maxIntake = 0
    for (let i = 0; i < DAYS; i++) {
      const d = new Date(`${startDate}T00:00:00`)
      d.setDate(d.getDate() + i)
      const date = RecordService.dateStr(d)
      const dayRecords = records.filter((r: FoodRecord) => r.date === date)
      let intake = 0
      for (const r of dayRecords) {
        intake += r.kcal
      }
      if (dayRecords.length > 0) {
        recordDays += 1
        total += intake
        if (intake <= this.goalKcal) {
          ok += 1
        } else {
          over += 1
        }
      }
      if (intake > maxIntake) {
        maxIntake = intake
      }
      list.push({
        date: date,
        weekText: WEEK_NAMES[d.getDay()],
        intakeKcal: intake,
        recordCount: dayRecords.length,
        remainKcal: this.goalKcal - intake,
        records: dayRecords
      })
    }
    this.days = list
    this.recordDays = recordDays
    this.dailyAvg = recordDays > 0 ? Math.round(total / recordDays) : 0
    this.okDays = ok
    this.overDays = over
    this.maxScale = Math.max(maxIntake, this.goalKcal, 1)
  }

  // 删除前弹确认：记录没有编辑功能，删了就找不回来
  private del(r: FoodRecord): void {
    const dialog: AlertDialogParamWithButtons = {
      message: `删除「${r.meal} · ${r.foodName}」这条记录？`,
      autoCancel: true,
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
        fontColor: $r('app.color.danger'),
        action: () => {
          this.doDelete(r.id)
        }
      }
    }
    this.getUIContext().showAlertDialog(dialog)
  }

  private doDelete(id: number | undefined): void {
    if (id === undefined) {
      return
    }
    const host = this.getUIContext().getHostContext()
    if (!isRealEntry()) { // 预览器：直接改内存数据
      MockData.removeById(id)
      this.load()
      return
    }
    RecordService.deleteRecord(host as common.UIAbilityContext, id) // 内部 bump，首页同步刷新
    this.load()
  }

  // 柱高（vp）：最高柱 + 标签区不超出绘图区
  private barH(intake: number): number {
    return Math.max(4, Math.round(intake / this.maxScale * (BAR_AREA_H - LABEL_AREA)))
  }

  // 日期标签 '9/25'
  private dateLabel(date: string): string {
    const parts = date.split('-')
    return `${parseInt(parts[1])}/${parseInt(parts[2])}`
  }

  build() {
    Column() {
      // 顶部标题栏
      Row() {
        Text('历史记录').fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        Blank()
        Text('最近 14 天').fontSize(12).fontColor($r('app.color.ink_tertiary'))
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

      Scroll() {
        Column({ space: 16 }) {
          // 顶部三统计卡
          Row({ space: 10 }) {
            Column({ space: 4 }) {
              Text('日均摄入').fontSize(12).fontColor($r('app.color.ink_tertiary'))
              Text(`${this.dailyAvg}`).fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
              Text('kcal').fontSize(11).fontColor($r('app.color.ink_tertiary'))
            }
            .layoutWeight(1)
            .padding({ top: 14, bottom: 14 })
            .backgroundColor($r('app.color.surface'))
            .borderRadius(16)

            Column({ space: 4 }) {
              Text('达标天数').fontSize(12).fontColor($r('app.color.ink_tertiary'))
              Text(`${this.okDays}`).fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.success'))
              Text('未超标').fontSize(11).fontColor($r('app.color.ink_tertiary'))
            }
            .layoutWeight(1)
            .padding({ top: 14, bottom: 14 })
            .backgroundColor($r('app.color.surface'))
            .borderRadius(16)

            Column({ space: 4 }) {
              Text('超标天数').fontSize(12).fontColor($r('app.color.ink_tertiary'))
              Text(`${this.overDays}`).fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.danger'))
              Text('超出目标').fontSize(11).fontColor($r('app.color.ink_tertiary'))
            }
            .layoutWeight(1)
            .padding({ top: 14, bottom: 14 })
            .backgroundColor($r('app.color.surface'))
            .borderRadius(16)
          }
          .width('100%')

          // 两周摄入趋势
          Column({ space: 12 }) {
            Row() {
              Text('两周摄入趋势').fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
              Blank()
              Text('单位：kcal').fontSize(12).fontColor($r('app.color.ink_tertiary'))
            }
            .width('100%')
            Text(`柱形为每日总摄入，高亮线为每日目标 ${this.goalKcal} kcal`)
              .fontSize(11).fontColor($r('app.color.ink_tertiary'))
              .width('100%')

            // 柱状图：目标横线用 Stack 叠加，位置按 goal/maxScale 折算
            Stack({ alignContent: Alignment.Top }) {
              Column()
                .width('100%')
                .height(2)
                .backgroundColor($r('app.color.accent'))
                .opacity(0.9)
                .margin({ top: BAR_AREA_H - LABEL_AREA - this.barH(this.goalKcal) })

              Row({ space: 4 }) {
                ForEach(this.days, (d: DayStat) => {
                  Column({ space: 4 }) {
                    Column()
                      .width('100%')
                      .height(this.barH(d.intakeKcal))
                      .backgroundColor(d.intakeKcal > this.goalKcal ? $r('app.color.accent') : $r('app.color.success'))
                      .borderRadius(3)
                    Text(this.dateLabel(d.date))
                      .fontSize(9)
                      .fontColor($r('app.color.ink_tertiary'))
                      .maxLines(1)
                  }
                  .layoutWeight(1)
                }, (d: DayStat) => `${d.date}_${this.recordVersion}`) // key 带数据版本：ForEach 同键会复用旧组件不刷新，改目标/记一笔后柱形才能重算
              }
              .alignItems(VerticalAlign.Bottom)
              .width('100%')
              .height(BAR_AREA_H)
            }
            .width('100%')
            .height(BAR_AREA_H)

            Text(`趋势判断：日均 ${this.dailyAvg} kcal，${this.overDays === 0 ? '未超目标' : `有 ${this.overDays} 天超出目标`}`)
              .fontSize(12).fontColor($r('app.color.ink_secondary'))
              .padding(10)
              .backgroundColor($r('app.color.surface_alt'))
              .borderRadius(10)
              .width('100%')
          }
          .padding(14)
          .backgroundColor($r('app.color.surface'))
          .borderRadius(16)
          .alignItems(HorizontalAlign.Start)
          .width('100%')

          // 每日明细列表
          Column({ space: 10 }) {
            Row() {
              Text('每日饮食明细').fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
              Blank()
              Text('点击展开').fontSize(12).fontColor($r('app.color.ink_tertiary'))
            }
            .width('100%')

            ForEach(this.days.slice().reverse(), (d: DayStat) => {
              Column({ space: 10 }) {
                // 日汇总行
                Row({ space: 10 }) {
                  Column({ space: 2 }) {
                    Text(d.weekText).fontSize(11).fontColor($r('app.color.ink_tertiary'))
                    Text(`${parseInt(d.date.split('-')[1])}月${parseInt(d.date.split('-')[2])}日`)
                      .fontSize(14).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
                  }
                  .alignItems(HorizontalAlign.Start)

                  Column({ space: 2 }) {
                    Row({ space: 4 }) {
                      Text(`${d.intakeKcal}`).fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
                      Text('kcal').fontSize(11).fontColor($r('app.color.ink_tertiary'))
                    }
                    .alignItems(VerticalAlign.Bottom)
                    Text(`${d.recordCount} 条记录`).fontSize(11).fontColor($r('app.color.ink_tertiary'))
                  }
                  .alignItems(HorizontalAlign.Start)

                  Blank()

                  Text(d.remainKcal >= 0 ? `剩余 ${d.remainKcal}` : `超出 ${-d.remainKcal}`)
                    .fontSize(12)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(d.remainKcal >= 0 ? $r('app.color.success') : $r('app.color.danger'))
                    .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                    .backgroundColor(d.remainKcal >= 0 ? $r('app.color.success_soft') : $r('app.color.danger_soft'))
                    .borderRadius(10)

                  Image(this.expandedDate === d.date ? $r('app.media.ic_chevron_up') : $r('app.media.ic_chevron_down'))
                    .width(16).height(16)
                }
                .width('100%')
                .onClick(() => {
                  this.expandedDate = this.expandedDate === d.date ? '' : d.date
                })

                // 展开区：当日明细
                if (this.expandedDate === d.date) {
                  if (d.records.length === 0) {
                    Text('当日暂无记录').fontSize(12).fontColor($r('app.color.ink_tertiary')).padding(8)
                      .width('100%').textAlign(TextAlign.Center)
                  } else {
                    ForEach(d.records, (r: FoodRecord) => {
                      Row({ space: 8 }) {
                        Column({ space: 2 }) {
                          Text(`${r.meal} · ${r.foodName}`).fontSize(13).fontColor($r('app.color.ink'))
                          Text(`${r.portion} · ${r.createTime}`).fontSize(11).fontColor($r('app.color.ink_tertiary'))
                        }
                        .alignItems(HorizontalAlign.Start)

                        Blank()

                        Text(`${r.kcal} kcal`).fontSize(13).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
                        Text('删')
                          .fontSize(12).fontColor($r('app.color.danger'))
                          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                          .backgroundColor($r('app.color.danger_soft'))
                          .borderRadius(10)
                          .onClick(() => this.del(r))
                      }
                      .width('100%')
                      .padding(8)
                      .backgroundColor($r('app.color.surface_alt'))
                      .borderRadius(10)
                    }, (r: FoodRecord) => `${r.id}`)
                  }
                }
              }
              .padding(12)
              .backgroundColor($r('app.color.surface'))
              .borderRadius(16)
              .width('100%')
            }, (d: DayStat) => `${d.date}_${this.recordVersion}`) // key 带数据版本：改目标后各日"剩余/超出"与展开明细才能同步
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
        }
        // 底部留出 AI 悬浮按钮的高度，避免遮住最后一张卡片
        .padding({ left: 16, right: 16, bottom: 96 })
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
