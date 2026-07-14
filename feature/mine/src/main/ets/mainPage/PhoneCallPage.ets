/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 */

import { ContactInfo, getContactById } from '../common/ContactStore';
import { NavInfo } from '../common/DataSource';

@Component
export struct PhoneCallPage {
  @Consume('pageInfos') pageInfos: NavPathStack;
  @State params: NavInfo = new NavInfo(0, '');
  @State contactId: number = 0;
  @State contact: ContactInfo = {
    id: 0,
    name: '',
    phone: '',
    email: '',
    department: '',
    position: '',
    location: '',
    icon: 'app.media.avatar1',
    starred: false
  };

  private loadContact(id: number): void {
    const info = getContactById(id);
    if (info) {
      this.contact = info;
    }
  }

  private callNow(): void {
    this.getUIContext().getPromptAction().showToast({
      message: `正在呼叫 ${this.contact.name} ${this.contact.phone}`,
      duration: 1200
    });
  }

  @Builder
  HeaderBuilder() {
    Stack({ alignContent: Alignment.Top }) {
      Row() {
      }
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
      .width('100%')
      .height((AppStorage.get('statusHeight')))
      .backgroundColor(Color.Black);

      Row() {
        Image($r('app.media.back'))
          .width(28)
          .height(28)
          .margin({ left: 12 })
          .onClick(() => {
            this.pageInfos.pop();
          });
        Text('电话')
          .fontSize(18)
          .fontColor(Color.White)
          .textAlign(TextAlign.Center)
          .layoutWeight(1);
        Blank()
          .width(40);
      }
      .height(44)
      .width('100%')
      .backgroundColor(Color.Black);
    };
  }

  @Builder
  InfoRow(label: string, value: string) {
    Row() {
      Text(label)
        .fontSize(14)
        .fontColor('#666666')
        .width(78);
      Text(value)
        .fontSize(15)
        .fontColor('#182431')
        .layoutWeight(1);
    }
    .width('100%')
    .padding({ top: 12, bottom: 12 });
  }

  build() {
    NavDestination() {
      Column() {
        this.HeaderBuilder();

        Column() {
          Image($r(this.contact.icon))
            .width(72)
            .height(72)
            .margin({ top: 30, bottom: 12 });
          Text(this.contact.name)
            .fontSize(24)
            .fontWeight(700);
          Text(this.contact.phone)
            .fontSize(18)
            .fontColor('#0A59F7')
            .margin({ top: 10, bottom: 20 });

          Text('立即拨号')
            .fontSize(16)
            .fontColor(Color.White)
            .textAlign(TextAlign.Center)
            .width('88%')
            .height(44)
            .backgroundColor('#16A34A')
            .borderRadius(8)
            .onClick(() => {
              this.callNow();
            });
        }
        .width('100%')
        .backgroundColor('#F5F7FA');

        Column() {
          this.InfoRow('部门', this.contact.department);
          Divider().color('#EEEEEE');
          this.InfoRow('职位', this.contact.position);
          Divider().color('#EEEEEE');
          this.InfoRow('办公地点', this.contact.location);
          Divider().color('#EEEEEE');
          this.InfoRow('邮箱', this.contact.email);
        }
        .alignItems(HorizontalAlign.Start)
        .width('92%')
        .padding({ left: 14, right: 14 })
        .backgroundColor(Color.White)
        .borderRadius(8)
        .margin({ top: 12 });

        Blank();
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#F5F7FA');
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      try {
        this.params = (ctx?.pathInfo?.param as NavInfo);
        this.contactId = this.params.phone;
        this.loadContact(this.contactId);
      } catch (e) {
      }
    });
  }
}
