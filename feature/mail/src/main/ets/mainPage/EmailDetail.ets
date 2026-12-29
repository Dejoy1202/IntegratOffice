/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0
 */

import { EmailDetailHeaderOptions, EmailDetailNavHeader } from '../components/EmailDetailNavHeader';
import { ComposeMailParam } from './EmailPage';
import { MailAttachmentPreviewParam } from './MailAttachmentPreview';
import { BottomDialog } from '../components/BottomDialog';
import { MailAiSummaryCache, MailAttachment, MailAttachmentAiSummaryCache, MailFolder, MailItem, MailStore } from '../common/MailStore';
import { common } from '@kit.AbilityKit';
import {
  AI_ATTACHMENT_SUMMARY_URL,
  AI_SUMMARY_URL,
  ensureSecurityDefaults,
  getMaskEnabled,
  getSensitiveLevel,
  getShieldEnabled,
  maskEmail,
  maskGenericText,
  maskName,
  SensitiveLevel,
  SecurityWatermark
} from '@temp/common';
import { http } from '@kit.NetworkKit';
import fs from '@ohos.file.fs';

export class EmailDetailParam {
  id: number = 0;

  constructor(id_: number) {
    this.id = id_;
  }
}

export interface ItemInfo {
  image: string;
  title: string;
}

interface AiScheduleItem {
  title: string;
  date: string;
  startTime: string;
  endTime: string;
}

interface AiServerResponse {
  success: boolean;
  masked: boolean;
  result: string;
  error?: string;
}


interface ExternalTodoPayload {
  id: number;
  title: string;
  detail: string;
}

interface ExternalCalendarPayload {
  id: number;
  title: string;
  date: string;
  startTime: string;
  endTime: string;
}

let downloadSequence: number = 0;

@Component
export struct EmailDetail {
  @Consume('pageInfos') pageInfos: NavPathStack;

  @State sender: string = '';
  @State receiver: string = '';
  @State cc: string = '';
  @State subject: string = '';
  @State content: string = '';
  @State time: string = '';
  @State folder: MailFolder = 'inbox';
  @State attachments: MailAttachment[] = [];
  @State attachmentDownloadVersion: number = 0;
  @State isFlagged: boolean = false;
  @State dndEnabled: boolean = false;
  @State sensitiveLevel: SensitiveLevel = 'low';
  @State assistantHint: string = '';

  @State aiLoading: boolean = false;
  @State aiSummary: string = '';
  @State aiRisk: string = '';
  @State aiTodos: string[] = [];
  @State aiKeywords: string[] = [];
  @State aiSchedules: AiScheduleItem[] = [];
  @State aiError: string = '';
  @State attachmentAiLoadingId: number = -1;
  @State attachmentAiResultId: number = -1;
  @State attachmentAiTitle: string = '';
  @State attachmentAiSummary: string = '';
  @State attachmentAiPoints: string[] = [];
  @State attachmentAiKeywords: string[] = [];
  @State attachmentAiRisk: string = '';
  @State attachmentAiError: string = '';
  @State addedTodoIndexList: number[] = [];
  @State addedScheduleIndexList: number[] = [];

  private readonly aiSummaryUrl: string = AI_SUMMARY_URL;
  private readonly aiAttachmentSummaryUrl: string = AI_ATTACHMENT_SUMMARY_URL;
  private readonly dndStorageKey: string = 'mailDetailDndEnabled';
  private readonly todoExternalQueueKey: string = 'todoExternalQueue';
  private readonly calendarExternalQueueKey: string = 'calendarExternalQueue';
  private readonly todoRefreshKey: string = 'todoRefreshVersion';
  private readonly todoPendingCountKey: string = 'todoPendingCount';

  private disposed: boolean = false;
  mailId: number = 0;
  dialogController: CustomDialogController | null = null;

  aboutToAppear(): void {
    ensureSecurityDefaults();
    const dndValue: boolean | undefined = AppStorage.get(this.dndStorageKey) as boolean | undefined;
    this.dndEnabled = dndValue ? dndValue : false;
    this.createDialogController();
    if (getShieldEnabled()) {
      this.showToast('当前页面已启用敏感信息保护提示');
    }
  }

  aboutToDisappear(): void {
    this.disposed = true;
    this.dialogController = null;
  }

  private createDialogController(): void {
    this.dialogController = new CustomDialogController({
      builder: BottomDialog({
        onAction: (index: number): void => {
          this.handleMoreAction(index);
          if (this.dialogController) {
            this.dialogController.close();
          }
        },
        onCancel: (): void => {
          if (this.dialogController) {
            this.dialogController.close();
          }
        }
      }),
      autoCancel: true,
      offset: { dx: 0, dy: 0 },
      customStyle: true,
      alignment: DialogAlignment.Bottom
    });
  }

