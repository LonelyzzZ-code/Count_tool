// 预览器内存数据 —— 预览器里没有 UIAbility（getHostContext 返回 undefined），
// RDB/Preferences/rawfile 都不可用；本文件提供与 Service 同构的内存数据供预览器直接出图。
// 真机/模拟器一律走 Service，不经过这里；菜单与 SeedData.ets 保持一致。
import { FoodRecord, FoodItem, FavoriteMeal, FavoriteMealItem, DailySummary } from '../model/Models'

const GOAL = 1800

// 食物库精选子集（数值与 rawfile/foods.json 完全一致），覆盖全部 8 分类与种子菜单
const FOODS: FoodItem[] = [
  { name: '米饭', category: '主食', portion: '一碗(约150g)', kcal: 174 },
  { name: '馒头', category: '主食', portion: '一个(约100g)', kcal: 223 },
  { name: '全麦面包', category: '主食', portion: '两片(约60g)', kcal: 156 },
  { name: '燕麦粥', category: '主食', portion: '一碗(约300g)', kcal: 180 },
  { name: '小米粥', category: '主食', portion: '一碗(约300g)', kcal: 168 },
  { name: '面条(熟)', category: '主食', portion: '一碗(约250g)', kcal: 280 },
  { name: '饺子', category: '主食', portion: '一盘(12个)', kcal: 480 },
  { name: '蒸饺', category: '主食', portion: '一笼(8个)', kcal: 320 },
  { name: '包子(猪肉)', category: '主食', portion: '一个(约75g)', kcal: 190 },
  { name: '三明治', category: '主食', portion: '一个(约180g)', kcal: 380 },
  { name: '皮蛋瘦肉粥', category: '主食', portion: '一碗(约400g)', kcal: 280 },
  { name: '红烧牛肉面', category: '主食', portion: '一碗(约500g)', kcal: 640 },
  { name: '兰州拉面', category: '主食', portion: '一碗(约400g)', kcal: 470 },
  { name: '鸡胸肉', category: '荤菜', portion: '一份(约100g)', kcal: 133 },
  { name: '红烧肉', category: '荤菜', portion: '一份(约100g)', kcal: 480 },
  { name: '清蒸鱼', category: '荤菜', portion: '一条(约200g)', kcal: 380 },
  { name: '宫保鸡丁', category: '荤菜', portion: '一份(约250g)', kcal: 460 },
  { name: '可乐鸡翅', category: '荤菜', portion: '一份(约250g)', kcal: 480 },
  { name: '白切鸡', category: '荤菜', portion: '一份(约200g)', kcal: 380 },
  { name: '青椒肉丝', category: '荤菜', portion: '一份(约250g)', kcal: 320 },
  { name: '牛排', category: '荤菜', portion: '一份(约150g)', kcal: 445 },
  { name: '炸鸡', category: '荤菜', portion: '一份(约200g)', kcal: 560 },
  { name: '西兰花', category: '素菜', portion: '一份(约150g)', kcal: 51 },
  { name: '番茄', category: '素菜', portion: '一个(约150g)', kcal: 27 },
  { name: '菠菜', category: '素菜', portion: '一份(约150g)', kcal: 40 },
  { name: '地三鲜', category: '素菜', portion: '一份(约300g)', kcal: 350 },
  { name: '番茄炒蛋', category: '素菜', portion: '一份(约250g)', kcal: 200 },
  { name: '蒜蓉空心菜', category: '素菜', portion: '一份(约250g)', kcal: 150 },
  { name: '凉拌木耳', category: '素菜', portion: '一份(约150g)', kcal: 90 },
  { name: '干锅花菜', category: '素菜', portion: '一份(约300g)', kcal: 300 },
  { name: '蔬菜沙拉', category: '素菜', portion: '一份(约200g)', kcal: 180 },
  { name: '鸡蛋(水煮)', category: '蛋奶', portion: '一个(约50g)', kcal: 72 },
  { name: '煎蛋', category: '蛋奶', portion: '一个(约60g)', kcal: 110 },
  { name: '茶叶蛋', category: '蛋奶', portion: '一个(约50g)', kcal: 80 },
  { name: '牛奶', category: '蛋奶', portion: '一杯(约250ml)', kcal: 135 },
  { name: '酸奶', category: '蛋奶', portion: '一杯(约200g)', kcal: 144 },
  { name: '豆浆', category: '蛋奶', portion: '一杯(约250ml)', kcal: 88 },
  { name: '火锅', category: '汤锅', portion: '一餐(人均估算)', kcal: 1100 },
  { name: '麻辣烫', category: '汤锅', portion: '一碗(约500g)', kcal: 600 },
  { name: '紫菜蛋花汤', category: '汤锅', portion: '一碗(约300ml)', kcal: 60 },
  { name: '冬瓜排骨汤', category: '汤锅', portion: '一碗(约300ml)', kcal: 150 },
  { name: '苹果', category: '水果', portion: '一个(约200g)', kcal: 104 },
  { name: '香蕉', category: '水果', portion: '一根(约120g)', kcal: 132 },
  { name: '草莓', category: '水果', portion: '十颗(约150g)', kcal: 48 },
  { name: '葡萄', category: '水果', portion: '一串(约200g)', kcal: 92 },
  { name: '橙子', category: '水果', portion: '一个(约180g)', kcal: 90 },
  { name: '蓝莓', category: '水果', portion: '一盒(约125g)', kcal: 72 },
  { name: '拿铁咖啡', category: '饮品', portion: '一杯(约350ml)', kcal: 180 },
  { name: '奶茶(全糖)', category: '饮品', portion: '一杯(500ml)', kcal: 350 },
  { name: '鲜榨橙汁', category: '饮品', portion: '一杯(约300ml)', kcal: 140 },
  { name: '可乐', category: '饮品', portion: '一罐(330ml)', kcal: 142 },
  { name: '坚果', category: '零食', portion: '一小袋(约30g)', kcal: 180 },
  { name: '曲奇饼干', category: '零食', portion: '三块(约45g)', kcal: 220 },
  { name: '薯片', category: '零食', portion: '一包(约70g)', kcal: 380 },
  { name: '巧克力', category: '零食', portion: '一块(约25g)', kcal: 140 },
  { name: '冰淇淋', category: '零食', portion: '一个(约80g)', kcal: 200 }
]

