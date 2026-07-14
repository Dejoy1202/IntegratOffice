/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0
 */

import { EmailSendNavHeader } from '../components/EmailSendNavHeader';
import {
  MAIL_ALLOWED_ATTACHMENT_SUFFIXES,
  MailAttachment,
  MailAttachmentValidator,
  MailStore
} from '../common/MailStore';
import picker from '@ohos.file.picker';
import fs from '@ohos.file.fs';

export class ComposeMailParam {
  receiver: string = '';
  cc: string = '';
  subject: string = '';
  content: string = '';

  constructor(receiver: string = '', cc: string = '', subject: string = '', content: string = '') {
    this.receiver = receiver;
    this.cc = cc;
    this.subject = subject;
    this.content = content;
  }
}

@Component
export struct EmailPage {
  @Consume('pageInfos') pageInfos: NavPathStack;

  @State receiver: string = '';
  @State cc: string = '';
  @State subject: string = '';
  @State content: string = '';
  @State attachments: MailAttachment[] = [];

  private readonly maxAttachmentCount: number = 5;

  private showToast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({
        message: message,
        duration: 1500
      });
    } catch (error) {
    }
  }

  private getFileNameFromUri(uri: string): string {
    let value: string = uri;
    const queryIndex: number = value.indexOf('?');
    if (queryIndex >= 0) {
      value = value.substring(0, queryIndex);
    }
    const slashIndex: number = value.lastIndexOf('/');
    if (slashIndex >= 0 && slashIndex < value.length - 1) {
      value = value.substring(slashIndex + 1);
    }
    try {
      value = decodeURIComponent(value);
    } catch (error) {
    }
    value = value.split('\\').join('_').split('/').join('_').split(':').join('_');
    if (value.trim() === '') {
      return `附件${Date.now()}`;
    }
    return value;
  }

  private getSuffix(fileName: string): string {
    return MailAttachmentValidator.getSuffix(fileName);
  }

  private isSupportedSuffix(suffix: string): boolean {
    return MAIL_ALLOWED_ATTACHMENT_SUFFIXES.indexOf(suffix) >= 0;
  }

  private getMimeType(suffix: string): string {
    if (suffix === '.pdf') {
      return 'application/pdf';
    }
    if (suffix === '.doc') {
      return 'application/msword';
    }
    if (suffix === '.docx') {
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    }
    if (suffix === '.xls') {
      return 'application/vnd.ms-excel';
    }
    if (suffix === '.xlsx') {
      return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    }
    if (suffix === '.ppt') {
      return 'application/vnd.ms-powerpoint';
    }
    if (suffix === '.pptx') {
      return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
    }
    if (suffix === '.md') {
      return 'text/markdown';
    }
    return 'text/plain';
  }

  private getFileDescription(suffix: string): string {
    if (suffix === '.pdf') {
      return 'PDF 文档';
    }
    if (suffix === '.doc' || suffix === '.docx') {
      return 'Word 文档';
    }
    if (suffix === '.xls' || suffix === '.xlsx') {
      return 'Excel 表格';
    }
    if (suffix === '.ppt' || suffix === '.pptx') {
      return 'PPT 演示文稿';
    }
    if (suffix === '.md') {
      return 'Markdown 文档';
    }
    return '文本文件';
  }

  private formatFileSize(size: number): string {
    if (size >= 1024 * 1024) {
      return `${(size / 1024 / 1024).toFixed(1)} MB`;
    }
    if (size >= 1024) {
      return `${Math.ceil(size / 1024)} KB`;
    }
    return `${size} B`;
  }

  private getTotalAttachmentSize(): number {
    let total: number = 0;
    for (let i = 0; i < this.attachments.length; i++) {
      total += this.attachments[i].byteSize;
    }
    return total;
  }

  private readFileSize(uri: string): number {
    try {
      return fs.statSync(uri).size;
    } catch (error) {
      return 0;
    }
  }

  private buildAttachment(uri: string, index: number): MailAttachment | undefined {
    const fileName: string = this.getFileNameFromUri(uri);
    const suffix: string = this.getSuffix(fileName);
    if (!this.isSupportedSuffix(suffix)) {
      this.showToast(`${fileName} 类型不支持`);
      return undefined;
    }

    const size: number = this.readFileSize(uri);
    if (size <= 0) {
      this.showToast(`${fileName} 文件为空或无法读取`);
      return undefined;
    }
    if (!MailAttachmentValidator.isSingleSizeValid(size)) {
      this.showToast(`${fileName} 超过 20MB`);
      return undefined;
    }
    if (!MailAttachmentValidator.isTotalSizeValid(this.getTotalAttachmentSize(), size)) {
      this.showToast('附件总大小不能超过 50MB');
      return undefined;
    }

    return new MailAttachment(
      Date.now() + index,
      'document',
      fileName,
      this.getFileDescription(suffix),
      this.formatFileSize(size),
      suffix === '.pdf' ? 'app.media.ic_PDF' : 'app.media.ic_file',
      '',
      this.getMimeType(suffix),
      '',
      uri,
      size,
      new Date().toISOString()
    );
  }

  private addPickedUris(uris: string[]): void {
    const nextAttachments: MailAttachment[] = this.attachments.slice();
    for (let i = 0; i < uris.length; i++) {
      if (nextAttachments.length >= this.maxAttachmentCount) {
        this.showToast(`最多只能添加 ${this.maxAttachmentCount} 个附件`);
        break;
      }
      const attachment: MailAttachment | undefined = this.buildAttachment(uris[i], i);
      if (attachment) {
        nextAttachments.push(attachment);
      }
    }
    this.attachments = nextAttachments;
  }

  private pickAttachments(): void {
    const remainCount: number = this.maxAttachmentCount - this.attachments.length;
    if (remainCount <= 0) {
      this.showToast(`最多只能添加 ${this.maxAttachmentCount} 个附件`);
      return;
    }

    const options: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
    options.fileSuffixFilters = MAIL_ALLOWED_ATTACHMENT_SUFFIXES;
    options.maxSelectNumber = remainCount;
    const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker();
    documentPicker.select(options).then((uris: string[]) => {
      if (uris.length === 0) {
        return;
      }
      this.addPickedUris(uris);
    }).catch(() => {
      this.showToast('未选择附件');
    });
  }

  private removeAttachment(id: number): void {
    const nextAttachments: MailAttachment[] = [];
    for (let i = 0; i < this.attachments.length; i++) {
      if (this.attachments[i].id !== id) {
        nextAttachments.push(this.attachments[i]);
      }
    }
    this.attachments = nextAttachments;
  }

  private handleSend(): void {
    if (this.receiver.trim() === '' || this.subject.trim() === '' || this.content.trim() === '') {
      this.showToast('收件人、主题、正文不能为空');
      return;
    }

    MailStore.sendMail('我', this.receiver, this.cc, this.subject, this.content, this.attachments);
    this.showToast(this.attachments.length > 0 ? '已发送，附件已随邮件保存' : '发送成功');

    try {
      this.pageInfos.pop();
    } catch (error) {
    }
  }

  @Builder
  inputRow(title: string, textValue: string, placeholderValue: string, changeAction: (value: string) => void) {
    Column() {
      Row() {
        Text(title)
          .width(60)
          .fontSize(15);

        TextInput({ text: textValue, placeholder: placeholderValue })
          .layoutWeight(1)
          .backgroundColor(Color.White)
          .fontSize(15)
          .onChange((value: string) => {
            changeAction(value);
          });
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 10, bottom: 10 })
      .backgroundColor(Color.White);

      Divider();
    }
  }

  @Builder
  private attachmentPanel(): void {
    Column() {
      Row() {
        Text('附件')
          .fontSize(15)
          .fontWeight(FontWeight.Medium);

        Text(`${this.attachments.length}/${this.maxAttachmentCount}`)
          .fontSize(12)
          .fontColor('#8A8F99')
          .margin({ left: 8 });

        Blank()
          .layoutWeight(1);

        Text('上传附件')
          .fontSize(13)
          .fontColor('#0A59F7')
          .backgroundColor('#E8F1FF')
          .borderRadius(14)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .onClick(() => {
            this.pickAttachments();
          });
      }
      .width('100%')
      .margin({ bottom: this.attachments.length > 0 ? 10 : 0 });

      if (this.attachments.length > 0) {
        ForEach(this.attachments, (item: MailAttachment) => {
          Row() {
            Image($r(item.resourceName))
              .width(34)
              .height(34)
              .objectFit(ImageFit.Contain)
              .margin({ right: 10 });

            Column() {
              Text(item.name)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%');

              Text(`${item.description} · ${item.fileSize}`)
                .fontSize(12)
                .fontColor('#8A8F99')
                .margin({ top: 3 })
                .width('100%');
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start);

            Text('删除')
              .fontSize(12)
              .fontColor('#E84026')
              .padding({ left: 10, right: 2, top: 6, bottom: 6 })
              .onClick(() => {
                this.removeAttachment(item.id);
              });
          }
          .width('100%')
          .padding({ top: 8, bottom: 8 })
          .border({ width: { bottom: 1 }, color: '#F0F1F3' });
        }, (item: MailAttachment) => `${item.id}`);
      }
    }
    .width('100%')
    .backgroundColor(Color.White)
    .padding({ left: 12, right: 12, top: 12, bottom: 12 });
  }

  build() {
    NavDestination() {
      Column() {
        EmailSendNavHeader({
          onSend: (): void => {
            this.handleSend();
          }
        });

        this.inputRow('收件人:', this.receiver, '输入收件人', (value: string): void => {
          this.receiver = value;
        });

        this.inputRow('抄送:', this.cc, '输入抄送', (value: string): void => {
          this.cc = value;
        });

        this.inputRow('主题:', this.subject, '输入主题', (value: string): void => {
          this.subject = value;
        });

        Column() {
          TextArea({ text: this.content, placeholder: '输入正文' })
            .placeholderFont({ size: '16fp' })
            .fontColor('#182431')
            .placeholderColor(Color.Gray)
            .fontSize('16fp')
            .backgroundColor(Color.White)
            .borderRadius(0)
            .height('100%')
            .onChange((value: string) => {
              this.content = value;
            });
        }
        .layoutWeight(1)
        .width('100%')
        .backgroundColor(Color.White)
        .padding({ left: 12, right: 12, top: 12, bottom: 12 });

        this.attachmentPanel();
      }
      .height('100%')
      .backgroundColor('#EDEFF3');
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      try {
        let param = ctx?.pathInfo?.param as ComposeMailParam;
        if (param) {
          this.receiver = param.receiver;
          this.cc = param.cc;
          this.subject = param.subject;
          this.content = param.content;
        }
      } catch (error) {
      }
    });
  }
}
