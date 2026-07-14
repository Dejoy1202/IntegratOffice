/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 */

import {
  ensureSecurityDefaults,
  getMaskEnabled,
  getMaskKey,
  getShieldEnabled,
  getShieldKey,
  getWatermarkEnabled,
  getWatermarkKey,
  setSecurityEnabled
} from '@temp/common';

const PROFILE_NICKNAME_KEY: string = 'profileNickname';
const PROFILE_NAME_KEY: string = 'profileName';
const PROFILE_ID_CARD_KEY: string = 'profileIdCard';
const PROFILE_AGE_KEY: string = 'profileAge';
const PROFILE_GENDER_KEY: string = 'profileGender';
const PROFILE_REGION_KEY: string = 'profileRegion';
const PROFILE_EDUCATION_KEY: string = 'profileEducation';
const PROFILE_JOB_KEY: string = 'profileJob';
const PROFILE_HOBBY_KEY: string = 'profileHobby';

function ensureProfilePersistence(): void {
  PersistentStorage.persistProp(PROFILE_NICKNAME_KEY, '沉默是金');
  PersistentStorage.persistProp(PROFILE_NAME_KEY, '');
  PersistentStorage.persistProp(PROFILE_ID_CARD_KEY, '');
  PersistentStorage.persistProp(PROFILE_AGE_KEY, '');
  PersistentStorage.persistProp(PROFILE_GENDER_KEY, '女');
  PersistentStorage.persistProp(PROFILE_REGION_KEY, '');
  PersistentStorage.persistProp(PROFILE_EDUCATION_KEY, '');
  PersistentStorage.persistProp(PROFILE_JOB_KEY, '');
  PersistentStorage.persistProp(PROFILE_HOBBY_KEY, '');
}

function getStatusBarHeight(): number {
  const value: number | undefined = AppStorage.get('statusHeight') as number | undefined;
  return value ? value : 0;
}

ensureProfilePersistence();

@Component
export struct PersonalSet {
  @Consume('pageInfos') pageInfos: NavPathStack;

  @State watermarkEnabled: boolean = true;
  @State maskEnabled: boolean = true;
  @State shieldEnabled: boolean = true;

  @StorageLink(PROFILE_NICKNAME_KEY) nickname: string = '沉默是金';
  @StorageLink(PROFILE_NAME_KEY) userName: string = '';
  @StorageLink(PROFILE_ID_CARD_KEY) idCard: string = '';
  @StorageLink(PROFILE_AGE_KEY) age: string = '';
  @StorageLink(PROFILE_GENDER_KEY) gender: string = '女';
  @StorageLink(PROFILE_REGION_KEY) region: string = '';
  @StorageLink(PROFILE_EDUCATION_KEY) education: string = '';
  @StorageLink(PROFILE_JOB_KEY) job: string = '';
  @StorageLink(PROFILE_HOBBY_KEY) hobby: string = '';

  aboutToAppear(): void {
    ensureSecurityDefaults();
    this.watermarkEnabled = getWatermarkEnabled();
    this.maskEnabled = getMaskEnabled();
    this.shieldEnabled = getShieldEnabled();
  }

