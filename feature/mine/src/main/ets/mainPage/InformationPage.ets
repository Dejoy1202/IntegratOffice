/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 */

import { ContactInfo, getContactById, toggleContactStar } from '../common/ContactStore';
import { ContactEditParam } from './BookPage';
import { NavInfo } from '../common/DataSource';

class ContactMailParam {
  receiver: string = '';
  cc: string = '';
  subject: string = '';
  content: string = '';

  constructor(receiver: string, cc: string, subject: string, content: string) {
    this.receiver = receiver;
    this.cc = cc;
    this.subject = subject;
    this.content = content;
  }
}

const WATERMARK_KEY: string = 'securityDynamicWatermark';
const MASK_KEY: string = 'securityMaskSensitive';
const SHIELD_KEY: string = 'securitySensitiveShield';

function ensureSecurityDefaults(): void {
  if (typeof AppStorage.get(WATERMARK_KEY) === 'undefined') {
    AppStorage.setOrCreate(WATERMARK_KEY, true);
  }
  if (typeof AppStorage.get(MASK_KEY) === 'undefined') {
    AppStorage.setOrCreate(MASK_KEY, true);
  }
  if (typeof AppStorage.get(SHIELD_KEY) === 'undefined') {
    AppStorage.setOrCreate(SHIELD_KEY, true);
  }
}

function getMaskEnabled(): boolean {
  ensureSecurityDefaults();
  const value: boolean = AppStorage.get(MASK_KEY) as boolean;
  return typeof value === 'boolean' ? value : true;
}

function getShieldEnabled(): boolean {
  ensureSecurityDefaults();
  const value: boolean = AppStorage.get(SHIELD_KEY) as boolean;
  return typeof value === 'boolean' ? value : true;
}

function getWatermarkEnabled(): boolean {
  ensureSecurityDefaults();
  const value: boolean = AppStorage.get(WATERMARK_KEY) as boolean;
  return typeof value === 'boolean' ? value : true;
}

function maskName(value: string): string {
  if (value.length <= 1) {
    return value;
  }
  return `${value.slice(0, 1)}*${value.slice(value.length - 1)}`;
}

function maskPhone(value: string): string {
  if (value.length < 7) {
    return value;
  }
  return `${value.slice(0, 3)}****${value.slice(value.length - 4)}`;
}

function maskEmail(value: string): string {
  const atIndex: number = value.indexOf('@');
  if (atIndex <= 1) {
    return value;
  }
  return `${value.slice(0, 1)}***${value.slice(atIndex - 1)}`;
}

@Component
export struct InformationPage {
  @Consume('pageInfos') pageInfos: NavPathStack;
  @StorageLink('contactRefreshVersion') @Watch('onContactRefreshChanged') contactRefreshVersion: number = 0;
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

  aboutToAppear(): void {
    ensureSecurityDefaults();
    this.loadContact(this.contactId);
    if (getShieldEnabled()) {
      try {
        this.getUIContext().getPromptAction().showToast({
          message: '当前联系人详情页已启用敏感页保护提示',
          duration: 1200
        });
      } catch (error) {
      }
    }
  }

  private onContactRefreshChanged(): void {
    if (this.contactId > 0) {
      this.loadContact(this.contactId);
    }
  }

  private loadContact(id: number): void {
    const info: ContactInfo | undefined = getContactById(id);
    if (info) {
      this.contact = {
        id: info.id,
        name: info.name,
        phone: info.phone,
        email: info.email,
        department: info.department,
        position: info.position,
        location: info.location,
        icon: info.icon,
        starred: info.starred
      };
    }
  }

  private openMessagePage(): void {
    this.pageInfos.pushPathByName('ConversationDetail', this.contact.name);
  }

  private openCallPage(): void {
    this.pageInfos.pushPathByName('PhoneCallPage', new NavInfo(this.contactId, this.contact.name));
  }

  private openEmailPage(): void {
    this.pageInfos.pushPathByName('EmailPage', new ContactMailParam(this.contact.email, '', '', ''));
  }

  private openEditPage(): void {
    this.pageInfos.pushPathByName('BookPage', new ContactEditParam(this.contactId, true));
  }

  private toggleStar(): void {
    const starred: boolean = toggleContactStar(this.contactId);
    this.loadContact(this.contactId);
    try {
      this.getUIContext().getPromptAction().showToast({
        message: starred ? '已设为常用联系人' : '已取消常用联系人',
        duration: 1000
      });
    } catch (error) {
    }
  }

