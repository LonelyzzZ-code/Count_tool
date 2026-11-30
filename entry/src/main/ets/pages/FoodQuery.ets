// 食物查询页 —— 全局 Tab 页（原型 F4）：搜索框 + 结果卡片列表（分类 tag）+ 记到今日
import { common } from '@kit.AbilityKit'
import { FoodItem } from '../model/Models'
import { FoodService } from '../service/FoodService'
import { RecordService } from '../service/RecordService'
import { catPhoto } from '../common/FoodVisuals'
import { MockData } from '../common/MockData'
import { isRealEntry } from '../common/EntryFlag'

@Component
export struct FoodQuery {
  @State keyword: string = ''
  @State results: FoodItem[] = []

  aboutToAppear(): void {
    this.applySearch('')
  }

  private ctx(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext
  }

  // 关键词/分类过滤：预览器走内存 mock，真机走食物库
  private applySearch(v: string): void {
    this.keyword = v
    this.results = !isRealEntry()
      ? MockData.search(v, '全部')
      : FoodService.search(this.ctx(), v, '全部')
  }

  // 按当前时刻推断餐次，直接记入今日
  private quickAdd(item: FoodItem): void {
    if (!isRealEntry()) { // 预览器不可写入，仅提示
      this.getUIContext().getPromptAction().showToast({ message: '预览器不支持写入，请在模拟器/真机上操作' })
      return
    }
    const meal = RecordService.mealByHour()
    RecordService.addRecord(this.ctx(), {
      date: RecordService.todayStr(),
      meal: meal,
      foodName: item.name,
      portion: item.portion,
      kcal: item.kcal,
      createTime: RecordService.nowTimeStr()
    })
    this.getUIContext().getPromptAction().showToast({ message: `已记入今日${meal}：${item.name} ${item.kcal} kcal` })
  }

  build() {
    Column() {
      // 顶部标题栏
      Row() {
        Text('食物热量查询').fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        Blank()
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

      Column() {
        // 搜索框
        Row({ space: 8 }) {
          Image($r('app.media.ic_search')).width(16).height(16)
          TextInput({ placeholder: '输入食物名称，如 米饭 / 奶茶', text: this.keyword })
            .backgroundColor(Color.Transparent)
            .padding(0)
            .height(38)
            .layoutWeight(1)
            .onChange((v: string) => {
              this.applySearch(v)
            })
        }
        .width('100%')
        .height(46)
        .padding({ left: 14, right: 14 })
        .backgroundColor($r('app.color.surface'))
        .borderRadius(23)
        .border({ width: 1, color: $r('app.color.border') })

        // 结果计数
        Row() {
          Text('查询结果').fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
          Blank()
          Text(`共 ${this.results.length} 种食物`).fontSize(12).fontColor($r('app.color.ink_tertiary'))
        }
        .width('100%')
        .margin({ top: 16, bottom: 10 })

        List({ space: 10 }) {
          ForEach(this.results, (item: FoodItem) => {
            ListItem() {
              Column({ space: 10 }) {
                Row({ space: 10 }) {
                  // 分类缩略图
                  Image(catPhoto(item.category))
                    .width(46)
                    .height(46)
                    .borderRadius(14)
                    .objectFit(ImageFit.Cover)

                  Column({ space: 3 }) {
                    Row({ space: 6 }) {
                      Text(item.name).fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
                      Text(item.category)
                        .fontSize(10)
                        .fontColor($r('app.color.ink_secondary'))
                        .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                        .backgroundColor($r('app.color.surface_alt'))
                        .borderRadius(8)
                    }
                    Text(`${item.portion} · ${item.kcal} kcal`).fontSize(12).fontColor($r('app.color.ink_tertiary'))
                  }
                  .alignItems(HorizontalAlign.Start)

                  Blank()

                  Row({ space: 2 }) {
                    Text(`${item.kcal}`).fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.accent'))
                    Text('kcal').fontSize(11).fontColor($r('app.color.ink_tertiary'))
                  }
                  .alignItems(VerticalAlign.Bottom)
                }
                .width('100%')

                // 记到今日
                Button(`记到今日（${item.kcal} kcal）`)
                  .width('100%')
                  .height(38)
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .backgroundColor($r('app.color.accent'))
                  .borderRadius(19)
                  .onClick(() => this.quickAdd(item))
              }
              .padding(12)
              .backgroundColor($r('app.color.surface'))
              .borderRadius(16)
              .width('100%')
            }
          }, (item: FoodItem) => item.name)
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
      .layoutWeight(1)
      .width('100%')
      .padding({ left: 16, right: 16, bottom: 16 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_page'))
  }
}
