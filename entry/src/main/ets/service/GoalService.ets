// 目标存取 —— Preferences 键值对，只存一个"当前值"，不存历史目标；
// 历史日的"剩余"一律按当下最新目标计算
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { Logger } from '../common/Logger'
import { DataEvents } from '../common/DataEvents'

const PREF_NAME = 'count_tool_prefs'
const KEY_GOAL = 'daily_goal_kcal'
export const DEFAULT_GOAL = 1800 // 从未设置过时的默认目标（目标页"恢复默认"也用它）

export class GoalService {
  private static getStore(context: common.Context): preferences.Preferences {
    return preferences.getPreferencesSync(context, { name: PREF_NAME })
  }

  // 读取当前目标
  static get(context: common.Context): number {
    return GoalService.getStore(context).getSync(KEY_GOAL, DEFAULT_GOAL) as number
  }

  // 写入当前目标
  static set(context: common.Context, goal: number): void {
    const store = GoalService.getStore(context)
    store.putSync(KEY_GOAL, goal)
    store.flush()
    DataEvents.bump()
    Logger.info(`目标已更新: ${goal} kcal`)
  }
}