  @Builder
  private HeaderBuilder(): void {
    Stack({ alignContent: Alignment.Top }) {
      Row() {
      }
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
      .width('100%')
      .height(AppStorage.get('statusHeight'))
      .backgroundColor(Color.Black);

      Row() {
        Image($r('app.media.back'))
          .width(28)
          .height(28)
          .margin({ left: 12 })
          .onClick(() => {
            this.pageInfos.pop();
          });

        Text('联系人详情')
          .fontSize(18)
          .fontColor(Color.White)
          .textAlign(TextAlign.Center)
          .layoutWeight(1);

        Row() {
          Text('编辑')
            .fontSize(14)
            .fontColor(Color.White)
            .margin({ right: 12 })
            .onClick(() => {
              this.openEditPage();
            });

          Text(this.contact.starred ? '取消常用' : '设为常用')
            .fontSize(14)
            .fontColor(Color.White)
            .margin({ right: 12 })
            .onClick(() => {
              this.toggleStar();
            });
        }
      }
      .height(44)
      .width('100%')
      .backgroundColor(Color.Black);
    }
  }

  @Builder
  private ActionButton(icon: Resource, text: string, clickAction: () => void): void {
    Column() {
      Image(icon)
        .width(24)
        .height(24)
        .margin({ bottom: 6 });

      Text(text)
        .fontSize(13)
        .fontColor('#182431');
    }
    .layoutWeight(1)
    .height(64)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      clickAction();
    });
  }

  @Builder
  private InfoRow(label: string, value: string): void {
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

  private displayName(): string {
    if (!getMaskEnabled()) {
      return this.contact.name;
    }
    return maskName(this.contact.name);
  }

  private displayPhone(): string {
    if (!getMaskEnabled()) {
      return this.contact.phone;
    }
    return maskPhone(this.contact.phone);
  }

  private displayEmail(): string {
    if (!getMaskEnabled()) {
      return this.contact.email;
    }
    return maskEmail(this.contact.email);
  }

  @Builder
  private WatermarkBuilder(): void {
    if (getWatermarkEnabled()) {
      Column() {
        Text('智汇办公 联系人详情')
          .fontSize(22)
          .fontColor('#22000000')
          .rotate({ z: 1, angle: -18 })
          .margin({ bottom: 120, left: -40 });
        Text('智汇办公 联系人详情')
          .fontSize(22)
          .fontColor('#22000000')
          .rotate({ z: 1, angle: -18 });
        Text('智汇办公 联系人详情')
          .fontSize(22)
          .fontColor('#22000000')
          .rotate({ z: 1, angle: -18 })
          .margin({ top: 120, left: 60 });
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .enabled(false);
    }
  }

  build() {
    NavDestination() {
      Stack() {
        this.WatermarkBuilder();

        Column() {
          this.HeaderBuilder();

          Column() {
            Image($r(this.contact.icon))
              .width(72)
              .height(72)
              .margin({ top: 24, bottom: 10 });

            Row() {
              Text(this.displayName())
                .fontSize(24)
                .fontWeight(700);
              if (this.contact.starred) {
                Text('常用')
                  .fontSize(11)
                  .fontColor('#0A59F7')
                  .backgroundColor('#E8F1FF')
                  .borderRadius(4)
                  .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                  .margin({ left: 8 });
              }
            }

            Text(`${this.contact.department} / ${this.contact.position}`)
              .fontSize(14)
              .fontColor('#666666')
              .margin({ top: 6, bottom: 16 });

            Row() {
              this.ActionButton($r('app.media.message1'), '消息', (): void => {
                this.openMessagePage();
              });
              this.ActionButton($r('app.media.phone'), '电话', (): void => {
                this.openCallPage();
              });
              this.ActionButton($r('app.media.email'), '邮件', (): void => {
                this.openEmailPage();
              });
            }
            .width('92%')
            .backgroundColor(Color.White)
            .borderRadius(8)
            .margin({ bottom: 12 });
          }
          .width('100%')
          .backgroundColor('#F5F7FA');

          Column() {
            this.InfoRow('手机号', this.displayPhone());
            Divider().color('#EEEEEE');
            this.InfoRow('邮箱', this.displayEmail());
            Divider().color('#EEEEEE');
            this.InfoRow('部门', this.contact.department);
            Divider().color('#EEEEEE');
            this.InfoRow('职位', this.contact.position);
            Divider().color('#EEEEEE');
            this.InfoRow('办公地点', this.contact.location);
          }
          .alignItems(HorizontalAlign.Start)
          .width('92%')
          .padding({ left: 14, right: 14 })
          .backgroundColor(Color.White)
          .borderRadius(8);

          Blank();
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#F5F7FA');
      }
    }
    .hideTitleBar(true)
    .onAppear(() => {
      if (this.contactId > 0) {
        this.loadContact(this.contactId);
      }
    })
    .onReady((ctx: NavDestinationContext) => {
      try {
        this.params = ctx?.pathInfo?.param as NavInfo;
        this.contactId = this.params.phone;
        this.loadContact(this.contactId);
      } catch (error) {
      }
    });
  }
}
