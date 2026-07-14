/*
 * 邮件附件预览页：图片在应用内直接预览，文档/视频写入缓存后交给系统打开。
 */

import { common, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import fs from '@ohos.file.fs';
import fileUri from '@ohos.file.fileuri';
import wantConstant from '@ohos.ability.wantConstant';
import webview from '@ohos.web.webview';
import zlib from '@ohos.zlib';
import { MailAttachment, MailStore } from '../common/MailStore';

export class MailAttachmentPreviewParam {
  id: number = 0;
  type: string = '';
  name: string = '';
  description: string = '';
  fileSize: string = '';
  resourceName: string = '';
  rawFilePath: string = '';
  mimeType: string = '';
  previewRawFilePath: string = '';
  previewRawFilePaths: string[] = [];
  previewText: string[] = [];
  sourceUri: string = '';

  constructor(attachment: MailAttachment) {
    this.id = attachment.id;
    this.type = attachment.type;
    this.name = attachment.name;
    this.description = attachment.description;
    this.fileSize = attachment.fileSize;
    this.resourceName = attachment.resourceName;
    this.rawFilePath = attachment.rawFilePath;
    this.mimeType = attachment.mimeType;
    this.previewRawFilePath = attachment.previewRawFilePath;
    this.previewRawFilePaths = attachment.previewRawFilePaths;
    this.previewText = attachment.previewText;
    this.sourceUri = attachment.sourceUri;
  }
}

export class WordPreviewBlock {
  type: string = '';
  text: string = '';
  imageUri: string = '';

  constructor(type: string, text: string = '', imageUri: string = '') {
    this.type = type;
    this.text = text;
    this.imageUri = imageUri;
  }
}

class WordImageRelation {
  id: string = '';
  target: string = '';

  constructor(id: string, target: string) {
    this.id = id;
    this.target = target;
  }
}
@Component
export struct MailAttachmentPreview {
  @Consume('pageInfos') pageInfos: NavPathStack;

  @State attachmentId: number = 0;
  @State attachmentType: string = '';
  @State attachmentName: string = '';
  @State attachmentDescription: string = '';
  @State attachmentSize: string = '';
  @State attachmentResource: string = '';
  @State rawFilePath: string = '';
  @State mimeType: string = '';
  @State previewRawFilePath: string = '';
  @State previewRawFilePaths: string[] = [];
  @State previewText: string[] = [];
  @State wordPreviewBlocks: WordPreviewBlock[] = [];
  @State sourceUri: string = '';
  @State downloaded: boolean = false;
  @State pdfViewerUrl: string = '';
  @State pdfViewerLoadFailed: boolean = false;
  @State wordLoading: boolean = false;
  @State showWordSearch: boolean = false;
  @State wordSearchKeyword: string = '';
  private webController: webview.WebviewController = new webview.WebviewController();

  private showToast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({
        message: message,
        duration: 1500
      });
    } catch (error) {
    }
  }

  private getTypeLabel(): string {
    if (this.attachmentType === 'image') {
      return '图片附件';
    }
    if (this.attachmentType === 'video') {
      return '视频附件';
    }
    return '文档附件';
  }

  private getIconResource(): Resource {
    if (this.attachmentType === 'video') {
      return $r('app.media.video');
    }
    if (this.attachmentName.endsWith('.pdf')) {
      return $r('app.media.ic_PDF');
    }
    return $r('app.media.ic_file');
  }

  private isPdfAttachment(): boolean {
    return this.attachmentName.toLowerCase().endsWith('.pdf') || this.mimeType === 'application/pdf';
  }

  private isWordAttachment(): boolean {
    return this.attachmentName.toLowerCase().endsWith('.docx') ||
      this.mimeType === 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
  }

  private isPlainTextAttachment(): boolean {
    const lowerName: string = this.attachmentName.toLowerCase();
    return lowerName.endsWith('.txt') || lowerName.endsWith('.md') ||
      this.mimeType === 'text/plain' || this.mimeType === 'text/markdown';
  }

  private hasPagePreview(): boolean {
    return this.previewRawFilePaths.length > 0 || this.previewRawFilePath !== '';
  }

  private hasTextPreview(): boolean {
    return this.previewText.length > 0;
  }

  private isTextHeading(text: string, index: number): boolean {
    return index === 0 || text.indexOf('、') === 1;
  }

  private getPagePreviews(): string[] {
    if (this.previewRawFilePaths.length > 0) {
      return this.previewRawFilePaths;
    }
    if (this.previewRawFilePath !== '') {
      return [this.previewRawFilePath];
    }
    return [];
  }

  private readUInt16LE(content: Uint8Array, offset: number): number {
    if (offset + 1 >= content.length) {
      return 0;
    }
    return content[offset] + content[offset + 1] * 256;
  }

  private readUInt32LE(content: Uint8Array, offset: number): number {
    if (offset + 3 >= content.length) {
      return 0;
    }
    return content[offset] + content[offset + 1] * 256 + content[offset + 2] * 65536 +
      content[offset + 3] * 16777216;
  }

  private decodeUtf8(content: Uint8Array, start: number, length: number): string {
    let result: string = '';
    let index: number = start;
    const end: number = Math.min(start + length, content.length);
    while (index < end) {
      const first: number = content[index];
      if (first < 0x80) {
        result += String.fromCharCode(first);
        index++;
      } else if (first >= 0xC0 && first < 0xE0 && index + 1 < end) {
        const code: number = (first - 0xC0) * 64 + (content[index + 1] - 0x80);
        result += String.fromCharCode(code);
        index += 2;
      } else if (first >= 0xE0 && first < 0xF0 && index + 2 < end) {
        const code: number = (first - 0xE0) * 4096 + (content[index + 1] - 0x80) * 64 +
          (content[index + 2] - 0x80);
        result += String.fromCharCode(code);
        index += 3;
      } else if (first >= 0xF0 && first < 0xF8 && index + 3 < end) {
        const codePoint: number = (first - 0xF0) * 262144 + (content[index + 1] - 0x80) * 4096 +
          (content[index + 2] - 0x80) * 64 + (content[index + 3] - 0x80);
        const adjusted: number = codePoint - 0x10000;
        result += String.fromCharCode(0xD800 + Math.floor(adjusted / 1024));
        result += String.fromCharCode(0xDC00 + adjusted % 1024);
        index += 4;
      } else {
        index++;
      }
    }
    return result;
  }

  private decodeXmlEntities(text: string): string {
    return text.split('&lt;').join('<')
      .split('&gt;').join('>')
      .split('&quot;').join('"')
      .split('&apos;').join("'")
      .split('&amp;').join('&');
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

  private extractDocxDocumentXml(content: Uint8Array): string {
    let offset: number = 0;
    while (offset <= content.length - 30) {
      const signature: number = this.readUInt32LE(content, offset);
      if (signature !== 0x04034B50) {
        offset++;
        continue;
      }
      const method: number = this.readUInt16LE(content, offset + 8);
      const compressedSize: number = this.readUInt32LE(content, offset + 18);
      const fileNameLength: number = this.readUInt16LE(content, offset + 26);
      const extraLength: number = this.readUInt16LE(content, offset + 28);
      const fileNameStart: number = offset + 30;
      const fileName: string = this.decodeUtf8(content, fileNameStart, fileNameLength);
      const dataStart: number = fileNameStart + fileNameLength + extraLength;

      if (fileName === 'word/document.xml') {
        if (method !== 0 || compressedSize <= 0 || dataStart + compressedSize > content.length) {
          return '';
        }
        return this.decodeUtf8(content, dataStart, compressedSize);
      }

      if (compressedSize <= 0) {
        offset = dataStart;
      } else {
        offset = dataStart + compressedSize;
      }
    }
    return '';
  }

  private ensureWordPreviewDir(context: common.UIAbilityContext): string {
    const dirPath: string = `${context.cacheDir}/mail_word_preview_${this.attachmentId}_${Date.now()}`;
    try {
      if (!fs.accessSync(dirPath)) {
        fs.mkdirSync(dirPath, true);
      }
    } catch (error) {
      try {
        fs.mkdirSync(dirPath, true);
      } catch (innerError) {
      }
    }
    return dirPath;
  }

  private loadCompressedWordPreviewText(): void {
    if (!this.isWordAttachment()) {
      return;
    }
    this.wordLoading = true;
    let attachmentPath: string = '';
    let previewDir: string = '';
    try {
      const context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      attachmentPath = this.materializeAttachment();
      previewDir = this.ensureWordPreviewDir(context);
    } catch (error) {
      this.wordLoading = false;
      return;
    }

    zlib.decompressFile(attachmentPath, previewDir, {}).then(() => {
      try {
        const xmlPath: string = `${previewDir}/word/document.xml`;
        const xmlBytes: Uint8Array = this.readFileBytes(xmlPath);
        const xml: string = this.decodeUtf8(xmlBytes, 0, xmlBytes.length);
        let relsXml: string = '';
        try {
          const relsPath: string = `${previewDir}/word/_rels/document.xml.rels`;
          const relsBytes: Uint8Array = this.readFileBytes(relsPath);
          relsXml = this.decodeUtf8(relsBytes, 0, relsBytes.length);
        } catch (relsError) {
          relsXml = '';
        }
        this.wordPreviewBlocks = this.parseWordBlocks(xml, relsXml, previewDir);
        this.previewText = this.wordPreviewBlocks.length > 0 ? this.getTextFromWordBlocks(this.wordPreviewBlocks) : this.parseWordXml(xml);
      } catch (error) {
        this.wordPreviewBlocks = [];
        this.previewText = [];
      }
      this.wordLoading = false;
    }).catch(() => {
      this.wordLoading = false;
    });
  }
  private findNextTag(xml: string, tagName: string, searchIndex: number): number {
    let index: number = searchIndex;
    const prefix: string = `<${tagName}`;
    while (true) {
      const found: number = xml.indexOf(prefix, index);
      if (found < 0) {
        return -1;
      }
      const nextIndex: number = found + prefix.length;
      if (nextIndex >= xml.length) {
        return found;
      }
      const nextChar: string = xml.charAt(nextIndex);
      if (nextChar === '>' || nextChar === ' ' || nextChar === '/') {
        return found;
      }
      index = nextIndex;
    }
  }
  private parseWordXml(xml: string): string[] {
    const result: string[] = [];
    let searchIndex: number = 0;
    while (true) {
      const paragraphStart: number = this.findNextTag(xml, 'w:p', searchIndex);
      if (paragraphStart < 0) {
        break;
      }
      const paragraphBodyStart: number = xml.indexOf('>', paragraphStart);
      const paragraphEnd: number = xml.indexOf('</w:p>', paragraphBodyStart);
      if (paragraphBodyStart < 0 || paragraphEnd < 0) {
        break;
      }

      const paragraphXml: string = xml.substring(paragraphBodyStart + 1, paragraphEnd);
      let textIndex: number = 0;
      let paragraphText: string = '';
      while (true) {
        const textStart: number = this.findNextTag(paragraphXml, 'w:t', textIndex);
        if (textStart < 0) {
          break;
        }
        const textBodyStart: number = paragraphXml.indexOf('>', textStart);
        const textEnd: number = paragraphXml.indexOf('</w:t>', textBodyStart);
        if (textBodyStart < 0 || textEnd < 0) {
          break;
        }
        paragraphText += this.decodeXmlEntities(paragraphXml.substring(textBodyStart + 1, textEnd));
        textIndex = textEnd + 6;
      }

      const cleanText: string = paragraphText.trim();
      if (cleanText !== '') {
        result.push(cleanText);
      }
      searchIndex = paragraphEnd + 6;
    }
    return result;
  }

  private getXmlAttribute(tag: string, name: string): string {
    const doublePrefix: string = `${name}="`;
    let start: number = tag.indexOf(doublePrefix);
    if (start >= 0) {
      const valueStart: number = start + doublePrefix.length;
      const valueEnd: number = tag.indexOf('"', valueStart);
      if (valueEnd > valueStart) {
        return tag.substring(valueStart, valueEnd);
      }
    }

    const singlePrefix: string = `${name}='`;
    start = tag.indexOf(singlePrefix);
    if (start >= 0) {
      const valueStart: number = start + singlePrefix.length;
      const valueEnd: number = tag.indexOf("'", valueStart);
      if (valueEnd > valueStart) {
        return tag.substring(valueStart, valueEnd);
      }
    }
    return '';
  }

  private parseImageRelations(relsXml: string): WordImageRelation[] {
    const result: WordImageRelation[] = [];
    let searchIndex: number = 0;
    while (true) {
      const relStart: number = relsXml.indexOf('<Relationship', searchIndex);
      if (relStart < 0) {
        break;
      }
      let relEnd: number = relsXml.indexOf('/>', relStart);
      if (relEnd < 0) {
        relEnd = relsXml.indexOf('>', relStart);
      }
      if (relEnd < 0) {
        break;
      }
      const tag: string = relsXml.substring(relStart, relEnd + 2);
      const id: string = this.getXmlAttribute(tag, 'Id');
      const target: string = this.getXmlAttribute(tag, 'Target');
      const type: string = this.getXmlAttribute(tag, 'Type');
      if (id !== '' && target !== '' && type.indexOf('/image') >= 0) {
        result.push(new WordImageRelation(id, target));
      }
      searchIndex = relEnd + 1;
    }
    return result;
  }

  private findImageTarget(relations: WordImageRelation[], relationId: string): string {
    for (let index = 0; index < relations.length; index++) {
      if (relations[index].id === relationId) {
        return relations[index].target;
      }
    }
    return '';
  }

  private buildWordImageUri(previewDir: string, target: string): string {
    let cleanTarget: string = target.split('\\').join('/');
    while (cleanTarget.indexOf('../') === 0) {
      cleanTarget = cleanTarget.substring(3);
    }
    while (cleanTarget.indexOf('/') === 0) {
      cleanTarget = cleanTarget.substring(1);
    }
    if (cleanTarget.indexOf('http://') === 0 || cleanTarget.indexOf('https://') === 0 || cleanTarget === '') {
      return '';
    }

    const imagePath: string = cleanTarget.indexOf('word/') === 0 ? `${previewDir}/${cleanTarget}` : `${previewDir}/word/${cleanTarget}`;
    try {
      if (fs.accessSync(imagePath)) {
        return fileUri.getUriFromPath(imagePath);
      }
    } catch (error) {
    }
    return '';
  }

  private extractParagraphText(paragraphXml: string): string {
    let textIndex: number = 0;
    let paragraphText: string = '';
    while (true) {
      const textStart: number = this.findNextTag(paragraphXml, 'w:t', textIndex);
      if (textStart < 0) {
        break;
      }
      const textBodyStart: number = paragraphXml.indexOf('>', textStart);
      const textEnd: number = paragraphXml.indexOf('</w:t>', textBodyStart);
      if (textBodyStart < 0 || textEnd < 0) {
        break;
      }
      paragraphText += this.decodeXmlEntities(paragraphXml.substring(textBodyStart + 1, textEnd));
      textIndex = textEnd + 6;
    }
    return paragraphText.trim();
  }

  private parseWordBlocks(xml: string, relsXml: string, previewDir: string): WordPreviewBlock[] {
    const result: WordPreviewBlock[] = [];
    const relations: WordImageRelation[] = this.parseImageRelations(relsXml);
    let searchIndex: number = 0;
    while (true) {
      const paragraphStart: number = this.findNextTag(xml, 'w:p', searchIndex);
      if (paragraphStart < 0) {
        break;
      }
      const paragraphBodyStart: number = xml.indexOf('>', paragraphStart);
      const paragraphEnd: number = xml.indexOf('</w:p>', paragraphBodyStart);
      if (paragraphBodyStart < 0 || paragraphEnd < 0) {
        break;
      }

      const paragraphXml: string = xml.substring(paragraphBodyStart + 1, paragraphEnd);
      const cleanText: string = this.extractParagraphText(paragraphXml);
      if (cleanText !== '') {
        result.push(new WordPreviewBlock('text', cleanText, ''));
      }

      let imageIndex: number = 0;
      while (true) {
        const blipStart: number = this.findNextTag(paragraphXml, 'a:blip', imageIndex);
        if (blipStart < 0) {
          break;
        }
        const blipEnd: number = paragraphXml.indexOf('>', blipStart);
        if (blipEnd < 0) {
          break;
        }
        const blipTag: string = paragraphXml.substring(blipStart, blipEnd + 1);
        const relationId: string = this.getXmlAttribute(blipTag, 'r:embed');
        const imageTarget: string = this.findImageTarget(relations, relationId);
        const imageUri: string = this.buildWordImageUri(previewDir, imageTarget);
        if (imageUri !== '') {
          result.push(new WordPreviewBlock('image', '', imageUri));
        }
        imageIndex = blipEnd + 1;
      }

      searchIndex = paragraphEnd + 6;
    }
    return result;
  }

  private getTextFromWordBlocks(blocks: WordPreviewBlock[]): string[] {
    const result: string[] = [];
    for (let index = 0; index < blocks.length; index++) {
      if (blocks[index].type === 'text' && blocks[index].text !== '') {
        result.push(blocks[index].text);
      }
    }
    return result;
  }
  private loadWordPreviewText(): string[] {
    try {
      let content: Uint8Array = new Uint8Array(0);
      if (this.rawFilePath !== '') {
        const context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
        content = context.resourceManager.getRawFileContentSync(this.rawFilePath);
      } else if (this.sourceUri !== '') {
        const attachmentPath: string = this.materializeAttachment();
        content = this.readFileBytes(attachmentPath);
      }

      if (content.length <= 0) {
        return [];
      }
      const xml: string = this.extractDocxDocumentXml(content);
      if (xml === '') {
        return [];
      }
      return this.parseWordXml(xml);
    } catch (error) {
      return [];
    }
  }

  private loadPlainTextPreviewText(): string[] {
    try {
      const content: Uint8Array = this.readAttachmentBytes();
      if (content.length <= 0) {
        return [];
      }
      const maxLength: number = Math.min(content.length, 120 * 1024);
      const text: string = this.decodeUtf8(content, 0, maxLength);
      const normalized: string = text.split('\r\n').join('\n').split('\r').join('\n');
      const rawLines: string[] = normalized.split('\n');
      const result: string[] = [];
      for (let index = 0; index < rawLines.length; index++) {
        const line: string = rawLines[index].trim();
        if (line !== '') {
          result.push(line);
        }
      }
      if (content.length > maxLength) {
        result.push('内容较长，仅显示前 120KB，可下载原文件查看完整内容。');
      }
      return result;
    } catch (error) {
      return [];
    }
  }

  private ensureAttachmentDir(context: common.UIAbilityContext): string {
    const dirPath: string = `${context.cacheDir}/mail_attachments`;
    try {
      if (!fs.accessSync(dirPath)) {
        fs.mkdirSync(dirPath, true);
      }
    } catch (error) {
      try {
        fs.mkdirSync(dirPath, true);
      } catch (innerError) {
      }
    }
    return dirPath;
  }

  private copyFileToCache(sourcePath: string, targetPath: string): void {
    const sourceFile: fs.File = fs.openSync(sourcePath, fs.OpenMode.READ_ONLY);
    const targetFile: fs.File = fs.openSync(targetPath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    const buffer: ArrayBuffer = new ArrayBuffer(64 * 1024);
    try {
      while (true) {
        const readSize: number = fs.readSync(sourceFile.fd, buffer);
        if (readSize <= 0) {
          break;
        }
        const writeBuffer: ArrayBuffer = readSize === buffer.byteLength ? buffer : buffer.slice(0, readSize);
        fs.writeSync(targetFile.fd, writeBuffer);
      }
    } finally {
      fs.closeSync(sourceFile);
      fs.closeSync(targetFile);
    }
  }

  private writeBytesToFile(targetPath: string, content: Uint8Array): void {
    const file: fs.File = fs.openSync(targetPath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    try {
      const buffer: ArrayBuffer = content.buffer.slice(content.byteOffset, content.byteOffset + content.byteLength);
      fs.writeSync(file.fd, buffer);
    } finally {
      fs.closeSync(file);
    }
  }

  private writeTextToFile(targetPath: string, content: string): void {
    const bytes: Uint8Array = new Uint8Array(content.length);
    for (let index = 0; index < content.length; index++) {
      bytes[index] = content.charCodeAt(index);
    }
    this.writeBytesToFile(targetPath, bytes);
  }

  private writeRawFileToCache(rawFilePath: string, targetPath: string): void {
    const context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const content: Uint8Array = context.resourceManager.getRawFileContentSync(rawFilePath);
    this.writeBytesToFile(targetPath, content);
  }

  private ensurePdfViewerDir(context: common.UIAbilityContext): string {
    const dirPath: string = `${context.cacheDir}/mail_pdf_viewer`;
    try {
      if (!fs.accessSync(dirPath)) {
        fs.mkdirSync(dirPath, true);
      }
    } catch (error) {
      try {
        fs.mkdirSync(dirPath, true);
      } catch (innerError) {
      }
    }
    return dirPath;
  }

  private preparePdfViewerFiles(viewerDir: string): void {
    this.writeRawFileToCache('pdfjs/pdf_viewer.html', `${viewerDir}/pdf_viewer.html`);
    this.writeRawFileToCache('pdfjs/pdf.min.js', `${viewerDir}/pdf.min.js`);
    this.writeRawFileToCache('pdfjs/pdf.worker.min.js', `${viewerDir}/pdf.worker.min.js`);
  }

  private readAttachmentBytes(): Uint8Array {
    const context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (this.rawFilePath !== '') {
      return context.resourceManager.getRawFileContentSync(this.rawFilePath);
    }
    if (this.sourceUri !== '') {
      const attachmentPath: string = this.materializeAttachment();
      return this.readFileBytes(attachmentPath);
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
      const triple: number = first * 65536 + second * 256 + third;
      result += chars.charAt(Math.floor(triple / 262144) % 64);
      result += chars.charAt(Math.floor(triple / 4096) % 64);
      result += index + 1 < content.length ? chars.charAt(Math.floor(triple / 64) % 64) : '=';
      result += index + 2 < content.length ? chars.charAt(triple % 64) : '=';
      index += 3;
    }
    return result;
  }

  private materializeAttachment(): string {
    const context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const dirPath: string = this.ensureAttachmentDir(context);
    const targetPath: string = `${dirPath}/${this.attachmentName}`;

    if (this.sourceUri !== '') {
      this.copyFileToCache(this.sourceUri, targetPath);
      return targetPath;
    }

    if (this.rawFilePath !== '') {
      const content: Uint8Array = context.resourceManager.getRawFileContentSync(this.rawFilePath);
      this.writeBytesToFile(targetPath, content);
      return targetPath;
    }

    throw new Error('empty attachment source');
  }

  private buildPdfViewerUrl(): string {
    try {
      const pdfContent: Uint8Array = this.readAttachmentBytes();
      if (pdfContent.length <= 0) {
        return '';
      }
      return this.encodeBase64(pdfContent);
    } catch (error) {
      return '';
    }
  }

  private escapeJavaScriptString(value: string): string {
    return value.split("\\").join("\\\\").split("\r").join("").split("\n").join("\\n");
  }

  private loadPdfInWeb(): void {
    if (this.pdfViewerUrl === '') {
      return;
    }
    const pdfBase64: string = this.escapeJavaScriptString(this.pdfViewerUrl);
    try {
      this.webController.runJavaScript(`window.startPdfPreviewBase64 && window.startPdfPreviewBase64('${pdfBase64}');`);
    } catch (error) {
      this.pdfViewerLoadFailed = true;
    }
  }
  private downloadAttachment(): void {
    try {
      this.materializeAttachment();
      MailStore.markAttachmentDownloaded(this.attachmentId);
      this.downloaded = true;
      this.showToast(`${this.attachmentName} 已下载`);
    } catch (error) {
      this.showToast('下载失败，附件文件不存在');
    }
  }

  private openWithSystem(): void {
    let targetPath: string = '';
    try {
      targetPath = this.materializeAttachment();
    } catch (error) {
      this.showToast('打开失败，附件文件不存在');
      return;
    }

    const context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const uri: string = fileUri.getUriFromPath(targetPath);
    const want: Want = {
      action: wantConstant.Action.ACTION_VIEW_DATA,
      uri: uri,
      type: this.mimeType,
      entities: [wantConstant.Entity.ENTITY_DEFAULT]
    };

    try {
      context.startAbility(want, (err: BusinessError) => {
        if (err.code) {
          this.showToast('未找到可打开该附件的应用');
        }
      });
    } catch (error) {
      this.showToast('系统打开失败');
    }
  }

  @Builder
  private Header(): void {
    Row() {
      Image($r('app.media.back'))
        .width(28)
        .height(28)
        .margin({ right: 12 })
        .onClick(() => {
          this.pageInfos.pop();
        });

      Text('附件预览')
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .layoutWeight(1);

      Text(this.getTypeLabel())
        .fontSize(13)
        .fontColor('#6b7280');
    }
    .height(64)
    .padding({ left: 16, right: 16 })
    .backgroundColor(Color.White)
    .width('100%');
  }

  @Builder
  private FileInfo(): void {
    Row() {
      Column() {
        Text(this.attachmentName)
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .width('100%');

        Text(`${this.attachmentDescription} · ${this.attachmentSize}`)
          .fontSize(13)
          .fontColor('#6b7280')
          .margin({ top: 6 })
          .width('100%');
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start);

      Text(this.downloaded ? '已下载' : '下载')
        .fontSize(14)
        .fontColor(this.downloaded ? '#16A34A' : Color.White)
        .backgroundColor(this.downloaded ? '#ECFDF3' : '#0A59F7')
        .borderRadius(18)
        .padding({ left: 18, right: 18, top: 8, bottom: 8 })
        .margin({ left: 12 })
        .onClick(() => {
          this.downloadAttachment();
        });
    }
    .alignItems(VerticalAlign.Center)
    .width('100%')
    .padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .backgroundColor(Color.White);
  }

  @Builder
  private ImagePreview(): void {
    Column() {
      Image($rawfile(this.rawFilePath))
        .width('100%')
        .height(420)
        .objectFit(ImageFit.Contain)
        .backgroundColor('#111111')
        .borderRadius(8);

      Button('打开原文件')
        .width('100%')
        .height(44)
        .margin({ top: 16 })
        .backgroundColor('#0A59F7')
        .fontColor(Color.White)
        .borderRadius(22)
        .onClick(() => {
          this.openWithSystem();
        });
    }
    .padding(16)
    .width('100%');
  }

  @Builder
  private DocumentPreview(): void {
    Column() {
      Row() {
        Text(`${this.getPagePreviews().length} 页`)
          .fontSize(13)
          .fontColor('#E5E7EB')
          .backgroundColor('#3F4248')
          .borderRadius(12)
          .padding({ left: 10, right: 10, top: 4, bottom: 4 });

        Blank();

        Text('下载原文件')
          .fontSize(13)
          .fontColor('#E5E7EB')
          .onClick(() => {
            this.downloadAttachment();
          });
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 10, bottom: 10 })
      .backgroundColor('#2F3136');

      Scroll() {
        Column() {
          ForEach(this.getPagePreviews(), (item: string, index: number) => {
            Column() {
              Image($rawfile(item))
                .width('100%')
                .objectFit(ImageFit.Contain)
                .backgroundColor(Color.White);

              Text(`${index + 1}`)
                .fontSize(12)
                .fontColor('#D1D5DB')
                .margin({ top: 8, bottom: 16 });
            }
            .width('100%');
          }, (item: string) => item)
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 14, bottom: 24 });
      }
      .layoutWeight(1)
      .width('100%')
      .backgroundColor('#2F3136');
    }
    .width('100%')
    .layoutWeight(1)
    .backgroundColor('#2F3136');
  }

  private getWordPageSize(): number {
    return 5;
  }

  private getWordBlocksForPreview(): WordPreviewBlock[] {
    if (this.wordPreviewBlocks.length > 0) {
      return this.wordPreviewBlocks;
    }
    const result: WordPreviewBlock[] = [];
    for (let index = 0; index < this.previewText.length; index++) {
      result.push(new WordPreviewBlock('text', this.previewText[index], ''));
    }
    return result;
  }

  private getWordPageCount(): number {
    const blockCount: number = this.getWordBlocksForPreview().length;
    if (blockCount <= 0) {
      return 1;
    }
    return Math.ceil(blockCount / this.getWordPageSize());
  }

  private getWordPageIndexes(): number[] {
    const pageCount: number = this.getWordPageCount();
    const result: number[] = [];
    for (let index = 0; index < pageCount; index++) {
      result.push(index);
    }
    return result;
  }

  private getWordPageBlocks(pageIndex: number): WordPreviewBlock[] {
    const blocks: WordPreviewBlock[] = this.getWordBlocksForPreview();
    const pageSize: number = this.getWordPageSize();
    const start: number = pageIndex * pageSize;
    const end: number = Math.min(start + pageSize, blocks.length);
    const result: WordPreviewBlock[] = [];
    for (let index = start; index < end; index++) {
      result.push(blocks[index]);
    }
    return result;
  }

  private getWordSearchHitCount(): number {
    const keyword: string = this.wordSearchKeyword.trim().toLowerCase();
    if (keyword === '') {
      return 0;
    }
    const blocks: WordPreviewBlock[] = this.getWordBlocksForPreview();
    let count: number = 0;
    for (let index = 0; index < blocks.length; index++) {
      if (blocks[index].type === 'text' && blocks[index].text.toLowerCase().indexOf(keyword) >= 0) {
        count++;
      }
    }
    return count;
  }

  private isWordTextMatched(text: string): boolean {
    const keyword: string = this.wordSearchKeyword.trim().toLowerCase();
    return keyword !== '' && text.toLowerCase().indexOf(keyword) >= 0;
  }

  private getWordPreviewMetaText(): string {
    const blocks: WordPreviewBlock[] = this.getWordBlocksForPreview();
    let imageCount: number = 0;
    let textCount: number = 0;
    for (let index = 0; index < blocks.length; index++) {
      if (blocks[index].type === 'image') {
        imageCount++;
      } else if (blocks[index].text !== '') {
        textCount++;
      }
    }
    if (imageCount > 0) {
      return `已解析 ${textCount} 段文字 · ${imageCount} 张图片`;
    }
    return `已解析 ${textCount} 段文字`;
  }
  @Builder
  private WordPreview(): void {
    Column() {
      Row() {
        Column() {
          Text('Word 预览')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor('#111827');

          Text(this.getWordPreviewMetaText())
            .fontSize(12)
            .fontColor('#6B7280')
            .margin({ top: 3 });
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start);

        Text(this.showWordSearch ? '收起搜索' : '搜索')
          .fontSize(13)
          .fontColor('#0A59F7')
          .padding({ left: 12, right: 12, top: 7, bottom: 7 })
          .backgroundColor('#EEF4FF')
          .borderRadius(16)
          .onClick(() => {
            this.showWordSearch = !this.showWordSearch;
          });
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 10, bottom: 10 })
      .backgroundColor(Color.White)
      .border({ width: { bottom: 1 }, color: '#EEF0F3' });

      if (this.showWordSearch) {
        Row() {
          TextInput({ placeholder: '搜索合同金额、日期、负责人...', text: this.wordSearchKeyword })
            .height(38)
            .layoutWeight(1)
            .fontSize(14)
            .backgroundColor('#F3F4F6')
            .borderRadius(19)
            .padding({ left: 14, right: 14 })
            .onChange((value: string) => {
              this.wordSearchKeyword = value;
            });

          Text(this.wordSearchKeyword.trim() === '' ? '0处' : `${this.getWordSearchHitCount()}处`)
            .fontSize(12)
            .fontColor('#6B7280')
            .margin({ left: 10 });
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 10 })
        .backgroundColor(Color.White);
      }

      Scroll() {
        Column() {
          if (this.getWordBlocksForPreview().length === 0) {
            Column() {
              Text(this.wordLoading ? '正在加载文档...' : '预览失败')
                .fontSize(18)
                .fontWeight(FontWeight.Medium)
                .fontColor('#111827')
                .margin({ bottom: 8 });

              Text(this.wordLoading ? '文档较大时需要一点时间生成预览' : '可能原因：文件损坏、格式暂不支持或附件源文件不存在')
                .fontSize(14)
                .fontColor('#6B7280')
                .lineHeight(22)
                .textAlign(TextAlign.Center)
                .width('100%');

              Button('用系统应用打开')
                .height(40)
                .margin({ top: 18 })
                .backgroundColor('#0A59F7')
                .fontColor(Color.White)
                .borderRadius(20)
                .onClick(() => {
                  this.openWithSystem();
                });
            }
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
            .width('100%')
            .height(360)
            .padding(24)
            .backgroundColor(Color.White)
            .borderRadius(10);
          } else {
            Column() {
              ForEach(this.getWordBlocksForPreview(), (item: WordPreviewBlock, index: number) => {
                if (item.type === 'image') {
                  Column() {
                    Image(item.imageUri)
                      .width('100%')
                      .height(230)
                      .objectFit(ImageFit.Contain)
                      .backgroundColor('#F8FAFC')
                      .borderRadius(6);
                  }
                  .width('100%')
                  .padding({ top: 8, bottom: 14 });
                } else {
                  Text(item.text)
                    .fontSize(16)
                    .fontWeight(FontWeight.Regular)
                    .fontColor('#111827')
                    .fontFamily('宋体')
                    .lineHeight(27)
                    .textAlign(TextAlign.Start)
                    .backgroundColor(this.isWordTextMatched(item.text) ? '#FFF3BF' : Color.White)
                    .borderRadius(4)
                    .padding(this.isWordTextMatched(item.text) ? { left: 4, right: 4, top: 2, bottom: 2 } : 0)
                    .margin({ bottom: 14 })
                    .width('100%');
                }
              }, (item: WordPreviewBlock, index: number) => `${index}-${item.type}-${item.text}-${item.imageUri}`)
            }
            .width('100%')
            .padding({ left: 22, right: 22, top: 28, bottom: 34 })
            .backgroundColor(Color.White)
            .borderRadius(10)
            .shadow({ radius: 8, color: '#14000000', offsetX: 0, offsetY: 2 });
          }
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 12, bottom: 24 });
      }
      .layoutWeight(1)
      .width('100%')
      .backgroundColor('#F3F5F8');

      Row() {
        Button('下载原文件')
          .layoutWeight(1)
          .height(44)
          .backgroundColor('#0A59F7')
          .fontColor(Color.White)
          .borderRadius(22)
          .onClick(() => {
            this.downloadAttachment();
          });

        Button('系统打开')
          .layoutWeight(1)
          .height(44)
          .margin({ left: 12 })
          .backgroundColor('#111827')
          .fontColor(Color.White)
          .borderRadius(22)
          .onClick(() => {
            this.openWithSystem();
          });
      }
      .padding({ left: 16, right: 16, top: 10, bottom: 14 })
      .backgroundColor(Color.White)
      .border({ width: { top: 1 }, color: '#EEF0F3' });
    }
    .width('100%')
    .layoutWeight(1)
    .backgroundColor('#F3F5F8');
  }  @Builder
  private PdfPreview(): void {
    Column() {
      if (this.pdfViewerUrl === '' || this.pdfViewerLoadFailed) {
        Column() {
          Image($r('app.media.ic_PDF'))
            .width(72)
            .height(72)
            .margin({ bottom: 18 });

          Text('PDF 预览加载失败')
            .fontSize(17)
            .fontWeight(FontWeight.Medium)
            .margin({ bottom: 8 });

          Text('请确认附件文件仍然存在，或重新下载后再打开')
            .fontSize(14)
            .fontColor('#6b7280')
            .textAlign(TextAlign.Center);
        }
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .width('100%')
        .height(500)
        .backgroundColor(Color.White)
        .borderRadius(8);
      } else {
        Web({ src: $rawfile('pdfjs/pdf_viewer.html'), controller: this.webController })
          .width('100%')
          .height(520)
          .backgroundColor('#2F3136')
          .javaScriptAccess(true)
          .fileAccess(true)
          .domStorageAccess(true)
          .onPageEnd(() => {
            this.loadPdfInWeb();
          })
          .onErrorReceive(() => {
            this.pdfViewerLoadFailed = true;
          });
      }    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 12, bottom: 16 });
  }

  @Builder
  private FileOpenPanel(): void {
    Column() {
      Image(this.getIconResource())
        .width(76)
        .height(76)
        .objectFit(ImageFit.Contain)
        .margin({ bottom: 18 });

      Text(this.attachmentName)
        .fontSize(18)
        .fontWeight(FontWeight.Medium)
        .textAlign(TextAlign.Center)
        .margin({ bottom: 8 });

      Text(this.sourceUri !== '' ? '本地文档已随邮件保存，点击下方按钮用系统应用查看原文件' : '暂无可预览内容，点击下方按钮打开原文件')
        .fontSize(14)
        .fontColor('#6b7280')
        .textAlign(TextAlign.Center)
        .margin({ bottom: 24 });

      Button('打开原文件')
        .width('100%')
        .height(44)
        .backgroundColor('#0A59F7')
        .fontColor(Color.White)
        .borderRadius(22)
        .onClick(() => {
          this.openWithSystem();
        });
    }
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .width('100%')
    .height(430)
    .padding(24)
    .margin({ left: 16, right: 16, top: 16 })
    .backgroundColor(Color.White)
    .borderRadius(8);
  }

  build() {
    NavDestination() {
      Column() {
        this.Header();
        this.FileInfo();

        if (this.attachmentType === 'image') {
          this.ImagePreview();
        } else if (this.isWordAttachment() || this.isPlainTextAttachment()) {
          this.WordPreview();
        } else if (this.hasPagePreview()) {
          this.DocumentPreview();
        } else if (this.isPdfAttachment()) {
          this.PdfPreview();
        } else {
          this.FileOpenPanel();
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#F5F6F8');
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      const param: MailAttachmentPreviewParam = ctx.pathInfo.param as MailAttachmentPreviewParam;
      this.attachmentId = param.id;
      this.attachmentType = param.type;
      this.attachmentName = param.name;
      this.attachmentDescription = param.description;
      this.attachmentSize = param.fileSize;
      this.attachmentResource = param.resourceName;
      this.rawFilePath = param.rawFilePath;
      this.mimeType = param.mimeType;
      this.previewRawFilePath = param.previewRawFilePath;
      this.previewRawFilePaths = param.previewRawFilePaths;
      this.sourceUri = param.sourceUri;
      this.downloaded = MailStore.isAttachmentDownloaded(param.id);
      if (this.isWordAttachment()) {
        this.wordPreviewBlocks = [];
        this.previewText = this.loadWordPreviewText();
        if (this.getWordBlocksForPreview().length === 0) {
          this.loadCompressedWordPreviewText();
        }
      } else if (this.isPlainTextAttachment()) {
        this.previewText = this.loadPlainTextPreviewText();
      } else {
        this.previewText = param.previewText;
      }
      if (this.isPdfAttachment()) {
        this.pdfViewerLoadFailed = false;
        this.pdfViewerUrl = this.buildPdfViewerUrl();
      }
    });
  }
}



