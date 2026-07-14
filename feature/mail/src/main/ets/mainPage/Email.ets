/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0
 */

import { MailFolder, MailItem, MailStore } from '../common/MailStore';

export class EmailDetailParam {
  id: number = 0;

  constructor(id_: number) {
    this.id = id_;
  }
}

export class EmailPageParam {
  constructor() {
  }
}

type MailFilterMode = 'all' | 'unread' | 'flagged';

@Component
export struct Email {
  @Consume('pageInfos') pageInfos: NavPathStack;
  @State currentFolder: MailFolder = 'inbox';
  @State keyword: string = '';
  @State filterMode: MailFilterMode = 'all';
  @StorageLink('mailRefreshVersion') mailRefreshVersion: number = 0;

  private getBaseList(): MailItem[] {
    const _: number = this.mailRefreshVersion;
    return MailStore.getList(this.currentFolder);
  }

  private getCurrentList(): MailItem[] {
    const baseList: MailItem[] = this.getBaseList();
    const result: MailItem[] = [];
    const keyword: string = this.keyword.trim().toLowerCase();

    for (let i = 0; i < baseList.length; i++) {
      const item: MailItem = baseList[i];
      if (this.filterMode === 'unread' && item.isRead) {
        continue;
      }
      if (this.filterMode === 'flagged' && !item.isFlagged) {
        continue;
      }
      if (keyword !== '') {
        const text: string = `${item.subject} ${item.sender} ${item.content}`.toLowerCase();
        if (text.indexOf(keyword) < 0) {
          continue;
        }
      }
      result.push(item);
    }
    return result;
  }

  private switchFolder(folder: MailFolder): void {
    this.currentFolder = folder;
    this.filterMode = 'all';
    this.keyword = '';
  }

  private getFolderTitle(folder: MailFolder): string {
    const _: number = this.mailRefreshVersion;
    if (folder === 'inbox') {
      return `收件箱 ${MailStore.getFolderCount('inbox')}`;
    }
    if (folder === 'sent') {
      return `已发送 ${MailStore.getFolderCount('sent')}`;
    }
    return `垃圾箱 ${MailStore.getFolderCount('trash')}`;
  }

  private getFilterCount(mode: MailFilterMode): number {
    const _: number = this.mailRefreshVersion;
    if (mode === 'all') {
      return MailStore.getFolderCount(this.currentFolder);
    }
    if (mode === 'unread') {
      return MailStore.getUnreadCount(this.currentFolder);
    }
    return MailStore.getFlaggedCount(this.currentFolder);
  }

  private getEmptyText(): string {
    if (this.keyword.trim() !== '') {
      return `没有匹配“${this.keyword}”的邮件`;
    }
    if (this.filterMode === 'unread') {
      return '当前筛选下暂无未读邮件';
    }
    if (this.filterMode === 'flagged') {
      return '当前筛选下暂无旗标邮件';
    }
    return '当前文件夹暂无邮件';
  }

  @Builder
  private FolderButton(folder: MailFolder): void {
    Text(this.getFolderTitle(folder))
      .fontSize(14)
      .fontColor(this.currentFolder === folder ? Color.White : '#666666')
      .backgroundColor(this.currentFolder === folder ? '#1296db' : '#f3f3f3')
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .borderRadius(16)
      .margin({ right: 10 })
      .onClick(() => {
        this.switchFolder(folder);
      });
  }

  @Builder
  private FilterChip(title: string, mode: MailFilterMode): void {
    Text(`${title} ${this.getFilterCount(mode)}`)
      .fontSize(13)
      .fontColor(this.filterMode === mode ? '#0A59F7' : '#666666')
      .backgroundColor(this.filterMode === mode ? '#E8F1FF' : '#F5F5F5')
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .borderRadius(14)
      .margin({ right: 8 })
      .onClick(() => {
        this.filterMode = mode;
      });
  }

