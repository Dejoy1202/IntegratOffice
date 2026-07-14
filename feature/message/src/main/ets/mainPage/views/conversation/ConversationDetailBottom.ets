/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 */

import { HomeConstants } from '../../../constants/HomeConstants';
import { StandardIcon } from '../image/StandardIcon';

@Component
export struct ConversationDetailBottom {
  @State inputValue: string = '';
  onSendMessage?: (content: string) => void;

  sendCurrentMessage(): void {
    const content = this.inputValue.trim();
    if (content.length === 0) {
      this.getUIContext().getPromptAction().showToast({
        message: '请输入消息内容',
        duration: 1000
      });
      return;
    }
    if (this.onSendMessage) {
      this.onSendMessage(content);
    }
    this.inputValue = '';
  }

  build() {
    Flex({ alignItems: ItemAlign.Center }) {
      Column() {
        StandardIcon({ icon: $r('app.media.ic_public_emoji') });
      }
      .flexBasis(HomeConstants.FLEX_BASIS_AUTO)
      .padding({
        right: '12vp',
        left: '16vp'
      });

      TextArea({ text: this.inputValue, placeholder: '输入消息' })
        .placeholderColor('#99000000')
        .caretColor('#007DFF')
        .backgroundColor(Color.White)
        .borderRadius(20)
        .height('40vp')
        .layoutWeight(1)
        .padding({ left: '12vp', right: '12vp' })
        .onChange((value: string) => {
          this.inputValue = value;
        });

      if (this.inputValue.trim().length > 0) {
        Text('发送')
          .fontSize(14)
          .fontColor(Color.White)
          .textAlign(TextAlign.Center)
          .backgroundColor('#0A59F7')
          .borderRadius(16)
          .width('56vp')
          .height('32vp')
          .margin({ left: '10vp', right: '12vp' })
          .onClick(() => {
            this.sendCurrentMessage();
          });
      } else {
        Column() {
          StandardIcon({ icon: $r('app.media.ic_public_add_norm') });
        }
        .padding({
          right: '16vp',
          left: '12vp'
        });
      }
    }
    .width('100%')
    .height('56vp')
    .backgroundColor('#F6F6F6');
  }
}
