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

import ConversationDetailItem from './views/conversation/ConversationDetailItem';
import { ConversationDetailBottom } from './views/conversation/ConversationDetailBottom';
import { ConversationDetailTopSearch } from './views/conversation/ConversationDetailTopSearch';
import { KeyboardAvoidMode } from '@ohos.arkui.UIContext';
import { window } from '@kit.ArkUI';
import {
  clearConversationUnread,
  ConversationMessage,
  ensureConversation,
  getConversationMessages,
  sendConversationMessage
} from '../viewModel/ConversationViewModel';

@Component
export struct ConversationDetail {
  currentConversationUserName: string = '';
  @State currentFeatureIndex: number = 1;
  @State messageList: ConversationMessage[] = [];
  @Consume('pageInfos') pageInfos: NavPathStack;

  aboutToAppear(): void {
    let windowStage = AppStorage.get('windowStage') as window.WindowStage;
    windowStage.getMainWindowSync().getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
  }

  reloadMessages(): void {
    clearConversationUnread(this.currentConversationUserName);
    this.messageList = getConversationMessages(this.currentConversationUserName).slice();
  }

  sendMessage(content: string): void {
    const trimContent = content.trim();
    if (trimContent.length === 0) {
      this.getUIContext().getPromptAction().showToast({
        message: '请输入消息内容',
        duration: 1000
      });
      return;
    }
    sendConversationMessage(this.currentConversationUserName, trimContent);
    this.reloadMessages();
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        //状态栏颜色
        Row() {
        }
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
        .width('100%')
        .height((AppStorage.get('statusHeight')))
        .backgroundColor(Color.Black);

        Flex({ direction: FlexDirection.Column }) {
          ConversationDetailTopSearch({ currentConversationUserName: this.currentConversationUserName })
            .height(44);

          Scroll() {
            Column() {
              ForEach(this.messageList, (item: ConversationMessage) => {
                ConversationDetailItem({
                  receivedName: this.currentConversationUserName,
                  isReceived: item.isReceived,
                  content: item.content,
                  isDocumentMsg: item.type === 'document',
                  currentFeatureIndex: $currentFeatureIndex
                });
              }, (item: ConversationMessage) => item.id);
            }
            .padding({ top: '12vp', bottom: '12vp' });
          }
          .layoutWeight(1);

          ConversationDetailBottom({
            onSendMessage: (content: string): void => this.sendMessage(content)
          });
        }
        .height('100%')
        .width('100%')
        .backgroundColor('#F6F6F6');
      };
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      try {
        this.currentConversationUserName = (ctx?.pathInfo?.param as string);
        ensureConversation(this.currentConversationUserName);
        this.reloadMessages();
      } catch (e) {
      }
    });
  }
}
