// 首页 —— 布局复刻立项书原型图；数据取自数据层（预览器走 MockData），并承载全局底部 Tabs
import { common } from '@kit.AbilityKit'
import { RecordPage } from './Record'
import { GoalSetting } from './GoalSetting'
import { History } from './History'
import { FoodQuery } from './FoodQuery'
import { Logger } from '../common/Logger'
import { catPhoto } from '../common/FoodVisuals'
import { MockData } from '../common/MockData'
import { isRealEntry } from '../common/EntryFlag'
import { RecordService } from '../service/RecordService'
import { FavoriteService } from '../service/FavoriteService'
import { FoodService } from '../service/FoodService'
import { AiAssistant } from '../components/AiAssistant'
import { FoodRecord, FoodItem, FavoriteMeal, FavoriteMealItem } from '../model/Models'

const QUICK_FALLBACK: string[] = ['米饭', '鸡蛋(水煮)', '鸡胸肉', '豆浆', '香蕉', '酸奶']

interface MealItem {
  id?: number // 记录主键：同餐吃两份同名食物时 name 不唯一，ForEach 的 key 必须用它
  name: string
  portion: string // 如：1 杯
  time: string // 如：08:12
  kcal: string
  category: string // 用于取分类缩略图，未知分类回退餐盘图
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
  // ---- 展示数据：由 loadData() 从数据层填充 ----
  @State dateText: string = '' // 日期，如：10月8日 周四
  @State goalKcal: string = '--' // 每日目标
  @State remainKcal: string = '--' // 今日剩余热量（恒为正数，超出与否由 overGoal 决定标签）
  @State overGoal: boolean = false // 今日摄入是否已超出目标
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

  // Tab 图标 SVG 双版本（线条图标不吃 fillColor，选中/未选中各一套）
  private tabIconsOn: Resource[] = [
    $r('app.media.tab_home_on'), $r('app.media.tab_record_on'), $r('app.media.tab_goal_on'),
    $r('app.media.tab_query_on'), $r('app.media.tab_history_on')
  ]
  private tabIconsOff: Resource[] = [
    $r('app.media.tab_home_off'), $r('app.media.tab_record_off'), $r('app.media.tab_goal_off'),
    $r('app.media.tab_query_off'), $r('app.media.tab_history_off')
  ]
  private tabNames: string[] = ['首页', '记录', '目标', '查询', '历史']

  aboutToAppear(): void {
    this.loadData()
  }

  // 回到前台时重载：App 常驻跨天后，日期标题和"今日"数据要跟着换到新的一天
  onPageShow(): void {
    this.loadData()
  }

