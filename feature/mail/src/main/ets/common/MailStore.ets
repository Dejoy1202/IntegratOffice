/*
 * 鏈湴閭欢鏁版嵁浠撳簱
 */

export type MailFolder = 'inbox' | 'sent' | 'trash';
const MAIL_REFRESH_KEY: string = 'mailRefreshVersion';
const MAIL_ATTACHMENT_DOWNLOAD_IDS_KEY: string = 'mailAttachmentDownloadIds';
export const MAIL_ALLOWED_ATTACHMENT_SUFFIXES: string[] = [
  '.pdf',
  '.doc',
  '.docx',
  '.txt',
  '.md',
  '.xls',
  '.xlsx',
  '.ppt',
  '.pptx'
];
export const MAIL_MAX_SINGLE_ATTACHMENT_SIZE: number = 20 * 1024 * 1024;
export const MAIL_MAX_TOTAL_ATTACHMENT_SIZE: number = 50 * 1024 * 1024;
AppStorage.setOrCreate(MAIL_REFRESH_KEY, 0);
AppStorage.setOrCreate(MAIL_ATTACHMENT_DOWNLOAD_IDS_KEY, '[]');

export class MailAttachmentValidator {
  static getSuffix(fileName: string): string {
    const dotIndex: number = fileName.lastIndexOf('.');
    if (dotIndex < 0) {
      return '';
    }
    return fileName.substring(dotIndex).toLowerCase();
  }

  static isSupportedFileName(fileName: string): boolean {
    return MAIL_ALLOWED_ATTACHMENT_SUFFIXES.indexOf(MailAttachmentValidator.getSuffix(fileName)) >= 0;
  }

  static isSingleSizeValid(size: number): boolean {
    return size > 0 && size <= MAIL_MAX_SINGLE_ATTACHMENT_SIZE;
  }

  static isTotalSizeValid(currentSize: number, appendSize: number): boolean {
    return currentSize + appendSize <= MAIL_MAX_TOTAL_ATTACHMENT_SIZE;
  }
}

export class MailAttachment {
  id: number;
  type: string;
  name: string;
  description: string;
  fileSize: string;
  resourceName: string;
  rawFilePath: string;
  mimeType: string;
  previewRawFilePath: string;
  previewRawFilePaths: string[];
  previewText: string[];
  sourceUri: string;
  byteSize: number;
  createdAt: string;

  constructor(
    id: number,
    type: string,
    name: string,
    description: string,
    fileSize: string,
    resourceName: string,
    rawFilePath: string,
    mimeType: string,
    previewRawFilePath: string,
    sourceUri: string = '',
    byteSize: number = 0,
    createdAt: string = '',
    previewRawFilePaths: string[] = [],
    previewText: string[] = []
  ) {
    this.id = id;
    this.type = type;
    this.name = name;
    this.description = description;
    this.fileSize = fileSize;
    this.resourceName = resourceName;
    this.rawFilePath = rawFilePath;
    this.mimeType = mimeType;
    this.previewRawFilePath = previewRawFilePath;
    this.previewRawFilePaths = previewRawFilePaths.length > 0 ? previewRawFilePaths :
      (previewRawFilePath !== '' ? [previewRawFilePath] : []);
    this.previewText = previewText;
    this.sourceUri = sourceUri;
    this.byteSize = byteSize;
    this.createdAt = createdAt;
  }
}

export class MailItem {
  id: number;
  sender: string;
  receiver: string;
  cc: string;
  subject: string;
  content: string;
  time: string;
  folder: MailFolder;
  isRecipient: boolean;
  isRead: boolean;
  isFlagged: boolean;
  attachments: MailAttachment[];

  constructor(
    id: number,
    sender: string,
    receiver: string,
    cc: string,
    subject: string,
    content: string,
    time: string,
    folder: MailFolder,
    isRecipient: boolean,
    isRead: boolean,
    isFlagged: boolean = false,
    attachments: MailAttachment[] = []
  ) {
    this.id = id;
    this.sender = sender;
    this.receiver = receiver;
    this.cc = cc;
    this.subject = subject;
    this.content = content;
    this.time = time;
    this.folder = folder;
    this.isRecipient = isRecipient;
    this.isRead = isRead;
    this.isFlagged = isFlagged;
    this.attachments = attachments;
  }
}

