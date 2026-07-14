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

export { PageHead } from './src/main/ets/components/PageHead';

export { PageSearch } from './src/main/ets/components/PageSearch';

export { LazyDataSource } from './src/main/ets/utils/LazyDataSource';

export { AI_ATTACHMENT_SUMMARY_URL, AI_PARSE_SCHEDULE_URL, AI_SUMMARY_URL } from './src/main/ets/constants/AiConfig';

export {
  buildWatermarkText,
  ensureSecurityDefaults,
  getMaskEnabled,
  getMaskKey,
  getSensitiveLevel,
  getShieldEnabled,
  getShieldKey,
  getWatermarkEnabled,
  getWatermarkKey,
  isSecurityEnabled,
  maskEmail,
  maskGenericText,
  maskName,
  maskPhone,
  SensitiveLevel,
  SecurityWatermark,
  setSecurityEnabled
} from './src/main/ets/utils/SecurityUtils';




