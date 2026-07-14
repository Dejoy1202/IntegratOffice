/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0
 */

import { hilog } from '@kit.PerformanceAnalysisKit';
import { http } from '@kit.NetworkKit';
import { AI_PARSE_SCHEDULE_URL } from '../common/AiConfig';
import BusinessConstants from '../common/BusinessConstants';
import { addCalendarInfo } from '../viewModel/CalendarInfo';

interface ScheduleParseResponse {
  success: boolean;
  result?: string;
  error?: string;
}

interface ParsedScheduleResult {
  title: string;
  date: string;
  startTime: string;
  endTime: string;
}

@Component
export struct SmartSchedulePage {
  @Consume('pageInfos') pageInfos: NavPathStack;

  private readonly tag: string = 'SmartSchedulePage';
  private readonly parseUrl: string = AI_PARSE_SCHEDULE_URL;

  @State inputText: string = '';
  @State loading: boolean = false;
  @State parseError: string = '';
  @State parsedTitle: string = '';
  @State parsedDate: string = '';
  @State parsedStartTime: string = '';
  @State parsedEndTime: string = '';
  @State statusHint: string = '输入一句自然语言，自动解析为日程';

  private showToast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({
        message: message,
        duration: 1200
      });
    } catch (error) {
      hilog.error(0x0001, this.tag, 'toast error: %{public}s', JSON.stringify(error));
    }
  }

  private hasParsedSchedule(): boolean {
    return this.parsedTitle !== '' && this.parsedDate !== '' && this.parsedStartTime !== '' && this.parsedEndTime !== '';
  }

  private clearParsedResult(): void {
    this.parseError = '';
    this.parsedTitle = '';
    this.parsedDate = '';
    this.parsedStartTime = '';
    this.parsedEndTime = '';
  }

  private extractJsonText(rawText: string): string {
    const startIndex: number = rawText.indexOf('{');
    const endIndex: number = rawText.lastIndexOf('}');
    if (startIndex >= 0 && endIndex > startIndex) {
      return rawText.substring(startIndex, endIndex + 1);
    }
    return rawText;
  }

  private applyExample(text: string): void {
    this.inputText = text;
    this.clearParsedResult();
    this.statusHint = '示例已填入，可以直接解析';
  }

  private async parseSchedule(): Promise<void> {
    const content: string = this.inputText.trim();
    if (content.length === 0) {
      this.showToast('请输入自然语言日程内容');
      return;
    }

    this.loading = true;
    this.clearParsedResult();
    this.statusHint = 'AI 正在解析，请稍候...';
    const httpRequest = http.createHttp();

    try {
      const response = await httpRequest.request(this.parseUrl, {
        method: http.RequestMethod.POST,
        header: {
          'Content-Type': 'application/json'
        },
        extraData: JSON.stringify({
          content: content
        }),
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 12000,
        readTimeout: 60000
      });

      if (response.responseCode !== 200) {
        this.parseError = `解析请求失败，状态码：${response.responseCode}`;
        this.statusHint = '解析失败，请调整描述后重试';
        return;
      }

      const serverData: ScheduleParseResponse = JSON.parse(String(response.result)) as ScheduleParseResponse;
      if (!serverData.success || !serverData.result) {
        this.parseError = serverData.error ? serverData.error : '解析失败';
        this.statusHint = '解析失败，请调整描述后重试';
        return;
      }

      const parsedText: string = this.extractJsonText(serverData.result);
      const parsedData: ParsedScheduleResult = JSON.parse(parsedText) as ParsedScheduleResult;
      this.parsedTitle = parsedData.title || '';
      this.parsedDate = parsedData.date || '';
      this.parsedStartTime = parsedData.startTime || '';
      this.parsedEndTime = parsedData.endTime || '';

      if (!this.hasParsedSchedule()) {
        this.parseError = '当前内容暂时无法生成明确日程，请补充日期或时间';
        this.statusHint = '试着补充日期、时间或会议对象';
      } else {
        this.statusHint = '已生成建议日程，可以直接保存';
      }
    } catch (error) {
      this.parseError = '调用 AI 日程解析失败，请检查 Python 服务或接口地址';
      this.statusHint = '服务不可用，请稍后重试';
    } finally {
      this.loading = false;
      httpRequest.destroy();
    }
  }

  private saveSchedule(): void {
    if (!this.hasParsedSchedule()) {
      this.showToast('请先生成可保存的日程');
      return;
    }

    addCalendarInfo(this.parsedStartTime, this.parsedEndTime, this.parsedTitle, this.parsedDate);
    this.showToast('日程已保存');
    this.pageInfos.pop();
  }

  @Builder
  private ExampleChip(text: string): void {
    Text(text)
      .fontSize(12)
      .fontColor('#0A59F7')
      .backgroundColor('#E8F1FF')
      .borderRadius(12)
      .padding({ left: 10, right: 10, top: 6, bottom: 6 })
      .margin({ right: 8, bottom: 8 })
      .onClick(() => {
        this.applyExample(text);
      });
  }

  @Builder
  private ResultRow(label: string, value: string): void {
    Row() {
      Text(label)
        .fontSize(14)
        .fontColor('#666666')
        .width(56);

      Text(value === '' ? '暂无' : value)
        .fontSize(15)
        .fontColor('#182431')
        .layoutWeight(1);
    }
    .width('100%')
    .margin({ bottom: 10 });
  }

  @Builder
  private ResultCard(): void {
    Column() {
      Text('解析结果')
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .width('100%')
        .margin({ bottom: 10 });

      this.ResultRow('标题', this.parsedTitle);
      this.ResultRow('日期', this.parsedDate);
      this.ResultRow('开始', this.parsedStartTime);
      this.ResultRow('结束', this.parsedEndTime);

      Button('保存到日程')
        .width('100%')
        .height(42)
        .margin({ top: 6 })
        .backgroundColor('#0A59F7')
        .fontColor(Color.White)
        .fontSize(15)
        .borderRadius(8)
        .onClick(() => {
          this.saveSchedule();
        });
    }
    .alignItems(HorizontalAlign.Start)
    .padding(16)
    .backgroundColor(Color.White)
    .borderRadius(10)
    .margin({ left: 12, right: 12, top: 12 });
  }

  build() {
    NavDestination() {
      Scroll() {
        Column() {
          Column() {
            Text(this.statusHint)
              .fontSize(14)
              .fontColor('#666666')
              .width('100%')
              .margin({ bottom: 10 });

            Flex({ wrap: FlexWrap.Wrap }) {
              this.ExampleChip('明天下午三点和产品部开评审会');
              this.ExampleChip('周五上午十点提醒我提交演示材料');
            }
            .width('100%')
            .margin({ bottom: 8 });

            TextArea({
              text: this.inputText,
              placeholder: '例如：明天下午三点和产品部开评审会'
            })
              .height(120)
              .width('100%')
              .fontSize(16)
              .backgroundColor('#F5F7FA')
              .borderRadius(8)
              .padding({ left: 12, right: 12, top: 12, bottom: 12 })
              .onChange((value: string) => {
                this.inputText = value;
              });

            Button(this.loading ? '解析中...' : 'AI 解析')
              .width('100%')
              .height(44)
              .margin({ top: 12 })
              .backgroundColor('#0A59F7')
              .fontColor(Color.White)
              .fontSize(15)
              .borderRadius(8)
              .enabled(!this.loading)
              .onClick(() => {
                this.parseSchedule();
              });
          }
          .padding(16)
          .backgroundColor(Color.White)
          .borderRadius(10)
          .margin({ left: 12, right: 12, top: 12 });

          if (this.parseError !== '') {
            Text(this.parseError)
              .fontSize(14)
              .fontColor('#E84026')
              .width('100%')
              .margin({ left: 12, right: 12, top: 12 });
          }

          if (this.hasParsedSchedule()) {
            this.ResultCard();
          }
        }
        .width('100%')
        .padding({ bottom: 24 });
      }
      .width(BusinessConstants.FULL_WIDTH)
      .height(BusinessConstants.FULL_HEIGHT)
      .backgroundColor('#f7f7f7');
    }
    .title('智能转日程')
    .hideTitleBar(false);
  }
}
