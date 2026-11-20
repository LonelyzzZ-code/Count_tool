// 数据模型 —— 数据层统一的类型定义

// 食物库条目（rawfile/foods.json，只读）
export interface FoodItem {
  name: string // 食物名称，如 '米饭'
  category: string // 分类：主食/荤菜/素菜/蛋奶/饮品/水果/零食/汤锅
  portion: string // 生活计量分量，如 '一碗(约150g)'
  kcal: number // 该分量对应热量
}

// 一条饮食记录（food_record 表一行 = 一次进食明细）
export interface FoodRecord {
  id?: number // 新增时留空，由数据库自增
  date: string // 'YYYY-MM-DD'
  meal: string // '早餐' / '午餐' / '晚餐'
  foodName: string
  portion: string
  kcal: number
  createTime: string // 'HH:mm' 录入时刻，首页展示用
}

// 收藏的一餐中单个食物项（来自已记录明细的快照）
export interface FavoriteMealItem {
  foodName: string
  portion: string
  kcal: number
}

// 用户收藏的一餐：某天某餐的整份食物组合
export interface FavoriteMeal {
  key: string // 唯一键 `${date}_${meal}`，同餐重复收藏即覆盖更新
  date: string // 收藏来源日期 'YYYY-MM-DD'
  meal: string // '早餐' / '午餐' / '晚餐' / '加餐'
  totalKcal: number
  savedAt: string // 收藏时刻 'MM-DD HH:mm'
  items: FavoriteMealItem[]
}

// 当日汇总（由明细实时计算，不落库）
export interface DailySummary {
  date: string
  goalKcal: number // 目标（全局当前值）
  intakeKcal: number // 已摄入 = SUM(kcal)
  remainKcal: number // 剩余 = 目标 - 已摄入，可为负
  excessKcal: number // 过剩 = max(0, 已摄入 - 目标)
}

// 单日聚合（历史页 14 天列表行）
export interface DayStat {
  date: string
  weekText: string // '周一'...'周日'
  intakeKcal: number
  recordCount: number
  remainKcal: number // 当前目标 - 摄入，可为负
  records: FoodRecord[] // 展开时的明细
}
