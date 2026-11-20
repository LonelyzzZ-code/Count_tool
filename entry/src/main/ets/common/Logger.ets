// 日志工具类 —— 全项目统一日志出口，底层封装 hilog
// 用法：Logger.info('xxx')，不要在业务代码里直接 import hilog
import { hilog } from '@kit.PerformanceAnalysisKit'

export class Logger {
  private static readonly DOMAIN: number = 0x0001 // 日志域，0x0000~0xFFFF
  private static readonly TAG: string = 'CountTool'

  static debug(msg: string): void {
    hilog.debug(Logger.DOMAIN, Logger.TAG, '%{public}s', msg)
  }

  static info(msg: string): void {
    hilog.info(Logger.DOMAIN, Logger.TAG, '%{public}s', msg)
  }

  static warn(msg: string): void {
    hilog.warn(Logger.DOMAIN, Logger.TAG, '%{public}s', msg)
  }

  static error(msg: string): void {
    hilog.error(Logger.DOMAIN, Logger.TAG, '%{public}s', msg)
  }
}
