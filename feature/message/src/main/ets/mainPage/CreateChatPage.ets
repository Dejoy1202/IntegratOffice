/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 */

import { createConversation } from '../viewModel/ConversationViewModel';

interface ContactInfo {
  name: string;
  department: string;
  avatar: Resource;
}

const contactList: ContactInfo[] = [
  { name: 'Lily', department: '产品部', avatar: $r('app.media.Lily') },
  { name: 'Tom', department: '行政部', avatar: $r('app.media.Tom') },
  { name: 'Joye', department: '研发部', avatar: $r('app.media.Joye') },
  { name: 'Angela', department: '市场部', avatar: $r('app.media.Angela') },
  { name: 'Kate', department: '财务部', avatar: $r('app.media.Kate') }
];

@Component
export struct CreateChatPage {
  @Consume('pageInfos') pageInfos: NavPathStack;
  @State selectedNames: string[] = [];
  @State keyword: string = '';

  isSelected(name: string): boolean {
    return this.selectedNames.indexOf(name) >= 0;
  }

  toggleSelected(name: string): void {
    const index = this.selectedNames.indexOf(name);
    if (index >= 0) {
      this.selectedNames.splice(index, 1);
    } else {
      this.selectedNames.push(name);
    }
    this.selectedNames = this.selectedNames.slice();
  }

  finishCreateChat(): void {
    if (this.selectedNames.length === 0) {
      this.getUIContext().getPromptAction().showToast({
        message: '请选择联系人',
        duration: 1000
      });
      return;
    }
    const conversation = createConversation(this.selectedNames);
    this.pageInfos.pop();
    this.pageInfos.pushPathByName('ConversationDetail', conversation.name);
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

      Flex({ direction: FlexDirection.Row, justifyContent: FlexAlign.SpaceAround, alignItems: ItemAlign.Center }) {
        Text('取消')
          .fontSize(14)
          .fontWeight(500)
          .fontColor(Color.White)
          .onClick(() => {
            this.pageInfos.pop();
          });

        Text(this.selectedNames.length > 1 ? '创建群聊' : '选择联系人')
          .fontSize(16)
          .fontWeight(500)
          .width('70%')
          .textAlign(TextAlign.Center)
          .fontColor(Color.White);

        Text('完成')
          .fontSize(14)
          .fontWeight(500)
          .fontColor(this.selectedNames.length > 0 ? Color.White : '#80FFFFFF')
          .onClick(() => {
            this.finishCreateChat();
          });
      }
      .width('100%')
      .height(44)
      .backgroundColor(Color.Black);
    };
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        Column() {
          this.HeaderBuilder();

          Stack({ alignContent: Alignment.Start }) {
            TextInput({ text: this.keyword, placeholder: '搜索联系人' })
              .placeholderFont({
                size: '14vp',
                weight: FontWeight.Normal
              })
              .borderRadius(0)
              .placeholderColor('#99000000')
              .height('56vp')
              .fontSize('16fp')
              .padding({
                left: '48vp',
                right: '12vp'
              })
              .width('100%')
              .backgroundColor(Color.White)
              .caretColor('#007DFF')
              .onChange((value: string) => {
                this.keyword = value;
              });

            Image($r('app.media.mi_people'))
              .width('24vp')
              .height('24vp')
              .margin({ left: '12vp' });
          };

          if (this.selectedNames.length > 0) {
            Text(`已选择：${this.selectedNames.join('、')}`)
              .fontSize(13)
              .fontColor('#666666')
              .padding({ left: 16, right: 16, top: 8, bottom: 8 })
              .width('100%')
              .backgroundColor('#F7F8FA');
          }

          List() {
            ForEach(contactList.filter((item: ContactInfo) => {
              return this.keyword.trim().length === 0 || item.name.toLowerCase().indexOf(this.keyword.toLowerCase()) >= 0;
            }), (item: ContactInfo) => {
              ListItem() {
                Row() {
                  Image(item.avatar)
                    .width('40vp')
                    .height('40vp')
                    .margin({ left: '16vp', right: '12vp' });

                  Column() {
                    Text(item.name)
                      .fontSize(16)
                      .fontWeight(500);
                    Text(item.department)
                      .fontSize(12)
                      .fontColor('#99000000')
                      .margin({ top: 4 });
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1);

                  Toggle({ type: ToggleType.Checkbox, isOn: this.isSelected(item.name) })
                    .margin({ right: '16vp' })
                    .onChange(() => {
                      this.toggleSelected(item.name);
                    });
                }
                .width('100%')
                .height('64vp')
                .backgroundColor(Color.White);
              };
            }, (item: ContactInfo) => item.name);
          }
          .width('100%')
          .layoutWeight(1);
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#ffeaeef3');
      };
    }
    .hideTitleBar(true);
  }
}
