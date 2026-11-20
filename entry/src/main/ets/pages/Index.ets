// 首页 Demo —— 布局复刻立项书原型图；数据位已接入数据层
import { common } from '@kit.AbilityKit'
import { RecordPage } from './Record'
import { GoalSetting } from './GoalSetting'
import { History } from './History'
import { FoodQuery } from './FoodQuery'
import { Logger } from '../common/Logger'
import { RecordService } from '../service/RecordService'
import { FavoriteService } from '../service/FavoriteService'
import { FoodService } from '../service/FoodService'
import { FoodRecord, FoodItem, FavoriteMeal, FavoriteMealItem } from '../model/Models'
import { promptAction } from '@kit.ArkUI'

const QUICK_FALLBACK: string[] = ['米饭', '鸡蛋(水煮)', '鸡胸肉', '豆浆', '香蕉', '酸奶']

// 分类 → emoji 图标（常吃收藏卡用）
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

interface MealItem {
  name: string
  portion: string // 如：1 杯
  time: string // 如：08:12
  kcal: string
  icon: string
}

interface MealGroup {
  meal: string // 早餐 / 午餐 / 晚餐
  total: string // 该餐合计
  items: MealItem[]
  records: FoodRecord[] // 原始记录（收藏一餐时取明细快照用）
}

@Entry
@Component
struct Index {
  // ---- 数据位（留空）：后续由 AppStorage / Preferences 填充 ----
  @State dateText: string = '' // 日期，如：10月8日 周四
  @State goalKcal: string = '--' // 每日目标
  @State remainKcal: string = '--' // 今日剩余热量
  @State intakeKcal: string = '--' // 今日已摄入
  @State percent: number = 0 // 目标完成百分比
  @State meals: MealGroup[] = [] // 当日饮食记录
  @State favorites: FavoriteMeal[] = [] // 收藏的一餐
  @State favSelectedKey: string = '' // 收藏列表当前选中项
  @State quickItems: FoodItem[] = [] // 常吃收藏（近 7 天常吃食物）

  // 全局 Tab 索引：StorageLink 存储，供子页面录入完成后切回首页（AppStorage.setOrCreate('activeTabIndex', 0)）
  @StorageLink('activeTabIndex') activeTab: number = 0
  // 数据变更通知：Service 写入后 bump，此处 @Watch 触发重新加载（录入返回后自动刷新）
  @StorageLink('recordVersion') @Watch('onDataChange') recordVersion: number = 0
  private pathStack: NavPathStack = new NavPathStack()
  // 页面编码表：跳转目标页从 1 开始的自然数序列，顺序与全局 Tab 序一致
  private pageCodes: string[] = ['Record', 'GoalSetting', 'FoodQuery', 'History']

  // 统一跳转入口：输出带页面编码的日志，目标页均由全局 Tabs 承载
  private goto(route: string): void {
    const code = this.pageCodes.indexOf(route) + 1
    if (code === 0) {
      Logger.warn(`未注册的页面路由: ${route}`)
      return
    }
    Logger.info(`跳转页面编码: ${code} (${route})`)
    // 编码与全局 Tab 序一致：Record=1 / GoalSetting=2 / FoodQuery=3 / History=4
    const tabRoutes: string[] = ['Record', 'GoalSetting', 'FoodQuery', 'History']
    this.activeTab = tabRoutes.indexOf(route) + 1
  }

  private tabIcons: string[] = ['🏠', '✏️', '🎯', '🔍', '📅']
  private tabNames: string[] = ['首页', '记录', '目标', '查询', '历史']

  aboutToAppear(): void {
    // 日期取系统时间，格式如：10月8日 周四
    const d = new Date()
    const weekNames: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六']
    this.dateText = `${d.getMonth() + 1}月${d.getDate()}日 ${weekNames[d.getDay()]}`
    this.loadData()
  }

  // 从数据层加载目标/汇总/今日明细，填充 UI 数据位
  private loadData(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    const today = RecordService.todayStr()
    const summary = RecordService.getTodaySummary(context, today)
    this.goalKcal = `${summary.goalKcal}`
    this.intakeKcal = `${summary.intakeKcal}`
    this.remainKcal = `${summary.remainKcal}`
    // 超标时 percent 封顶 100，避免进度条宽度溢出
    this.percent = summary.goalKcal > 0
      ? Math.min(100, Math.round(summary.intakeKcal * 100 / summary.goalKcal)) : 0

    // 明细分组为首页卡片结构（含加餐）
    const records: FoodRecord[] = RecordService.getByDate(context, today)
    const mealNames: string[] = ['早餐', '午餐', '晚餐', '加餐']
    const groups: MealGroup[] = []
    for (let i = 0; i < mealNames.length; i++) {
      const name = mealNames[i]
      const items: MealItem[] = []
      const groupRecords: FoodRecord[] = []
      let total = 0
      for (let j = 0; j < records.length; j++) {
        const r = records[j]
        if (r.meal === name) {
          items.push({
            name: r.foodName,
            portion: r.portion,
            time: r.createTime,
            kcal: `${r.kcal}`,
            icon: '🍽️'
          })
          groupRecords.push(r)
          total += r.kcal
        }
      }
      if (items.length > 0) {
        groups.push({ meal: name, total: `${total} kcal`, items: items, records: groupRecords })
      }
    }
    this.meals = groups
    this.favorites = FavoriteService.get(context)
    this.loadQuickFavorites(context)
  }

