/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 */

let navHeight: number = 44;
let imageWidth: number = 40;

export interface EmailDetailHeaderOptions {
  title: string;
  pageInfos: NavPathStack;
  onAssistantClick: () => void;
  onPrevClick: () => void;
  onNextClick: () => void;
}

@Builder
export function EmailDetailNavHeader(options: EmailDetailHeaderOptions) {
  Stack({ alignContent: Alignment.Top }) {
    Row() {
    }
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
    .width('100%')
    .height(AppStorage.get('statusHeight'))
    .backgroundColor(Color.Black);

    Row() {
      Row() {
        Image($r('app.media.back'))
          .width(30)
          .height(30)
          .margin({ left: 10 })
          .objectFit(ImageFit.None);
      }
      .height(navHeight)
      .width(imageWidth)
      .onClick(() => {
        options.pageInfos.pop();
      });

      Row() {
        Image($r('app.media.help'))
          .width(30)
          .height(30)
          .margin({ left: 10 })
          .objectFit(ImageFit.None);
      }
      .height(navHeight)
      .width(imageWidth)
      .onClick(() => {
        options.onAssistantClick();
      });

      Text(options.title)
        .fontSize(18)
        .fontWeight(FontWeight.Medium)
        .maxLines(2)
        .wordBreak(WordBreak.BREAK_ALL)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
        .height(navHeight)
        .fontColor(Color.White);

      Row() {
        Image($r('app.media.up'))
          .width(30)
          .height(30)
          .margin({ right: 10 })
          .objectFit(ImageFit.None);
      }
      .justifyContent(FlexAlign.End)
      .height(navHeight)
      .width(imageWidth)
      .onClick(() => {
        options.onPrevClick();
      });

      Row() {
        Image($r('app.media.down'))
          .width(30)
          .height(30)
          .margin({ right: 10 })
          .objectFit(ImageFit.None);
      }
      .justifyContent(FlexAlign.End)
      .height(navHeight)
      .width(imageWidth)
      .onClick(() => {
        options.onNextClick();
      });
    }
    .backgroundColor(Color.Black)
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Center)
    .width('100%')
    .height(navHeight);
  }
}
