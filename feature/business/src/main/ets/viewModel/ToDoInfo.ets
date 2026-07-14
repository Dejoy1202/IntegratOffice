/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 */
const TODO_REFRESH_KEY: string = 'todoRefreshVersion';
const TODO_PENDING_COUNT_KEY: string = 'todoPendingCount';
const TODO_APPROVED_COUNT_KEY: string = 'todoApprovedCount';
const TODO_REJECTED_COUNT_KEY: string = 'todoRejectedCount';
const TODO_EXTERNAL_QUEUE_KEY: string = 'todoExternalQueue';
AppStorage.setOrCreate(TODO_REFRESH_KEY, 0);
AppStorage.setOrCreate(TODO_PENDING_COUNT_KEY, 0);
AppStorage.setOrCreate(TODO_APPROVED_COUNT_KEY, 0);
AppStorage.setOrCreate(TODO_REJECTED_COUNT_KEY, 0);
AppStorage.setOrCreate(TODO_EXTERNAL_QUEUE_KEY, '[]');

export class ToDoInfo {
  id: number = 0;
  img?: Resource;
  title: string = '';
  detail: string = '';
  time: string = '';
  applicant: string = '';
  department: string = '';
  type: string = '';
  amount: string = '';
  reason: string = '';
  submitTime: string = '';
  approver: string = '';
  status: string = 'pending';
}

export const toDoInfoList: ToDoInfo[] = [
  {
    id: 1,
    img: $r('app.media.mi_people'),
    title: '差旅报销审批',
    detail: 'Lily 提交上海客户拜访交通报销',
    time: '05/18',
    applicant: 'Lily',
    department: '产品部',
    type: '费用报销',
    amount: '1280 元',
    reason: '上海客户现场沟通智能办公工作台需求，包含往返交通及市内交通费用。',
    submitTime: '2026-05-18 09:20',
    approver: '当前登录用户',
    status: 'pending'
  },
  {
    id: 2,
    img: $r('app.media.mi_people'),
    title: '请假审批',
    detail: 'Tom 提交 1 天事假申请',
    time: '05/18',
    applicant: 'Tom',
    department: '行政部',
    type: '请假申请',
    amount: '1 天',
    reason: '处理个人事务，已完成当日工作交接。',
    submitTime: '2026-05-18 10:05',
    approver: '当前登录用户',
    status: 'pending'
  },
  {
    id: 3,
    img: $r('app.media.mi_people'),
    title: '采购审批',
    detail: 'Joye 申请购买测试设备',
    time: '05/17',
    applicant: 'Joye',
    department: '研发部',
    type: '采购申请',
    amount: '3560 元',
    reason: '用于 HarmonyOS NEXT 多设备协同功能测试，覆盖手机和平板场景。',
    submitTime: '2026-05-17 16:40',
    approver: '当前登录用户',
    status: 'pending'
  },
  {
    id: 4,
    img: $r('app.media.mi_people'),
    title: '会议室申请',
    detail: 'Angela 预约大会议室进行方案评审',
    time: '05/16',
    applicant: 'Angela',
    department: '市场部',
    type: '资源预约',
    amount: '2 小时',
    reason: '组织安全智能协同工作台创新功能评审会议。',
    submitTime: '2026-05-16 14:30',
    approver: '当前登录用户',
    status: 'approved'
  }
];

interface ExternalTodoPayload {
  id: number;
  title: string;
  detail: string;
}

function syncExternalTodos(): void {
  const rawValue: string | undefined = AppStorage.get(TODO_EXTERNAL_QUEUE_KEY) as string | undefined;
  if (!rawValue || rawValue === '[]') {
    return;
  }

  let payloadList: ExternalTodoPayload[] = [];
  try {
    payloadList = JSON.parse(rawValue) as ExternalTodoPayload[];
  } catch (error) {
    AppStorage.set(TODO_EXTERNAL_QUEUE_KEY, '[]');
    return;
  }

  if (payloadList.length === 0) {
    AppStorage.set(TODO_EXTERNAL_QUEUE_KEY, '[]');
    return;
  }

  const now: Date = new Date();
  const month: string = `${now.getMonth() + 1}`.padStart(2, '0');
  const day: string = `${now.getDate()}`.padStart(2, '0');
  const hour: string = `${now.getHours()}`.padStart(2, '0');
  const minute: string = `${now.getMinutes()}`.padStart(2, '0');

  for (let i = 0; i < payloadList.length; i++) {
    const item: ExternalTodoPayload = payloadList[i];
    const exists: boolean = toDoInfoList.some((todo: ToDoInfo) => todo.id === item.id);
    if (exists) {
      continue;
    }

    toDoInfoList.unshift({
      id: item.id,
      img: $r('app.media.mi_people'),
      title: item.title,
      detail: item.detail,
      time: `${month}/${day}`,
      applicant: 'AI助手',
      department: '智能办公',
      type: '邮件待办',
      amount: '',
      reason: '由 AI 邮件总结一键生成',
      submitTime: `${now.getFullYear()}-${month}-${day} ${hour}:${minute}`,
      approver: '当前登录用户',
      status: 'pending'
    });
  }

  AppStorage.set(TODO_EXTERNAL_QUEUE_KEY, '[]');
  syncToDoStats();
}

export function getToDoInfoList(): ToDoInfo[] {
  syncExternalTodos();
  return toDoInfoList;
}

export function getToDoInfoById(id: number): ToDoInfo | undefined {
  syncExternalTodos();
  return toDoInfoList.find((item: ToDoInfo) => item.id === id);
}

function syncToDoStats(): void {
  AppStorage.set(TODO_PENDING_COUNT_KEY, getPendingToDoCount());
  AppStorage.set(TODO_APPROVED_COUNT_KEY, getApprovedToDoCount());
  AppStorage.set(TODO_REJECTED_COUNT_KEY, getRejectedToDoCount());
}

export function updateToDoStatus(id: number, status: string): void {
  const item = getToDoInfoById(id);
  if (item) {
    item.status = status;
    const currentValue: number | undefined = AppStorage.get(TODO_REFRESH_KEY) as number | undefined;
    const nextValue: number = typeof currentValue === 'number' ? currentValue + 1 : 1;
    AppStorage.set(TODO_REFRESH_KEY, nextValue);
    syncToDoStats();
  }
}

export function getPendingToDoCount(): number {
  syncExternalTodos();
  return toDoInfoList.filter((item: ToDoInfo) => item.status === 'pending').length;
}

export function getApprovedToDoCount(): number {
  syncExternalTodos();
  return toDoInfoList.filter((item: ToDoInfo) => item.status === 'approved').length;
}

export function getRejectedToDoCount(): number {
  syncExternalTodos();
  return toDoInfoList.filter((item: ToDoInfo) => item.status === 'rejected').length;
}

export function getStatusText(status: string): string {
  if (status === 'approved') {
    return '已通过';
  }
  if (status === 'rejected') {
    return '已驳回';
  }
  return '待审批';
}

export function getStatusColor(status: string): string {
  if (status === 'approved') {
    return '#16A34A';
  }
  if (status === 'rejected') {
    return '#DC2626';
  }
  return '#0A59F7';
}

syncToDoStats();
