// 记录页 —— 全局 Tab 页（原型 F3）：四餐次 / 分类筛选 / 食物 chips 流式选择；支持整餐预填确认
import { common } from '@kit.AbilityKit'
import { FoodItem, FavoriteMealItem, FavoriteMeal } from '../model/Models'
import { FoodService } from '../service/FoodService'
import { RecordService } from '../service/RecordService'
import { promptAction } from '@kit.ArkUI'

const CATEGORIES: string[] = ['全部', '主食', '荤菜', '素菜', '蛋奶', '饮品', '水果', '零食', '汤锅']
const MEAL_NAMES: string[] = ['早餐', '午餐', '晚餐', '加餐']

// 分类 → emoji 图标（收藏卡与 chips 用）
function catIcon(category: string): string {
  switch (category) {
    case '主食': return '🍚'
    case '荤菜': return '🥩'
    case '素菜': return '🥬'
    case '蛋奶': return '🥚'
    case '饮品': return '🥤'
    case '水果': return '🍎'
    case '零食': return '🍪'
    case '汤锅': return '🍲'
    default: return '🍽️'
  }
}

@Component
export struct RecordPage {
  @State meal: string = '早餐'
  @State keyword: string = ''
  @State category: string = '全部'
  @State results: FoodItem[] = []
  @State selected: FoodItem | null = null
  @State todayIntake: number = 0
  // 收藏的一餐预填：首页点"添加"后经 AppStorage 传入，确认后才入库
  @StorageLink('pendingFavorite') @Watch('onPendingFavorite') pendingJson: string = ''
  @State pendingItems: FavoriteMealItem[] = []
  // 数据变更总线：他页写入后刷新今日已摄入（TabContent 懒加载，aboutToAppear 只执行一次）
  @StorageLink('recordVersion') @Watch('refreshData') recordVersion: number = 0

  aboutToAppear(): void {
    // 按当前时刻推断默认餐次：<10点早餐，10-15点午餐，其余晚餐
    const h = new Date().getHours()
    this.meal = h < 10 ? '早餐' : (h < 15 ? '午餐' : '晚餐')
    this.refreshData()
  }

  private ctx(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext
  }

  // 收藏一餐预填到达：选中餐次 + 带入整餐清单
  private onPendingFavorite(): void {
    if (this.pendingJson === '') {
      return
    }
    const fav = JSON.parse(this.pendingJson) as FavoriteMeal
    this.meal = fav.meal
    this.pendingItems = fav.items
    this.selected = null
    promptAction.showToast({ message: `已带入收藏的${fav.meal}（${fav.items.length} 项），确认后入库` })
  }

  // 整餐入库：逐条写入当前餐次，完成后切回首页
  private savePending(): void {
    const today = RecordService.todayStr()
    const now = RecordService.nowTimeStr()
    for (const p of this.pendingItems) {
      RecordService.addRecord(this.ctx(), {
        date: today,
        meal: this.meal,
        foodName: p.foodName,
        portion: p.portion,
        kcal: p.kcal,
        createTime: now
      })
    }
    promptAction.showToast({ message: `已记录整餐 ${this.pendingItems.length} 项` })
    this.pendingItems = []
    this.pendingJson = '' // 清空预填源，同一收藏再次带入时值变化才能触发 @Watch
    AppStorage.setOrCreate('activeTabIndex', 0)
  }

  // chip 选中态：单选 或 命中预填清单
  private isPicked(item: FoodItem): boolean {
    if (this.selected?.name === item.name) {
      return true
    }
    return this.pendingItems.some((p: FavoriteMealItem) => p.foodName === item.name)
  }

  private refreshData(): void {
    this.results = FoodService.search(this.ctx(), this.keyword, this.category)
    this.todayIntake = RecordService.getTodaySummary(this.ctx(), RecordService.todayStr()).intakeKcal
  }

  // 写入一条当前餐次记录；backHome=true 时切回首页查看汇总
  private save(item: FoodItem, backHome: boolean): void {
    RecordService.addRecord(this.ctx(), {
      date: RecordService.todayStr(),
      meal: this.meal,
      foodName: item.name,
      portion: item.portion,
      kcal: item.kcal,
      createTime: RecordService.nowTimeStr()
    })
    promptAction.showToast({ message: `已记入${this.meal}：${item.name} ${item.kcal} kcal` })
    this.selected = null
    this.refreshData()
    if (backHome) {
      AppStorage.setOrCreate('activeTabIndex', 0) // 首页 @StorageLink 自动切换并刷新
    }
  }

