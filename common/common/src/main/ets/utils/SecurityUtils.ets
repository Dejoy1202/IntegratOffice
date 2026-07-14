/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0
 */

const WATERMARK_KEY: string = 'securityDynamicWatermark';
const MASK_KEY: string = 'securityMaskSensitive';
const SHIELD_KEY: string = 'securitySensitiveShield';

export type SensitiveLevel = 'low' | 'medium' | 'high';

export function ensureSecurityDefaults(): void {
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

export function isSecurityEnabled(key: string, defaultValue: boolean = true): boolean {
  ensureSecurityDefaults();
  const value = AppStorage.get(key) as boolean;
  if (typeof value === 'boolean') {
    return value;
  }
  return defaultValue;
}

export function getWatermarkEnabled(): boolean {
  return isSecurityEnabled(WATERMARK_KEY, true);
}

export function getMaskEnabled(): boolean {
  return isSecurityEnabled(MASK_KEY, true);
}

export function getShieldEnabled(): boolean {
  return isSecurityEnabled(SHIELD_KEY, true);
}

export function setSecurityEnabled(key: string, value: boolean): void {
  AppStorage.setOrCreate(key, value);
}

export function getWatermarkKey(): string {
  return WATERMARK_KEY;
}

export function getMaskKey(): string {
  return MASK_KEY;
}

export function getShieldKey(): string {
  return SHIELD_KEY;
}

export function maskPhone(value: string): string {
  if (value.length < 7) {
    return value;
  }
  return `${value.slice(0, 3)}****${value.slice(value.length - 4)}`;
}

export function maskEmail(value: string): string {
  const atIndex = value.indexOf('@');
  if (atIndex <= 1) {
    return value;
  }
  return `${value.slice(0, 1)}***${value.slice(atIndex - 1)}`;
}

export function maskName(value: string): string {
  if (value.length <= 1) {
    return value;
  }
  return `${value.slice(0, 1)}*${value.slice(value.length - 1)}`;
}

export function maskGenericText(value: string): string {
  return value
    .replace(/1\d{10}/g, (match: string) => maskPhone(match))
    .replace(/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/g, (match: string) => maskEmail(match))
    .replace(/\b\d{15,18}[0-9Xx]?\b/g, (match: string) => `${match.slice(0, 3)}********${match.slice(match.length - 3)}`);
}

export function buildWatermarkText(scene: string): string {
  const date: Date = new Date();
  const hour: string = date.getHours() < 10 ? `0${date.getHours()}` : `${date.getHours()}`;
  const minute: string = date.getMinutes() < 10 ? `0${date.getMinutes()}` : `${date.getMinutes()}`;
  return `智能办公 ${scene} ${hour}:${minute}`;
}

export function getSensitiveLevel(text: string): SensitiveLevel {
  if (!text || text.trim() === '') {
    return 'low';
  }

  const hasPhone: boolean = /1\d{10}/.test(text);
  const hasEmail: boolean = /[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/.test(text);
  const hasIdCard: boolean = /\b\d{15,18}[0-9Xx]?\b/.test(text);
  const hasMoney: boolean = /(\d+\s*元|\d+\s*万元|预算|金额|报价)/.test(text);
  const hasApproval: boolean = /(审批|验收|合同|采购|交付|上线|客户资料)/.test(text);

  if (hasIdCard || (hasPhone && hasEmail) || (hasMoney && hasApproval)) {
    return 'high';
  }

  if (hasPhone || hasEmail || hasMoney || hasApproval) {
    return 'medium';
  }

  return 'low';
}

@Component
export struct SecurityWatermark {
  scene: string = '安全模式';

  build() {
    if (getWatermarkEnabled()) {
      Column() {
        Text(buildWatermarkText(this.scene))
          .fontSize(22)
          .fontColor('#22000000')
          .rotate({ z: 1, angle: -18 })
          .margin({ bottom: 120, left: -40 });
        Text(buildWatermarkText(this.scene))
          .fontSize(22)
          .fontColor('#22000000')
          .rotate({ z: 1, angle: -18 });
        Text(buildWatermarkText(this.scene))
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
}