export class MailAttachmentAiSummaryCache {
  summary: string;
  points: string[];
  risk: string;
  keywords: string[];

  constructor(summary: string, points: string[], risk: string, keywords: string[] = []) {
    this.summary = summary;
    this.points = points;
    this.risk = risk;
    this.keywords = keywords;
  }
}

export class MailAiSummaryCache {
  summary: string;
  todos: string[];
  risk: string;
  keywords: string[];
  schedules: string[];

  constructor(summary: string, todos: string[], risk: string, keywords: string[] = [], schedules: string[] = []) {
    this.summary = summary;
    this.todos = todos;
    this.risk = risk;
    this.keywords = keywords;
    this.schedules = schedules;
  }
}

class MailStoreClass {
  private aiSummaryCache: Map<number, MailAiSummaryCache> = new Map<number, MailAiSummaryCache>();
  private attachmentAiSummaryCache: Map<string, MailAttachmentAiSummaryCache> = new Map<string, MailAttachmentAiSummaryCache>();
  private mails: MailItem[] = [
    new MailItem(
      1,
      '林莉｜项目经理',
      'me',
      '',
      '协同办公 2.0 联调进展与周三验收安排',
      '各位同事：\n\n协同办公 2.0 本周联调已完成，邮件、消息、通讯录和个人中心四个模块均已合入最新测试包。目前主流程运行稳定，但邮件附件预览在部分设备上仍有加载偏慢的问题，测试组已登记 3 条兼容性缺陷，暂未发现阻断上线的严重问题。\n\n请开发同事在 7 月 15 日上午 11:00 前完成缺陷复核并提交修复说明；测试组随后执行一轮回归，并在当日 14:00 前更新验收清单。我们计划于 7 月 15 日 14:30 至 16:00 在 B305 会议室进行版本验收，请产品、开发和测试负责人准时参加。附件包含最新桌面截图及版本联调记录，请重点核对功能完成度、遗留问题和上线风险。如发现新增阻断问题，请直接在联调群中标记负责人并同步预计解决时间。',
      '13:12',
      'inbox',
      false,
      false,
      false,
      [
        new MailAttachment(
          101,
          'image',
          '桌面截图.png',
          'PNG 图片',
          '2.7 MB',
          'app.media.picture_applet_link',
          'attachments/desktop_screenshot.png',
          'image/png',
          'attachments/desktop_screenshot.png'
        ),
        new MailAttachment(
          102,
          'document',
          '版本联调记录.pdf',
          'PDF 文档',
          '158 KB',
          'app.media.ic_PDF',
          'attachments/version_report.pdf',
          'application/pdf',
          'attachments/version_report_preview.png',
          '',
          0,
          '',
          [
            'attachments/version_report_page_1.png',
            'attachments/version_report_page_2.png',
            'attachments/version_report_page_3.png'
          ]
        ),
        new MailAttachment(
          103,
          'image',
          '项目结题验收会议通知.png',
          'PNG 图片',
          '1.2 MB',
          'app.media.picture_applet_link',
          'attachments/project_acceptance_notice.png',
          'image/png',
          'attachments/project_acceptance_notice.png',
          '',
          1255286
        )
      ]
    ),
    new MailItem(
      2,
      '陈晓',
      'me',
      '',
      '城市艺术中心数字光影展参观邀请',
      '你好，上次聊天时你提到对数字艺术和沉浸式展览比较感兴趣，城市艺术中心最近正好推出“光影与未来城市”主题展，内容包括互动投影、生成式艺术和声音装置三个展区。我准备在 7 月 18 日下午去参观，预约场次是 14:00，预计整个行程需要两个半小时。\n\n如果你有时间，我们可以 13:30 在艺术中心 A 入口会合，参观结束后再到附近咖啡馆聊聊最近的项目。门票可以提前一天取消，我暂时预留了两张，请在 7 月 16 日晚上 20:00 前告诉我是否参加；如果时间不合适，我也可以改约下周末。',
      '12:42',
      'inbox',
      false,
      false,
      false
    ),
    new MailItem(
      3,
      '周睿｜技术负责人',
      'me',
      '',
      'UDP 实验报告与测试环境变更审批',
      '你好，网络通信实验第二阶段已经结束，项目组已完成 UDP 收发、丢包重传和多终端并发三项测试，详细过程及结果见附件《06-实验报告》。本轮测试共执行 126 个用例，通过 119 个，剩余 7 个问题主要集中在弱网环境下的超时处理和日志记录不完整，技术组计划在本周内完成修复。\n\n现申请将测试环境升级为新的抓包与性能分析方案，预计新增临时云资源和测试设备租用费用共 4,800 元，使用周期为两周。该变更不会影响现有生产环境，但执行期间需要短暂停止旧测试服务，预计窗口为 7 月 14 日 19:00 至 20:30。请你在今天 18:00 前完成审批，并补充确认费用归属、环境负责人及数据保留期限。\n\n需要特别关注的是，实验日志中可能包含内网地址、设备标识和测试账号信息，下载或转发附件时请限制在项目成员范围内。若审批未能按时完成，环境切换将顺延一天，并可能影响周五的阶段验收。审批通过后请回复“同意执行”，如有异议请直接列明调整项，技术组会在切换前再次确认。',
      '11:35',
      'inbox',
      true,
      false,
      false,
      [
        new MailAttachment(
          301,
          'document',
          '06-实验报告.docx',
          'Word 文档',
          '126 KB',
          'app.media.ic_file',
          'attachments/udp_report.docx',
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
          '',
          '',
          0,
          '',
          []
        )
      ]
    ),
    new MailItem(
      4,
      '王涛｜产品委员会',
      'me',
      '',
      '季度项目复盘结论及下一阶段执行计划',
      '各位同事：\n\n今天上午的季度项目复盘会已结束，现将主要结论和后续安排同步如下。本季度协同办公项目完成了邮件、即时消息、通讯录、日程和个人中心五个核心模块，整体完成度约为 92%。其中邮件附件预览、AI 邮件总结和自然语言日程识别已进入可演示状态；消息已读回执、跨设备同步和异常恢复仍需继续优化。产品委员会同意按当前范围冻结新增需求，从今天起进入集中开发、缺陷收敛和验收准备阶段。\n\n第一，开发组由李明负责，在 7 月 16 日 18:00 前完成高优先级缺陷修复，重点处理附件大文件加载、会话列表刷新和日程重复创建问题。第二，测试组由赵敏负责，根据冻结后的需求清单补齐回归用例，并在 7 月 17 日上午提交测试报告。第三，产品组需要完善演示脚本、操作说明和异常场景提示，确保每个功能都有明确的入口、结果反馈与失败提示。第四，运维同事需检查测试服务端口、防火墙策略和日志留存情况，避免现场演示时因网络变化导致 AI 服务不可访问。\n\n当前主要风险有三项：一是部分真机在切换无线网络后无法继续访问电脑端 AI 服务；二是附件 OCR 依赖本机组件，若环境缺少中文语言包会降低识别效果；三是演示数据仍需覆盖长邮件、多待办、明确日程和敏感信息脱敏等典型场景。请各负责人每天 17:30 前在项目群更新进度，若预计延期超过半天，必须同时说明原因、影响范围和补救方案。\n\n下一次专项检查安排在 7 月 17 日 10:00 至 11:00，地点为 A502 会议室，参会人员包括产品、开发、测试和运维负责人。会议将逐项确认缺陷关闭情况、测试结论、演示环境及上线建议。请大家提前准备材料，不要在会议当天临时补充数据；如对上述分工或时间节点有异议，请在明天中午 12:00 前回复邮件。',
      '10:11',
      'inbox',
      false,
      true,
      false,
      [
        new MailAttachment(
          401,
          'video',
          '会议录屏片段.mp4',
          'MP4 视频',
          '18.6 MB',
          'app.media.video',
          'attachments/meeting_clip.mp4',
          'video/mp4',
          ''
        )
      ]
    )
  ];
  private buildTimeString(): string {
    let now: Date = new Date();
    let hour: string = `${now.getHours()}`.padStart(2, '0');
    let minute: string = `${now.getMinutes()}`.padStart(2, '0');
    return `${hour}:${minute}`;
  }

