/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 */

import { ItemInfo } from '../mainPage/EmailDetail';

@CustomDialog
export struct BottomDialog {
  controller?: CustomDialogController;
  onAction?: (index: number) => void;
  onCancel?: () => void;

  itemList: ItemInfo[] = [
    { image: 'Inbox/1.png', title: '旗标' },
    { image: 'Inbox/0.png', title: '标记为未读' },
    { image: 'detail/2.png', title: '移动到' },
    { image: 'detail/3.png', title: '语音会议' },
    { image: 'detail/5.png', title: '设置免打扰' },
    { image: 'detail/7.png', title: '分享正文' },
  ];

  build() {
    Column() {
      Grid() {
        ForEach(this.itemList, (item: ItemInfo, index: number) => {
          GridItem() {
            Column() {
              Column() {
                Image($rawfile(item.image))
                  .width(30)
                  .height(30);
              }
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
              .width(50)
              .height(50)
              .backgroundColor(Color.White)
              .borderRadius(25)
              .margin({ top: 10, bottom: 5 })
              .onClick(() => {
                if (this.onAction) {
                  this.onAction(index);
                }
              });

              Text(item.title)
                .margin({ bottom: 10 })
                .fontSize(13);
            }
          }
        }, (item: ItemInfo) => item.title);
      }
      .columnsTemplate('1fr 1fr 1fr 1fr')
      .width('100%')
      .height(185)
      .backgroundColor('#ececec');

      Column() {
        Text('取消')
          .textAlign(TextAlign.Center)
          .backgroundColor(Color.White)
          .width('100%')
          .height(50);

        Row()
          .backgroundColor(Color.White)
          .width('100%')
          .height(AppStorage.get('bottomHeight'))
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM]);
      }
      .onClick(() => {
        if (this.onCancel) {
          this.onCancel();
        }
      });
    }
    .width('100%')
    .height(225)
    .transition(
      TransitionEffect.asymmetric(
        TransitionEffect.translate({ y: 40 }).animation({ duration: 500, curve: Curve.Sharp }),
        TransitionEffect.IDENTITY
      )
    );
  }
}
