// 测试数据种子 —— 近 7 天无任何记录时自动灌入一周饮食数据（含目标/收藏），供真机验收 UI 用；
// 已有记录则跳过，避免覆盖真实数据。菜单直接复用 MockData.ets 的同一份，两边不会漂移。
// 只在 debug 构建生效：release 包不灌种子，否则真实用户一周没记录就会被塞进假数据、目标被重置。
import { common } from '@kit.AbilityKit'
import BuildProfile from 'BuildProfile'
import { FoodRecord, FoodItem, FavoriteMeal, FavoriteMealItem } from '../model/Models'
import { RecordService } from '../service/RecordService'
import { GoalService } from '../service/GoalService'
import { FavoriteService } from '../service/FavoriteService'
import { FoodService } from '../service/FoodService'
import { Logger } from './Logger'
import { MockFavorite, WEEK, FAVORITES } from './MockData'

const SEED_GOAL = 1800

// 距今天数 → 日期字符串
function offsetDate(today: string, offset: number): string {
  const d = new Date(`${today}T00:00:00`)
  d.setDate(d.getDate() - offset)
  return RecordService.dateStr(d)
}

// 从食物库构建一条收藏（找不到任何食物时返回 null）
function buildFavorite(all: FoodItem[], date: string, plan: MockFavorite): FavoriteMeal | null {
  const items: FavoriteMealItem[] = []
  let sum = 0
  for (const n of plan.foods) {
    const hit = all.find((f: FoodItem) => f.name === n)
    if (hit) {
      items.push({ foodName: hit.name, portion: hit.portion, kcal: hit.kcal })
      sum += hit.kcal
    }
  }
  if (items.length === 0) {
    return null
  }
  const fav: FavoriteMeal = {
    key: `${date}_${plan.meal}`,
    date: date,
    meal: plan.meal,
    totalKcal: sum,
    savedAt: `${date.slice(5)} ${plan.time}`,
    items: items
  }
  return fav
}

// 近 7 天无记录时灌入：目标 1800 + 一周明细 + 3 条收藏一餐
export function seedTestData(context: common.Context): void {
  if (!BuildProfile.DEBUG) { // release 包不灌测试数据
    return
  }
  const today = RecordService.todayStr()
  const end = new Date(`${today}T00:00:00`)
  const startD = new Date(end.getTime() - 6 * 24 * 3600 * 1000)
  const existing = RecordService.getRange(context, RecordService.dateStr(startD), today)
  if (existing.length > 0) {
    Logger.info('近 7 天已有记录，跳过测试数据种子')
    return
  }

  GoalService.set(context, SEED_GOAL)

  const all = FoodService.getAll(context)
  let count = 0
  for (const e of WEEK) {
    const hit = all.find((f: FoodItem) => f.name === e.food)
    if (!hit) {
      Logger.warn(`种子食物不在库中，跳过: ${e.food}`)
      continue
    }
    const r: FoodRecord = {
      date: offsetDate(today, e.offset),
      meal: e.meal,
      foodName: hit.name,
      portion: hit.portion,
      kcal: hit.kcal,
      createTime: e.time
    }
    RecordService.addRecord(context, r)
    count += 1
  }

  let favCount = 0
  for (const plan of FAVORITES) {
    const fav = buildFavorite(all, offsetDate(today, plan.offset), plan)
    if (fav !== null) {
      FavoriteService.add(context, fav)
      favCount += 1
    }
  }

  Logger.info(`测试数据已灌入: 记录 ${count} 条, 收藏 ${favCount} 条, 目标 ${SEED_GOAL} kcal`)
}