  @Builder
  private SearchBar(): void {
    Stack({ alignContent: Alignment.Start }) {
      TextInput({ text: this.keyword, placeholder: '搜索主题、发件人、正文' })
        .height(42)
        .width('100%')
        .backgroundColor('#F3F5F7')
        .borderRadius(20)
        .padding({ left: 38, right: 14 })
        .fontColor('#182431')
        .fontSize(15)
        .placeholderColor('#999999')
        .caretColor('#0A59F7')
        .onChange((value: string) => {
          this.keyword = value;
        });

      Image($r('app.media.search'))
        .width(18)
        .height(18)
        .margin({ left: 14 })
        .hitTestBehavior(HitTestMode.None);
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 4, bottom: 8 });
  }

  @Builder
  private MailItemView(item: MailItem): void {
    Column() {
      Row() {
        Circle()
          .width(10)
          .height(10)
          .fill(item.isRead ? '#ffffff' : '#1296db')
          .stroke('#1296db')
          .strokeWidth(1)
          .margin({ right: 8, top: 6 });

        Column() {
          Row() {
            Text(item.subject)
              .fontSize(17)
              .fontWeight(item.isRead ? FontWeight.Normal : FontWeight.Medium)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1);

            if (item.isFlagged) {
              Text('旗标')
                .fontSize(11)
                .fontColor('#d97706')
                .backgroundColor('#fff7ed')
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .borderRadius(4)
                .margin({ left: 8 });
            }
          }
          .width('100%');

          Text(item.sender)
            .fontSize(13)
            .fontColor('#666666')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: 4 });
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1);

        Column() {
          Text(item.time)
            .fontSize(12)
            .fontColor('#999999');

          if (item.isRecipient) {
            Text('主送')
              .fontSize(11)
              .fontColor('#888888')
              .backgroundColor('#efefef')
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius(4)
              .margin({ top: 6 });
          }
        }
        .alignItems(HorizontalAlign.End);
      }
      .width('100%')
      .alignItems(VerticalAlign.Top);

      Text(item.content)
        .fontSize(14)
        .fontColor('#999999')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .margin({ top: 8 });

      Divider()
        .color('#e9e9e9')
        .height(1)
        .margin({ top: 12 });
    }
    .width('100%')
    .padding({ top: 12, bottom: 12 });
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          this.FolderButton('inbox');
          this.FolderButton('sent');
          this.FolderButton('trash');

          Blank()
            .layoutWeight(1);

          Text('写邮件')
            .fontSize(14)
            .fontColor(Color.White)
            .backgroundColor('#1296db')
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .borderRadius(16)
            .onClick(() => {
              this.pageInfos.pushPathByName('EmailPage', new EmailPageParam());
            });
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 8 });

        this.SearchBar();

        Row() {
          this.FilterChip('全部', 'all');
          this.FilterChip('未读', 'unread');
          this.FilterChip('旗标', 'flagged');
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 8 });

        if (this.getCurrentList().length === 0) {
          Column() {
            Text(this.getEmptyText())
              .fontSize(16)
              .fontColor('#999999')
              .margin({ top: 80 });
          }
          .width('100%')
          .layoutWeight(1);
        } else {
          List() {
            ForEach(this.getCurrentList(), (item: MailItem) => {
              ListItem() {
                this.MailItemView(item);
              }
              .onClick(() => {
                MailStore.markAsRead(item.id);
                this.pageInfos.pushPathByName('EmailDetail', new EmailDetailParam(item.id));
              });
            }, (item: MailItem) => `${item.id}-${item.isRead}-${item.isFlagged}-${item.folder}`);
          }
          .width('100%')
          .layoutWeight(1)
          .divider({ strokeWidth: 0 })
          .padding({ left: 16, right: 16 });
        }
      }
      .backgroundColor(Color.White)
      .width('100%')
      .height('100%');
    }
    .hideTitleBar(true);
  }
}