  private saveProfile(): void {
    this.nickname = this.nickname.trim() === '' ? '沉默是金' : this.nickname.trim();
    this.userName = this.userName.trim();
    this.idCard = this.idCard.trim();
    this.age = this.age.trim();
    this.gender = this.gender.trim() === '' ? '女' : this.gender.trim();
    this.region = this.region.trim();
    this.education = this.education.trim();
    this.job = this.job.trim();
    this.hobby = this.hobby.trim();

    AppStorage.set(PROFILE_NICKNAME_KEY, this.nickname);
    AppStorage.set(PROFILE_NAME_KEY, this.userName);
    AppStorage.set(PROFILE_ID_CARD_KEY, this.idCard);
    AppStorage.set(PROFILE_AGE_KEY, this.age);
    AppStorage.set(PROFILE_GENDER_KEY, this.gender);
    AppStorage.set(PROFILE_REGION_KEY, this.region);
    AppStorage.set(PROFILE_EDUCATION_KEY, this.education);
    AppStorage.set(PROFILE_JOB_KEY, this.job);
    AppStorage.set(PROFILE_HOBBY_KEY, this.hobby);

    try {
      this.getUIContext().getPromptAction().showToast({
        message: '个人资料已保存',
        duration: 1000
      });
    } catch (error) {
    }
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

        Text('个人资料')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .layoutWeight(1)
          .textAlign(TextAlign.Center);

        Blank()
          .width(40);
      }
      .width('100%')
      .height(44)
      .backgroundColor(Color.Black);
    }
    .width('100%')
    .padding({ top: getStatusBarHeight() })
    .backgroundColor(Color.Black);
  }

  @Builder
  private FormRow(label: string, value: string, placeholder: string, onChange: (value: string) => void): void {
    Row() {
      Text(label)
        .fontSize(16)
        .fontColor('#666666')
        .width(86);

      TextInput({ text: value, placeholder: placeholder })
        .layoutWeight(1)
        .backgroundColor(Color.White)
        .fontSize(15)
        .textAlign(TextAlign.End)
        .onChange((text: string) => {
          onChange(text);
        });
    }
    .width('100%')
    .height(48)
    .padding({ left: 14, right: 14 })
    .alignItems(VerticalAlign.Center);
  }

  @Builder
  private SectionCard(): void {
    Column() {
      Row() {
        Text('头像')
          .fontSize(16)
          .fontColor('#666666')
          .layoutWeight(1);

        Image($r('app.media.avatar1'))
          .width(42)
          .height(42);
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 10, bottom: 10 });

      Divider().strokeWidth(1).color('#0c000000').margin({ left: 14, right: 14 });
      this.FormRow('昵称', this.nickname, '请填写', (value: string) => {
        this.nickname = value;
      });

      Divider().strokeWidth(1).color('#0c000000').margin({ left: 14, right: 14 });
      this.FormRow('姓名', this.userName, '请填写', (value: string) => {
        this.userName = value;
      });

      Divider().strokeWidth(1).color('#0c000000').margin({ left: 14, right: 14 });
      this.FormRow('身份证号', this.idCard, '请填写', (value: string) => {
        this.idCard = value;
      });

      Divider().strokeWidth(1).color('#0c000000').margin({ left: 14, right: 14 });
      this.FormRow('年龄', this.age, '请填写', (value: string) => {
        this.age = value;
      });

      Divider().strokeWidth(1).color('#0c000000').margin({ left: 14, right: 14 });
      this.FormRow('性别', this.gender, '请填写', (value: string) => {
        this.gender = value;
      });

      Divider().strokeWidth(1).color('#0c000000').margin({ left: 14, right: 14 });
      this.FormRow('地区', this.region, '请填写', (value: string) => {
        this.region = value;
      });
    }
    .width('100%')
    .borderRadius(24)
    .backgroundColor('#FFFFFF');
  }

  @Builder
  private SingleInputCard(label: string, value: string, placeholder: string, onChange: (value: string) => void): void {
    Column() {
      this.FormRow(label, value, placeholder, onChange);
    }
    .width('100%')
    .borderRadius(24)
    .backgroundColor('#FFFFFF');
  }

  @Builder
  private SecurityItem(title: string, value: boolean, onChange: (isOn: boolean) => void): void {
    Row() {
      Text(title)
        .fontSize(16)
        .fontColor('#99182431')
        .layoutWeight(1)
        .margin({ left: 12 });

      Toggle({ type: ToggleType.Switch, isOn: value })
        .onChange((isOn: boolean) => {
          onChange(isOn);
        });
    }
    .width('100%')
    .height(56)
    .padding({ left: 12, right: 12 })
    .alignItems(VerticalAlign.Center);
  }

  build() {
    NavDestination() {
      Column() {
        this.HeaderBuilder();

        Column() {
          Scroll() {
            Column({ space: 12 }) {
              this.SectionCard();

              this.SingleInputCard('学历', this.education, '请填写', (value: string) => {
                this.education = value;
              });

              this.SingleInputCard('职业', this.job, '请填写', (value: string) => {
                this.job = value;
              });

              this.SingleInputCard('爱好', this.hobby, '请填写', (value: string) => {
                this.hobby = value;
              });

              Column() {
                Row() {
                  Text('安全设置')
                    .fontSize(18)
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#182431')
                    .margin({ left: 12, top: 12, bottom: 8 });
                }
                .width('100%');

                this.SecurityItem('动态水印', this.watermarkEnabled, (isOn: boolean) => {
                  this.watermarkEnabled = isOn;
                  setSecurityEnabled(getWatermarkKey(), isOn);
                });
                Divider().strokeWidth(1).color('#0c000000').margin({ left: 24, right: 24 });

                this.SecurityItem('敏感信息脱敏', this.maskEnabled, (isOn: boolean) => {
                  this.maskEnabled = isOn;
                  setSecurityEnabled(getMaskKey(), isOn);
                });
                Divider().strokeWidth(1).color('#0c000000').margin({ left: 24, right: 24 });

                this.SecurityItem('敏感页保护提示', this.shieldEnabled, (isOn: boolean) => {
                  this.shieldEnabled = isOn;
                  setSecurityEnabled(getShieldKey(), isOn);
                });
              }
              .width('100%')
              .borderRadius(24)
              .backgroundColor('#FFFFFF');

              Blank().height(12);
            }
            .width('100%');
          }
          .layoutWeight(1)
          .width('100%');

          Button('保存')
            .width('100%')
            .backgroundColor('#1b0b64')
            .fontColor(Color.White)
            .onClick(() => {
              this.saveProfile();
            });
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 12, right: 12, top: 10, bottom: 12 })
        .backgroundColor('#F1F3F5');
      }
      .width('100%')
      .height('100%');
    }
    .hideTitleBar(true);
  }
}
