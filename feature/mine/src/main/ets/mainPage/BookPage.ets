/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 */

import { ContactInfo, createContact, getContactById, updateContact } from '../common/ContactStore';

export class ContactEditParam {
  id: number = 0;
  isEdit: boolean = false;

  constructor(id: number = 0, isEdit: boolean = false) {
    this.id = id;
    this.isEdit = isEdit;
  }
}

function getStatusHeight(): number {
  const value: number | undefined = AppStorage.get('statusHeight') as number | undefined;
  return value ? value : 0;
}

@Component
export struct BookPage {
  @Consume('pageInfos') pageInfos: NavPathStack;

  @State private contactId: number = 0;
  @State private isEdit: boolean = false;
  @State private name: string = '';
  @State private phone: string = '';
  @State private email: string = '';
  @State private department: string = '';
  @State private jobTitle: string = '';
  @State private location: string = '';
  @State private starred: boolean = false;

  private loadContact(id: number): void {
    const contact: ContactInfo | undefined = getContactById(id);
    if (!contact) {
      return;
    }

    this.name = contact.name;
    this.phone = contact.phone;
    this.email = contact.email;
    this.department = contact.department;
    this.jobTitle = contact.position;
    this.location = contact.location;
    this.starred = contact.starred;
  }

  private validateForm(): boolean {
    if (this.name.trim() === '' || this.phone.trim() === '' || this.email.trim() === '') {
      try {
        this.getUIContext().getPromptAction().showToast({
          message: '姓名、手机号、邮箱不能为空',
          duration: 1200
        });
      } catch (error) {
      }
      return false;
    }
    return true;
  }

  private saveContact(): void {
    if (!this.validateForm()) {
      return;
    }

    const payload: ContactInfo = {
      id: this.contactId,
      name: this.name.trim(),
      phone: this.phone.trim(),
      email: this.email.trim(),
      department: this.department.trim(),
      position: this.jobTitle.trim(),
      location: this.location.trim(),
      icon: 'app.media.avatar1',
      starred: this.starred
    };

    if (this.isEdit) {
      updateContact(payload);
    } else {
      createContact(payload);
    }

    try {
      this.getUIContext().getPromptAction().showToast({
        message: this.isEdit ? '联系人已更新' : '联系人已新增',
        duration: 1200
      });
    } catch (error) {
    }

    this.pageInfos.pop();
  }

  @Builder
  private HeaderBuilder(): void {
    Column() {
      Row() {
        Image($r('app.media.back'))
          .width(28)
          .height(28)
          .margin({ left: 12 })
          .onClick(() => {
            this.pageInfos.pop();
          });

        Text(this.isEdit ? '编辑联系人' : '新增联系人')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .layoutWeight(1)
          .textAlign(TextAlign.Center);

        Text('保存')
          .fontSize(14)
          .fontColor(Color.White)
          .margin({ right: 12 })
          .onClick(() => {
            this.saveContact();
          });
      }
      .width('100%')
      .height(44)
      .backgroundColor(Color.Black);
    }
    .width('100%')
    .padding({ top: getStatusHeight() })
    .backgroundColor(Color.Black);
  }

  @Builder
  private InputRow(label: string, value: string, placeholder: string, onChange: (value: string) => void): void {
    Row() {
      Text(label)
        .fontSize(15)
        .fontColor('#666666')
        .width(72);

      TextInput({ text: value, placeholder: placeholder })
        .layoutWeight(1)
        .height(42)
        .backgroundColor(Color.White)
        .fontColor('#182431')
        .onChange((text: string) => {
          onChange(text);
        });
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 10, bottom: 10 });
  }

  build() {
    NavDestination() {
      Column() {
        this.HeaderBuilder();

        Column({ space: 10 }) {
          Column() {
            this.InputRow('姓名', this.name, '请输入姓名', (value: string) => {
              this.name = value;
            });
            Divider().color('#EEEEEE');

            this.InputRow('手机号', this.phone, '请输入手机号', (value: string) => {
              this.phone = value;
            });
            Divider().color('#EEEEEE');

            this.InputRow('邮箱', this.email, '请输入邮箱', (value: string) => {
              this.email = value;
            });
            Divider().color('#EEEEEE');

            this.InputRow('部门', this.department, '请输入部门', (value: string) => {
              this.department = value;
            });
            Divider().color('#EEEEEE');

            this.InputRow('职位', this.jobTitle, '请输入职位', (value: string) => {
              this.jobTitle = value;
            });
            Divider().color('#EEEEEE');

            this.InputRow('地点', this.location, '请输入办公地点', (value: string) => {
              this.location = value;
            });
          }
          .width('92%')
          .backgroundColor(Color.White)
          .borderRadius(10);

          Row() {
            Text('设为常用联系人')
              .fontSize(15)
              .fontColor('#182431')
              .layoutWeight(1);

            Toggle({ type: ToggleType.Switch, isOn: this.starred })
              .onChange((isOn: boolean) => {
                this.starred = isOn;
              });
          }
          .width('92%')
          .height(56)
          .padding({ left: 14, right: 14 })
          .backgroundColor(Color.White)
          .borderRadius(10)
          .alignItems(VerticalAlign.Center);

          Button(this.isEdit ? '保存修改' : '新增联系人')
            .width('92%')
            .backgroundColor('#1b0b64')
            .fontColor(Color.White)
            .onClick(() => {
              this.saveContact();
            });
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ top: 14, bottom: 12 })
        .backgroundColor('#F5F7FA')
        .alignItems(HorizontalAlign.Center);
      }
      .width('100%')
      .height('100%');
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      try {
        const param: ContactEditParam = ctx?.pathInfo?.param as ContactEditParam;
        if (param) {
          this.contactId = param.id;
          this.isEdit = param.isEdit;
          if (this.isEdit && this.contactId > 0) {
            this.loadContact(this.contactId);
          }
        }
      } catch (error) {
      }
    });
  }
}