  private showToast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({
        message: message,
        duration: 1500
      });
    } catch (error) {
    }
  }

  private getHeaderOptions(): EmailDetailHeaderOptions {
    return {
      title: '邮件详情',
      pageInfos: this.pageInfos,
      onAssistantClick: (): void => {
        this.startVoiceMeeting();
      },
      onPrevClick: (): void => {
        this.navigateAdjacentMail('prev');
      },
      onNextClick: (): void => {
        this.navigateAdjacentMail('next');
      }
    };
  }

  private getBottomItems(): ItemInfo[] {
    if (this.folder === 'trash') {
      return [
        { image: 'app.media.reply', title: '回复' },
        { image: 'app.media.forward', title: '转发' },
        { image: 'app.media.delete', title: '恢复' },
        { image: 'app.media.more', title: '更多' }
      ];
    }

    return [
      { image: 'app.media.reply', title: '回复' },
      { image: 'app.media.forward', title: '转发' },
      { image: 'app.media.delete', title: '删除' },
      { image: 'app.media.more', title: '更多' }
    ];
  }

  private buildAiContent(): string {
    return this.content;
  }

  private getAttachmentTypeLabel(type: string): string {
    if (type === 'image') {
      return '图片';
    }
    if (type === 'video') {
      return '视频';
    }
    return '文档';
  }

  private canPreviewAttachment(item: MailAttachment): boolean {
    const lowerName: string = item.name.toLowerCase();
    return item.type === 'image' ||
      item.previewRawFilePath !== '' ||
      item.previewRawFilePaths.length > 0 ||
      lowerName.endsWith('.pdf') ||
      lowerName.endsWith('.docx') ||
      lowerName.endsWith('.txt') ||
      lowerName.endsWith('.md');
  }

  private openAttachment(item: MailAttachment): void {
    this.pageInfos.pushPathByName('MailAttachmentPreview', new MailAttachmentPreviewParam(item));
  }

  private async saveAttachmentToCache(item: MailAttachment): Promise<void> {
    const context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const dirPath: string = `${context.cacheDir}/mail_attachments`;
    const targetPath: string = `${dirPath}/${item.name}`;
    // 预览页也会使用同名缓存，写完后再替换目标文件。
    const tempPath: string = `${context.cacheDir}/mail_download_${Date.now()}_${downloadSequence++}`;
    try {
      await fs.mkdir(dirPath, true);
    } catch (error) {
      if (!await fs.access(dirPath)) {
        throw new Error(String(error));
      }
    }
    try {
      if (item.sourceUri !== '') {
        const source: fs.File = await fs.open(item.sourceUri, fs.OpenMode.READ_ONLY);
        try {
          await fs.copyFile(source.fd, tempPath);
        } finally {
          try {
            await fs.close(source);
          } catch (closeError) {
            console.warn('Failed to close mail attachment');
          }
        }
      } else if (item.rawFilePath !== '') {
        const content: Uint8Array = await context.resourceManager.getRawFileContent(item.rawFilePath);
        const file: fs.File = await fs.open(tempPath, fs.OpenMode.WRITE_ONLY | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
        try {
          const buffer: ArrayBuffer = content.buffer.slice(content.byteOffset, content.byteOffset + content.byteLength);
          if (await fs.write(file.fd, buffer) !== buffer.byteLength) {
            throw new Error('incomplete attachment write');
          }
        } finally {
          try {
            await fs.close(file);
          } catch (closeError) {
            console.warn('Failed to close mail attachment');
          }
        }
      } else {
        throw new Error('empty attachment source');
      }
      await fs.rename(tempPath, targetPath);
    } catch (error) {
      try {
        await fs.unlink(tempPath);
      } catch (cleanupError) {
      }
      throw new Error(String(error));
    }
  }

  private readFileBytes(filePath: string): Uint8Array {
    const stat = fs.statSync(filePath);
    const file: fs.File = fs.openSync(filePath, fs.OpenMode.READ_ONLY);
    const buffer: ArrayBuffer = new ArrayBuffer(stat.size);
    try {
      fs.readSync(file.fd, buffer);
    } finally {
      fs.closeSync(file);
    }
    return new Uint8Array(buffer);
  }

  private readAttachmentBytes(item: MailAttachment): Uint8Array {
    const context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (item.rawFilePath !== '') {
      return context.resourceManager.getRawFileContentSync(item.rawFilePath);
    }
    if (item.sourceUri !== '') {
      return this.readFileBytes(item.sourceUri);
    }
    return new Uint8Array(0);
  }

  private encodeBase64(content: Uint8Array): string {
    const chars: string = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
    let result: string = '';
    let index: number = 0;
    while (index < content.length) {
      const first: number = content[index];
      const second: number = index + 1 < content.length ? content[index + 1] : 0;
      const third: number = index + 2 < content.length ? content[index + 2] : 0;
      result += chars.charAt(first >> 2);
      result += chars.charAt(((first & 3) << 4) | (second >> 4));
      result += index + 1 < content.length ? chars.charAt(((second & 15) << 2) | (third >> 6)) : '=';
      result += index + 2 < content.length ? chars.charAt(third & 63) : '=';
      index += 3;
    }
    return result;
  }

  private hasAttachmentAiPanel(): boolean {
    return this.attachmentAiLoadingId >= 0 ||
      this.attachmentAiSummary !== '' ||
      this.attachmentAiPoints.length > 0 ||
      this.attachmentAiKeywords.length > 0 ||
      this.attachmentAiRisk !== '' ||
      this.attachmentAiError !== '';
  }

  private loadAttachmentAiSummaryCache(item: MailAttachment): boolean {
    const cache: MailAttachmentAiSummaryCache | undefined = MailStore.getAttachmentAiSummaryCache(this.mailId, item.id);
    if (!cache) {
      return false;
    }
    this.attachmentAiLoadingId = -1;
    this.attachmentAiResultId = item.id;
    this.attachmentAiTitle = item.name;
    this.attachmentAiSummary = cache.summary;
    this.attachmentAiPoints = cache.points.slice();
    this.attachmentAiRisk = cache.risk;
    this.attachmentAiKeywords = cache.keywords.slice();
    this.attachmentAiError = '';
    return true;
  }

  private clearAttachmentAiSummary(): void {
    if (this.attachmentAiResultId >= 0) {
      MailStore.clearAttachmentAiSummaryCache(this.mailId, this.attachmentAiResultId);
    }
    this.attachmentAiLoadingId = -1;
    this.attachmentAiResultId = -1;
    this.attachmentAiTitle = '';
    this.attachmentAiSummary = '';
    this.attachmentAiPoints = [];
    this.attachmentAiKeywords = [];
    this.attachmentAiRisk = '';
    this.attachmentAiError = '';
    this.showToast('附件总结已删除');
  }

  private applyAttachmentAiResult(item: MailAttachment, rawText: string): boolean {
    try {
      const jsonText: string = this.extractJsonText(rawText);
      const rawData: Record<string, Object> = JSON.parse(jsonText) as Record<string, Object>;
      this.attachmentAiResultId = item.id;
      this.attachmentAiTitle = item.name;
      this.attachmentAiSummary = String(rawData.summary ?? '').trim();
      this.attachmentAiPoints = this.normalizeStringList(rawData.points);
      this.attachmentAiRisk = String(rawData.risk ?? '').trim();
      this.attachmentAiKeywords = this.normalizeStringList(rawData.keywords);
      return this.attachmentAiSummary !== '' ||
        this.attachmentAiPoints.length > 0 ||
        this.attachmentAiRisk !== '' ||
        this.attachmentAiKeywords.length > 0;
    } catch (error) {
      return false;
    }
  }

  private async requestAttachmentAiSummary(item: MailAttachment): Promise<void> {
    if (this.attachmentAiLoadingId >= 0) {
      return;
    }
    if (this.loadAttachmentAiSummaryCache(item)) {
      this.showToast('已加载附件总结缓存');
      return;
    }

    this.attachmentAiLoadingId = item.id;
    this.attachmentAiResultId = item.id;
    this.attachmentAiTitle = item.name;
    this.attachmentAiSummary = '';
    this.attachmentAiPoints = [];
    this.attachmentAiKeywords = [];
    this.attachmentAiRisk = '';
    this.attachmentAiError = '';

    const httpRequest = http.createHttp();
    try {
      const content: Uint8Array = this.readAttachmentBytes(item);
      if (content.length <= 0) {
        this.attachmentAiError = '附件文件为空或不存在';
        return;
      }
      if (content.length > 8 * 1024 * 1024) {
        this.attachmentAiError = '附件过大，暂不支持直接 AI 识别';
        return;
      }

      const response = await httpRequest.request(this.aiAttachmentSummaryUrl, {
        method: http.RequestMethod.POST,
        header: {
          'Content-Type': 'application/json'
        },
        extraData: JSON.stringify({
          name: item.name,
          mimeType: item.mimeType,
          attachmentType: item.type,
          fileSize: item.fileSize,
          fileBase64: this.encodeBase64(content)
        }),
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 60000,
        readTimeout: 60000
      });

      if (response.responseCode !== 200) {
        this.attachmentAiError = `附件 AI 请求失败，状态码：${response.responseCode}`;
        return;
      }

      const serverData: AiServerResponse = JSON.parse(String(response.result)) as AiServerResponse;
      if (!serverData.success) {
        this.attachmentAiError = serverData.error ? serverData.error : '附件 AI 识别失败';
        return;
      }

      const parsedOk: boolean = this.applyAttachmentAiResult(item, serverData.result);
      if (!parsedOk) {
        this.attachmentAiError = '附件 AI 返回格式异常，请重试';
        return;
      }

      MailStore.saveAttachmentAiSummaryCache(
        this.mailId,
        item.id,
        this.attachmentAiSummary,
        this.attachmentAiPoints,
        this.attachmentAiRisk,
        this.attachmentAiKeywords
      );
    } catch (error) {
      this.attachmentAiError = '附件 AI 识别失败，请检查 Python 服务或接口地址';
    } finally {
      this.attachmentAiLoadingId = -1;
      httpRequest.destroy();
    }
  }

  private async downloadAttachment(item: MailAttachment): Promise<void> {
    try {
      await this.saveAttachmentToCache(item);
      MailStore.markAttachmentDownloaded(item.id);
      if (this.disposed) {
        return;
      }
      this.attachmentDownloadVersion++;
      this.showToast(`${item.name} 已下载`);
    } catch (error) {
      if (!this.disposed) {
        this.showToast('下载失败，附件文件不存在');
      }
    }
  }

  private isAttachmentDownloaded(item: MailAttachment): boolean {
    const version: number = this.attachmentDownloadVersion;
    return version >= 0 && MailStore.isAttachmentDownloaded(item.id);
  }

  private loadMail(): void {
    const mail: MailItem | undefined = MailStore.getById(this.mailId);
    if (!mail) {
      return;
    }

    this.sender = mail.sender;
    this.receiver = mail.receiver;
    this.cc = mail.cc;
    this.subject = mail.subject;
    this.content = mail.content;
    this.time = mail.time;
    this.folder = mail.folder;
    this.attachments = mail.attachments;
    this.isFlagged = mail.isFlagged;
    this.sensitiveLevel = getSensitiveLevel(`${mail.subject}\n${mail.content}`);
    this.loadAiSummaryCache();
  }

  private loadAiSummaryCache(): void {
    const cache: MailAiSummaryCache | undefined = MailStore.getAiSummaryCache(this.mailId);
    this.addedTodoIndexList = [];
    this.addedScheduleIndexList = [];
    if (!cache) {
      this.aiSummary = '';
      this.aiRisk = '';
      this.aiTodos = [];
      this.aiKeywords = [];
      this.aiSchedules = [];
      this.aiError = '';
      return;
    }

    this.aiSummary = cache.summary;
    this.aiRisk = cache.risk;
    this.aiTodos = cache.todos.slice();
    this.aiKeywords = cache.keywords.slice();
    this.aiSchedules = this.parseScheduleCache(cache.schedules);
    this.aiError = '';
  }

  private parseScheduleCache(rawList: string[]): AiScheduleItem[] {
    const result: AiScheduleItem[] = [];
    for (let i = 0; i < rawList.length; i++) {
      try {
        const item: AiScheduleItem = JSON.parse(rawList[i]) as AiScheduleItem;
        if (item.title && item.date && item.startTime && item.endTime) {
          result.push(item);
        }
      } catch (error) {
      }
    }
    return result;
  }

  private serializeSchedules(): string[] {
    const result: string[] = [];
    for (let i = 0; i < this.aiSchedules.length; i++) {
      result.push(JSON.stringify(this.aiSchedules[i]));
    }
    return result;
  }

  private extractJsonText(rawText: string): string {
    const startIndex: number = rawText.indexOf('{');
    const endIndex: number = rawText.lastIndexOf('}');
    if (startIndex >= 0 && endIndex > startIndex) {
      return rawText.substring(startIndex, endIndex + 1);
    }
    return rawText;
  }

  private normalizeStringList(value: Object | string[] | string | undefined): string[] {
    if (Array.isArray(value)) {
      const result: string[] = [];
      for (let i = 0; i < value.length; i++) {
        result.push(String(value[i]).trim());
      }
      return result.filter((item: string) => item !== '');
    }

    if (typeof value === 'string') {
      return value
        .split(/[,，、\n]/)
        .map((item: string) => item.trim())
        .filter((item: string) => item !== '');
    }

    return [];
  }

  private normalizeScheduleList(value: Object | AiScheduleItem[] | string | undefined): AiScheduleItem[] {
    if (!Array.isArray(value)) {
      return [];
    }

    const result: AiScheduleItem[] = [];
    for (let i = 0; i < value.length; i++) {
      const item: Record<string, Object> = value[i] as Record<string, Object>;
      const title: string = String(item.title ?? '').trim();
      const date: string = String(item.date ?? '').trim();
      const startTime: string = String(item.startTime ?? '').trim();
      const endTime: string = String(item.endTime ?? '').trim();
      if (title !== '' && date !== '' && startTime !== '' && endTime !== '') {
        result.push({
          title: title,
          date: date,
          startTime: startTime,
          endTime: endTime
        });
      }
    }
    return result;
  }

  private applyAiResult(rawText: string): boolean {
    try {
      const jsonText: string = this.extractJsonText(rawText);
      const rawData: Record<string, Object> = JSON.parse(jsonText) as Record<string, Object>;
      this.aiSummary = String(rawData.summary ?? '').trim();
      this.aiRisk = String(rawData.risk ?? '').trim();
      this.aiTodos = this.normalizeStringList(rawData.todos);
      this.aiKeywords = this.normalizeStringList(rawData.keywords);
      this.aiSchedules = this.normalizeScheduleList(rawData.schedule);
      return this.aiSummary !== '' ||
        this.aiRisk !== '' ||
        this.aiTodos.length > 0 ||
        this.aiKeywords.length > 0 ||
        this.aiSchedules.length > 0;
    } catch (error) {
      return false;
    }
  }

  private clearAiSummary(): void {
    MailStore.clearAiSummaryCache(this.mailId);
    this.aiSummary = '';
    this.aiRisk = '';
    this.aiTodos = [];
    this.aiKeywords = [];
    this.aiSchedules = [];
    this.aiError = '';
    this.addedTodoIndexList = [];
    this.addedScheduleIndexList = [];
    this.showToast('AI 总结已删除');
  }

  private buildReplyContent(): string {
    return `\n\n---------------- 回复原邮件 ----------------\n发件人：${this.sender}\n时间：${this.time}\n主题：${this.subject}\n\n${this.content}`;
  }

  private buildForwardContent(): string {
    return `\n\n---------------- 转发邮件 ----------------\n发件人：${this.sender}\n收件人：${this.receiver}\n时间：${this.time}\n主题：${this.subject}\n\n${this.content}`;
  }

  private handleReply(): void {
    const replySubject: string = this.subject.startsWith('Re:') ? this.subject : `Re: ${this.subject}`;
    const param: ComposeMailParam = new ComposeMailParam(this.sender, '', replySubject, this.buildReplyContent());
    this.pageInfos.pushPathByName('EmailPage', param);
  }

  private handleForward(): void {
    const forwardSubject: string = this.subject.startsWith('Fwd:') ? this.subject : `Fwd: ${this.subject}`;
    const param: ComposeMailParam = new ComposeMailParam('', '', forwardSubject, this.buildForwardContent());
    this.pageInfos.pushPathByName('EmailPage', param);
  }

  private handleDelete(): void {
    MailStore.moveToTrash(this.mailId);
    this.showToast('已移入垃圾箱');
    this.pageInfos.pop();
  }

  private handleRestore(): void {
    MailStore.restoreToInbox(this.mailId);
    this.showToast('已恢复到收件箱');
    this.pageInfos.pop();
  }

  private handleBottomAction(index: number): void {
    if (index === 0) {
      this.handleReply();
      return;
    }
    if (index === 1) {
      this.handleForward();
      return;
    }
    if (index === 2) {
      if (this.folder === 'trash') {
        this.handleRestore();
      } else {
        this.handleDelete();
      }
      return;
    }
    if (index === 3 && this.dialogController) {
      this.dialogController.open();
    }
  }

  private navigateAdjacentMail(direction: 'prev' | 'next'): void {
    const nextId: number | undefined = MailStore.getAdjacentMailId(this.mailId, this.folder, direction);
    if (typeof nextId !== 'number') {
      this.showToast(direction === 'prev' ? '已经是上一封了' : '已经是最后一封了');
      return;
    }

    this.mailId = nextId;
    MailStore.markAsRead(nextId);
    this.loadMail();
    this.aiLoading = false;
    this.assistantHint = '';
  }

  private toggleFlag(): void {
    this.isFlagged = MailStore.toggleFlag(this.mailId);
    this.showToast(this.isFlagged ? '已添加旗标' : '已取消旗标');
  }

  private markUnreadAndBack(): void {
    MailStore.markAsUnread(this.mailId);
    this.showToast('已标记为未读');
    this.pageInfos.pop();
  }

  private moveMail(): void {
    if (this.folder === 'inbox') {
      MailStore.moveToFolder(this.mailId, 'sent');
      this.folder = 'sent';
      this.showToast('已移动到已发送');
      return;
    }
    if (this.folder === 'sent') {
      MailStore.moveToFolder(this.mailId, 'inbox');
      this.folder = 'inbox';
      this.showToast('已移动到收件箱');
      return;
    }
    MailStore.restoreToInbox(this.mailId);
    this.folder = 'inbox';
    this.showToast('已恢复到收件箱');
  }

  private startVoiceMeeting(): void {
    this.assistantHint = '已从当前邮件发起语音会议';
    this.showToast('已打开语音会议页面');
    this.pageInfos.pushPathByName('meetingPublish', null);
  }

  private toggleDoNotDisturb(): void {
    this.dndEnabled = !this.dndEnabled;
    AppStorage.setOrCreate(this.dndStorageKey, this.dndEnabled);
    this.showToast(this.dndEnabled ? '已开启免打扰' : '已关闭免打扰');
  }

  private shareContent(): void {
    const param: ComposeMailParam = new ComposeMailParam('', '', `分享：${this.subject}`, this.content);
    this.showToast('已带入分享正文');
    this.pageInfos.pushPathByName('EmailPage', param);
  }

  private handleMoreAction(index: number): void {
    switch (index) {
      case 0:
        this.toggleFlag();
        break;
      case 1:
        this.markUnreadAndBack();
        break;
      case 2:
        this.moveMail();
        break;
      case 3:
        this.startVoiceMeeting();
        break;
      case 4:
        this.toggleDoNotDisturb();
        break;
      case 5:
        this.shareContent();
        break;
      default:
        break;
    }
  }

  private addTodoFromAi(index: number): void {
    if (this.addedTodoIndexList.indexOf(index) >= 0) {
      this.showToast('该待办已加入');
      return;
    }

    const todoText: string = this.aiTodos[index];
    if (!todoText) {
      return;
    }

    let queue: ExternalTodoPayload[] = [];
    const rawValue: string | undefined = AppStorage.get(this.todoExternalQueueKey) as string | undefined;
    if (rawValue) {
      try {
        queue = JSON.parse(rawValue) as ExternalTodoPayload[];
      } catch (error) {
        queue = [];
      }
    }

    const payload: ExternalTodoPayload = {
      id: Date.now(),
      title: `邮件待办：${this.subject}`,
      detail: todoText
    };
    queue.push(payload);

    AppStorage.set(this.todoExternalQueueKey, JSON.stringify(queue));
    const refreshValue: number | undefined = AppStorage.get(this.todoRefreshKey) as number | undefined;
    AppStorage.set(this.todoRefreshKey, typeof refreshValue === 'number' ? refreshValue + 1 : 1);
    const pendingValue: number | undefined = AppStorage.get(this.todoPendingCountKey) as number | undefined;
    AppStorage.set(this.todoPendingCountKey, typeof pendingValue === 'number' ? pendingValue + 1 : 1);
    this.addedTodoIndexList.push(index);
    this.showToast('已加入待办');
  }

  private addScheduleFromAi(index: number): void {
    if (this.addedScheduleIndexList.indexOf(index) >= 0) {
      this.showToast('该日程已加入');
      return;
    }

    const schedule: AiScheduleItem | undefined = this.aiSchedules[index];
    if (!schedule) {
      return;
    }

    let queue: ExternalCalendarPayload[] = [];
    const rawValue: string | undefined = AppStorage.get(this.calendarExternalQueueKey) as string | undefined;
    if (rawValue) {
      try {
        queue = JSON.parse(rawValue) as ExternalCalendarPayload[];
      } catch (error) {
        queue = [];
      }
    }

    const payload: ExternalCalendarPayload = {
      id: Date.now(),
      title: schedule.title,
      date: schedule.date,
      startTime: schedule.startTime,
      endTime: schedule.endTime
    };
    queue.push(payload);
    AppStorage.set(this.calendarExternalQueueKey, JSON.stringify(queue));
    this.addedScheduleIndexList.push(index);
    this.showToast('已加入日程');
  }

  private async requestAiSummary(): Promise<void> {
    if (getShieldEnabled() && this.sensitiveLevel !== 'low') {
      this.showToast(this.sensitiveLevel === 'high' ? '高敏感邮件将先脱敏再发送给 AI' : '当前邮件包含敏感信息，将先脱敏后发送给 AI');
    }

    this.aiLoading = true;
    this.aiError = '';
    this.aiSummary = '';
    this.aiRisk = '';
    this.aiTodos = [];
    this.aiKeywords = [];
    this.aiSchedules = [];
    this.addedTodoIndexList = [];
    this.addedScheduleIndexList = [];

    const httpRequest = http.createHttp();

    try {
      const response = await httpRequest.request(this.aiSummaryUrl, {
        method: http.RequestMethod.POST,
        header: {
          'Content-Type': 'application/json'
        },
        extraData: JSON.stringify({
          subject: this.subject,
          sender: this.sender,
          content: this.buildAiContent()
        }),
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 60000,
        readTimeout: 60000
      });

      if (response.responseCode !== 200) {
        this.aiError = `AI 服务请求失败，状态码：${response.responseCode}`;
        return;
      }

      const serverData: AiServerResponse = JSON.parse(String(response.result)) as AiServerResponse;
      if (!serverData.success) {
        this.aiError = serverData.error ? serverData.error : 'AI 总结失败';
        return;
      }

      const parsedOk: boolean = this.applyAiResult(serverData.result);
      if (!parsedOk) {
        this.aiError = 'AI 返回格式异常，请重试';
        return;
      }

      MailStore.saveAiSummaryCache(
        this.mailId,
        this.aiSummary,
        this.aiTodos,
        this.aiRisk,
        this.aiKeywords,
        this.serializeSchedules()
      );
    } catch (error) {
      this.aiError = '调用 AI 服务失败，请检查 Python 服务或接口地址';
    } finally {
      this.aiLoading = false;
      httpRequest.destroy();
    }
  }

  @Builder
  private infoTag(label: string, value: string): void {
    Row() {
      Text(label)
        .fontSize(12)
        .fontColor(Color.Gray)
        .margin({ right: 8 });

      Text(` ${value || '暂无'} `)
        .fontSize(12)
        .height(22)
        .borderRadius(4)
        .backgroundColor('#efefef');
    }
    .margin({ top: 10, left: 16, right: 16 })
    .width('100%');
  }

  @Builder
  private statusTagRow(): void {
    Row() {
      Text(` ${this.folder} `)
        .fontSize(12)
        .height(22)
        .borderRadius(4)
        .backgroundColor('#efefef');

      if (this.isFlagged) {
        Text(' 旗标 ')
          .fontSize(12)
          .height(22)
          .borderRadius(4)
          .fontColor('#d97706')
          .backgroundColor('#fff7ed')
          .margin({ left: 8 });
      }

      if (this.dndEnabled) {
        Text(' 免打扰 ')
          .fontSize(12)
          .height(22)
          .borderRadius(4)
          .fontColor('#0369a1')
          .backgroundColor('#e0f2fe')
          .margin({ left: 8 });
      }

      if (this.sensitiveLevel === 'medium') {
        Text(' 中敏感 ')
          .fontSize(12)
          .height(22)
          .borderRadius(4)
          .fontColor('#9A6700')
          .backgroundColor('#FEF3C7')
          .margin({ left: 8 });
      }

      if (this.sensitiveLevel === 'high') {
        Text(' 高敏感 ')
          .fontSize(12)
          .height(22)
          .borderRadius(4)
          .fontColor('#B42318')
          .backgroundColor('#FEE4E2')
          .margin({ left: 8 });
      }
    }
    .margin({ top: 10, left: 16, right: 16 })
    .width('100%');
  }

  @Builder
  private bottomItem(image: string, title: string, index: number): void {
    Column() {
      Image($r(image))
        .width(20)
        .height(20)
        .margin({ top: 5, bottom: 5 });

      Text(title)
        .fontColor(Color.Gray)
        .fontSize(13)
        .margin({ bottom: 5 });
    }
    .width('25%')
    .onClick(() => {
      this.handleBottomAction(index);
    });
  }

  @Builder
  private attachmentSection(): void {
    Column() {
      Row() {
        Text('附件')
          .fontSize(16)
          .fontWeight(FontWeight.Medium);

        Blank()
          .layoutWeight(1);

        Text(`共 ${this.attachments.length} 个`)
          .fontSize(12)
          .fontColor('#6b7280');
      }
      .width('100%')
      .margin({ bottom: 10 });

      ForEach(this.attachments, (item: MailAttachment) => {
        if (item.type === 'image') {
          Column() {
            Image($rawfile(item.rawFilePath))
              .width('100%')
              .height(128)
              .objectFit(ImageFit.Cover)
              .borderRadius(8)
              .backgroundColor('#eeeeee');

            Row() {
              Text(this.getAttachmentTypeLabel(item.type))
                .fontSize(12)
                .fontColor('#0A59F7')
                .backgroundColor('#E8F1FF')
                .borderRadius(12)
                .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                .margin({ right: 10 });

              Column() {
                Text(item.name)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .width('100%');

                Text(`${item.description} · ${item.fileSize}`)
                  .fontSize(12)
                  .fontColor('#6b7280')
                  .margin({ top: 3 })
                  .width('100%');
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start);

              Text(this.canPreviewAttachment(item) ? '预览' : '打开')
                .fontSize(12)
                .fontColor('#0A59F7')
                .backgroundColor('#E8F1FF')
                .borderRadius(12)
                .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                .margin({ left: 8 })
                .onClick(() => {
                  this.openAttachment(item);
                });

              Text(this.attachmentAiLoadingId === item.id ? '识别中' : 'AI识别')
                .fontSize(12)
                .fontColor('#7C3AED')
                .backgroundColor('#F3E8FF')
                .borderRadius(12)
                .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                .margin({ left: 8 })
                .onClick(() => {
                  this.requestAttachmentAiSummary(item);
                });

              Text(this.isAttachmentDownloaded(item) ? '已下载' : '下载')
                .fontSize(12)
                .fontColor(this.isAttachmentDownloaded(item) ? '#16A34A' : '#0A59F7')
                .backgroundColor(this.isAttachmentDownloaded(item) ? '#ECFDF3' : '#E8F1FF')
                .borderRadius(12)
                .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                .margin({ left: 8 })
                .onClick(() => {
                  this.downloadAttachment(item);
                });
            }
            .width('100%')
            .margin({ top: 10 });
          }
          .width('100%')
          .padding({ top: 10, bottom: 12 })
          .border({ width: { bottom: 1 }, color: '#eeeeee' });
        } else {
          Row() {
            Image($r(item.resourceName))
              .width(42)
              .height(42)
              .objectFit(ImageFit.Contain)
              .margin({ right: 12 });

            Column() {
              Text(item.name)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .width('100%');

              Text(`${item.description} · ${item.fileSize}`)
                .fontSize(12)
                .fontColor('#6b7280')
                .margin({ top: 5 })
                .width('100%');
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start);

            Text(this.canPreviewAttachment(item) ? '预览' : '打开')
              .fontSize(12)
              .fontColor('#0A59F7')
              .backgroundColor('#E8F1FF')
              .borderRadius(12)
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .onClick(() => {
                this.openAttachment(item);
              });

            Text(this.attachmentAiLoadingId === item.id ? '识别中' : 'AI识别')
              .fontSize(12)
              .fontColor('#7C3AED')
              .backgroundColor('#F3E8FF')
              .borderRadius(12)
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .margin({ left: 8 })
              .onClick(() => {
                this.requestAttachmentAiSummary(item);
              });

            Text(this.isAttachmentDownloaded(item) ? '已下载' : '下载')
              .fontSize(12)
              .fontColor(this.isAttachmentDownloaded(item) ? '#16A34A' : '#0A59F7')
              .backgroundColor(this.isAttachmentDownloaded(item) ? '#ECFDF3' : '#E8F1FF')
              .borderRadius(12)
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .margin({ left: 8 })
              .onClick(() => {
                this.downloadAttachment(item);
              });
          }
          .alignItems(VerticalAlign.Center)
          .width('100%')
          .padding({ top: 12, bottom: 12 })
          .border({ width: { bottom: 1 }, color: '#eeeeee' });
        }
      }, (item: MailAttachment) => `${item.id}-${item.name}`);
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(16)
    .margin({ left: 16, right: 16, top: 10, bottom: 8 })
    .backgroundColor('#F7F8FA')
    .borderRadius(8);
  }


  @Builder
  private attachmentAiSummaryCard(): void {
    Column() {
      Row() {
        Text(this.attachmentAiLoadingId >= 0 ? '附件 AI 识别中' : '附件 AI 识别结果')
          .fontSize(16)
          .fontWeight(FontWeight.Medium);

        Blank()
          .layoutWeight(1);

        if (this.attachmentAiLoadingId < 0 && this.attachmentAiResultId >= 0) {
          Text('删除')
            .fontSize(12)
            .fontColor('#6b7280')
            .onClick(() => {
              this.clearAttachmentAiSummary();
            });
        }
      }
      .width('100%')
      .margin({ bottom: 10 });

      Text(this.attachmentAiTitle)
        .fontSize(13)
        .fontColor('#6b7280')
        .width('100%')
        .margin({ bottom: 8 });

      if (this.attachmentAiLoadingId >= 0) {
        Text('正在读取真实附件并生成摘要，请稍候...')
          .fontSize(14)
          .fontColor('#666666')
          .lineHeight(22)
          .width('100%');
      } else if (this.attachmentAiError !== '') {
        Text(this.attachmentAiError)
          .fontSize(14)
          .fontColor('#E84026')
          .lineHeight(22)
          .width('100%');
      } else {
        if (this.attachmentAiSummary !== '') {
          Text(`摘要：${this.attachmentAiSummary}`)
            .fontSize(14)
            .fontColor('#111827')
            .lineHeight(22)
            .width('100%')
            .margin({ bottom: 10 });
        }

        if (this.attachmentAiPoints.length > 0) {
          Text('关键点：')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .margin({ bottom: 8 });
          ForEach(this.attachmentAiPoints, (item: string) => {
            Text(`• ${item}`)
              .fontSize(14)
              .lineHeight(22)
              .width('100%')
              .margin({ bottom: 5 });
          }, (item: string, index: number) => `${index}-${item}`);
        }

        if (this.attachmentAiKeywords.length > 0) {
          Text('关键词：')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .margin({ top: 8, bottom: 8 });
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.attachmentAiKeywords, (item: string) => {
              Text(item)
                .fontSize(12)
                .fontColor('#0A59F7')
                .backgroundColor('#E8F1FF')
                .borderRadius(12)
                .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                .margin({ right: 8, bottom: 8 });
            }, (item: string) => item);
          }
          .width('100%');
        }

        if (this.attachmentAiRisk !== '') {
          Text(`风险提示：${this.attachmentAiRisk}`)
            .fontSize(14)
            .fontColor('#A16207')
            .lineHeight(22)
            .width('100%')
            .margin({ top: 8 });
        }
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(16)
    .margin({ left: 16, right: 16, top: 10, bottom: 8 })
    .backgroundColor('#FFF7ED')
    .borderRadius(8);
  }

  @Builder
  private aiSummaryCard(): void {
    Column() {
      Row() {
        Text('AI 邮件总结')
          .fontSize(18)
          .fontWeight(FontWeight.Medium);

        Blank()
          .layoutWeight(1);

        if (!this.aiLoading &&
          (this.aiSummary !== '' || this.aiTodos.length > 0 || this.aiKeywords.length > 0 || this.aiSchedules.length > 0 ||
            this.aiRisk !== '')) {
          Text('删除总结')
            .fontSize(13)
            .fontColor('#E84026')
            .onClick(() => {
              this.clearAiSummary();
            });
        }
      }
      .width('100%')
      .margin({ bottom: 12 });

      if (this.aiLoading) {
        Text('正在生成总结...')
          .fontSize(14)
          .fontColor('#666666');
      } else if (this.aiError !== '') {
        Text(this.aiError)
          .fontSize(14)
          .fontColor('#E84026');
      } else {
        if (this.aiSummary === '' && this.aiTodos.length === 0 && this.aiKeywords.length === 0 &&
          this.aiSchedules.length === 0 && this.aiRisk === '') {
          Text('本次未提取到有效结果，请尝试重新生成')
            .fontSize(14)
            .fontColor('#666666');
        }

        if (this.aiSummary !== '') {
          Text(`摘要：${this.aiSummary}`)
            .fontSize(14)
            .lineHeight(22)
            .width('100%')
            .margin({ bottom: 10 });
        }

        if (this.aiTodos.length > 0) {
          Text('待办事项：')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .margin({ bottom: 8 });

          ForEach(this.aiTodos, (item: string, index: number) => {
            Row() {
              Text(`• ${item}`)
                .fontSize(14)
                .lineHeight(22)
                .layoutWeight(1)
                .margin({ right: 8 });

              Text(this.addedTodoIndexList.indexOf(index) >= 0 ? '已加入' : '转待办')
                .fontSize(12)
                .fontColor(this.addedTodoIndexList.indexOf(index) >= 0 ? '#16A34A' : '#0A59F7')
                .backgroundColor(this.addedTodoIndexList.indexOf(index) >= 0 ? '#ECFDF3' : '#E8F1FF')
                .borderRadius(12)
                .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                .onClick(() => {
                  this.addTodoFromAi(index);
                });
            }
            .alignItems(VerticalAlign.Top)
            .width('100%')
            .margin({ bottom: 8 });
          }, (item: string, index: number) => `${index}-${item}`);
        }

        if (this.aiKeywords.length > 0) {
          Text('关键词：')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .margin({ top: 8, bottom: 8 });

          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.aiKeywords, (item: string) => {
              Text(item)
                .fontSize(12)
                .fontColor('#0A59F7')
                .backgroundColor('#E8F1FF')
                .borderRadius(12)
                .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                .margin({ right: 8, bottom: 8 });
            }, (item: string) => item);
          }
          .width('100%');
        }

        if (this.aiSchedules.length > 0) {
          Text('建议日程：')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .margin({ top: 8, bottom: 8 });

          ForEach(this.aiSchedules, (item: AiScheduleItem, index: number) => {
            Row() {
              Column() {
                Text(item.title)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .width('100%');

                Text(`${item.date} ${item.startTime}-${item.endTime}`)
                  .fontSize(12)
                  .fontColor('#6b7280')
                  .margin({ top: 4 })
                  .width('100%');
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              .margin({ right: 8 });

              Text(this.addedScheduleIndexList.indexOf(index) >= 0 ? '已加入' : '转日程')
                .fontSize(12)
                .fontColor(this.addedScheduleIndexList.indexOf(index) >= 0 ? '#16A34A' : '#0A59F7')
                .backgroundColor(this.addedScheduleIndexList.indexOf(index) >= 0 ? '#ECFDF3' : '#E8F1FF')
                .borderRadius(12)
                .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                .onClick(() => {
                  this.addScheduleFromAi(index);
                });
            }
            .alignItems(VerticalAlign.Center)
            .width('100%')
            .margin({ bottom: 10 });
          }, (item: AiScheduleItem, index: number) => `${index}-${item.title}-${item.date}-${item.startTime}`);
        }

        if (this.aiRisk !== '') {
          Text(`风险提示：${this.aiRisk}`)
            .fontSize(14)
            .fontColor('#A16207')
            .lineHeight(22)
            .width('100%')
            .margin({ top: 10 });
        }
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(16)
    .margin({ left: 16, right: 16, top: 16, bottom: 16 })
    .backgroundColor('#F7F8FA')
    .borderRadius(8);
  }

  private displaySender(): string {
    if (!getMaskEnabled()) {
      return this.sender;
    }
    return maskName(this.sender);
  }

  private displayReceiver(): string {
    if (!getMaskEnabled()) {
      return this.receiver;
    }
    return maskEmail(this.receiver);
  }

  private displayCc(): string {
    if (!getMaskEnabled()) {
      return this.cc;
    }
    return maskEmail(this.cc);
  }

  private displayContent(): string {
    if (!getMaskEnabled()) {
      return this.content;
    }
    return maskGenericText(this.content);
  }

  build() {
    NavDestination() {
      Stack() {
        SecurityWatermark({ scene: '邮件详情' });

        Column() {
          Column() {
            EmailDetailNavHeader(this.getHeaderOptions());

            Scroll() {
              Column() {
                Text(this.subject || '无主题')
                  .fontSize(22)
                  .fontWeight(FontWeight.Medium)
                  .width('100%')
                  .margin({ top: 20, bottom: 8, left: 16, right: 16 });

                Text(this.time)
                  .fontSize(12)
                  .fontColor(Color.Gray)
                  .width('100%')
                  .margin({ left: 16, right: 16, bottom: 8 });

                this.infoTag('发件人：', this.displaySender());
                this.infoTag('收件人：', this.displayReceiver());

                if (this.cc !== '') {
                  this.infoTag('抄送：', this.displayCc());
                }

                Row() {
                  Text('所在文件夹：')
                    .fontSize(12)
                    .fontColor(Color.Gray)
                    .margin({ right: 8 });
                }
                .margin({ top: 10, left: 16, right: 16 })
                .width('100%');

                this.statusTagRow();

                if (this.sensitiveLevel !== 'low') {
                  Text(this.sensitiveLevel === 'high'
                    ? '安全提示：当前邮件为高敏感内容，AI 总结将优先使用脱敏文本。'
                    : '安全提示：当前邮件包含敏感内容，AI 总结会先进行脱敏处理。')
                    .fontSize(12)
                    .fontColor(this.sensitiveLevel === 'high' ? '#B42318' : '#9A6700')
                    .margin({ top: 12, left: 16, right: 16 })
                    .width('100%');
                }

                if (this.assistantHint !== '') {
                  Text(this.assistantHint)
                    .fontSize(12)
                    .fontColor('#4b5563')
                    .margin({ top: 12, left: 16, right: 16 })
                    .width('100%');
                }

                Button(this.aiLoading ? '生成中...' : 'AI 总结')
                  .width(108)
                  .height(36)
                  .margin({ top: 16, left: 16 })
                  .backgroundColor('#0A59F7')
                  .fontColor(Color.White)
                  .fontSize(14)
                  .borderRadius(18)
                  .enabled(!this.aiLoading)
                  .onClick(() => {
                    this.requestAiSummary();
                  });

                Column() {
                  Text(this.displayContent())
                    .fontSize(16)
                    .lineHeight(26)
                    .width('100%');
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 24, bottom: 8 });

                if (this.attachments.length > 0) {
                  this.attachmentSection();
                }

                if (this.hasAttachmentAiPanel()) {
                  this.attachmentAiSummaryCard();
                }

                if (this.aiLoading ||
                  this.aiSummary !== '' ||
                  this.aiTodos.length > 0 ||
                  this.aiKeywords.length > 0 ||
                  this.aiSchedules.length > 0 ||
                  this.aiError !== '') {
                  this.aiSummaryCard();
                }

                Blank()
                  .height(120);
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%');
            }
          }
          .layoutWeight(1);

          Flex() {
            ForEach(this.getBottomItems(), (item: ItemInfo, index: number) => {
              this.bottomItem(item.image, item.title, index);
            }, (item: ItemInfo) => item.title);
          }
          .backgroundColor('#ececec')
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM]);
        }
      }
      .width('100%')
      .height('100%');
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      try {
        this.mailId = (ctx?.pathInfo?.param as EmailDetailParam).id;
        MailStore.markAsRead(this.mailId);
        this.loadMail();
      } catch (error) {
        this.showToast('邮件加载失败');
      }
    });
  }
}

