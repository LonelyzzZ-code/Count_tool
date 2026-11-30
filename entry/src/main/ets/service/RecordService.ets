// 饮食记录 —— RelationalStore(SQLite) 明细表：每条进食一行，已存数据只增不改；
// 汇总（已摄入/剩余/过剩）不落库，查询时实时计算，避免派生字段不一致
import { common } from '@kit.AbilityKit'
import { relationalStore } from '@kit.ArkData'
import { FoodRecord, DailySummary } from '../model/Models'
import { GoalService } from './GoalService'
import { Logger } from '../common/Logger'
import { DataEvents } from '../common/DataEvents'

const TABLE = 'food_record'
const MEAL_ORDER: string[] = ['早餐', '午餐', '晚餐', '加餐']

export class RecordService {
  private static store: relationalStore.RdbStore | null = null

  // 懒加载并建表（DDL 为内部常量，无外部输入）
  private static getStore(context: common.Context): relationalStore.RdbStore {
    if (RecordService.store !== null) {
      return RecordService.store
    }
    const config: relationalStore.StoreConfig = {
      name: 'count_tool.db',
      securityLevel: relationalStore.SecurityLevel.S1
    }
    const db = relationalStore.getRdbStoreSync(context, config)
    db.executeSql(`CREATE TABLE IF NOT EXISTS ${TABLE} (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      date TEXT NOT NULL,
      meal TEXT NOT NULL,
      food_name TEXT NOT NULL,
      portion TEXT NOT NULL,
      kcal INTEGER NOT NULL,
      create_time TEXT NOT NULL
    )`)
    RecordService.store = db
    Logger.info('food_record 表已就绪')
    return db
  }

  private static rowToRecord(rs: relationalStore.ResultSet): FoodRecord {
    return {
      id: rs.getLong(rs.getColumnIndex('id')),
      date: rs.getString(rs.getColumnIndex('date')),
      meal: rs.getString(rs.getColumnIndex('meal')),
      foodName: rs.getString(rs.getColumnIndex('food_name')),
      portion: rs.getString(rs.getColumnIndex('portion')),
      kcal: rs.getLong(rs.getColumnIndex('kcal')),
      createTime: rs.getString(rs.getColumnIndex('create_time'))
    }
  }

  // 所有查询走 RdbPredicates（参数绑定），不拼接 SQL
  private static queryRecords(context: common.Context,
    predicates: relationalStore.RdbPredicates): FoodRecord[] {
    const columns = ['id', 'date', 'meal', 'food_name', 'portion', 'kcal', 'create_time']
    const rs = RecordService.getStore(context).querySync(predicates, columns)
    const list: FoodRecord[] = []
    while (rs.goToNextRow()) {
      list.push(RecordService.rowToRecord(rs))
    }
    rs.close()
    // meal 存中文，SQLite 字典序不等于 早→午→晚，应用层排序
    list.sort((a: FoodRecord, b: FoodRecord) => {
      const mealDiff = MEAL_ORDER.indexOf(a.meal) - MEAL_ORDER.indexOf(b.meal)
      return mealDiff !== 0 ? mealDiff : a.createTime.localeCompare(b.createTime)
    })
    return list
  }

  // 新增一条进食记录
  static addRecord(context: common.Context, r: FoodRecord): void {
    const bucket: relationalStore.ValuesBucket = {
      'date': r.date,
      'meal': r.meal,
      'food_name': r.foodName,
      'portion': r.portion,
      'kcal': r.kcal,
      'create_time': r.createTime
    }
    RecordService.getStore(context).insertSync(TABLE, bucket)
    DataEvents.bump()
    Logger.info(`新增记录: ${r.date} ${r.meal} ${r.foodName} ${r.kcal}kcal`)
  }

  // 按主键删除一条记录
  static deleteRecord(context: common.Context, id: number): void {
    const predicates = new relationalStore.RdbPredicates(TABLE)
    predicates.equalTo('id', id)
    RecordService.getStore(context).deleteSync(predicates)
    DataEvents.bump()
    Logger.info(`删除记录 id=${id}`)
  }

  // 某天全部明细，早→午→晚 + 录入时刻排序
  static getByDate(context: common.Context, date: string): FoodRecord[] {
    const predicates = new relationalStore.RdbPredicates(TABLE)
    predicates.equalTo('date', date)
    return RecordService.queryRecords(context, predicates)
  }

  // 近 7 天明细（含 endDate 当天），供 F7 AI 分析拼接 prompt
  static getRecent7Days(context: common.Context, endDate: string): FoodRecord[] {
    const end = new Date(`${endDate}T00:00:00`)
    const start = new Date(end.getTime() - 6 * 24 * 3600 * 1000)
    const predicates = new relationalStore.RdbPredicates(TABLE)
    predicates.greaterThanOrEqualTo('date', RecordService.dateStr(start))
    predicates.lessThanOrEqualTo('date', endDate)
    return RecordService.queryRecords(context, predicates)
  }

  // [startDate, endDate] 区间明细（闭区间），供历史页 14 天统计
  static getRange(context: common.Context, startDate: string, endDate: string): FoodRecord[] {
    const predicates = new relationalStore.RdbPredicates(TABLE)
    predicates.greaterThanOrEqualTo('date', startDate)
    predicates.lessThanOrEqualTo('date', endDate)
    return RecordService.queryRecords(context, predicates)
  }

  // 当日汇总：摄入 = SUM(kcal)；剩余 = 目标 - 摄入（可为负）；过剩 = max(0, 摄入 - 目标)
  static getTodaySummary(context: common.Context, date: string): DailySummary {
    const predicates = new relationalStore.RdbPredicates(TABLE)
    predicates.equalTo('date', date)
    const rs = RecordService.getStore(context).querySync(predicates, ['kcal'])
    let intake = 0
    while (rs.goToNextRow()) {
      intake += rs.getLong(rs.getColumnIndex('kcal'))
    }
    rs.close()
    const goal = GoalService.get(context)
    return {
      date: date,
      goalKcal: goal,
      intakeKcal: intake,
      remainKcal: goal - intake,
      excessKcal: Math.max(0, intake - goal)
    }
  }

  // Date → 'YYYY-MM-DD'（ISO 文本可直接字符串比较）
  static dateStr(d: Date): string {
    const month = `${d.getMonth() + 1}`.padStart(2, '0')
    const day = `${d.getDate()}`.padStart(2, '0')
    return `${d.getFullYear()}-${month}-${day}`
  }

  // 当前日期
  static todayStr(): string {
    return RecordService.dateStr(new Date())
  }

  // 当前时刻 'HH:mm'
  static nowTimeStr(): string {
    const d = new Date()
    const hour = `${d.getHours()}`.padStart(2, '0')
    const minute = `${d.getMinutes()}`.padStart(2, '0')
    return `${hour}:${minute}`
  }

  // 按当前时段推断餐次（一键记录与记录页默认餐次共用）：<10 早餐，10~15 午餐，15~21 晚餐，其余加餐
  static mealByHour(): string {
    const h = new Date().getHours()
    return h < 10 ? '早餐' : (h < 15 ? '午餐' : (h < 21 ? '晚餐' : '加餐'))
  }
}
