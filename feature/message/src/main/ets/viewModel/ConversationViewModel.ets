/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 */

import { common, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const CONVERSATION_REFRESH_KEY: string = 'conversationRefreshVersion';
AppStorage.setOrCreate(CONVERSATION_REFRESH_KEY, 0);

export interface ConversationDataInterface {
  id: string;
  name: string;
  msg: string;
  time: string;
  icon: Resource;
  unreadCount: number;
  isGroup: boolean;
  hidden: boolean;
}

export interface ConversationMessage {
  id: string;
  sender: string;
  content: string;
  time: string;
  isReceived: boolean;
  type: string;
}

const DEFAULT_AVATAR: Resource = $r('app.media.avatar1');

function getCurrentTime(): string {
  const date = new Date();
  const hour = formatTimeNumber(date.getHours());
  const minute = formatTimeNumber(date.getMinutes());
  return `${hour}:${minute}`;
}

function formatTimeNumber(value: number): string {
  return value < 10 ? `0${value}` : `${value}`;
}

export let conversationListData: ConversationDataInterface[] = [
  {
    id: 'c_001',
    name: '产品评审群',
    msg: '明天 10:00 评审新版工作台原型',
    time: '09:30',
    icon: $r('app.media.team_a'),
    unreadCount: 2,
    isGroup: true,
    hidden: false
  },
  {
    id: 'c_002',
    name: 'Lily',
    msg: '需求文档我已经补充到附件里了',
    time: '昨天',
    icon: $r('app.media.Lily'),
    unreadCount: 0,
    isGroup: false,
    hidden: false
  },
  {
    id: 'c_003',
    name: 'Tom',
    msg: '收到，我下午处理审批',
    time: '周一',
    icon: $r('app.media.Tom'),
    unreadCount: 0,
    isGroup: false,
    hidden: false
  }
];

const conversationMessageMap: Map<string, ConversationMessage[]> = new Map<string, ConversationMessage[]>([
  ['产品评审群', [
    {
      id: 'm_001',
      sender: '产品评审群',
      content: '市场部 2026 年智能办公工作台宣传规划.pdf',
      time: '09:12',
      isReceived: true,
      type: 'document'
    },
    {
      id: 'm_002',
      sender: '产品评审群',
      content: '明天 10:00 评审新版工作台原型，请大家提前看邮件里的需求摘要。',
      time: '09:30',
      isReceived: true,
      type: 'text'
    }
  ]],
  ['Lily', [
    {
      id: 'm_003',
      sender: 'Lily',
      content: '需求文档我已经补充到附件里了，你看下审批流程那里还要不要加一个状态标签。',
      time: '昨天',
      isReceived: true,
      type: 'text'
    }
  ]],
  ['Tom', [
    {
      id: 'm_004',
      sender: 'Tom',
      content: '收到，我下午处理审批。',
      time: '周一',
      isReceived: true,
      type: 'text'
    }
  ]]
]);

function findConversationIndex(name: string): number {
  return conversationListData.findIndex((item: ConversationDataInterface) => item.name === name);
}

function notifyConversationChanged(): void {
  const currentValue: number | undefined = AppStorage.get(CONVERSATION_REFRESH_KEY) as number | undefined;
  const nextValue: number = typeof currentValue === 'number' ? currentValue + 1 : 1;
  AppStorage.set(CONVERSATION_REFRESH_KEY, nextValue);
}

export function getConversationListData(): ConversationDataInterface[] {
  const result: ConversationDataInterface[] = [];
  for (let i = 0; i < conversationListData.length; i++) {
    if (!conversationListData[i].hidden) {
      result.push(conversationListData[i]);
    }
  }
  return result;
}

export function deleteConversation(name: string): void {
  const index = findConversationIndex(name);
  if (index >= 0) {
    conversationListData[index].hidden = true;
    notifyConversationChanged();
  }
}

export function getConversationMessages(name: string): ConversationMessage[] {
  if (!conversationMessageMap.has(name)) {
    conversationMessageMap.set(name, []);
  }
  return conversationMessageMap.get(name) as ConversationMessage[];
}

export function ensureConversation(name: string): ConversationDataInterface {
  const existedIndex = findConversationIndex(name);
  if (existedIndex >= 0) {
    if (conversationListData[existedIndex].hidden) {
      conversationListData[existedIndex].hidden = false;
      notifyConversationChanged();
    }
    return conversationListData[existedIndex];
  }

  const conversation: ConversationDataInterface = {
    id: `c_${Date.now()}`,
    name: name,
    msg: '新会话已创建',
    time: getCurrentTime(),
    icon: DEFAULT_AVATAR,
    unreadCount: 0,
    isGroup: false,
    hidden: false
  };
  conversationListData.unshift(conversation);
  if (!conversationMessageMap.has(name)) {
    conversationMessageMap.set(name, []);
  }
  notifyConversationChanged();
  return conversation;
}

export function clearConversationUnread(name: string): void {
  const index = findConversationIndex(name);
  if (index >= 0) {
    if (conversationListData[index].unreadCount !== 0) {
      conversationListData[index].unreadCount = 0;
      notifyConversationChanged();
    }
  }
}

export function sendConversationMessage(name: string, content: string): ConversationMessage {
  ensureConversation(name);
  const message: ConversationMessage = {
    id: `m_${Date.now()}`,
    sender: '我',
    content: content,
    time: getCurrentTime(),
    isReceived: false,
    type: 'text'
  };
  const messages = getConversationMessages(name);
  messages.push(message);

  const index = findConversationIndex(name);
  if (index >= 0) {
    conversationListData[index].msg = content;
    conversationListData[index].time = message.time;
    const current: ConversationDataInterface = conversationListData[index];
    conversationListData.splice(index, 1);
    conversationListData.unshift(current);
  }
  notifyConversationChanged();
  return message;
}

export function createConversation(nameList: string[]): ConversationDataInterface {
  const title = nameList.length > 1 ? nameList.join('、') : nameList[0];
  const existedIndex = findConversationIndex(title);
  if (existedIndex >= 0) {
    return conversationListData[existedIndex];
  }

  const conversation: ConversationDataInterface = {
    id: `c_${Date.now()}`,
    name: title,
    msg: '新会话已创建',
    time: getCurrentTime(),
    icon: DEFAULT_AVATAR,
    unreadCount: 0,
    isGroup: nameList.length > 1,
    hidden: false
  };
  conversationListData.unshift(conversation);
  conversationMessageMap.set(title, [
    {
      id: `m_${Date.now()}_welcome`,
      sender: title,
      content: `已创建与 ${title} 的协同会话，可以开始沟通工作事项。`,
      time: conversation.time,
      isReceived: true,
      type: 'text'
    }
  ]);
  notifyConversationChanged();
  return conversation;
}

export class ConversationViewModel {
  public startAppletAbility(context: common.UIAbilityContext, index: number): void {
    const want: Want = {
      bundleName: context.applicationInfo.name,
      abilityName: 'AppletAbility',
      parameters: {
        position: index
      }
    };
    try {
      context.startAbility(want, (err: BusinessError) => {
        if (err.code) {
        }
      });
    } catch (error) {
      hilog.error(0x00004, 'ConversationViewModel', '%{public}s', error);
    }
  }

  public startDocumentAbility(context: common.UIAbilityContext, index: number): void {
    const want: Want = {
      bundleName: context.applicationInfo.name,
      abilityName: 'DocumentAbility',
      parameters: {
        position: index
      }
    };
    try {
      context.startAbility(want, (err: BusinessError) => {
        if (err.code) {
        }
      });
    } catch (error) {
    }
  }
}
