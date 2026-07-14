/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 */

export interface ContactInfo {
  id: number;
  name: string;
  phone: string;
  email: string;
  department: string;
  position: string;
  location: string;
  icon: string;
  starred: boolean;
}

const CONTACT_REFRESH_KEY: string = 'contactRefreshVersion';
AppStorage.setOrCreate(CONTACT_REFRESH_KEY, 0);

const contactList: ContactInfo[] = [
  {
    id: 1,
    name: 'Lily',
    phone: '15980001001',
    email: 'lily@smart-office.demo',
    department: '产品部',
    position: '产品经理',
    location: '南京研发中心 A 座',
    icon: 'app.media.Lily',
    starred: true
  },
  {
    id: 2,
    name: 'Tom',
    phone: '15980001002',
    email: 'tom@smart-office.demo',
    department: '行政部',
    position: '行政专员',
    location: '南京研发中心 B 座',
    icon: 'app.media.Tom',
    starred: false
  },
  {
    id: 3,
    name: 'Joye',
    phone: '15980001003',
    email: 'joye@smart-office.demo',
    department: '研发部',
    position: 'HarmonyOS 开发',
    location: '南京研发中心 C 座',
    icon: 'app.media.Joye',
    starred: false
  },
  {
    id: 4,
    name: 'Angela',
    phone: '15980001004',
    email: 'angela@smart-office.demo',
    department: '市场部',
    position: '市场运营',
    location: '上海办事处',
    icon: 'app.media.Angela',
    starred: false
  },
  {
    id: 5,
    name: 'Kate',
    phone: '15980001005',
    email: 'kate@smart-office.demo',
    department: '财务部',
    position: '财务审批',
    location: '南京研发中心 A 座',
    icon: 'app.media.Kate',
    starred: true
  },
  {
    id: 6,
    name: 'Ben',
    phone: '15980001006',
    email: 'ben@smart-office.demo',
    department: '安全合规部',
    position: '安全管理员',
    location: '深圳总部',
    icon: 'app.media.avatar1',
    starred: false
  }
];

export function getContactList(): ContactInfo[] {
  return contactList;
}

export function searchContactList(keyword: string): ContactInfo[] {
  const value: string = keyword.trim().toLowerCase();
  if (value.length === 0) {
    return contactList;
  }
  return contactList.filter((item: ContactInfo) => {
    return item.name.toLowerCase().indexOf(value) >= 0 ||
      item.department.toLowerCase().indexOf(value) >= 0 ||
      item.position.toLowerCase().indexOf(value) >= 0 ||
      item.phone.indexOf(value) >= 0;
  });
}

export function getContactById(id: number): ContactInfo | undefined {
  return contactList.find((item: ContactInfo) => item.id === id);
}

function notifyContactChanged(): void {
  const currentValue: number | undefined = AppStorage.get(CONTACT_REFRESH_KEY) as number | undefined;
  const nextValue: number = typeof currentValue === 'number' ? currentValue + 1 : 1;
  AppStorage.set(CONTACT_REFRESH_KEY, nextValue);
}

export function toggleContactStar(id: number): boolean {
  const contact = getContactById(id);
  if (contact) {
    contact.starred = !contact.starred;
    notifyContactChanged();
    return contact.starred;
  }
  return false;
}

export function createContact(contact: ContactInfo): ContactInfo {
  const newId: number = Date.now();
  const newContact: ContactInfo = {
    id: newId,
    name: contact.name,
    phone: contact.phone,
    email: contact.email,
    department: contact.department,
    position: contact.position,
    location: contact.location,
    icon: contact.icon,
    starred: contact.starred
  };
  contactList.unshift(newContact);
  notifyContactChanged();
  return newContact;
}

export function updateContact(contact: ContactInfo): void {
  for (let i = 0; i < contactList.length; i++) {
    if (contactList[i].id === contact.id) {
      contactList[i].name = contact.name;
      contactList[i].phone = contact.phone;
      contactList[i].email = contact.email;
      contactList[i].department = contact.department;
      contactList[i].position = contact.position;
      contactList[i].location = contact.location;
      contactList[i].icon = contact.icon;
      contactList[i].starred = contact.starred;
      notifyContactChanged();
      return;
    }
  }
}
