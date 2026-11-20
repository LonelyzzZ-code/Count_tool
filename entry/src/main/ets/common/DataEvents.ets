// 数据变更总线 —— Service 写数据后 bump 版本号；
// 页面用 @StorageLink('recordVersion') + @Watch 监听，实现跨页刷新（如录入后首页自动更新）
export class DataEvents {
  private static readonly KEY: string = 'recordVersion'

  static bump(): void {
    const v = (AppStorage.get<number>(DataEvents.KEY) ?? 0) + 1
    AppStorage.setOrCreate(DataEvents.KEY, v)
  }
}
