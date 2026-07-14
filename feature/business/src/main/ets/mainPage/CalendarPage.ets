/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0
 */

import { hilog } from '@kit.PerformanceAnalysisKit';
import BusinessConstants from '../common/BusinessConstants';
import { CJDateItem, VariableCalendar } from '../components/Calendar';
import { addCalendarInfo, CalendarInfo, deleteCalendarInfo, getCalendarInfoByDate } from '../viewModel/CalendarInfo';
import { EmptyComponent } from '../components/EmptyComponent';
import { Reminder } from '../common/Reminder';

@Component
export struct CalendarPage {
  @Consume('pageInfos') pageInfos: NavPathStack;
  @StorageLink('calendarRefreshVersion') @Watch('onCalendarRefreshChanged') calendarRefreshVersion: number = 0;

  private TAG: string = 'HuaweiCalendarDemo';

  @State currentDate: string = '';
  @State selectItem: CJDateItem = new CJDateItem(new Date());
  @State title: string = '';
  @State list: CalendarInfo[] = [];
  @State showCreatePanel: boolean = false;
  @State scheduleTitle: string = '';
  @State scheduleStartTime: string = '09:00';
  @State scheduleEndTime: string = '10:00';

  aboutToAppear(): void {
    this.title = `${this.selectItem.fullYear}年${this.selectItem.month + 1}月`;
    this.getDate();
  }

  private onCalendarRefreshChanged(): void {
    this.getDate();
  }

  private getCurrentDate(): string {
    const year: string = `${this.selectItem.fullYear}`;
    const month: string = `${this.selectItem.month + 1}`.padStart(2, '0');
    const day: string = `${this.selectItem.date}`.padStart(2, '0');
    return `${year}-${month}-${day}`;
  }

  private getDate(): void {
    this.currentDate = this.getCurrentDate();
    this.list = getCalendarInfoByDate(this.currentDate).slice();
  }

  private getSelectItem(item: CJDateItem): void {
    this.selectItem = item;
    this.getDate();
  }

  private getTitle(title: string): void {
    this.title = title;
  }

  private addSchedule(): void {
    const title: string = this.scheduleTitle.trim();
    if (title.length === 0) {
      this.getUIContext().getPromptAction().showToast({
        message: '请输入日程标题',
        duration: 1000
      });
      return;
    }

    addCalendarInfo(this.scheduleStartTime, this.scheduleEndTime, title, this.currentDate);
    this.scheduleTitle = '';
    this.showCreatePanel = false;
    this.getDate();
    this.getUIContext().getPromptAction().showToast({
      message: '日程已添加',
      duration: 800
    });
  }

  private removeSchedule(id: number): void {
    deleteCalendarInfo(id);
    this.getDate();
    this.getUIContext().getPromptAction().showToast({
      message: '日程已删除',
      duration: 800
    });
  }

  @Builder
  private CreateSchedulePanel(): void {
    Column() {
      Row() {
        Text('新增日程')
          .fontSize(16)
          .fontWeight(600)
          .layoutWeight(1);

        Text('取消')
          .fontSize(14)
          .fontColor('#666666')
          .onClick(() => {
            this.showCreatePanel = false;
          });
      }
      .width('100%')
      .margin({ bottom: 10 });

      TextInput({ text: this.scheduleTitle, placeholder: '日程标题' })
        .height(40)
        .backgroundColor('#F5F7FA')
        .borderRadius(6)
        .padding({ left: 10, right: 10 })
        .onChange((value: string) => {
          this.scheduleTitle = value;
        });

      Row({ space: 8 }) {
        TextInput({ text: this.scheduleStartTime, placeholder: '开始时间' })
          .height(40)
          .layoutWeight(1)
          .backgroundColor('#F5F7FA')
          .borderRadius(6)
          .padding({ left: 10, right: 10 })
          .onChange((value: string) => {
            this.scheduleStartTime = value;
          });

        TextInput({ text: this.scheduleEndTime, placeholder: '结束时间' })
          .height(40)
          .layoutWeight(1)
          .backgroundColor('#F5F7FA')
          .borderRadius(6)
          .padding({ left: 10, right: 10 })
          .onChange((value: string) => {
            this.scheduleEndTime = value;
          });
      }
      .width('100%')
      .margin({ top: 8 });

      Text('保存')
        .fontSize(16)
        .fontColor(Color.White)
        .textAlign(TextAlign.Center)
        .height(40)
        .width('100%')
        .backgroundColor('#0A59F7')
        .borderRadius(6)
        .margin({ top: 10 })
        .onClick(() => {
          this.addSchedule();
        });
    }
    .alignItems(HorizontalAlign.Start)
    .padding(12)
    .margin({ left: 10, right: 10, top: 10 })
    .backgroundColor(Color.White)
    .borderRadius(8);
  }

