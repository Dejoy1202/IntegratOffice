/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 */

import BusinessConstants from '../common/BusinessConstants';
import { NavInfo } from '../common/NavInfo';
import {
  getStatusColor,
  getStatusText,
  getToDoInfoById,
  ToDoInfo,
  updateToDoStatus
} from '../viewModel/ToDoInfo';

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
  const value = AppStorage.get(MASK_KEY) as boolean;
  return typeof value === 'boolean' ? value : true;
}

function getShieldEnabled(): boolean {
  ensureSecurityDefaults();
  const value = AppStorage.get(SHIELD_KEY) as boolean;
  return typeof value === 'boolean' ? value : true;
}

function getWatermarkEnabled(): boolean {
  ensureSecurityDefaults();
  const value = AppStorage.get(WATERMARK_KEY) as boolean;
  return typeof value === 'boolean' ? value : true;
}

function maskName(value: string): string {
  if (value.length <= 1) {
    return value;
  }
  return `${value.slice(0, 1)}*${value.slice(value.length - 1)}`;
}

function maskGenericText(value: string): string {
  return value
    .replace(/1\d{10}/g, (match: string) => `${match.slice(0, 3)}****${match.slice(match.length - 4)}`)
    .replace(/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/g, (match: string) => {
      const atIndex: number = match.indexOf('@');
      return atIndex <= 1 ? match : `${match.slice(0, 1)}***${match.slice(atIndex - 1)}`;
    });
}

@Component
export struct WebPage {
  @Consume('pageInfos') pageInfos: NavPathStack;
  @State imageWH: number = 24;
  @State params: NavInfo = new NavInfo('审批详情', '');
  @State title: string = '审批详情';
  @State todoId: number = 0;
  @State todoInfo: ToDoInfo = new ToDoInfo();
  @State actionLoading: boolean = false;
  @State lastActionText: string = '';

  aboutToAppear(): void {
    ensureSecurityDefaults();
    if (getShieldEnabled()) {
      try {
        this.getUIContext().getPromptAction().showToast({
          message: '当前审批详情页已启用敏感信息保护提示',
          duration: 1200
        });
      } catch (e) {
      }
    }
  }

  private loadToDoInfo(id: number): void {
    const info = getToDoInfoById(id);
    if (info) {
      this.todoInfo = info;
    }
  }

  private handleApprove(status: string): void {
    if (this.actionLoading || this.todoInfo.status !== 'pending') {
      return;
    }
    this.actionLoading = true;
    updateToDoStatus(this.todoId, status);
    this.loadToDoInfo(this.todoId);
    this.lastActionText = status === 'approved' ? '本次审批已通过' : '本次审批已驳回';
    try {
      this.getUIContext().getPromptAction().showToast({
        message: this.lastActionText,
        duration: 900
      });
    } catch (e) {
    }
    this.actionLoading = false;
    this.pageInfos.pop();
  }

  @Builder
  NavDestinationHeaderBuilder() {
    Stack({ alignContent: Alignment.Top }) {
      Row() {
      }
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
      .width('100%')
      .height((AppStorage.get('statusHeight')))
      .backgroundColor(Color.Black);

      Row() {
        Image($r('app.media.arrow'))
          .width(this.imageWH)
          .height(this.imageWH)
          .fillColor(Color.White)
          .rotate({
            x: 0,
            y: 0,
            z: 1,
            centerX: '50%',
            centerY: '50%',
            angle: 180
          })
          .onClick(() => {
            this.pageInfos.pop();
          });
        Text(this.title)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .fontColor(Color.White);
        Blank()
          .width(this.imageWH);
      }
      .backgroundColor(Color.Black)
      .zIndex(100)
      .padding({ left: 10, right: 10 })
      .height(44)
      .width(BusinessConstants.FULL_WIDTH);
    };
  }

  @Builder
  InfoRow(label: string, value: string) {
    Row() {
      Text(label)
        .fontSize(14)
        .fontColor('#666666')
        .width(86);
      Text(value)
        .fontSize(14)
        .fontColor('#182431')
        .layoutWeight(1);
    }
    .width('100%')
    .padding({ top: 8, bottom: 8 });
  }

  private displayText(value: string): string {
    if (!getMaskEnabled()) {
      return value;
    }
    return maskGenericText(value);
  }

  private displayName(value: string): string {
    if (!getMaskEnabled()) {
      return value;
    }
    return maskName(value);
  }