  private cloneAttachments(attachments: MailAttachment[]): MailAttachment[] {
    const result: MailAttachment[] = [];
    for (let i = 0; i < attachments.length; i++) {
      result.push(new MailAttachment(
        attachments[i].id,
        attachments[i].type,
        attachments[i].name,
        attachments[i].description,
        attachments[i].fileSize,
        attachments[i].resourceName,
        attachments[i].rawFilePath,
        attachments[i].mimeType,
        attachments[i].previewRawFilePath,
          attachments[i].sourceUri,
          attachments[i].byteSize,
          attachments[i].createdAt,
          attachments[i].previewRawFilePaths,
          attachments[i].previewText
        ));
    }
    return result;
  }

  private cloneMail(mail: MailItem): MailItem {
    return new MailItem(
      mail.id,
      mail.sender,
      mail.receiver,
      mail.cc,
      mail.subject,
      mail.content,
      mail.time,
      mail.folder,
      mail.isRecipient,
      mail.isRead,
      mail.isFlagged,
      this.cloneAttachments(mail.attachments)
    );
  }

  private notifyChanged(): void {
    const currentValue: number | undefined = AppStorage.get(MAIL_REFRESH_KEY) as number | undefined;
    const nextValue: number = typeof currentValue === 'number' ? currentValue + 1 : 1;
    AppStorage.set(MAIL_REFRESH_KEY, nextValue);
  }