  build() {
    Column() {
      // 顶部标题栏（Tab 页无返回键）
      Row() {
        Text('记录饮食').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#1F2430')
        Blank()
        Column({ space: 2 }) {
          Text('今日已摄入').fontSize(11).fontColor('#8A9099')
          Text(`${this.todayIntake} kcal`).fontSize(15).fontWeight(FontWeight.Bold).fontColor('#0FA968')
        }
        .alignItems(HorizontalAlign.End)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

      Scroll() {
        Column({ space: 16 }) {
          // 记录到哪一餐
          Column({ space: 10 }) {
            Text('记录到哪一餐').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#1F2430')
            Row({ space: 10 }) {
              ForEach(MEAL_NAMES, (m: string) => {
                Text(m)
                  .fontSize(14)
                  .fontColor(this.meal === m ? Color.White : '#5A6472')
                  .fontWeight(this.meal === m ? FontWeight.Bold : FontWeight.Normal)
                  .padding({ left: 20, right: 20, top: 9, bottom: 9 })
                  .backgroundColor(this.meal === m ? '#0FA968' : Color.White)
                  .borderRadius(20)
                  .border({ width: 1, color: this.meal === m ? '#0FA968' : '#E4E8EE' })
                  .layoutWeight(1)
                  .textAlign(TextAlign.Center)
                  .onClick(() => {
                    this.meal = m
                  })
              }, (m: string) => m)
            }
            .width('100%')
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')

          // 选择食物卡片
          Column({ space: 12 }) {
            Text('选择食物').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#1F2430')
              .width('100%')

            Row({ space: 8 }) {
              Text('🔍').fontSize(14)
              TextInput({ placeholder: '搜索食物，如 米饭 / 鸡胸肉', text: this.keyword })
                .backgroundColor(Color.Transparent)
                .padding(0)
                .height(36)
                .onChange((v: string) => {
                  this.keyword = v
                  this.results = FoodService.search(this.ctx(), v, this.category)
                })
            }
            .width('100%')
            .padding({ left: 12, right: 12 })
            .height(44)
            .backgroundColor('#F2F4F7')
            .borderRadius(22)

            // 分类 chips 横滑
            Scroll() {
              Row({ space: 8 }) {
                ForEach(CATEGORIES, (c: string) => {
                  Text(c)
                    .fontSize(13)
                    .fontColor(this.category === c ? Color.White : '#5A6472')
                    .fontWeight(this.category === c ? FontWeight.Bold : FontWeight.Normal)
                    .padding({ left: 16, right: 16, top: 7, bottom: 7 })
                    .backgroundColor(this.category === c ? '#1F2430' : Color.White)
                    .borderRadius(16)
                    .border({ width: 1, color: this.category === c ? '#1F2430' : '#E4E8EE' })
                    .onClick(() => {
                      this.category = c
                      this.results = FoodService.search(this.ctx(), this.keyword, c)
                    })
                }, (c: string) => c)
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')

            // 食物 chips 流式布局
            Flex({ wrap: FlexWrap.Wrap, alignContent: FlexAlign.Start }) {
              ForEach(this.results, (item: FoodItem) => {
                Row({ space: 6 }) {
                  Text(catIcon(item.category)).fontSize(14)
                  Text(item.name).fontSize(13).fontColor('#1F2430')
                }
                .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                .margin({ right: 8, bottom: 8 })
                .backgroundColor(this.isPicked(item) ? '#E6F6EF' : Color.White)
                .borderRadius(18)
                .border({
                  width: 1,
                  color: this.isPicked(item) ? '#0FA968' : '#E4E8EE'
                })
                .onClick(() => {
                  this.pendingItems = [] // 手动点选时清除整餐预填
                  this.pendingJson = ''
                  this.selected = item
                })
              }, (item: FoodItem) => `${item.name}_${this.category}`)
            }
            .width('100%')
          }
          .padding(14)
          .backgroundColor(Color.White)
          .borderRadius(16)
          .alignItems(HorizontalAlign.Start)
          .width('100%')

          // 底部确认条
          Column({ space: 10 }) {
            if (this.pendingItems.length > 0) {
              Text(`整餐待记录：${this.pendingItems.length} 项 · 合计 ${this.pendingItems.map((p: FavoriteMealItem) => p.kcal).reduce((a: number, b: number) => a + b, 0)} kcal · 计入${this.meal}`)
                .fontSize(13)
                .fontColor('#5A6472')
            } else if (this.selected !== null) {
              Text(`已选：${this.selected.name} · ${this.selected.portion} · ${this.selected.kcal} kcal`)
                .fontSize(13)
                .fontColor('#5A6472')
            } else {
              Text('先在上方点选一个食物').fontSize(13).fontColor('#9AA1AA')
            }
            if (this.pendingItems.length > 0) {
              Button(`记录整餐（${this.pendingItems.length} 项）`)
                .width('100%')
                .height(46)
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .backgroundColor('#0FA968')
                .onClick(() => this.savePending())
            } else {
              Button(this.selected === null ? '记录本次进食' : `记入${this.meal} +${this.selected.kcal} kcal`)
                .width('100%')
                .height(46)
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .backgroundColor(this.selected !== null ? '#0FA968' : '#B8E6D3')
                .enabled(this.selected !== null)
                .onClick(() => {
                  if (this.selected !== null) {
                    this.save(this.selected, true)
                  }
                })
            }
          }
          .width('100%')
        }
        .padding({ left: 16, right: 16, bottom: 24 })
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
