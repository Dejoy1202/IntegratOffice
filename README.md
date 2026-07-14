# 综合办公

## 介绍

本设计为办公类应用APP的鸿蒙化架构设计实践，应用提供办公类应用常见的工作，邮件，通讯录，审批公告等办公功能。

- Stage开发模型+声明式UI开发方式。
- 应用只部署在手机端，规划一个Entry类型HAP包。
- 性能优先原则，模块全部采用HAR类型。

## 效果预览：

![示例1](Screenshots/examples.gif)

## 约束与限制

- 本示例支持API Version 20 Release及以上版本。
- 本示例支持HarmonyOS 6.0.0 Release SDK及以上版本。
- 本示例需要使用DevEco Studio 6.0.0 Release及以上版本进行编译运行。

## 权限说明

获取添加、移除或更改日历活动权限：[ohos.permission.WRITE_CALENDAR](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/permissions-for-all-user#ohospermissionwrite_calendar)。
获取读取日历信息权限：[ohos.permission.READ_CALENDAR](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/permissions-for-all-user#ohospermissionread_calendar)。
## 实现思路

### 点击跳转通话界面

使用 [Telephony Kit](https://developer.huawei.com/consumer/cn/doc/harmonyos-references-V5/telephony-arkts-V5) 的call API实现拉起拨号界面并显示待拨号码。该Kit还提供了发送短消息以及SIM卡管理等能力。

```
import call from '@ohos.telephony.call';
import { BusinessError } from '@ohos.base';

// 添加自己所需要的电话号码
call.makeCall((this.phone).toString(), (err: BusinessError) => {
  // ...
});
```

### 日历项

日历项的显示包含了四个主要部分，日历项数据的构造，事件回调注册，事件触发获取数据，以及显示日历项。

```
//日历info
class CalendarInfo {
  id: number = 0;
  startTime?: string = ''; //头像
  endTime?: string = ''; //标题
  title?: string = ''; //标题
  date?: string = ''; //年月日

  constructor(id: number, startTime?: string, endTime?: string, title?: string, date?: string) {
    this.id = id;
    this.startTime = startTime;
    this.endTime = endTime;
    this.title = title;
    this.date = date;
  }
}

//日历列表数据
const calendarInfoList: CalendarInfo[] = [
  new CalendarInfo(1, '14:00', '15:00', '视频会议-10', `${str}`),
  new CalendarInfo(2, '15:00', '16:00', '视频会议-11', `${str}`),
  // ...
];

// 事件回调注册
VariableCalendar({
  getSelectItem: (item:CJDateItem):void => this.getSelectItem(item),
  getYearAndMonth: (title:string):void => this.getTitle(title)
})

// 获取日历项数据
getDate(){
  this.currentDate = this.getCurrentDate();
  this.List = CalendarInfoList.filter(v => v.date == this.currentDate);
}

// 显示日历项
List() {
  ForEach(this.list, (item: CalendarInfo) => {
    ListItem() {
      Column() {
        Row() {
          Image($r('app.media.time'))
            .width(16)
            .height(16)
            .margin({
              right: 8
            });
          Text(`${item.startTime}-${item.endTime}`);
        };

        Text(`${item.title}`)
          .margin({
            top: 8
          });
      }
      .padding(10)
      .alignItems(HorizontalAlign.Start);
    };
  }, (item: CalendarInfo) => JSON.stringify(item)); // + Math.random()
};
```

## 工程目录

```
├──common                                        // 通用模块HAR
│  ├──common/src/main/ets
│  │  ├──components
│  │  │  ├──PageHead.ets
│  │  │  └──PageSearch.ets
│  │  └──utils
│  │     ├──LazyDataSource.ets   
│  │     └──ObservedArray.ets 
│  └──dfx/src/main/ets/components
│     ├──Logger.ets   
│     └──MainPage.ets 
├──entry/src/main/ets                            // 主页面
│  ├──entryability
│  │  └──EntryAbility.ets
│  └──pages
│     └──Index.ets
├──entry/src/main/resources                      // 资源文件目录
└──feature
   ├──business/src/main/ets                      // 业务模块HAR 
   │  ├──common
   │  │  ├──BusinessConstants.ets
   │  │  ├──NavInfo.ets
   │  │  ├──Reminder.ets
   │  │  └──ReminderService.ets
   │  ├──components
   │  │  ├──Calendar.ets
   │  │  ├──EmptyComponent.ets
   │  │  └──SectionTitle.ets
   │  ├──mainPage
   │  │  ├──BusinessPage.ets
   │  │  ├──CalendarPage.ets
   │  │  ├──SignInPage.ets
   │  │  ├──ToDoPage.ets
   │  │  └──WebPage.ets
   │  └──viewModel
   │     ├──ApplicationInfo.ets
   │     ├──CalendarInfo.ets
   │     ├──ClockInfo.ets
   │     ├──LazyDataSource.ets
   │     └──ToDoInfo.ets
   ├──mail/src/main/ets                          // 邮件模块HAR
   │  ├──components
   │  │  ├──BottomDialog.ets
   │  │  ├──EmailDetailNavHeader.ets
   │  │  └──EmailSendNavHeader.ets
   │  └──mainPage
   │     ├──Email.ets
   │     ├──EmailDetail.ets
   │     ├──EmailPage.ets
   │     └──InboxPage.ets
   ├──message/src/main/ets                       // 消息模块HAR
   │  ├──constants
   │  │  └──HomeConstants.ets
   │  ├──mainPage
   │  │  ├──ConversationDetail.ets
   │  │  ├──ConversationPage.ets
   │  │  ├──CreateChatPage.ets
   │  │  ├──MeetingPublish.ets
   │  │  ├──MessagePage.ets
   │  │  ├──PersonalSet.ets
   │  │  └──views
   │  │     ├──MessageBubble.ets
   │  │     ├──common
   │  │     │  └──HomTopSearch.ets
   │  │     ├──conversation
   │  │     │  ├──ConversationDetailBottom.ets
   │  │     │  ├──ConversationDetailItem.ets
   │  │     │  ├──ConversationDetailTopSearch.ets
   │  │     │  └──ConversationItem.ets
   │  │     ├──image
   │  │     │  └──StandardIcon.ets
   │  │     └──text
   │  │        ├──IntroduceText.ets
   │  │        └──NormalText.ets
   │  └──viewModel
   │     └──ConversationViewModel.ets
   └──mine/src/main/ets                          // 个人信息模块HAR
      ├──common
      │  ├──DataSource.ets
      │  ├──HomeConstants.ets
      │  ├──RegionData.ets
      │  ├──RegionDataGroups.ets
      │  └──RegionRequestData.ets
      ├──components
      │  ├──MinePage.ets
      │  ├──PageHead.ets
      │  └──PageSearch.ets
      └──mainPage
         ├──BookPage.ets
         ├──InformationPage.ets
         └──SelectRegionPage.ets
```

## 参考文档

[Calendar Kit简介](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/calendarmanager-overview)

[@ohos.telephony.call（拨打电话）](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-call)