// 一条记录种子：食物名 + 餐次 + 时刻 + 距今天数（0=今天）
export interface MockEntry {
  offset: number
  food: string
  meal: string
  time: string
}

// 近 7 天菜单：3 天达标 / 3 天超标，今天只录早午+加餐（晚餐留给手工测试）。
// SeedData.ets（真机种子）直接 import 这一份，预览器与真机不会各维护一份而漂移
export const WEEK: MockEntry[] = [
  { offset: 6, food: '燕麦粥', meal: '早餐', time: '07:40' },
  { offset: 6, food: '鸡蛋(水煮)', meal: '早餐', time: '07:40' },
  { offset: 6, food: '牛奶', meal: '早餐', time: '07:45' },
  { offset: 6, food: '米饭', meal: '午餐', time: '12:10' },
  { offset: 6, food: '鸡胸肉', meal: '午餐', time: '12:10' },
  { offset: 6, food: '西兰花', meal: '午餐', time: '12:15' },
  { offset: 6, food: '苹果', meal: '加餐', time: '15:20' },
  { offset: 6, food: '米饭', meal: '晚餐', time: '18:30' },
  { offset: 6, food: '红烧肉', meal: '晚餐', time: '18:30' },
  { offset: 6, food: '蒜蓉空心菜', meal: '晚餐', time: '18:35' },
  { offset: 5, food: '包子(猪肉)', meal: '早餐', time: '07:55' },
  { offset: 5, food: '豆浆', meal: '早餐', time: '07:55' },
  { offset: 5, food: '红烧牛肉面', meal: '午餐', time: '12:20' },
  { offset: 5, food: '蔬菜沙拉', meal: '午餐', time: '12:25' },
  { offset: 5, food: '酸奶', meal: '加餐', time: '15:10' },
  { offset: 5, food: '坚果', meal: '加餐', time: '15:10' },
  { offset: 5, food: '米饭', meal: '晚餐', time: '18:50' },
  { offset: 5, food: '清蒸鱼', meal: '晚餐', time: '18:50' },
  { offset: 5, food: '番茄', meal: '晚餐', time: '18:55' },
  { offset: 4, food: '全麦面包', meal: '早餐', time: '08:05' },
  { offset: 4, food: '煎蛋', meal: '早餐', time: '08:05' },
  { offset: 4, food: '米饭', meal: '午餐', time: '12:00' },
  { offset: 4, food: '宫保鸡丁', meal: '午餐', time: '12:00' },
  { offset: 4, food: '地三鲜', meal: '午餐', time: '12:05' },
  { offset: 4, food: '香蕉', meal: '加餐', time: '16:00' },
  { offset: 4, food: '小米粥', meal: '晚餐', time: '18:40' },
  { offset: 4, food: '凉拌木耳', meal: '晚餐', time: '18:40' },
  { offset: 3, food: '皮蛋瘦肉粥', meal: '早餐', time: '08:15' },
  { offset: 3, food: '茶叶蛋', meal: '早餐', time: '08:15' },
  { offset: 3, food: '兰州拉面', meal: '午餐', time: '12:30' },
  { offset: 3, food: '番茄炒蛋', meal: '午餐', time: '12:30' },
  { offset: 3, food: '奶茶(全糖)', meal: '加餐', time: '15:40' },
  { offset: 3, food: '米饭', meal: '晚餐', time: '19:05' },
  { offset: 3, food: '可乐鸡翅', meal: '晚餐', time: '19:05' },
  { offset: 3, food: '干锅花菜', meal: '晚餐', time: '19:10' },
  { offset: 2, food: '燕麦粥', meal: '早餐', time: '07:50' },
  { offset: 2, food: '鸡蛋(水煮)', meal: '早餐', time: '07:50' },
  { offset: 2, food: '米饭', meal: '午餐', time: '12:15' },
  { offset: 2, food: '白切鸡', meal: '午餐', time: '12:15' },
  { offset: 2, food: '菠菜', meal: '午餐', time: '12:20' },
  { offset: 2, food: '草莓', meal: '加餐', time: '15:30' },
  { offset: 2, food: '酸奶', meal: '加餐', time: '15:30' },
  { offset: 2, food: '蒸饺', meal: '晚餐', time: '18:25' },
  { offset: 2, food: '紫菜蛋花汤', meal: '晚餐', time: '18:25' },
  { offset: 1, food: '三明治', meal: '早餐', time: '08:20' },
  { offset: 1, food: '牛奶', meal: '早餐', time: '08:20' },
  { offset: 1, food: '米饭', meal: '午餐', time: '12:10' },
  { offset: 1, food: '青椒肉丝', meal: '午餐', time: '12:10' },
  { offset: 1, food: '西兰花', meal: '午餐', time: '12:15' },
  { offset: 1, food: '火锅', meal: '晚餐', time: '19:00' },
  { offset: 0, food: '燕麦粥', meal: '早餐', time: '08:00' },
  { offset: 0, food: '鸡蛋(水煮)', meal: '早餐', time: '08:00' },
  { offset: 0, food: '豆浆', meal: '早餐', time: '08:05' },
  { offset: 0, food: '米饭', meal: '午餐', time: '12:15' },
  { offset: 0, food: '鸡胸肉', meal: '午餐', time: '12:15' },
  { offset: 0, food: '西兰花', meal: '午餐', time: '12:20' },
  { offset: 0, food: '苹果', meal: '加餐', time: '15:20' }
]

