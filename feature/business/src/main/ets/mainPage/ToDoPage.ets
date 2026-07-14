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

import BusinessConstants from '../common/BusinessConstants';
import {
  getStatusColor,
  getStatusText,
  getToDoInfoList,
  ToDoInfo
} from '../viewModel/ToDoInfo';
import { NavInfo } from '../common/NavInfo';

type ToDoFilterType = 'all' | 'pending' | 'approved' | 'rejected';

interface FilterOption {
  key: ToDoFilterType;
  label: string;
  count: number;
}

@Component
export struct ToDoPage {
  @StorageLink('todoRefreshVersion') todoRefreshVersion: number = 0;
  @StorageLink('todoPendingCount') todoPendingCount: number = 0;
  @StorageLink('todoApprovedCount') todoApprovedCount: number = 0;
  @StorageLink('todoRejectedCount') todoRejectedCount: number = 0;
  @Consume('pageInfos') pageInfos: NavPathStack;
  @State imageWH: number = 24;
  @State activeFilter: ToDoFilterType = 'all';
  @State keyword: string = '';

  private getAllCount(): number {
    const _: number = this.todoRefreshVersion;
    return getToDoInfoList().length;
  }

  private getStatusCount(status: ToDoFilterType): number {
    const _: number = this.todoRefreshVersion;
    return getToDoInfoList().filter((item: ToDoInfo) => item.status === status).length;
  }

  private getFilterOptions(): FilterOption[] {
    return [
      { key: 'all', label: '全部', count: this.getAllCount() },
      { key: 'pending', label: '待审批', count: this.getStatusCount('pending') },
      { key: 'approved', label: '已通过', count: this.getStatusCount('approved') },
      { key: 'rejected', label: '已驳回', count: this.getStatusCount('rejected') }
    ];
  }

  private getDisplayList(): ToDoInfo[] {
    const _: number = this.todoRefreshVersion;
    const keyword: string = this.keyword.trim().toLowerCase();
    return getToDoInfoList().filter((item: ToDoInfo) => {
      const matchedFilter: boolean = this.activeFilter === 'all' || item.status === this.activeFilter;
      if (!matchedFilter) {
        return false;
      }
      if (keyword.length === 0) {
        return true;
      }
      const searchText: string =
        `${item.title} ${item.detail} ${item.applicant} ${item.department} ${item.type}`.toLowerCase();
      return searchText.indexOf(keyword) >= 0;
    });
  }

  private selectFilter(filter: ToDoFilterType): void {
    this.activeFilter = filter;
  }

  @Builder
  FilterTabs() {
    Row({ space: 8 }) {
      ForEach(this.getFilterOptions(), (item: FilterOption) => {
        Row() {
          Text(`${item.label} ${item.count}`)
            .fontSize(13)
            .fontColor(this.activeFilter === item.key ? '#0A59F7' : '#666666')
            .fontWeight(this.activeFilter === item.key ? 600 : 400);
        }
        .padding({ left: 12, right: 12, top: 8, bottom: 8 })
        .borderRadius(16)
        .backgroundColor(this.activeFilter === item.key ? '#EAF2FF' : '#F5F7FA')
        .onClick(() => {
          this.selectFilter(item.key);
        });
      }, (item: FilterOption) => `${item.key}-${item.count}`);
    }
    .width('100%')
    .margin({ top: 10, bottom: 10, left: 10, right: 10 });
  }

  @Builder
  SearchBar() {
    Row() {
      TextInput({ text: this.keyword, placeholder: '搜索审批标题、申请人或部门' })
        .layoutWeight(1)
        .height(38)
        .fontSize(14)
        .backgroundColor('#F5F7FA')
        .borderRadius(19)
        .padding({ left: 12, right: 12 })
        .onChange((value: string) => {
          this.keyword = value;
        });
    }
    .width('100%')
    .padding({ left: 10, right: 10, top: 10 });
  }

  @Builder
  SummaryCard() {
    Row({ space: 10 }) {
      this.SummaryItem('待审批', 'pending', '#0A59F7', '#EAF2FF');
      this.SummaryItem('已通过', 'approved', '#16A34A', '#ECFDF3');
      this.SummaryItem('已驳回', 'rejected', '#DC2626', '#FEF2F2');
    }
    .width('100%')
    .padding({ left: 10, right: 10, top: 10 });
  }

