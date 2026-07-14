/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0
 */

let navHeight: number = 44;

@Component
export struct EmailSendNavHeader {
  @Consume pageInfos: NavPathStack;
  onSend: () => void = (): void => {};

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Row() {
      }
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
      .width('100%')
      .height(AppStorage.get('statusHeight') as number)
      .backgroundColor(Color.Black);

      Row() {
        Row() {
          Text('取消')
            .fontColor(Color.White)
            .width(50)
            .height(30)
            .textAlign(TextAlign.Center);
        }
        .height(navHeight)
        .width(50)
        .onClick(() => {
          try {
            this.pageInfos.pop();
          } catch (e) {
          }
        });

        Text('写邮件')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .height(navHeight)
          .fontColor(Color.White);

        Row() {
          Text('发送')
            .fontColor('#4da3ff')
            .width(50)
            .height(30)
            .textAlign(TextAlign.Center);
        }
        .height(navHeight)
        .width(50)
        .onClick(() => {
          try {
            this.onSend();
          } catch (e) {
          }
        });
      }
      .backgroundColor(Color.Black)
      .justifyContent(FlexAlign.Start)
      .alignItems(VerticalAlign.Center)
      .width('100%')
      .height(navHeight);
    }
  }
}