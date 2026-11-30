// 入口标记 —— 真实 EntryAbility.onCreate 置 true；
// 预览器走 DevEco 注入的 FakeUIAbility（.preview/fakeuiability，onCreate 为空），标记永远为 false。
// 页面据此区分真机（Service/种子数据）与预览器（MockData 内存数据），不依赖 API 报错探测。
export class EntryFlag {
  static realEntry: boolean = false
}

export function isRealEntry(): boolean {
  return EntryFlag.realEntry
}