  // 常吃收藏 = 近 7 天记录按食物名去重的前 8 个；不足时用内置常见组合补齐
  private loadQuickFavorites(context: common.UIAbilityContext): void {
    const recent = RecordService.getRecent7Days(context, RecordService.todayStr())
    const names: string[] = []
    for (const r of recent) {
      if (!names.includes(r.foodName)) {
        names.push(r.foodName)
      }
    }
    const all = FoodService.getAll(context)
    const quick: FoodItem[] = []
    for (const n of names) {
      const hit = all.find((f: FoodItem) => f.name === n)
      if (hit) {
        quick.push(hit)
      }
    }
    for (const n of QUICK_FALLBACK) {
      if (quick.length >= 8) {
        break
      }
      const hit = all.find((f: FoodItem) => f.name === n)
      if (hit && !quick.some((q: FoodItem) => q.name === n)) {
        quick.push(hit)
      }
    }
    this.quickItems = quick.slice(0, 8)
  }

  // 常吃卡点击：按当前时段推断餐次直接入库（addRecord 内部 bump，页面自动刷新）
  private quickAddFood(item: FoodItem): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    const h = new Date().getHours()
    const meal = h < 10 ? '早餐' : (h < 15 ? '午餐' : (h < 21 ? '晚餐' : '加餐'))
    RecordService.addRecord(context, {
      date: RecordService.todayStr(),
      meal: meal,
      foodName: item.name,
      portion: item.portion,
      kcal: item.kcal,
      createTime: RecordService.nowTimeStr()
    })
    promptAction.showToast({ message: `已记入今日${meal}：${item.name} ${item.kcal} kcal` })
  }

  private onDataChange(): void {
    this.loadData()
  }

  // 收藏今日某一餐（取整餐明细快照，同餐重复收藏即覆盖）
  private favMeal(group: MealGroup): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    const today = RecordService.todayStr()
    let sum = 0
    const items: FavoriteMealItem[] = group.records.map((r: FoodRecord): FavoriteMealItem => {
      sum += r.kcal
      return { foodName: r.foodName, portion: r.portion, kcal: r.kcal }
    })
    FavoriteService.add(context, {
      key: `${today}_${group.meal}`,
      date: today,
      meal: group.meal,
      totalKcal: sum,
      savedAt: `${today.slice(5)} ${RecordService.nowTimeStr()}`,
      items: items
    })
    promptAction.showToast({ message: `已收藏今日${group.meal}（${items.length} 项）` })
  }

  // 删除一条收藏
  private removeFavorite(key: string): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    FavoriteService.remove(context, key)
    if (this.favSelectedKey === key) {
      this.favSelectedKey = ''
    }
  }

  // 把选中的收藏一餐带入记录页预填（确认后才入库）
  private addFavoriteToToday(): void {
    const hit = this.favorites.find((f: FavoriteMeal) => f.key === this.favSelectedKey)
    if (!hit) {
      return
    }
    AppStorage.setOrCreate('pendingFavorite', JSON.stringify(hit))
    AppStorage.setOrCreate('activeTabIndex', 1) // 跳到记录 Tab
  }

  @Builder
  Header() {
    Row() {
      Column({ space: 4 }) {
        Text(this.dateText).fontSize(14).fontColor('#8A9099')
        Text('今天也要好好记录')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1F2430')
      }
      .alignItems(HorizontalAlign.Start)

      Blank()

      Text('🥗')
        .fontSize(22)
        .width(44)
        .height(44)
        .textAlign(TextAlign.Center)
        .backgroundColor('#DFF3E9')
        .borderRadius(22)
    }
    .width('100%')
    .padding({ top: 16, bottom: 4 })
  }

  @Builder
  SummaryCard() {
    Column() {
      Row() {
        Text('今日剩余热量').fontSize(14).fontColor('#E8FBF2')

        Blank()

        Column({ space: 2 }) {
          Text('每日目标').fontSize(14).fontColor('#D2F2E4')
          Row({ space: 4 }) {
            Text(this.goalKcal)
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
            Text('kcal').fontSize(13).fontColor('#D2F2E4')
          }
          Text('修改目标')
            .fontSize(14)
            .fontColor('#D2F2E4')
            .decoration({ type: TextDecorationType.Underline, color: Color.White })
            .onClick(() => {
              this.goto('GoalSetting')
            })
        }
        .alignItems(HorizontalAlign.End)
      }
      .width('100%')

      Row({ space: 6 }) {
        Text(this.remainKcal)
          .fontSize(34)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
        Text('kcal')
          .fontSize(14)
          .fontColor('#E8FBF2')
          .margin({ bottom: 6 })
      }
      .width('100%')
      .alignItems(VerticalAlign.Bottom)
      .margin({ top: 2 })

      // 进度条：数据接入后由 percent 控制白色填充宽度
      Row() {
        Row()
          .width(this.percent + '%')
          .height('100%')
          .backgroundColor(Color.White)
          .borderRadius(3)
      }
      .width('100%')
      .height(5)
      .backgroundColor('rgba(255,255,255,0.35)')
      .borderRadius(3)
      .margin({ top: 8 })

      Row() {
        Text(`已摄入 ${this.intakeKcal} kcal`)
          .fontSize(13)
          .fontColor(Color.White)
        Blank()
        Text(this.percent > 0 ? `${this.percent}%` : '--%')
          .fontSize(13)
          .fontColor(Color.White)
      }
      .width('100%')
      .margin({ top: 4 })
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 10, bottom: 10 })
    .borderRadius(20)
    .linearGradient({
      angle: 135,
      colors: [['#3AC293', 0.0], ['#0B9B6C', 1.0]]
    })
    .margin({ top: 16 })
  }

  @Builder
  TodaySection() {
    Row() {
      Text('今日饮食记录')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1F2430')
      Blank()
      // TODO: 阶段三已接通，见下方 onClick
      Text('去记录').fontSize(14).fontColor('#0FA968')
        .onClick(() => {
          this.goto('Record')
        })
    }
    .width('100%')
    .margin({ top: 20, bottom: 12 })

    if (this.meals.length === 0) {
      // 数据留空占位
      Text('暂无饮食记录')
        .width('100%')
        .textAlign(TextAlign.Center)
        .padding({ top: 48, bottom: 48 })
        .backgroundColor(Color.White)
        .borderRadius(16)
        .fontSize(14)
        .fontColor('#A9B0BA')
    } else {
      List({ space: 12 }) {
        ForEach(this.meals, (group: MealGroup) => {
          ListItem() {
            Column() {
              Row() {
                Text(group.meal)
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor('#1F2430')
                Blank()
                Text(group.total).fontSize(13).fontColor('#9AA1AA')
                // 收藏这一餐：整餐明细快照入收藏夹
                Text('⭐')
                  .fontSize(15)
                  .margin({ left: 10 })
                  .onClick(() => this.favMeal(group))
              }
              .width('100%')
              .padding({ left: 14, right: 14, top: 12, bottom: 4 })

              ForEach(group.items, (item: MealItem) => {
                Row({ space: 10 }) {
                  Text(item.icon)
                    .fontSize(20)
                    .width(38)
                    .height(38)
                    .textAlign(TextAlign.Center)
                    .backgroundColor('#F4F6F8')
                    .borderRadius(19)
                  Column({ space: 2 }) {
                    Text(item.name).fontSize(15).fontColor('#1F2430')
                    Text(`${item.portion} · ${item.time}`)
                      .fontSize(12)
                      .fontColor('#9AA1AA')
                  }
                  .alignItems(HorizontalAlign.Start)

                  Blank()

                  Text(item.kcal)
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#1F2430')
                }
                .width('100%')
                .padding({ left: 14, right: 14, top: 10, bottom: 10 })
              }, (item: MealItem) => item.name)
            }
            .width('100%')
            .backgroundColor(Color.White)
            .borderRadius(16)
          }
        }, (group: MealGroup) => group.meal)
      }
      .width('100%')
    }
  }

  // 常吃收藏：近 7 天常吃食物横滑卡，点一下按当前时段直接记入
  @Builder
  QuickFavoriteSection() {
    Column({ space: 8 }) {
      Row({ space: 6 }) {
        Text('❤️').fontSize(14)
        Text('常吃收藏').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#1F2430')
        Text('点一下直接添加').fontSize(12).fontColor('#9AA1AA')
      }
      .width('100%')

      Scroll() {
        Row({ space: 10 }) {
          ForEach(this.quickItems, (item: FoodItem) => {
            Column({ space: 6 }) {
              Text(catIcon(item.category)).fontSize(28)
              Text(item.name).fontSize(13).fontColor('#1F2430')
              Text(`${item.kcal} kcal`).fontSize(12).fontWeight(FontWeight.Bold).fontColor('#0FA968')
            }
            .width(88)
            .padding({ top: 14, bottom: 14 })
            .backgroundColor(Color.White)
            .borderRadius(16)
            .onClick(() => this.quickAddFood(item))
          }, (item: FoodItem) => item.name)
        }
        .padding({ left: 2, right: 2 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .margin({ top: 20 })
  }

  // 我的收藏：收藏的一餐列表（选中后添加到今日，跳记录页预填确认）
  @Builder
  FavoriteSection() {
    if (this.favorites.length > 0) {
      Column({ space: 10 }) {
        Row() {
          Text('我的收藏').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#1F2430')
          Blank()
          Text('点选后添加到今日').fontSize(12).fontColor('#9AA1AA')
        }
        .width('100%')
        .margin({ top: 20 })

        ForEach(this.favorites, (f: FavoriteMeal) => {
          Row({ space: 10 }) {
            Column({ space: 3 }) {
              Row({ space: 6 }) {
                Text(f.meal).fontSize(14).fontWeight(FontWeight.Bold).fontColor('#1F2430')
                Text(`收藏于 ${f.savedAt}`).fontSize(11).fontColor('#9AA1AA')
              }
              Text(f.items.map((it: FavoriteMealItem) => it.foodName).join('、'))
                .fontSize(12).fontColor('#9AA1AA')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Text(`${f.totalKcal} kcal`).fontSize(14).fontWeight(FontWeight.Bold).fontColor('#0FA968')

            Text('删')
              .fontSize(12).fontColor('#E5484D')
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .backgroundColor('#FDECEC')
              .borderRadius(10)
              .onClick(() => this.removeFavorite(f.key))
          }
          .width('100%')
          .padding(12)
          .backgroundColor(this.favSelectedKey === f.key ? '#E6F6EF' : Color.White)
          .borderRadius(16)
          .border({
            width: 1,
            color: this.favSelectedKey === f.key ? '#0FA968' : Color.Transparent
          })
          .onClick(() => {
            this.favSelectedKey = this.favSelectedKey === f.key ? '' : f.key
          })
        }, (f: FavoriteMeal) => f.key)

        Button('添加这一餐到今日 →')
          .width('100%')
          .height(44)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .backgroundColor(this.favSelectedKey !== '' ? '#0FA968' : '#B8E6D3')
          .enabled(this.favSelectedKey !== '')
          .onClick(() => this.addFavoriteToToday())
      }
      .width('100%')
    }
  }

  // 全局底部导航单项
  @Builder
  TabBarItem(idx: number) {
    Column({ space: 2 }) {
      Text(this.tabIcons[idx]).fontSize(20).opacity(idx === this.activeTab ? 1 : 0.45)
      Text(this.tabNames[idx])
        .fontSize(12)
        .fontColor(idx === this.activeTab ? '#0FA968' : '#9AA1AA')
        .fontWeight(idx === this.activeTab ? FontWeight.Bold : FontWeight.Normal)
    }
    .width('100%')
    .padding({ top: 6, bottom: 6 })
  }

  // 首页内容（Tab 1）
  @Builder
  HomeContent() {
    Scroll() {
      Column() {
        this.Header()
        this.SummaryCard()
        this.TodaySection()
        this.QuickFavoriteSection()
        this.FavoriteSection()
      }
      .width('100%')
      .padding({ left: 16, right: 16, bottom: 24 })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
  }

  build() {
    Navigation(this.pathStack) {
      // 全局 Tabs：五个主页面共享底部导航栏，任何页面都能直接切换
      Tabs({ barPosition: BarPosition.End, index: this.activeTab }) {
        TabContent() {
          this.HomeContent()
        }
        .tabBar(this.TabBarItem(0))

        TabContent() {
          RecordPage()
        }
        .tabBar(this.TabBarItem(1))

        TabContent() {
          GoalSetting()
        }
        .tabBar(this.TabBarItem(2))

        TabContent() {
          FoodQuery()
        }
        .tabBar(this.TabBarItem(3))

        TabContent() {
          History()
        }
        .tabBar(this.TabBarItem(4))
      }
      .layoutWeight(1)
      .barMode(BarMode.Fixed)
      .barHeight(54)
      .backgroundColor(Color.White)
      .onChange((idx: number) => {
        this.activeTab = idx
      })
    }
    .mode(NavigationMode.Stack)
    .hideTitleBar(true) // 首页自绘 Header，隐藏系统标题栏
    .width('100%')
    .height('100%')
    .backgroundColor('#F6F7F9')
  }
}
