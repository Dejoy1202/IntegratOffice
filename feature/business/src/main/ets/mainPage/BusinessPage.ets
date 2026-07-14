/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import BusinessConstants from '../common/BusinessConstants';
import { SectionTitle } from '../components/SectionTitle';
import { ApplicationInfo, applicationInfoList } from '../viewModel/ApplicationInfo';
import { addClockRecord, ClockTimeInfo, getClockRecordList, getClockStatusText } from '../viewModel/ClockInfo';
import { NavInfo } from '../common/NavInfo';
import ReminderService from '../common/ReminderService';
import { getTodayCalendarCount } from '../viewModel/CalendarInfo';
import { getToDoInfoList, ToDoInfo } from '../viewModel/ToDoInfo';

@Component
export struct BusinessPage {
  @StorageLink('todoRefreshVersion') todoRefreshVersion: number = 0;
  @StorageLink('todoPendingCount') todoPendingCount: number = 0;
  @StorageLink('todoApprovedCount') todoApprovedCount: number = 0;
  @StorageLink('todoRejectedCount') todoRejectedCount: number = 0;
  @StorageLink('calendarRefreshVersion') @Watch('onCalendarRefreshChanged') calendarRefreshVersion: number = 0;
  @State applicationList: ApplicationInfo[] = applicationInfoList;
  @State clockArr: ClockTimeInfo[] = [];
  @State todayCalendarCount: number = 0;
  @State clockStatusText: string = '今日未打卡';
  @Consume('pageInfos') pageInfos: NavPathStack;
  private reminderService: ReminderService = new ReminderService();

  aboutToAppear(): void {
    const date: Date = new Date();
    const hours: number = date.getHours();
    const minutes: number = date.getMinutes();
    this.refreshBusinessSummary();
    this.reminderService.addReminder({ id: 10, hour: hours + Math.floor(minutes / 58), minute: (minutes + 2) % 60 });
  }

  private refreshBusinessSummary(): void {
    this.clockArr = getClockRecordList().slice();
    this.clockStatusText = getClockStatusText();
    this.todayCalendarCount = getTodayCalendarCount();
  }

  private onCalendarRefreshChanged(): void {
    this.todayCalendarCount = getTodayCalendarCount();
  }

  private getTodoStatusCount(status: string): number {
    const _: number = this.todoRefreshVersion;
    return getToDoInfoList().filter((item: ToDoInfo) => item.status === status).length;
  }

  private clockIn(): void {
    addClockRecord();
    this.refreshBusinessSummary();
    this.getUIContext().getPromptAction().showToast({
      message: '打卡成功',
      duration: 500
    });
  }

  private goToPage(type: number): void {
    let url: string = '';
    if (type === 1) {
      url = 'CalendarPage';
      this.pageInfos.pushPathByName(url, '');
      this.reminderService.addReminder({ id: 1, hour: 10, minute: 30 });
    } else if (type === 2) {
      url = 'ClockInPage';
      const params = new NavInfo('手机打卡', JSON.stringify(this.clockArr));
      this.pageInfos.pushPathByName(url, params);
    } else if (type === 3) {
      url = 'ToDoPage';
      this.pageInfos.pushPathByName(url, '');
    }
  }

