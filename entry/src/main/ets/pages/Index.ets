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

import { BookPage, InformationPage, PhoneCallPage, SelectRegionPage } from '@temp/mine';
import { Email, EmailDetail, EmailPage, InboxPage, MailAttachmentPreview } from '@temp/post';
import { BusinessPage, CalendarPage, SignInPage, SmartSchedulePage, ToDoPage, WebPage } from '@temp/business';
import { ConversationDetail, ConversationPage, CreateChatPage, MeetingPublish, PersonalSet } from '@temp/message';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';

@Entry
@Component
struct Index {
  @State message: string = '消息';
  @State currentTabIndex: number = 0;
  @State bottom: number = 28;
  @Provide('pageInfos') pageInfos: NavPathStack = new NavPathStack();

  getTabBarColor(index: number, currentTabIndex: number): ResourceColor {
    return currentTabIndex === index ? $r('app.color.tab_choose_image') : $r('app.color.tab_un_image');
  }

  private TAG: string = '[DefaultScan]';

  @Builder
  PagesMap(name: string) {
    if (name === 'InformationPage') {
      InformationPage();
    } else if (name === 'BookPage') {
      BookPage();
    } else if (name === 'PhoneCallPage') {
      PhoneCallPage();
    } else if (name === 'CalendarPage') {
      CalendarPage();
    } else if (name === 'SmartSchedulePage') {
      SmartSchedulePage();
    } else if (name === 'ClockInPage') {
      SignInPage();
    } else if (name === 'EmailDetail') {
      EmailDetail();
    } else if (name === 'EmailPage') {
      EmailPage();
    } else if (name === 'InboxPage') {
      InboxPage();
    } else if (name === 'MailAttachmentPreview') {
      MailAttachmentPreview();
    } else if (name === 'ConversationDetail') {
      ConversationDetail();
    } else if (name === 'PersonalSet') {
      PersonalSet();
    } else if (name === 'meetingPublish') {
      MeetingPublish();
    } else if (name === 'CreateChatPage') {
      CreateChatPage();
    } else if (name === 'ToDoPage') {
      ToDoPage();
    } else if (name === 'WebPage') {
      WebPage();
    }
  }