// 收藏一餐种子：组合自 FOODS
export interface MockFavorite {
  offset: number
  meal: string
  time: string
  foods: string[]
}

export const FAVORITES: MockFavorite[] = [
  { offset: 2, meal: '早餐', time: '07:50', foods: ['燕麦粥', '鸡蛋(水煮)', '豆浆'] },
  { offset: 2, meal: '晚餐', time: '18:25', foods: ['蒸饺', '紫菜蛋花汤'] },
  { offset: 0, meal: '午餐', time: '12:15', foods: ['米饭', '鸡胸肉', '西兰花'] }
]

export class MockData {
  private static cache: FoodRecord[] | null = null

  private static dateStr(d: Date): string {
    const month = `${d.getMonth() + 1}`.padStart(2, '0')
    const day = `${d.getDate()}`.padStart(2, '0')
    return `${d.getFullYear()}-${month}-${day}`
  }

  private static todayStr(): string {
    return MockData.dateStr(new Date())
  }

  private static findFood(name: string): FoodItem {
    // 种子菜单全部来自 FOODS，找不到时用米饭兜底避免预览崩溃
    return FOODS.find((f: FoodItem) => f.name === name) ?? FOODS[0]
  }

  // 近 7 天记录（首次构建后常驻内存，预览器里删除/新增直接改这份）
  static records(): FoodRecord[] {
    if (MockData.cache !== null) {
      return MockData.cache
    }
    const today = MockData.todayStr()
    const list: FoodRecord[] = []
    let id = 1
    for (const e of WEEK) {
      const d = new Date(`${today}T00:00:00`)
      d.setDate(d.getDate() - e.offset)
      const food = MockData.findFood(e.food)
      const r: FoodRecord = {
        id: id,
        date: MockData.dateStr(d),
        meal: e.meal,
        foodName: food.name,
        portion: food.portion,
        kcal: food.kcal,
        createTime: e.time
      }
      list.push(r)
      id += 1
    }
    MockData.cache = list
    return list
  }

