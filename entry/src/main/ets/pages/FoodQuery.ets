// 食物查询页 —— 全局 Tab 页（原型 F4）：搜索框 + 结果卡片列表（分类 tag）+ 记到今日
import { common } from '@kit.AbilityKit'
import { FoodItem } from '../model/Models'
import { FoodService } from '../service/FoodService'
import { RecordService } from '../service/RecordService'
import { promptAction } from '@kit.ArkUI'

// 分类 → emoji 图标
function catIcon(category: string): string {
  switch (category) {
    case '主食': return '🍚'
    case '荤菜': return '🥩'
    case '素菜': return '🥬'
    case '蛋奶': return '🥚'
    case '饮品': return '🥤'
    case '水果': return '🍎'
    case '零食': return '🍪'
    case '汤锅': return '🍲'
    default: return '🍽️'
  }
}

@Component
export struct FoodQuery {
  @State keyword: string = ''
  @State results: FoodItem[] = []

  aboutToAppear(): void {
    this.results = FoodService.search(this.ctx(), '', '全部')
  }

  private ctx(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext
  }

  // 按当前时刻推断餐次，直接记入今日
  private quickAdd(item: FoodItem): void {
    const h = new Date().getHours()
    const meal = h < 10 ? '早餐' : (h < 15 ? '午餐' : (h < 21 ? '晚餐' : '加餐'))
    RecordService.addRecord(this.ctx(), {
      date: RecordService.todayStr(),
      meal: meal,
      foodName: item.name,
      portion: item.portion,
      kcal: item.kcal,
      createTime: RecordService.nowTimeStr()
    })
    promptAction.showToast({ message: `已记入今日${meal}：${item.name} ${item.kcal} kcal` })
  }

  build() {
    Column() {
      // 顶部标题栏
      Row() {
        Text('食物热量查询').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#1F2430')
        Blank()
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

      Column() {
        // 搜索框
        Row({ space: 8 }) {
          Text('🔍').fontSize(15)
          TextInput({ placeholder: '输入食物名称，如 米饭 / 奶茶', text: this.keyword })
            .backgroundColor(Color.Transparent)
            .padding(0)
            .height(38)
            .layoutWeight(1)
            .onChange((v: string) => {
              this.keyword = v
              this.results = FoodService.search(this.ctx(), v, '全部')
            })
        }
        .width('100%')
        .height(46)
        .padding({ left: 14, right: 14 })
        .backgroundColor(Color.White)
        .borderRadius(23)
        .border({ width: 1, color: '#E4E8EE' })

        // 结果计数
        Row() {
          Text('查询结果').fontSize(15).fontWeight(FontWeight.Bold).fontColor('#1F2430')
          Blank()
          Text(`共 ${this.results.length} 种食物`).fontSize(12).fontColor('#9AA1AA')
        }
        .width('100%')
        .margin({ top: 16, bottom: 10 })

        List({ space: 10 }) {
          ForEach(this.results, (item: FoodItem) => {
            ListItem() {
              Column({ space: 10 }) {
                Row({ space: 10 }) {
                  // 分类图标
                  Text(catIcon(item.category))
                    .fontSize(22)
                    .width(46).height(46)
                    .textAlign(TextAlign.Center)
                    .backgroundColor('#F4F6F8')
                    .borderRadius(14)

                  Column({ space: 3 }) {
                    Row({ space: 6 }) {
                      Text(item.name).fontSize(15).fontWeight(FontWeight.Bold).fontColor('#1F2430')
                      Text(item.category)
                        .fontSize(10)
                        .fontColor('#5A6472')
                        .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                        .backgroundColor('#F2F4F7')
                        .borderRadius(8)
                    }
                    Text(`${item.portion} · ${item.kcal} kcal`).fontSize(12).fontColor('#9AA1AA')
                  }
                  .alignItems(HorizontalAlign.Start)

                  Blank()

                  Row({ space: 2 }) {
                    Text(`${item.kcal}`).fontSize(18).fontWeight(FontWeight.Bold).fontColor('#0FA968')
                    Text('kcal').fontSize(11).fontColor('#9AA1AA')
                  }
                  .alignItems(VerticalAlign.Bottom)
                }
                .width('100%')

                // 记到今日
                Button(`＋ 记到今日（${item.kcal} kcal）`)
                  .width('100%')
                  .height(38)
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .backgroundColor('#0FA968')
                  .borderRadius(19)
                  .onClick(() => this.quickAdd(item))
              }
              .padding(12)
              .backgroundColor(Color.White)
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
    .backgroundColor('#F6F7F9')
  }
}