  @Builder
  private MainMenuItem(icon: Resource, title: string, action: () => void) {
    Row() {
      Image(icon)
        .width(20)
        .height(20)
        .margin({ right: 6 });
      Text(title)
        .fontSize(15);
    }
    .width('100%')
    .height(34)
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      action();
    });
  }

  @Builder
  MenuBuilder() {
    Flex({ direction: FlexDirection.Column, justifyContent: FlexAlign.Center, alignItems: ItemAlign.Center }) {
      Column() {
        if (this.currentTabIndex === 0) {
          this.MainMenuItem($r('app.media.conversation'), '创建群聊', () => {
            this.pageInfos.pushPathByName('CreateChatPage', null);
          });
          this.MainMenuItem($r('app.media.video'), '视频会议', () => {
            this.pageInfos.pushPathByName('meetingPublish', null);
          });
          this.MainMenuItem($r('app.media.scan_'), '扫一扫', () => {
            this.ScanCode();
          });
        } else if (this.currentTabIndex === 1) {
          this.MainMenuItem($r('app.media.edit'), '写邮件', () => {
            this.pageInfos.pushPathByName('EmailPage', null);
          });
          this.MainMenuItem($r('app.media.scan'), '扫一扫', () => {
            this.ScanCode();
          });
        } else if (this.currentTabIndex === 2) {
          this.MainMenuItem($r('app.media.people_two'), '新增联系人', () => {
            this.pageInfos.pushPathByName('BookPage', null);
          });
          this.MainMenuItem($r('app.media.scan'), '扫一扫', () => {
            this.ScanCode();
          });
        } else {
          this.MainMenuItem($r('app.media.time'), '日程', () => {
            this.pageInfos.pushPathByName('CalendarPage', null);
          });
          this.MainMenuItem($r('app.media.edit_0'), '智能转日程', () => {
            this.pageInfos.pushPathByName('SmartSchedulePage', null);
          });
          this.MainMenuItem($r('app.media.scan'), '扫一扫', () => {
            this.ScanCode();
          });
        }
      }
      .padding(6);
    }
    .width(this.currentTabIndex === 3 ? 132 : 120);
  }

  @Builder
  BuildTabs(icon: Resource, title: ResourceStr, index: number) {
    Column() {
      Image(icon)
        .width($r('app.string.common_image_width'))
        .height($r('app.string.common_image_height'))
        .fillColor(this.getTabBarColor(index, this.currentTabIndex));
      Text(title)
        .fontSize($r('app.string.tab_text_size'))
        .lineHeight($r('app.string.tab_text_height'))
        .fontWeight(FontWeight.Regular)
        .fontColor(this.getTabBarColor(index, this.currentTabIndex));
    };
  }

  @Builder
  navigationTitle() {
    Row() {
      Text(this.message)
        .fontWeight(FontWeight.Bold);
    }.width('100%').justifyContent(FlexAlign.Center);
  }

  @Builder
  NavigationMenus() {
    Row() {
      Stack() {
        Image($r('app.media.plus'))
          .width('84px')
          .height('84px');
        Image($r('app.media.plus_back'))
          .width('140px')
          .height('140px');
      }
      .bindMenu(this.MenuBuilder());

      Stack() {
        Image($r('app.media.ic_public_more'))
          .width('84px')
          .height('84px');
        Image($r('app.media.plus_back'))
          .width('140px')
          .height('140px');
      }
      .margin({ left: '28px' })
      .padding({
        right: '56px'
      })
      .onClick(() => {
        this.pageInfos.pushPath({ name: 'PersonalSet' });
      });
    }
    .margin({
      top: 8
    });
  }

  build() {
    Navigation(this.pageInfos) {
      Column() {
        Column() {

          Tabs({ barPosition: BarPosition.End }) {
            TabContent() {
              ConversationPage();
            }
            .tabBar(this.BuildTabs($r('app.media.home'), $r('app.string.tab_bar_home'), 0))
            .backgroundColor(Color.White);

            TabContent() {
              Email();
            }
            .tabBar(this.BuildTabs($r('app.media.fortune'), $r('app.string.tab_bar_fortunes'), 1))
            .backgroundColor(Color.White);

            TabContent() {
              SelectRegionPage();
            }
            .tabBar(this.BuildTabs($r('app.media.life_filled'), $r('app.string.tab_bar_life'), 2))
            .backgroundColor(Color.White);

            TabContent() {
              BusinessPage();
            }
            .tabBar(this.BuildTabs($r('app.media.cards_filled'), $r('app.string.tab_bar_mine'), 3))
            .backgroundColor(Color.White);
          }
          .barWidth('100%')
          .backgroundColor($r('app.color.sixty_percent_white'))
          .backgroundImageSize(ImageSize.Contain)
          .scrollable(false)
          .onChange((index: number) => {
            this.currentTabIndex = index;
            switch (index) {
              case 0:
                this.message = '消息';
                break;
              case 1:
                this.message = '收件箱';
                break;
              case 2:
                this.message = '通讯录';
                break;
              case 3:
                this.message = '业务';
                break;
            }
          });

        }
        .width('100%');
      }
      .height('100%');
    }
    .hideToolBar(true)
    .navDestination(this.PagesMap)
    .title(this.message)
    .menus(this.NavigationMenus);

  }

  ScanCode() {
    // 定义扫码参数options
    let options: scanBarcode.ScanOptions = {
      scanTypes: [scanCore.ScanType.ALL], // 设置扫码类型，默认扫码ALL（全部码类型）
      enableMultiMode: true, // 是否开启多码识别，默认false。
      enableAlbum: true // 是否开启相册，默认true,  此参数只控制默认界面扫码能力中的相册扫码且只支持单码识别。
    };
    try {
      scanBarcode.startScanForResult(this.getUIContext().getHostContext(), options)
        .then((result: scanBarcode.ScanResult) => {
          // 收到扫码结果后返回
          // 处理扫码结果
          this.showScanResult(result);
        })
        .catch((error: BusinessError) => {
          hilog.error(0x0001, this.TAG, 'Promise error: %{public}s', JSON.stringify(error));
        });
    } catch (error) {
      hilog.error(0x0001, this.TAG, 'failReason: %{public}s', JSON.stringify(error));
    }
  }

  async showScanResult(result: scanBarcode.ScanResult) {
    if (result) {
      // 使用toast显示出扫码结果
      try {
        this.getUIContext().getPromptAction().showToast({
          message: JSON.stringify(result),
          duration: 5000
        });
      } catch (error) {
        hilog.error(0x0001, this.TAG, 'showToast error: %{public}s ', JSON.stringify(error));
      }
    }
  }
}
