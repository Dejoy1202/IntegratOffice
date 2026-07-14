/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

let date = new Date();
const CALENDAR_EXTERNAL_QUEUE_KEY: string = 'calendarExternalQueue';
const CALENDAR_REFRESH_KEY: string = 'calendarRefreshVersion';
AppStorage.setOrCreate(CALENDAR_EXTERNAL_QUEUE_KEY, '[]');
AppStorage.setOrCreate(CALENDAR_REFRESH_KEY, 0);

let str = `${date.getFullYear()}`;
if (date.getMonth() + 1 >= 10) {
  str = `${str}-${date.getMonth() + 1}`;
} else {
  str = `${str}-0${date.getMonth() + 1}`;
}
let gus = `${str}-10`;
let mon = str;
if (date.getDate() >= 10) {
  str = `${str}-${date.getDate()}`;
  mon = `${mon}-${date.getDate() - 1}`;
} else {
  str = `${str}-0${date.getDate()}`;
  if (date.getDate() !== 1) {
    mon = `${mon}-0${date.getDate() - 1}`;
  }
}

//日历info
class CalendarInfo {
  id: number = 0;
  startTime?: string = ''; //头像
  endTime?: string = ''; //标题
  title?: string = ''; //标题
  date?: string = ''; //年月日

  constructor(id: number, startTime?: string, endTime?: string, title?: string, date?: string) {
    this.id = id;
    this.startTime = startTime;
    this.endTime = endTime;
    this.title = title;
    this.date = date;
  }
}

//日历列表数据
const calendarInfoList: CalendarInfo[] = [
  new CalendarInfo(1, '14:00', '15:00', '视频会议-10', `${str}`),
  new CalendarInfo(2, '15:00', '16:00', '视频会议-11', `${str}`),
  new CalendarInfo(3, '16:00', '17:00', '视频会议-13', `${str}`),
  new CalendarInfo(4, '17:00', '18:00', '视频会议-14', `${str}`),
  new CalendarInfo(5, '20:40', '21:00', '视频会议-15', `${str}`),
  new CalendarInfo(6, '19:00', '20:00', '视频会议-16', `${mon}`),
  new CalendarInfo(7, '20:00', '21:00', '视频会议-17', `${mon}`),
  new CalendarInfo(8, '21:00', '22:00', '视频会议-18', `${mon}`),
  new CalendarInfo(9, '22:00', '23:00', '视频会议-19', `${gus}`),
  new CalendarInfo(10, '23:00', '23:30', '视频会议-20', `${gus}`),
];

interface ExternalCalendarPayload {
  id: number;
  title: string;
  date: string;
  startTime: string;
  endTime: string;
}

function notifyCalendarChanged(): void {
  const currentValue: number | undefined = AppStorage.get(CALENDAR_REFRESH_KEY) as number | undefined;
  const nextValue: number = typeof currentValue === 'number' ? currentValue + 1 : 1;
  AppStorage.set(CALENDAR_REFRESH_KEY, nextValue);
}

function syncExternalCalendarInfos(): void {
  const rawValue: string | undefined = AppStorage.get(CALENDAR_EXTERNAL_QUEUE_KEY) as string | undefined;
  if (!rawValue || rawValue === '[]') {
    return;
  }

  let payloadList: ExternalCalendarPayload[] = [];
  try {
    payloadList = JSON.parse(rawValue) as ExternalCalendarPayload[];
  } catch (error) {
    AppStorage.set(CALENDAR_EXTERNAL_QUEUE_KEY, '[]');
    return;
  }

  if (payloadList.length === 0) {
    AppStorage.set(CALENDAR_EXTERNAL_QUEUE_KEY, '[]');
    return;
  }

  for (let i = 0; i < payloadList.length; i++) {
    const item: ExternalCalendarPayload = payloadList[i];
    const exists: boolean = calendarInfoList.some((calendar: CalendarInfo) => calendar.id === item.id);
    if (exists) {
      continue;
    }
    calendarInfoList.push(new CalendarInfo(item.id, item.startTime, item.endTime, item.title, item.date));
  }

  AppStorage.set(CALENDAR_EXTERNAL_QUEUE_KEY, '[]');
  notifyCalendarChanged();
}

function getCalendarInfoList(): CalendarInfo[] {
  syncExternalCalendarInfos();
  return calendarInfoList;
}

function getCalendarInfoByDate(date: string): CalendarInfo[] {
  syncExternalCalendarInfos();
  return calendarInfoList.filter((item: CalendarInfo) => item.date === date);
}

function addCalendarInfo(startTime: string, endTime: string, title: string, date: string): CalendarInfo {
  const item: CalendarInfo = new CalendarInfo(Date.now(), startTime, endTime, title, date);
  calendarInfoList.push(item);
  notifyCalendarChanged();
  return item;
}

function deleteCalendarInfo(id: number): void {
  const index = calendarInfoList.findIndex((item: CalendarInfo) => item.id === id);
  if (index >= 0) {
    calendarInfoList.splice(index, 1);
    notifyCalendarChanged();
  }
}

function getTodayCalendarCount(): number {
  syncExternalCalendarInfos();
  return getCalendarInfoByDate(str).length;
}

export {
  addCalendarInfo,
  CalendarInfo,
  calendarInfoList,
  deleteCalendarInfo,
  getCalendarInfoByDate,
  getCalendarInfoList,
  getTodayCalendarCount
};
