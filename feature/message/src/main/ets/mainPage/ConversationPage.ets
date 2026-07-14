/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import {
  clearConversationUnread,
  ConversationDataInterface,
  deleteConversation,
  getConversationListData
} from '../viewModel/ConversationViewModel';
import { ConversationItem } from './views/conversation/ConversationItem';

@Component
export struct ConversationPage {
  @StorageLink('conversationRefreshVersion') conversationRefreshVersion: number = 0;
  @State private currentIndex: number = -1;
  @State private keyword: string = '';
  currentConversationUserName: string = '';
  @Consume('pageInfos') pageInfos: NavPathStack;

  private getConversationList(): ConversationDataInterface[] {
    const _: number = this.conversationRefreshVersion;
    const sourceList: ConversationDataInterface[] = getConversationListData().slice();
    const normalizedKeyword: string = this.keyword.trim().toLowerCase();
    if (normalizedKeyword === '') {
      return sourceList;
    }

    const result: ConversationDataInterface[] = [];
    for (let i = 0; i < sourceList.length; i++) {
      const item: ConversationDataInterface = sourceList[i];
      const content: string = `${item.name} ${item.msg}`.toLowerCase();
      if (content.indexOf(normalizedKeyword) >= 0) {
        result.push(item);
      }
    }
    return result;
  }

  private openConversation(item: ConversationDataInterface, index: number): void {
    this.currentConversationUserName = item.name;
    this.currentIndex = index;
    clearConversationUnread(item.name);
    this.pageInfos.pushPathByName('ConversationDetail', this.currentConversationUserName);
  }

  private removeConversation(item: ConversationDataInterface): void {
    deleteConversation(item.name);
    this.currentIndex = -1;
    try {
      this.getUIContext().getPromptAction().showToast({
        message: '会话已删除',
        duration: 1200
      });
    } catch (error) {
    }
  }

  private getSearchEmptyText(): string {
    return this.keyword.trim() === '' ? '暂无会话' : `没有匹配“${this.keyword}”的会话`;
  }

  @Builder
  private SearchBar(): void {
    Stack({ alignContent: Alignment.Start }) {
      TextInput({ text: this.keyword, placeholder: '搜索会话、消息内容' })
        .height(44)
        .width('100%')
        .margin({ left: 8, right: 8 })
        .backgroundColor('#F3F5F7')
        .borderRadius(22)
        .padding({ left: 40, right: 14 })
        .fontColor('#182431')
        .fontSize(16)
        .placeholderColor('#999999')
        .caretColor('#0A59F7')
        .onChange((value: string) => {
          this.keyword = value;
        });

      Image($r('app.media.search'))
        .width(18)
        .height(18)
        .margin({ left: 22 })
        .hitTestBehavior(HitTestMode.None);
    }
    .padding({ left: 10, right: 10, bottom: 10 })
    .width('100%')
    .backgroundColor(Color.White);
  }

  @Builder
  private DeleteAction(item: ConversationDataInterface): void {
    Row() {
      Text('删除')
        .fontSize(15)
        .fontColor(Color.White)
        .fontWeight(FontWeight.Medium);
    }
    .width(76)
    .height('100%')
    .backgroundColor('#E84026')
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      this.removeConversation(item);
    });
  }

  @Builder
  private ConversationListItem(item: ConversationDataInterface, index: number): void {
    ConversationItem(item)
      .onClick(() => {
        this.openConversation(item, index);
      })
      .backgroundColor(this.currentIndex === index ? '#33D8D8D8' : Color.White);
  }

  build() {
    NavDestination() {
      Flex({ direction: FlexDirection.Column }) {
        this.SearchBar();

        if (this.getConversationList().length === 0) {
          Column() {
            Text(this.getSearchEmptyText())
              .fontSize(16)
              .fontColor('#999999')
              .margin({ top: 80 });
          }
          .width('100%')
          .layoutWeight(1);
        } else {
          List() {
            ForEach(this.getConversationList(), (item: ConversationDataInterface, index: number) => {
              ListItem() {
                this.ConversationListItem(item, index);
              }
              .swipeAction({ end: this.DeleteAction(item) });
            }, (item: ConversationDataInterface) => `${item.id}-${item.time}-${item.msg}-${item.unreadCount}-${item.hidden}`);
          }
          .backgroundColor(Color.White)
          .width('100%')
          .height('100%');
        }
      }
      .height('100%')
      .width('100%');
    }
    .hideTitleBar(true);
  }
}