  @Builder
  private NavigationMenus(): void {
    Row() {
      Stack() {
        Image($r('app.media.plus_back'))
          .width('140px')
          .height('140px');
        Reminder();
      }

      Stack() {
        Image($r('app.media.ic_public_more'))
          .width('84px')
          .height('84px');
        Image($r('app.media.plus_back'))
          .width('140px')
          .height('140px');
      }
      .margin({ left: '28px' })
      .padding({ right: '56px' })
      .onClick(() => {
        this.pageInfos.pushPath({ name: 'PersonalSet' });
      });
    }
    .margin({ top: 8 });
  }

  build() {
    NavDestination() {
      Column() {
        VariableCalendar({
          getSelectItem: (item: CJDateItem): void => this.getSelectItem(item),
          getYearAndMonth: (title: string): void => this.getTitle(title)
        });

        Row() {
          Text(this.currentDate)
            .fontSize(14)
            .fontColor('#666666')
            .layoutWeight(1);

          Row({ space: 12 }) {
            Text('智能转日程')
              .fontSize(14)
              .fontColor('#0A59F7')
              .onClick(() => {
                this.pageInfos.pushPathByName('SmartSchedulePage', '');
              });

            Text(this.showCreatePanel ? '收起' : '新增日程')
              .fontSize(14)
              .fontColor('#0A59F7')
              .onClick(() => {
                this.showCreatePanel = !this.showCreatePanel;
              });
          }
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 10 });

        if (this.showCreatePanel) {
          this.CreateSchedulePanel();
        }

        if (this.list.length > 0) {
          List() {
            ForEach(this.list, (item: CalendarInfo) => {
              ListItem() {
                Row() {
                  Column() {
                    Row() {
                      Image($r('app.media.time'))
                        .width(16)
                        .height(16)
                        .margin({ right: 8 });

                      Text(`${item.startTime}-${item.endTime}`)
                        .fontSize(13)
                        .fontColor('#666666');
                    }

                    Text(`${item.title}`)
                      .fontSize(16)
                      .fontWeight(500)
                      .margin({ top: 8 });
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start);

                  Text('删除')
                    .fontSize(13)
                    .fontColor('#DC2626')
                    .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                    .onClick(() => {
                      this.removeSchedule(item.id);
                    });
                }
                .padding(10)
                .width('100%');
              }
            }, (item: CalendarInfo) => JSON.stringify(item));
          }
          .layoutWeight(1)
          .padding({ bottom: 10 })
          .backgroundColor(Color.White)
          .borderWidth({ top: 4 })
          .margin({ top: 10 })
          .borderColor('#f7f7f7')
          .borderStyle(BorderStyle.Solid)
          .divider({ strokeWidth: 1, color: '#eeeeee' });
        } else {
          EmptyComponent({
            message: '暂无数据'
          })
            .layoutWeight(1);
        }
      }
    }
    .width(BusinessConstants.FULL_WIDTH)
    .height(BusinessConstants.FULL_HEIGHT)
    .backgroundColor('#f7f7f7')
    .menus(this.NavigationMenus)
    .title(this.title)
    .onReady((ctx: NavDestinationContext) => {
      try {
        const value: string = ctx?.pathInfo?.param as string;
      } catch (error) {
        hilog.error(0x0001, this.TAG, 'calendar onReady error: %{public}s', JSON.stringify(error));
      }
    });
  }
}
