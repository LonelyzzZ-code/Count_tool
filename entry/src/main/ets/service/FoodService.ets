// 食物库 —— rawfile/foods.json 只读，首次读取后缓存于内存
import { common } from '@kit.AbilityKit'
import { util } from '@kit.ArkTS'
import { FoodItem } from '../model/Models'

export class FoodService {
  private static cache: FoodItem[] | null = null

  private static load(context: common.Context): FoodItem[] {
    if (FoodService.cache !== null) {
      return FoodService.cache
    }
    const raw = context.resourceManager.getRawFileContentSync('foods.json')
    const text = util.TextDecoder.create('utf-8').decodeToString(raw)
    FoodService.cache = JSON.parse(text) as FoodItem[]
    return FoodService.cache
  }

  // 全量食物库
  static getAll(context: common.Context): FoodItem[] {
    return FoodService.load(context)
  }

  // 按名称模糊搜索 + 分类过滤；keyword 为空时只按分类过滤，category 为空/全部时不过滤
  static search(context: common.Context, keyword: string, category: string): FoodItem[] {
    const kw = keyword.trim()
    const items = FoodService.load(context)
    return items.filter((item: FoodItem) => {
      const kwOk = kw === '' || item.name.includes(kw)
      const catOk = category === '' || category === '全部' || item.category === category
      return kwOk && catOk
    })
  }
}
