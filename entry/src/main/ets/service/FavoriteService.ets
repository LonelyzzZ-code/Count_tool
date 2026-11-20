// 收藏的一餐 —— Preferences 键值对存储（JSON 数组），新的在前，上限 20 条；
// 与 GoalService 共用同一个 preferences 文件实例
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { FavoriteMeal } from '../model/Models'
import { Logger } from '../common/Logger'
import { DataEvents } from '../common/DataEvents'

const PREF_NAME = 'count_tool_prefs'
const KEY_FAVORITES = 'favorite_meals'
const MAX_FAVORITES = 20

export class FavoriteService {
  private static getStore(context: common.Context): preferences.Preferences {
    return preferences.getPreferencesSync(context, { name: PREF_NAME })
  }

  // 读取全部收藏
  static get(context: common.Context): FavoriteMeal[] {
    const raw = FavoriteService.getStore(context).getSync(KEY_FAVORITES, '[]') as string
    return JSON.parse(raw) as FavoriteMeal[]
  }

  // 添加收藏：同一天同一餐覆盖更新；超上限淘汰最旧
  static add(context: common.Context, meal: FavoriteMeal): void {
    const list = FavoriteService.get(context).filter((f: FavoriteMeal) => f.key !== meal.key)
    list.unshift(meal)
    if (list.length > MAX_FAVORITES) {
      list.length = MAX_FAVORITES
    }
    FavoriteService.getStore(context).putSync(KEY_FAVORITES, JSON.stringify(list))
    FavoriteService.getStore(context).flush()
    DataEvents.bump()
    Logger.info(`收藏一餐: ${meal.key} (${meal.items.length} 项)`)
  }

  // 按 key 删除收藏
  static remove(context: common.Context, key: string): void {
    const list = FavoriteService.get(context).filter((f: FavoriteMeal) => f.key !== key)
    FavoriteService.getStore(context).putSync(KEY_FAVORITES, JSON.stringify(list))
    FavoriteService.getStore(context).flush()
    DataEvents.bump()
    Logger.info(`删除收藏: ${key}`)
  }
}
