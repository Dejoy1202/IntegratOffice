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

import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import {
  MAIL_MAX_SINGLE_ATTACHMENT_SIZE,
  MAIL_MAX_TOTAL_ATTACHMENT_SIZE,
  MailAttachment,
  MailAttachmentValidator,
  MailStore
} from '../main/ets/common/MailStore';

export default function localUnitTest() {
  describe('localUnitTest', () => {
    // Defines a test suite. Two parameters are supported: test suite name and test suite function.
    beforeAll(() => {
      // Presets an action, which is performed only once before all test cases of the test suite start.
      // This API supports only one parameter: preset action function.
    });
    beforeEach(() => {
      // Presets an action, which is performed before each unit test case starts.
      // The number of execution times is the same as the number of test cases defined by **it**.
      // This API supports only one parameter: preset action function.
    });
    afterEach(() => {
      // Presets a clear action, which is performed after each unit test case ends.
      // The number of execution times is the same as the number of test cases defined by **it**.
      // This API supports only one parameter: clear action function.
    });
    afterAll(() => {
      // Presets a clear action, which is performed after all test cases of the test suite end.
      // This API supports only one parameter: clear action function.
    });
    it('assertContain', 0, () => {
      // Defines a test case. This API supports three parameters: test case name, filter parameter, and test case function.
      let a = 'abc';
      let b = 'b';
      // Defines a variety of assertion methods, which are used to declare expected boolean conditions.
      expect(a).assertContain(b);
      expect(a).assertEqual(a);
    });

    it('sendMailWithAttachment', 0, () => {
      const attachment: MailAttachment = new MailAttachment(
        90001,
        'document',
        '项目文档.pdf',
        'PDF 文档',
        '12 KB',
        'app.media.ic_PDF',
        '',
        'application/pdf',
        '',
        'file://docs/storage/项目文档.pdf',
        12 * 1024,
        '2026-06-17T00:00:00.000Z'
      );

      MailStore.sendMail('我', 'Tom', '', '附件测试', '这是一封带附件的测试邮件', [attachment]);
      const sentMails = MailStore.getList('sent');
      expect(sentMails[0].attachments.length).assertEqual(1);
      expect(sentMails[0].attachments[0].name).assertEqual('项目文档.pdf');
    });

    it('sendMailWithoutAttachment', 0, () => {
      MailStore.sendMail('我', 'Tom', '', '普通邮件测试', '这是一封普通邮件');
      const sentMails = MailStore.getList('sent');
      expect(sentMails[0].attachments.length).assertEqual(0);
    });

    it('attachmentTypeValidate', 0, () => {
      expect(MailAttachmentValidator.isSupportedFileName('方案.docx')).assertTrue();
      expect(MailAttachmentValidator.isSupportedFileName('脚本.exe')).assertFalse();
    });

    it('attachmentSizeValidate', 0, () => {
      expect(MailAttachmentValidator.isSingleSizeValid(0)).assertFalse();
      expect(MailAttachmentValidator.isSingleSizeValid(MAIL_MAX_SINGLE_ATTACHMENT_SIZE + 1)).assertFalse();
      expect(MailAttachmentValidator.isSingleSizeValid(1024)).assertTrue();
      expect(MailAttachmentValidator.isTotalSizeValid(MAIL_MAX_TOTAL_ATTACHMENT_SIZE - 10, 20)).assertFalse();
    });
  });
}