  @Builder
  SummaryItem(label: string, status: ToDoFilterType, color: string, bgColor: string) {
    Column() {
      Text(`${this.getStatusCount(status)}`)
        .fontSize(20)
        .fontWeight(700)
        .fontColor(color);
      Text(label)
        .fontSize(12)
        .fontColor('#666666')
        .margin({ top: 4 });
    }
    .width('31%')
    .padding({ top: 12, bottom: 12 })
    .backgroundColor(bgColor)
    .borderRadius(8);
  }

  @Builder
  EmptyView() {
    Column() {
      Text('暂无匹配的审批记录')
        .fontSize(15)
        .fontColor('#999999');
      Text('可以切换筛选条件或修改搜索关键词')
        .fontSize(12)
        .fontColor('#BBBBBB')
        .margin({ top: 6 });
    }
    .justifyContent(FlexAlign.Center)
    .width('100%')
    .height(220);
  }

  @Builder
  ListItemBuilder(item: ToDoInfo) {
    Row() {
      Image(item.img)
        .width(20)
        .height(20)
        .margin({ right: 10 });

      Column() {
        Row() {
          Text(item.title)
            .fontSize(16)
            .fontWeight(500)
            .layoutWeight(1);
          Text(getStatusText(item.status))
            .fontSize(12)
            .fontColor(getStatusColor(item.status))
            .backgroundColor('#F2F6FF')
            .borderRadius(4)
            .padding({ left: 6, right: 6, top: 2, bottom: 2 });
        }
        .width('100%');

        Text(item.detail)
          .fontSize(12)
          .fontColor('#666666')
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: 6 });

        Row() {
          Text(`${item.applicant} · ${item.department}`)
            .fontSize(12)
            .fontColor('#999999');
          Text(item.time)
            .fontSize(12)
            .fontColor('#999999');
        }
        .width(BusinessConstants.FULL_WIDTH)
        .justifyContent(FlexAlign.SpaceBetween)
        .margin({ top: 8 });
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start);
    }
    .width(BusinessConstants.FULL_WIDTH)
    .padding(12)
    .backgroundColor(Color.White)
    .borderRadius(10)
    .margin({ left: 10, right: 10, bottom: 10 })
    .onClick(() => {
      this.pageInfos.pushPathByName('WebPage', new NavInfo('审批详情', `${item.id}`));
    });
  }

  @Builder
  NavDestinationHeaderBuilder() {
    Stack({ alignContent: Alignment.Top }) {
      Row() {
      }
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
      .width('100%')
      .height((AppStorage.get('statusHeight')))
      .backgroundColor(Color.Black);

      Row() {
        Row() {
          Image($r('app.media.arrow'))
            .width(this.imageWH)
            .height(this.imageWH)
            .fillColor(Color.White)
            .rotate({
              x: 0,
              y: 0,
              z: 1,
              centerX: '50%',
              centerY: '50%',
              angle: 180
            })
            .onClick(() => {
              this.pageInfos.pop();
            });
          Image($r('app.media.kefu'))
            .width(this.imageWH)
            .height(this.imageWH)
            .fillColor(Color.White);
        };

        Text('待办审批')
          .fontColor(Color.White);

        Row() {
          Image($r('app.media.more_2'))
            .width(this.imageWH)
            .height(this.imageWH)
            .fillColor(Color.White);
        };
      }
      .backgroundColor(Color.Black)
      .zIndex(100)
      .padding({ left: 10, right: 10 })
      .justifyContent(FlexAlign.SpaceBetween)
      .height(44)
      .width(BusinessConstants.FULL_WIDTH);
    };
  }

  build() {
    NavDestination() {
      Column() {
        this.NavDestinationHeaderBuilder();
        this.SummaryCard();
        this.SearchBar();
        this.FilterTabs();

        if (this.getDisplayList().length > 0) {
          List({ space: 0 }) {
            ForEach(this.getDisplayList(), (item: ToDoInfo) => {
              ListItem() {
                this.ListItemBuilder(item);
              };
            }, (item: ToDoInfo) => `${item.id}-${item.status}`);
          }
          .layoutWeight(1)
          .padding({ top: 4, bottom: 10 });
        } else {
          this.EmptyView();
          Blank()
            .layoutWeight(1);
        }
      }
      .backgroundColor('#F5F7FA')
      .width(BusinessConstants.FULL_WIDTH)
      .height(BusinessConstants.FULL_HEIGHT);
    }
    .width(BusinessConstants.FULL_WIDTH)
    .height(BusinessConstants.FULL_HEIGHT)
    .hideTitleBar(true);
  }
}
