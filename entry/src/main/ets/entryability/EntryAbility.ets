import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { ColorMetrics } from '@kit.ArkUI';
import { Logger } from '../common/Logger';
import { seedTestData } from '../common/SeedData';
import { EntryFlag } from '../common/EntryFlag';
import { AuthService } from '../service/AuthService';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    Logger.info('Ability onCreate');
    // 标记真实入口：预览器走 FakeUIAbility（空 onCreate）不会执行到这里，页面据此切换 mock 数据
    EntryFlag.realEntry = true;
  }

  onDestroy(): void {
    Logger.info('Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Main window is created, set main page for this ability
    Logger.info('Ability onWindowStageCreate');

    // 窗口背景与页面同色（色板资源），消除顶部状态栏区域的露白
    try {
      windowStage.getMainWindowSync()
        .setWindowBackgroundColor(ColorMetrics.resourceColor($r('app.color.bg_page')));
    } catch (err) {
      Logger.error(`Failed to set window background. Cause: ${JSON.stringify(err)}`);
    }

    // 恢复登录态：读取上次保存的 token，AI 接口据此带上 Authorization
    try {
      AuthService.init(this.context);
    } catch (err) {
      Logger.error(`Failed to restore login. Cause: ${JSON.stringify(err)}`);
    }

    // 近 7 天无记录时自动灌入一周测试数据（含目标/收藏），验收 UI 用；已有数据则跳过
    try {
      seedTestData(this.context);
    } catch (err) {
      Logger.error(`Failed to seed test data. Cause: ${JSON.stringify(err)}`);
    }

    // 先进启动动画页，动画结束后由它 replaceUrl 到 pages/Index
    windowStage.loadContent('pages/Splash', (err) => {
      if (err.code) {
        Logger.error(`Failed to load the content. Cause: ${JSON.stringify(err)}`);
        return;
      }
      Logger.info('Succeeded in loading the content.');
    });

    // 色板只有浅色一套，强制浅色避免输入框/弹层跟随系统深色而错乱
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
    } catch (err) {
      Logger.error(`Failed to set colorMode. Cause: ${JSON.stringify(err)}`);
    }
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    Logger.info('Ability onWindowStageDestroy');
  }

  onForeground(): void {
    // Ability has brought to foreground
    Logger.info('Ability onForeground');
  }

  onBackground(): void {
    // Ability has back to background
    Logger.info('Ability onBackground');
  }
}