  // 预览器里模拟删除一条记录
  static removeById(id: number): void {
    if (MockData.cache === null) {
      return
    }
    MockData.cache = MockData.cache.filter((r: FoodRecord) => r.id !== id)
  }

  static todayRecords(): FoodRecord[] {
    const today = MockData.todayStr()
    return MockData.records().filter((r: FoodRecord) => r.date === today)
  }

  static goal(): number {
    return GOAL
  }

  // 食物子集（首页按食物名查分类取图用）
  static foods(): FoodItem[] {
    return FOODS
  }

  // 当日汇总，口径与 RecordService.getTodaySummary 一致
  static summary(date: string): DailySummary {
    let intake = 0
    for (const r of MockData.records()) {
      if (r.date === date) {
        intake += r.kcal
      }
    }
    const s: DailySummary = {
      date: date,
      goalKcal: GOAL,
      intakeKcal: intake,
      remainKcal: GOAL - intake,
      excessKcal: Math.max(0, intake - GOAL)
    }
    return s
  }

  // 名称模糊 + 分类过滤，口径与 FoodService.search 一致
  static search(keyword: string, category: string): FoodItem[] {
    const kw = keyword.trim()
    return FOODS.filter((item: FoodItem) => {
      const kwOk = kw === '' || item.name.includes(kw)
      const catOk = category === '' || category === '全部' || item.category === category
      return kwOk && catOk
    })
  }

  static favorites(): FavoriteMeal[] {
    const list: FavoriteMeal[] = []
    for (const plan of FAVORITES) {
      const d = new Date(`${MockData.todayStr()}T00:00:00`)
      d.setDate(d.getDate() - plan.offset)
      const date = MockData.dateStr(d)
      const items: FavoriteMealItem[] = []
      let sum = 0
      for (const n of plan.foods) {
        const food = MockData.findFood(n)
        const item: FavoriteMealItem = { foodName: food.name, portion: food.portion, kcal: food.kcal }
        items.push(item)
        sum += food.kcal
      }
      const fav: FavoriteMeal = {
        key: `${date}_${plan.meal}`,
        date: date,
        meal: plan.meal,
        totalKcal: sum,
        savedAt: `${date.slice(5)} ${plan.time}`,
        items: items
      }
      list.push(fav)
    }
    return list
  }
}