  private getDownloadedAttachmentIds(): number[] {
    const rawValue: string | undefined = AppStorage.get(MAIL_ATTACHMENT_DOWNLOAD_IDS_KEY) as string | undefined;
    if (!rawValue) {
      return [];
    }
    try {
      return JSON.parse(rawValue) as number[];
    } catch (error) {
      return [];
    }
  }

  isAttachmentDownloaded(id: number): boolean {
    const ids: number[] = this.getDownloadedAttachmentIds();
    return ids.indexOf(id) >= 0;
  }

  markAttachmentDownloaded(id: number): void {
    const ids: number[] = this.getDownloadedAttachmentIds();
    if (ids.indexOf(id) < 0) {
      ids.push(id);
      AppStorage.set(MAIL_ATTACHMENT_DOWNLOAD_IDS_KEY, JSON.stringify(ids));
    }
  }

  getList(folder: MailFolder): MailItem[] {
    let result: MailItem[] = [];
    for (let i = 0; i < this.mails.length; i++) {
      if (this.mails[i].folder === folder) {
        result.push(this.cloneMail(this.mails[i]));
      }
    }
    return result;
  }

  getFolderCount(folder: MailFolder): number {
    let count: number = 0;
    for (let i = 0; i < this.mails.length; i++) {
      if (this.mails[i].folder === folder) {
        count++;
      }
    }
    return count;
  }

  getUnreadCount(folder: MailFolder): number {
    let count: number = 0;
    for (let i = 0; i < this.mails.length; i++) {
      if (this.mails[i].folder === folder && !this.mails[i].isRead) {
        count++;
      }
    }
    return count;
  }

  getFlaggedCount(folder: MailFolder): number {
    let count: number = 0;
    for (let i = 0; i < this.mails.length; i++) {
      if (this.mails[i].folder === folder && this.mails[i].isFlagged) {
        count++;
      }
    }
    return count;
  }

  getById(id: number): MailItem | undefined {
    for (let i = 0; i < this.mails.length; i++) {
      if (this.mails[i].id === id) {
        return this.cloneMail(this.mails[i]);
      }
    }
    return undefined;
  }

  sendMail(
    sender: string,
    receiver: string,
    cc: string,
    subject: string,
    content: string,
    attachments: MailAttachment[] = []
  ): void {
    let newMail: MailItem = new MailItem(
      Date.now(),
      sender,
      receiver,
      cc,
      subject,
      content,
      this.buildTimeString(),
      'sent',
      false,
      true,
      false,
      this.cloneAttachments(attachments)
    );
    this.mails.unshift(newMail);
    this.notifyChanged();
  }