  // 从数据层加载目标/汇总/今日明细，填充 UI 数据位
  private loadData(): void {
    // 日期取系统时间，格式如：10月8日 周四
    const d = new Date()
    const weekNames: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六']
    this.dateText = `${d.getMonth() + 1}月${d.getDate()}日 ${weekNames[d.getDay()]}`
    const host = this.getUIContext().getHostContext()
    const isPreview = !isRealEntry() // 预览器走 FakeUIAbility（空生命周期），用内存 mock
    const context = host as common.UIAbilityContext
    const today = RecordService.todayStr()
    const summary = isPreview ? MockData.summary(today) : RecordService.getTodaySummary(context, today)
    this.goalKcal = `${summary.goalKcal}`
    this.intakeKcal = `${summary.intakeKcal}`
    this.remainKcal = `${Math.abs(summary.remainKcal)}` // 超标时也只显示正数，负号语义由 overGoal 的标签表达
    this.overGoal = summary.remainKcal < 0
    // 超标时 percent 封顶 100，避免进度条宽度溢出
    this.percent = summary.goalKcal > 0
      ? Math.min(100, Math.round(summary.intakeKcal * 100 / summary.goalKcal)) : 0

    // 明细分组为首页卡片结构（含加餐）
    const records: FoodRecord[] = isPreview ? MockData.todayRecords() : RecordService.getByDate(context, today)
    const allFoods: FoodItem[] = isPreview ? MockData.foods() : FoodService.getAll(context)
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
          const hit = allFoods.find((f: FoodItem) => f.name === r.foodName)
          items.push({
            id: r.id,
            name: r.foodName,
            portion: r.portion,
            time: r.createTime,
            kcal: `${r.kcal}`,
            category: hit ? hit.category : ''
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
    this.favorites = isPreview ? MockData.favorites() : FavoriteService.get(context)
    const recent = isPreview ? MockData.records() : RecordService.getRecent7Days(context, today)
    this.loadQuickFavorites(recent, allFoods)
  }

  // 常吃收藏 = 近 7 天记录按食物名去重的前 8 个；不足时用内置常见组合补齐
  private loadQuickFavorites(recent: FoodRecord[], all: FoodItem[]): void {
    const names: string[] = []
    for (const r of recent) {
      if (!names.includes(r.foodName)) {
        names.push(r.foodName)
      }
    }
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
    if (!isRealEntry()) { // 预览器不可写入，仅提示
      this.getUIContext().getPromptAction().showToast({ message: '预览器不支持写入，请在模拟器/真机上操作' })
      return
    }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    const meal = RecordService.mealByHour()
    RecordService.addRecord(context, {
      date: RecordService.todayStr(),
      meal: meal,
      foodName: item.name,
      portion: item.portion,
      kcal: item.kcal,
      createTime: RecordService.nowTimeStr()
    })
    this.getUIContext().getPromptAction().showToast({ message: `已记入今日${meal}：${item.name} ${item.kcal} kcal` })
  }

  private onDataChange(): void {
    this.loadData()
  }

  // 删除当日一条记录（误触撤销入口）：先弹确认再删，deleteRecord 内部 bump，本页 @Watch 自动刷新
  private delRecord(group: MealGroup, item: MealItem): void {
    const id = item.id
    if (id === undefined) {
      return
    }
    if (!isRealEntry()) { // 预览器不可写入，仅提示
      this.getUIContext().getPromptAction().showToast({ message: '预览器不支持写入，请在模拟器/真机上操作' })
      return
    }
    const dialog: AlertDialogParamWithButtons = {
      message: `删除「${group.meal} · ${item.name}」这条记录？`,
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
          const context = this.getUIContext().getHostContext() as common.UIAbilityContext
          RecordService.deleteRecord(context, id)
        }
      }
    }
    this.getUIContext().showAlertDialog(dialog)
  }

  // 收藏今日某一餐（取整餐明细快照，同餐重复收藏即覆盖）
  private favMeal(group: MealGroup): void {
    if (!isRealEntry()) { // 预览器不可写入，仅提示
      this.getUIContext().getPromptAction().showToast({ message: '预览器不支持写入，请在模拟器/真机上操作' })
      return
    }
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
    this.getUIContext().getPromptAction().showToast({ message: `已收藏今日${group.meal}（${items.length} 项）` })
  }

