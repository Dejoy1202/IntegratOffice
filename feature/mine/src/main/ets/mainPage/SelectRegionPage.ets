/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 */

import { ContactInfo, getContactList, searchContactList } from '../common/ContactStore';
import { ContactEditParam } from './BookPage';
import { NavInfo } from '../common/DataSource';

@Component
export struct SelectRegionPage {
  @StorageLink('contactRefreshVersion') contactRefreshVersion: number = 0;
  @Consume('pageInfos') pageInfos: NavPathStack;
  @State keyword: string = '';

  private getStarredContacts(): ContactInfo[] {
    const _: number = this.contactRefreshVersion;
    return getContactList().filter((item: ContactInfo) => item.starred);
  }

  private getContactResults(): ContactInfo[] {
    const _: number = this.contactRefreshVersion;
    return searchContactList(this.keyword).slice();
  }

  private openContactDetail(contact: ContactInfo): void {
    const params = new NavInfo(contact.id, JSON.stringify(contact));
    this.pageInfos.pushPathByName('InformationPage', params);
  }

  private openCreatePage(): void {
    this.pageInfos.pushPathByName('BookPage', new ContactEditParam(0, false));
  }

  @Builder
  SearchBuilder() {
    Row() {
      Image($r('app.media.search_'))
        .width(18)
        .height(18)
        .margin({ left: 12, right: 8 });
      TextInput({ text: this.keyword, placeholder: '搜索姓名、部门、手机号' })
        .layoutWeight(1)
        .height(40)
        .backgroundColor('#F1F3F5')
        .onChange((value: string) => {
          this.keyword = value;
        });
    }
    .height(44)
    .width('92%')
    .backgroundColor('#F1F3F5')
    .borderRadius(22)
    .margin({ top: 8, bottom: 8 });
  }

  @Builder
  ContactRow(contact: ContactInfo) {
    Row() {
      Image($r(contact.icon))
        .width(44)
        .height(44)
        .margin({ left: 16, right: 12 });
      Column() {
        Row() {
          Text(contact.name)
            .fontSize(16)
            .fontWeight(600);
          if (contact.starred) {
            Text('常用')
              .fontSize(10)
              .fontColor('#0A59F7')
              .backgroundColor('#E8F1FF')
              .borderRadius(3)
              .padding({ left: 4, right: 4 })
              .margin({ left: 6 });
          }
        }
        .width('100%');
        Text(`${contact.department} / ${contact.position}`)
          .fontSize(12)
          .fontColor('#666666')
          .margin({ top: 4 });
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);
      Text(contact.phone)
        .fontSize(12)
        .fontColor('#999999')
        .margin({ right: 16 });
    }
    .width('100%')
    .height(68)
    .backgroundColor(Color.White)
    .onClick(() => {
      this.openContactDetail(contact);
    });
  }

  @Builder
  SectionTitle(title: string) {
    Text(title)
      .fontSize(13)
      .fontColor('#666666')
      .fontWeight(600)
      .width('100%')
      .padding({ left: 16, top: 10, bottom: 8 })
      .backgroundColor('#F5F7FA');
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Blank()
            .layoutWeight(1);
          Text('新增联系人')
            .fontSize(14)
            .fontColor(Color.White)
            .backgroundColor('#0A59F7')
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .borderRadius(16)
            .margin({ right: 16, top: 10 })
            .onClick(() => {
              this.openCreatePage();
            });
        }
        .width('100%');

        this.SearchBuilder();

        List() {
          if (this.keyword.trim().length === 0) {
            ListItem() {
              this.SectionTitle('常用联系人');
            }
            ForEach(this.getStarredContacts(), (item: ContactInfo) => {
              ListItem() {
                this.ContactRow(item);
              };
            }, (item: ContactInfo) => `star_${item.id}_${item.starred}`);

            ListItem() {
              this.SectionTitle('全部联系人');
            }
          }

          ForEach(this.getContactResults(), (item: ContactInfo) => {
            ListItem() {
              this.ContactRow(item);
            };
          }, (item: ContactInfo) => `all_${item.id}_${item.starred}`);

          if (this.getContactResults().length === 0) {
            ListItem() {
              Column() {
                Text('未找到联系人')
                  .fontSize(16)
                  .fontColor('#999999');
              }
              .width('100%')
              .height(180)
              .justifyContent(FlexAlign.Center);
            };
          }
        }
        .divider({ strokeWidth: 1, color: '#EEEEEE' })
        .layoutWeight(1)
        .backgroundColor(Color.White);
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#F5F7FA');
    }
    .hideTitleBar(true)
  }
}