  moveToFolder(id: number, folder: MailFolder): void {
    for (let i = 0; i < this.mails.length; i++) {
      if (this.mails[i].id === id) {
        this.mails[i].folder = folder;
        this.notifyChanged();
        return;
      }
    }
  }

  moveToTrash(id: number): void {
    for (let i = 0; i < this.mails.length; i++) {
      if (this.mails[i].id === id) {
        this.mails[i].folder = 'trash';
        this.notifyChanged();
        return;
      }
    }
  }

  restoreToInbox(id: number): void {
    for (let i = 0; i < this.mails.length; i++) {
      if (this.mails[i].id === id) {
        this.mails[i].folder = 'inbox';
        this.notifyChanged();
        return;
      }
    }
  }

  markAsRead(id: number): void {
    for (let i = 0; i < this.mails.length; i++) {
      if (this.mails[i].id === id) {
        this.mails[i].isRead = true;
        this.notifyChanged();
        return;
      }
    }
  }

  markAsUnread(id: number): void {
    for (let i = 0; i < this.mails.length; i++) {
      if (this.mails[i].id === id) {
        this.mails[i].isRead = false;
        this.notifyChanged();
        return;
      }
    }
  }

  toggleFlag(id: number): boolean {
    for (let i = 0; i < this.mails.length; i++) {
      if (this.mails[i].id === id) {
        this.mails[i].isFlagged = !this.mails[i].isFlagged;
        this.notifyChanged();
        return this.mails[i].isFlagged;
      }
    }
    return false;
  }

  getAdjacentMailId(currentId: number, folder: MailFolder, direction: 'prev' | 'next'): number | undefined {
    const list: MailItem[] = this.getList(folder);
    for (let i = 0; i < list.length; i++) {
      if (list[i].id === currentId) {
        if (direction === 'prev' && i > 0) {
          return list[i - 1].id;
        }
        if (direction === 'next' && i < list.length - 1) {
          return list[i + 1].id;
        }
      }
    }
    return undefined;
  }

  private getAttachmentSummaryKey(mailId: number, attachmentId: number): string {
    return `${mailId}-${attachmentId}`;
  }

  getAttachmentAiSummaryCache(mailId: number, attachmentId: number): MailAttachmentAiSummaryCache | undefined {
    const cache: MailAttachmentAiSummaryCache | undefined = this.attachmentAiSummaryCache.get(
      this.getAttachmentSummaryKey(mailId, attachmentId)
    );
    if (!cache) {
      return undefined;
    }
    return new MailAttachmentAiSummaryCache(
      cache.summary,
      cache.points.slice(),
      cache.risk,
      cache.keywords.slice()
    );
  }

  saveAttachmentAiSummaryCache(
    mailId: number,
    attachmentId: number,
    summary: string,
    points: string[],
    risk: string,
    keywords: string[] = []
  ): void {
    this.attachmentAiSummaryCache.set(
      this.getAttachmentSummaryKey(mailId, attachmentId),
      new MailAttachmentAiSummaryCache(summary, points.slice(), risk, keywords.slice())
    );
  }

  clearAttachmentAiSummaryCache(mailId: number, attachmentId: number): void {
    this.attachmentAiSummaryCache.delete(this.getAttachmentSummaryKey(mailId, attachmentId));
  }

  getAiSummaryCache(id: number): MailAiSummaryCache | undefined {
    const cache: MailAiSummaryCache | undefined = this.aiSummaryCache.get(id);
    if (!cache) {
      return undefined;
    }

    return new MailAiSummaryCache(
      cache.summary,
      cache.todos.slice(),
      cache.risk,
      cache.keywords.slice(),
      cache.schedules.slice()
    );
  }

  saveAiSummaryCache(
    id: number,
    summary: string,
    todos: string[],
    risk: string,
    keywords: string[] = [],
    schedules: string[] = []
  ): void {
    this.aiSummaryCache.set(
      id,
      new MailAiSummaryCache(summary, todos.slice(), risk, keywords.slice(), schedules.slice())
    );
  }

  clearAiSummaryCache(id: number): void {
    this.aiSummaryCache.delete(id);
  }
}

export const MailStore: MailStoreClass = new MailStoreClass();