  @Builder
  SectionCard(title: string) {
    Column() {
      Text(title)
        .fontSize(16)
        .fontWeight(600)
        .fontColor('#182431')
        .width('100%')
        .margin({ bottom: 8 });
      this.InfoRow('申请人', `${this.displayName(this.todoInfo.applicant)} / ${this.todoInfo.department}`);
      this.InfoRow('审批类型', this.todoInfo.type);
      this.InfoRow('申请内容', this.displayText(this.todoInfo.amount));
      this.InfoRow('提交时间', this.todoInfo.submitTime);
      this.InfoRow('审批人', this.displayName(this.todoInfo.approver));
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(14)
    .backgroundColor(Color.White)
    .borderRadius(8)
    .margin({ bottom: 10 });
  }

  @Builder
  StatusSummaryCard() {
    Column() {
      Row() {
        Text('当前状态')
          .fontSize(14)
          .fontColor('#666666')
          .layoutWeight(1);
        Text(getStatusText(this.todoInfo.status))
          .fontSize(13)
          .fontColor(getStatusColor(this.todoInfo.status))
          .backgroundColor('#F2F6FF')
          .borderRadius(4)
          .padding({ left: 8, right: 8, top: 4, bottom: 4 });
      }
      .width('100%');

      Text(
        this.todoInfo.status === 'pending'
          ? '当前审批等待处理，可以直接在本页完成同意或驳回。'
          : `${this.displayName(this.todoInfo.approver)} 已完成处理，列表页会同步展示最新结果。`
      )
        .fontSize(13)
        .fontColor('#666666')
        .lineHeight(22)
        .width('100%')
        .margin({ top: 10 });

      if (this.lastActionText.length > 0) {
        Text(this.lastActionText)
          .fontSize(12)
          .fontColor('#0A59F7')
          .margin({ top: 8 });
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(14)
    .backgroundColor(Color.White)
    .borderRadius(8)
    .margin({ bottom: 10 });
  }

  @Builder
  WatermarkBuilder() {
    if (getWatermarkEnabled()) {
      Column() {
        Text('智汇办公 审批详情')
          .fontSize(22)
          .fontColor('#22000000')
          .rotate({ z: 1, angle: -18 })
          .margin({ bottom: 120, left: -40 });
        Text('智汇办公 审批详情')
          .fontSize(22)
          .fontColor('#22000000')
          .rotate({ z: 1, angle: -18 });
        Text('智汇办公 审批详情')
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
          this.NavDestinationHeaderBuilder();

          Scroll() {
            Column() {
              Column() {
                Row() {
                  Text(this.todoInfo.title)
                    .fontSize(20)
                    .fontWeight(700)
                    .layoutWeight(1);
                  Text(getStatusText(this.todoInfo.status))
                    .fontSize(13)
                    .fontColor(getStatusColor(this.todoInfo.status))
                    .backgroundColor('#F2F6FF')
                    .borderRadius(4)
                    .padding({ left: 8, right: 8, top: 4, bottom: 4 });
                }
                .width('100%')
                .margin({ bottom: 8 });

                Text(this.displayText(this.todoInfo.detail))
                  .fontSize(14)
                  .fontColor('#666666')
                  .width('100%');
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding(14)
              .backgroundColor(Color.White)
              .borderRadius(8)
              .margin({ bottom: 10 });

              this.StatusSummaryCard();
              this.SectionCard('申请信息');

              Column() {
                Text('申请原因')
                  .fontSize(16)
                  .fontWeight(600)
                  .width('100%')
                  .margin({ bottom: 8 });
                Text(this.displayText(this.todoInfo.reason))
                  .fontSize(14)
                  .fontColor('#333333')
                  .lineHeight(22)
                  .width('100%');
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding(14)
              .backgroundColor(Color.White)
              .borderRadius(8)
              .margin({ bottom: 10 });

              Column() {
                Text('审批流程')
                  .fontSize(16)
                  .fontWeight(600)
                  .width('100%')
                  .margin({ bottom: 8 });
                this.InfoRow('提交申请', `${this.displayName(this.todoInfo.applicant)} 已提交`);
                this.InfoRow('当前节点', getStatusText(this.todoInfo.status));
                this.InfoRow(
                  '结果记录',
                  this.todoInfo.status === 'pending'
                    ? '等待审批处理'
                    : `${this.displayName(this.todoInfo.approver)} ${getStatusText(this.todoInfo.status)}`
                );
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding(14)
              .backgroundColor(Color.White)
              .borderRadius(8);

              Blank()
                .height(20);
            }
            .padding(10);
          }
          .layoutWeight(1);

          if (this.todoInfo.status === 'pending') {
            Row({ space: 12 }) {
              Text(this.actionLoading ? '处理中...' : '驳回')
                .fontSize(16)
                .fontColor('#DC2626')
                .textAlign(TextAlign.Center)
                .layoutWeight(1)
                .height(44)
                .backgroundColor(Color.White)
                .borderRadius(6)
                .border({ width: 1, color: '#DC2626' })
                .opacity(this.actionLoading ? 0.6 : 1)
                .onClick(() => {
                  this.handleApprove('rejected');
                });
              Text(this.actionLoading ? '处理中...' : '同意')
                .fontSize(16)
                .fontColor(Color.White)
                .textAlign(TextAlign.Center)
                .layoutWeight(1)
                .height(44)
                .backgroundColor('#0A59F7')
                .borderRadius(6)
                .opacity(this.actionLoading ? 0.6 : 1)
                .onClick(() => {
                  this.handleApprove('approved');
                });
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            .backgroundColor(Color.White)
            .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM]);
          }
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#F5F7FA');
      }
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      try {
        this.params = (ctx?.pathInfo?.param as NavInfo);
        this.title = this.params.title;
        this.todoId = Number(this.params.params);
        this.loadToDoInfo(this.todoId);
      } catch (e) {
      }
    });
  }
}