  @Builder
  ApplicationSection(list: ApplicationInfo[]) {
    Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start, alignItems: ItemAlign.Center }) {
      ForEach(list, (item: ApplicationInfo) => {
        Column() {
          Image(item.img)
            .fillColor(Color.White)
            .backgroundColor(item.bgColor)
            .borderRadius(5)
            .padding(5)
            .width(36)
            .height(36)
            .margin({ bottom: 6 });
          Text(item.title)
            .maxLines(1)
            .fontSize(12)
            .textOverflow({ overflow: TextOverflow.Ellipsis });
        }
        .width('20%')
        .margin({ top: 5, bottom: 15 })
        .onClick(() => {
          this.getUIContext().getPromptAction().showToast({
            message: `${item.title} 功能已打开`,
            duration: 800
          });
        });
      }, (item: ApplicationInfo) => JSON.stringify(item));
    };
  }

  @Builder
  TodoSummaryCards() {
    Row({ space: 10 }) {
      this.TodoSummaryItem('待审批', 'pending', '#0A59F7', '#EAF2FF');
      this.TodoSummaryItem('已通过', 'approved', '#16A34A', '#ECFDF3');
      this.TodoSummaryItem('已驳回', 'rejected', '#DC2626', '#FEF2F2');
    }
    .width('100%')
    .padding({ left: 10, right: 10, bottom: 10 });
  }

  @Builder
  TodoSummaryItem(label: string, status: string, color: string, bgColor: string) {
    Column() {
      Text(`${this.getTodoStatusCount(status)}`)
        .fontSize(18)
        .fontWeight(700)
        .fontColor(color);
      Text(label)
        .fontSize(12)
        .fontColor('#666666')
        .margin({ top: 4 });
    }
    .layoutWeight(1)
    .padding({ top: 12, bottom: 12 })
    .backgroundColor(bgColor)
    .borderRadius(8);
  }

  build() {
    NavDestination() {
      Column() {
        Scroll() {
          Column() {
            Column() {
              SectionTitle({
                title: '日历',
                hasTip: true,
                tipWord: this.todayCalendarCount > 0 ? `今日 ${this.todayCalendarCount} 个日程` : '暂无内容',
                onClickItem: (): void => this.goToPage(1),
              });
            }
            .backgroundColor(Color.White)
            .margin({ bottom: 10 })
            .borderRadius(10);

            Column() {
              SectionTitle({
                title: '手机打卡',
                onClickItem: (): void => this.goToPage(2)
              });
              Row() {
                if (this.clockArr.length === 0) {
                  Text(this.clockStatusText)
                    .fontColor('#999999')
                    .fontSize(14)
                    .margin({ left: 10 });
                } else {
                  Column() {
                    Text('首次')
                      .fontSize(12)
                      .fontColor('#666666');
                    Text(this.clockArr[0]?.currentDateTime)
                      .fontColor('#67c23a')
                      .fontWeight(FontWeight.Medium)
                      .fontSize(18)
                      .margin({ bottom: 10, top: 5 });
                    if (this.clockArr.length >= 2) {
                      Text('末次')
                        .fontSize(12)
                        .fontColor('#666666');
                      Text(this.clockArr[this.clockArr.length - 1]?.currentDateTime)
                        .fontColor('#67c23a')
                        .fontWeight(FontWeight.Medium)
                        .fontSize(18)
                        .margin({ top: 5 });
                    }
                  }
                  .alignItems(HorizontalAlign.Start);
                }

                Row() {
                  Text('打卡')
                    .fontColor(Color.White)
                    .backgroundColor('#67c23a')
                    .width('100%')
                    .height('100%')
                    .borderRadius(100)
                    .textAlign(TextAlign.Center);
                }
                .padding(10)
                .width(90)
                .height(90)
                .borderWidth(1)
                .borderColor('#67c23a')
                .borderStyle(BorderStyle.Solid)
                .borderRadius(100)
                .onClick(() => {
                  this.clockIn();
                });
              }
              .width(BusinessConstants.FULL_WIDTH)
              .justifyContent(FlexAlign.SpaceBetween)
              .padding(10);
            }
            .backgroundColor(Color.White)
            .width(BusinessConstants.FULL_WIDTH)
            .margin({ bottom: 10 })
            .borderRadius(10);

            Column() {
              SectionTitle({
                title: '待办审批',
                hasTip: true,
                tipWord: this.getTodoStatusCount('pending') > 0
                  ? `${this.getTodoStatusCount('pending')} 条待处理`
                  : '暂无移动待办',
                onClickItem: (): void => this.goToPage(3)
              });
              this.TodoSummaryCards();
            }
            .backgroundColor(Color.White)
            .margin({ bottom: 10 })
            .borderRadius(10);

            Column() {
              SectionTitle({
                title: '常用应用',
                hasArrow: false,
                hasTip: true,
                tipWord: '办公工具入口'
              });
              this.ApplicationSection(this.applicationList);
            }
            .backgroundColor(Color.White)
            .margin({ bottom: 10 })
            .borderRadius(10);
          }
          .padding(10);
        }
        .layoutWeight(1);
      }
      .width(BusinessConstants.FULL_WIDTH)
      .height(BusinessConstants.FULL_HEIGHT);
    }
    .hideTitleBar(true)
    .onAppear(() => {
      this.refreshBusinessSummary();
    })
    .width(BusinessConstants.FULL_WIDTH)
    .height(BusinessConstants.FULL_HEIGHT)
    .backgroundColor('#f7f7f7');
  }
}