  // 删除一条收藏：先弹确认（删了就找不回来）
  private removeFavorite(f: FavoriteMeal): void {
    if (!isRealEntry()) { // 预览器不可写入，仅提示
      this.getUIContext().getPromptAction().showToast({ message: '预览器不支持写入，请在模拟器/真机上操作' })
      return
    }
    const dialog: AlertDialogParamWithButtons = {
      message: `删除收藏的${f.meal}（${f.savedAt}）？`,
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
          this.doRemoveFavorite(f.key)
        }
      }
    }
    this.getUIContext().showAlertDialog(dialog)
  }

  private doRemoveFavorite(key: string): void {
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
    AppStorage.setOrCreate('pendingFavorite', '') // 先清空：同值写入不触发 @Watch，上次预填若没被消费掉，这里必须构成"变化"
    AppStorage.setOrCreate('pendingFavorite', JSON.stringify(hit))
    AppStorage.setOrCreate('activeTabIndex', 1) // 跳到记录 Tab
  }

  @Builder
  Header() {
    Row() {
      Column({ space: 4 }) {
        Text(this.dateText).fontSize(14).fontColor($r('app.color.ink_secondary'))
        Text('今天也要好好记录')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.ink'))
      }
      .alignItems(HorizontalAlign.Start)

      Blank()

      Image($r('app.media.photo_apple'))
        .width(44)
        .height(44)
        .borderRadius(22)
        .objectFit(ImageFit.Cover)
    }
    .width('100%')
    .padding({ top: 6, bottom: 2 })
  }

  @Builder
  SummaryCard() {
    Column() {
      Row() {
        Text(this.overGoal ? '今日超出热量' : '今日剩余热量').fontSize(14).fontColor($r('app.color.on_dark_muted'))

        Blank()

        Column({ space: 2 }) {
          Text('每日目标').fontSize(14).fontColor($r('app.color.on_dark_muted'))
          Row({ space: 4 }) {
            Text(this.goalKcal)
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.on_dark'))
            Text('kcal').fontSize(13).fontColor($r('app.color.on_dark_muted'))
          }
          Text('修改目标')
            .fontSize(14)
            .fontColor($r('app.color.on_dark_muted'))
            .decoration({ type: TextDecorationType.Underline, color: $r('app.color.on_dark') })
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
          .fontColor($r('app.color.on_dark'))
        Text('kcal')
          .fontSize(14)
          .fontColor($r('app.color.on_dark_muted'))
          .margin({ bottom: 6 })
      }
      .width('100%')
      .alignItems(VerticalAlign.Bottom)
      .margin({ top: 2 })

      // 进度条：数据接入后由 percent 控制填充宽度
      Row() {
        Row()
          .width(this.percent + '%')
          .height('100%')
          .backgroundColor($r('app.color.on_dark'))
          .borderRadius(3)
      }
      .width('100%')
      .height(5)
      .backgroundColor($r('app.color.track_on_dark'))
      .borderRadius(3)
      .margin({ top: 8 })

      Row() {
        Text(`已摄入 ${this.intakeKcal} kcal`)
          .fontSize(13)
          .fontColor($r('app.color.on_dark'))
        Blank()
        Text(this.percent > 0 ? `${this.percent}%` : '--%')
          .fontSize(13)
          .fontColor($r('app.color.on_dark'))
      }
      .width('100%')
      .margin({ top: 4 })
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 8, bottom: 8 })
    .borderRadius(20)
    .backgroundColor($r('app.color.ink'))
    .margin({ top: 10 })
  }

  @Builder
  TodaySection() {
    Row() {
      Text('今日饮食记录')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.ink'))
      Blank()
      Text('去记录').fontSize(14).fontColor($r('app.color.accent'))
        .onClick(() => {
          this.goto('Record')
        })
    }
    .width('100%')
    .margin({ top: 8, bottom: 4 })

    if (this.meals.length === 0) {
      // 无记录时的空态
      Column({ space: 10 }) {
        Image($r('app.media.photo_plate'))
          .width(64)
          .height(64)
          .borderRadius(32)
          .objectFit(ImageFit.Cover)
        Text('暂无饮食记录')
          .fontSize(14)
          .fontColor($r('app.color.ink_tertiary'))
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding({ top: 32, bottom: 32 })
      .backgroundColor($r('app.color.surface'))
      .borderRadius(16)
    } else {
      List({ space: 6 }) {
        ForEach(this.meals, (group: MealGroup) => {
          ListItem() {
            Column() {
              Row() {
                Text(group.meal)
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.ink'))
                Blank()
                Text(group.total).fontSize(13).fontColor($r('app.color.ink_tertiary'))
                // 收藏这一餐：整餐明细快照入收藏夹
                Image($r('app.media.ic_star'))
                  .width(16)
                  .height(16)
                  .margin({ left: 10 })
                  .onClick(() => this.favMeal(group))
              }
              .width('100%')
              .padding({ left: 14, right: 14, top: 6, bottom: 2 })

              ForEach(group.items, (item: MealItem) => {
                Row({ space: 10 }) {
                  Image(catPhoto(item.category))
                    .width(38)
                    .height(38)
                    .borderRadius(19)
                    .objectFit(ImageFit.Cover)
                  Column({ space: 2 }) {
                    Text(item.name).fontSize(15).fontColor($r('app.color.ink'))
                    Text(`${item.portion} · ${item.time}`)
                      .fontSize(12)
                      .fontColor($r('app.color.ink_tertiary'))
                  }
                  .alignItems(HorizontalAlign.Start)

                  Blank()

                  Text(item.kcal)
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.ink'))
                  // 删除入口：误触多记时可立即删掉这一条（确认后删库，各页经总线同步）
                  Text('删')
                    .fontSize(12)
                    .fontColor($r('app.color.danger'))
                    .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                    .backgroundColor($r('app.color.danger_soft'))
                    .borderRadius(10)
                    .margin({ left: 8 })
                    .onClick(() => this.delRecord(group, item))
                }
                .width('100%')
                .padding({ left: 14, right: 14, top: 4, bottom: 4 })
              }, (item: MealItem) => `${item.id}`)
            }
            .width('100%')
            .backgroundColor($r('app.color.surface'))
            .borderRadius(16)
          }
        }, (group: MealGroup) => `${group.meal}_${this.recordVersion}`) // key 带数据版本：ForEach 同键复用旧组件不刷新，同餐再记一条时列表才会重建
      }
      .width('100%')
    }
  }

  // 常吃收藏：近 7 天常吃食物横滑卡，点一下按当前时段直接记入
  @Builder
  QuickFavoriteSection() {
    Column({ space: 8 }) {
      Row({ space: 6 }) {
        Text('常吃收藏').fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        Text('点一下直接添加').fontSize(12).fontColor($r('app.color.ink_tertiary'))
      }
      .width('100%')

      Scroll() {
        Row({ space: 10 }) {
          ForEach(this.quickItems, (item: FoodItem) => {
            Column({ space: 6 }) {
              Image(catPhoto(item.category))
                .width(56)
                .height(56)
                .borderRadius(28)
                .objectFit(ImageFit.Cover)
              Text(item.name).fontSize(13).fontColor($r('app.color.ink'))
              Text(`${item.kcal} kcal`).fontSize(12).fontWeight(FontWeight.Bold).fontColor($r('app.color.accent'))
            }
            .width(88)
            .padding({ top: 10, bottom: 10 })
            .backgroundColor($r('app.color.surface'))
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
    .margin({ top: 8 })
  }

  // 我的收藏：收藏的一餐列表（选中后添加到今日，跳记录页预填确认）
  @Builder
  FavoriteSection() {
    if (this.favorites.length > 0) {
      Column({ space: 10 }) {
        Row() {
          Text('我的收藏').fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
          Blank()
          Text('点选后添加到今日').fontSize(12).fontColor($r('app.color.ink_tertiary'))
        }
        .width('100%')
        .margin({ top: 8 })

        ForEach(this.favorites, (f: FavoriteMeal) => {
          Row({ space: 10 }) {
            Column({ space: 3 }) {
              Row({ space: 6 }) {
                Text(f.meal).fontSize(14).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
                Text(`收藏于 ${f.savedAt}`).fontSize(11).fontColor($r('app.color.ink_tertiary'))
              }
              Text(f.items.map((it: FavoriteMealItem) => it.foodName).join('、'))
                .fontSize(12).fontColor($r('app.color.ink_tertiary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Text(`${f.totalKcal} kcal`).fontSize(14).fontWeight(FontWeight.Bold).fontColor($r('app.color.accent'))

            Text('删')
              .fontSize(12).fontColor($r('app.color.danger'))
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .backgroundColor($r('app.color.danger_soft'))
              .borderRadius(10)
              .onClick(() => this.removeFavorite(f))
          }
          .width('100%')
          .padding(12)
          .backgroundColor(this.favSelectedKey === f.key ? $r('app.color.accent_soft') : $r('app.color.surface'))
          .borderRadius(16)
          .border({
            width: 1,
            color: this.favSelectedKey === f.key ? $r('app.color.accent') : Color.Transparent
          })
          .onClick(() => {
            this.favSelectedKey = this.favSelectedKey === f.key ? '' : f.key
          })
        }, (f: FavoriteMeal) => `${f.key}_${f.savedAt}`) // savedAt 参与键值：重复收藏覆盖同 key 收藏时，行内容才能刷新

        Button('添加这一餐到今日')
          .width('100%')
          .height(44)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .backgroundColor(this.favSelectedKey !== '' ? $r('app.color.accent') : $r('app.color.cta_disabled'))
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
      Image(idx === this.activeTab ? this.tabIconsOn[idx] : this.tabIconsOff[idx])
        .width(24)
        .height(24)
      Text(this.tabNames[idx])
        .fontSize(12)
        .fontColor(idx === this.activeTab ? $r('app.color.accent') : $r('app.color.ink_tertiary'))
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
      // 底部留出 AI 悬浮按钮的高度，避免遮住最后一张卡片
      .padding({ left: 16, right: 16, bottom: 96 })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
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
        // 全局 Tabs：五个主页面共享底部导航栏，任何页面都能直接切换
        Tabs({ barPosition: BarPosition.End, index: this.activeTab }) {
          TabContent() {
            // AI 助手悬浮入口叠在首页右下角
            Stack({ alignContent: Alignment.BottomEnd }) {
              this.HomeContent()
              AiAssistant()
            }
            .width('100%')
            .height('100%')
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
            // AI 助手悬浮入口叠在历史页右下角
            Stack({ alignContent: Alignment.BottomEnd }) {
              History()
              AiAssistant()
            }
            .width('100%')
            .height('100%')
          }
          .tabBar(this.TabBarItem(4))
        }
        .layoutWeight(1)
        .barMode(BarMode.Fixed)
        .barHeight(54)
        .backgroundColor($r('app.color.surface'))
        .onChange((idx: number) => {
          this.activeTab = idx
        })
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }
}
