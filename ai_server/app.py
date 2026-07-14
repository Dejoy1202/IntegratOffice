from flask import Flask, jsonify, request
import os
import re
import base64
import json
import zipfile
import shutil
import subprocess
import tempfile
from html import unescape
from io import BytesIO
from datetime import date
import requests
from dotenv import load_dotenv

load_dotenv(override=True)

app = Flask(__name__)

DEEPSEEK_API_KEY = os.getenv("DEEPSEEK_API_KEY", "")
DEEPSEEK_BASE_URL = os.getenv("DEEPSEEK_BASE_URL", "https://api.deepseek.com")
DEEPSEEK_MODEL = os.getenv("DEEPSEEK_MODEL", "deepseek-chat")
AI_PROVIDER = os.getenv("AI_PROVIDER", "deepseek").strip().lower()
LOCAL_LLM_BASE_URL = os.getenv("LOCAL_LLM_BASE_URL", "http://127.0.0.1:11434").rstrip("/")
LOCAL_LLM_MODEL = os.getenv("LOCAL_LLM_MODEL", "qwen2.5:1.5b")
LOCAL_LLM_TIMEOUT = int(os.getenv("LOCAL_LLM_TIMEOUT", "120"))
LOCAL_LLM_NUM_PREDICT = int(os.getenv("LOCAL_LLM_NUM_PREDICT", "1536"))
OCR_LANG = os.getenv("OCR_LANG", "chi_sim+eng")
TESSERACT_CMD = os.getenv("TESSERACT_CMD", "").strip()
PDF_MAX_PAGES = int(os.getenv("PDF_MAX_PAGES", "12"))
PDF_MAX_CHARS = int(os.getenv("PDF_MAX_CHARS", "30000"))
PDF_RENDER_DPI = int(os.getenv("PDF_RENDER_DPI", "160"))

_rapid_ocr_engine = None


def mask_sensitive_text(text: str) -> str:
    if not text:
        return ""

    text = re.sub(r"1\d{10}", lambda m: m.group(0)[:3] + "****" + m.group(0)[-4:], text)
    text = re.sub(
        r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}",
        lambda m: m.group(0)[0] + "***@" + m.group(0).split("@")[1],
        text,
    )
    text = re.sub(r"\b\d{15,18}[0-9Xx]?\b", lambda m: m.group(0)[:3] + "********" + m.group(0)[-3:], text)
    return text


def build_mail_summary_prompt(subject: str, sender: str, content: str) -> str:
    return f"""
你是一个办公邮件智能助手。请根据下面的邮件内容，输出严格 JSON。
不要输出 markdown，不要输出解释，不要补充多余文本。

输出格式：
{{
  "summary": "两到四句话摘要，覆盖背景、核心事项、时间地点或对象、需要关注的结论",
  "todos": ["待办1", "待办2"],
  "risk": "风险提示，没有就写无明显风险",
  "keywords": ["关键词", "关键词"],
  "schedule": [
    {{
      "title": "建议日程标题",
      "date": "YYYY-MM-DD",
      "startTime": "HH:mm",
      "endTime": "HH:mm"
    }}
  ]
}}

要求：
1. summary 不要过短，建议 80 到 180 个中文字符，覆盖背景、核心事项、涉及对象、时间地点和结论。
2. todos 只提取邮件明确要求收件人执行、反馈或交付的动作，不要把背景介绍、会议议程、说明、结论、风险提示或发件人自己的安排当成待办。
3. todos 返回 0 到 4 条，每条 15 到 60 个中文字符，优先用动词开头；保留原文已有的责任人、动作对象和截止时间，但绝不补造责任人或期限。语义重复的事项合并为一条。
4. “会议将讨论/确认某事项”“请知悉”“不要临时补数据”等单纯议程、告知或禁止性提醒，不单独生成待办；只有原文明确要求“准备、提交、回复、整改、确认、参加、提供”等动作时才生成。
5. risk 要说明具体风险来源，例如审批、金额、联系方式、交付节点、隐私信息、外部资料等；没有就写无明显风险。
6. keywords 提取 4 到 8 个最重要的关键词，优先保留人名、部门、时间、地点、项目名和事项名。
7. schedule 只提取邮件中明确出现或可高度确定的会议、提醒、截止事项，没有就返回空数组；日程标题必须取自对应事件名称，不能取“不要……”“如有异议……”等提醒语。
8. 每条 schedule 的日期和时间必须来自描述同一事件的同一句或同一条款，禁止把邮件不同段落中的日期、时间和事项拼接。若有多个事件，分别生成，优先排列正式会议、检查、验收和评审。
9. 如果只有开始时间没有结束时间，endTime 默认比 startTime 晚 1 小时；如果日期或时间不明确，不要强行生成 schedule。
10. 返回内容必须是合法 JSON。

当前日期：{date.today().isoformat()}
邮件主题：{subject}
发件人：{sender}
邮件正文：{content}
""".strip()


def build_schedule_parse_prompt(content: str) -> str:
    return f"""
你是一个办公日程解析助手。请根据下面的自然语言输入，输出严格 JSON。
不要输出 markdown，不要输出解释，不要补充多余文本。

输出格式：
{{
  "title": "日程标题",
  "date": "YYYY-MM-DD",
  "startTime": "HH:mm",
  "endTime": "HH:mm"
}}

要求：
1. date 必须使用 YYYY-MM-DD。
2. startTime 和 endTime 必须使用 24 小时制 HH:mm。
3. 如果只有开始时间没有结束时间，endTime 默认比 startTime 晚 1 小时。
4. title 要简洁清晰，适合作为日程标题。
5. 如果日期或时间缺失，可以结合当前日期推断“今天、明天、周五”等相对时间。
6. 如果仍然无法确定日期或时间，返回空字符串字段，不要编造。
7. 返回内容必须是合法 JSON。

当前日期：{date.today().isoformat()}
用户输入：{content}
""".strip()


def chinese_number_to_int(value: str) -> int:
    digit_map = {
        "零": 0, "一": 1, "二": 2, "两": 2, "三": 3, "四": 4,
        "五": 5, "六": 6, "七": 7, "八": 8, "九": 9, "十": 10,
    }
    if value.isdigit():
        return int(value)
    if value == "十":
        return 10
    if "十" in value:
        left, right = value.split("十", 1)
        tens = digit_map.get(left, 1) if left else 1
        ones = digit_map.get(right, 0) if right else 0
        return tens * 10 + ones
    return digit_map.get(value, 0)


def parse_relative_date(text: str) -> str:
    today = date.today()
    if "后天" in text:
        return (today.fromordinal(today.toordinal() + 2)).isoformat()
    if "明天" in text:
        return (today.fromordinal(today.toordinal() + 1)).isoformat()
    if "今天" in text:
        return today.isoformat()

    match = re.search(r"(\d{1,2})月(\d{1,2})[日号]?", text)
    if match:
        month = int(match.group(1))
        day = int(match.group(2))
        year = today.year
        try:
            candidate = date(year, month, day)
            if candidate < today:
                candidate = date(year + 1, month, day)
            return candidate.isoformat()
        except Exception:
            return ""

    week_map = {
        "一": 0, "二": 1, "三": 2, "四": 3, "五": 4, "六": 5, "日": 6, "天": 6,
        "1": 0, "2": 1, "3": 2, "4": 3, "5": 4, "6": 5, "7": 6,
    }
    week_match = re.search(r"(?:周|星期)([一二三四五六日天1234567])", text)
    if week_match:
        target = week_map.get(week_match.group(1), today.weekday())
        delta = (target - today.weekday()) % 7
        if delta == 0:
            delta = 7
        return (today.fromordinal(today.toordinal() + delta)).isoformat()
    return ""


def normalize_hour(raw_hour: int, text: str) -> int:
    if any(word in text for word in ("下午", "晚上", "傍晚")) and raw_hour < 12:
        return raw_hour + 12
    if "中午" in text and raw_hour < 11:
        return raw_hour + 12
    if "凌晨" in text and raw_hour == 12:
        return 0
    return raw_hour


def parse_time_match(match: re.Match, text: str) -> tuple[int, int]:
    hour = normalize_hour(chinese_number_to_int(match.group(1)), text)
    if match.group(2):
        minute = int(match.group(2))
    elif match.group(3):
        minute = 30
    elif match.group(4):
        minute = int(match.group(4))
    else:
        minute = 0
    return hour, minute


def parse_time_range(text: str) -> tuple[str, str]:
    time_pattern = re.compile(r"([0-2]?\d|[一二两三四五六七八九十]{1,3})(?:[:：](\d{2})|点(半)?(?:(\d{1,2})分?)?)")
    matches = list(time_pattern.finditer(text))
    if not matches:
        return "", ""

    start_hour, start_minute = parse_time_match(matches[0], text)
    if len(matches) >= 2:
        middle = text[matches[0].end():matches[1].start()]
        if any(separator in middle for separator in ("到", "至", "-", "~")):
            end_hour, end_minute = parse_time_match(matches[1], text)
            if end_hour < start_hour:
                end_hour += 12
            return f"{start_hour:02d}:{start_minute:02d}", f"{end_hour:02d}:{end_minute:02d}"

    end_hour = start_hour + 1
    return f"{start_hour:02d}:{start_minute:02d}", f"{end_hour:02d}:{start_minute:02d}"


def build_schedule_title(text: str) -> str:
    arranged_event_match = re.search(
        r"(?:下一次|下次|本次|此次)?([A-Za-z0-9\u4e00-\u9fa5]{2,16}?(?:专项检查|检查|验收|评审|培训|面试|复盘|演示|答辩|汇报|例会|会议))(?:安排)?(?:在|于)",
        text,
    )
    if arranged_event_match:
        return arranged_event_match.group(1)
    action_meeting_match = re.search(r"(?:开|召开|参加)([A-Za-z0-9\u4e00-\u9fa5]{2,16}(?:评审会|讨论会|会议|例会))", text)
    if action_meeting_match:
        return action_meeting_match.group(1)
    meeting_match = re.search(r"([A-Za-z0-9\u4e00-\u9fa5]{2,16}(?:评审会|讨论会|会议|例会))", text)
    if meeting_match:
        return meeting_match.group(1)[-12:]

    title = re.sub(r"今天|明天|后天|(?:周|星期)[一二三四五六日天1234567]", "", text)
    title = re.sub(r"\d{1,2}月\d{1,2}[日号]?", "", title)
    title = re.sub(r"上午|下午|晚上|中午|凌晨|早上|傍晚", "", title)
    title = re.sub(r"[0-2]?\d[:：]\d{2}", "", title)
    title = re.sub(r"([0-2]?\d|[一二两三四五六七八九十]{1,3})点半?", "", title)
    title = re.sub(r"在[^，,。\s]{1,20}", "", title)
    title = re.sub(r"提醒我|记得|请|需要|参加|召开|开|到|至", "", title)
    title = re.sub(r"[，,。\s]+", "", title).strip()
    return title[:16] or "办公日程"


def parse_schedule_by_rules(content: str) -> dict | None:
    parsed_date = parse_relative_date(content)
    start_time, end_time = parse_time_range(content)
    if not parsed_date or not start_time:
        return None
    return {
        "title": build_schedule_title(content),
        "date": parsed_date,
        "startTime": start_time,
        "endTime": end_time,
    }


def parse_schedules_by_segments(content: str) -> list[dict]:
    """Extract schedules without mixing dates and times from unrelated sentences."""
    intent_words = (
        "会议", "例会", "检查", "验收", "评审", "培训", "面试", "复盘",
        "演示", "答辩", "汇报", "提醒", "截止", "提交", "切换", "安排",
    )
    priority_words = ("专项", "会议", "例会", "检查", "验收", "评审", "培训", "面试", "复盘")
    segments = re.split(r"(?<=[。！？!?；;])|\n+", content)
    candidates = []

    for index, raw_segment in enumerate(segments):
        segment = raw_segment.strip()
        if not segment or not any(word in segment for word in intent_words):
            continue

        schedule = parse_schedule_by_rules(segment)
        if not schedule:
            continue

        score = sum(3 for word in priority_words if word in segment)
        if re.search(r"(?:到|至|-|~)\s*(?:[0-2]?\d|[一二两三四五六七八九十]{1,3})(?:[:：]|点)", segment):
            score += 3
        if "地点" in segment or "会议室" in segment:
            score += 2
        candidates.append((score, index, schedule))

    candidates.sort(key=lambda item: (-item[0], item[1]))
    schedules = []
    seen = set()
    for _, _, schedule in candidates:
        identity = (
            schedule["title"], schedule["date"],
            schedule["startTime"], schedule["endTime"],
        )
        if identity in seen:
            continue
        seen.add(identity)
        schedules.append(schedule)
        if len(schedules) >= 4:
            break
    return schedules


def post_deepseek_chat(messages: list, temperature: float) -> str:
    if not DEEPSEEK_API_KEY:
        raise ValueError("DEEPSEEK_API_KEY is not set")

    url = f"{DEEPSEEK_BASE_URL}/chat/completions"
    headers = {
        "Authorization": f"Bearer {DEEPSEEK_API_KEY}",
        "Content-Type": "application/json",
    }
    payload = {
        "model": DEEPSEEK_MODEL,
        "messages": messages,
        "temperature": temperature,
    }

    response = requests.post(url, headers=headers, json=payload, timeout=60)
    response.raise_for_status()
    result = response.json()
    return result["choices"][0]["message"]["content"]


def post_local_chat(messages: list, temperature: float) -> str:
    url = f"{LOCAL_LLM_BASE_URL}/api/chat"
    payload = {
        "model": LOCAL_LLM_MODEL,
        "messages": messages,
        "stream": False,
        "options": {
            "temperature": temperature,
            "num_predict": LOCAL_LLM_NUM_PREDICT,
            "top_p": 0.9,
        },
    }

    response = requests.post(url, json=payload, timeout=LOCAL_LLM_TIMEOUT)
    response.raise_for_status()
    result = response.json()
    message = result.get("message", {})
    content = message.get("content", "")
    if not content:
        raise ValueError("Local LLM returned empty content")
    return content


def post_chat(messages: list, temperature: float) -> str:
    if AI_PROVIDER == "local":
        return post_local_chat(messages, temperature)
    return post_deepseek_chat(messages, temperature)


def extract_json_object(text: str) -> dict | None:
    try:
        return json.loads(text)
    except Exception:
        pass
    start = text.find("{")
    end = text.rfind("}")
    if start >= 0 and end > start:
        try:
            return json.loads(text[start:end + 1])
        except Exception:
            return None
    return None


def repair_mail_summary_schedule(result_text: str, source_content: str) -> str:
    data = extract_json_object(result_text)
    if data is None:
        return result_text

    model_schedules = data.get("schedule", [])
    if isinstance(model_schedules, list):
        for item in model_schedules:
            if not isinstance(item, dict):
                continue
            if all(str(item.get(field, "")).strip() for field in ("title", "date", "startTime", "endTime")):
                return result_text

    rule_schedules = parse_schedules_by_segments(source_content)
    if not rule_schedules:
        return result_text
    data["schedule"] = rule_schedules
    return json.dumps(data, ensure_ascii=False)


def call_deepseek_mail_summary(subject: str, sender: str, content: str) -> str:
    prompt = build_mail_summary_prompt(subject, sender, content)
    return post_chat(
        [
            {"role": "system", "content": "你是一个严格按 JSON 输出的办公邮件智能助手。"},
            {"role": "user", "content": prompt},
        ],
        0.3,
    )


def call_deepseek_schedule_parse(content: str) -> str:
    prompt = build_schedule_parse_prompt(content)
    return post_chat(
        [
            {"role": "system", "content": "你是一个严格按 JSON 输出的办公日程解析助手。"},
            {"role": "user", "content": prompt},
        ],
        0.2,
    )


def strip_xml_tags(text: str) -> str:
    text = re.sub(r"<w:tab[^>]*/>", "    ", text)
    text = re.sub(r"<w:br[^>]*/>", "\n", text)
    text = re.sub(r"</w:p>", "\n", text)
    text = re.sub(r"<[^>]+>", "", text)
    text = unescape(text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    return text.strip()


def extract_docx_text(file_bytes: bytes) -> str:
    try:
        with zipfile.ZipFile(BytesIO(file_bytes)) as docx:
            xml = docx.read("word/document.xml").decode("utf-8", errors="ignore")
        pieces = re.findall(r"<w:t[^>]*>(.*?)</w:t>", xml, flags=re.S)
        if pieces:
            return unescape("".join(pieces)).strip()
        return strip_xml_tags(xml)
    except Exception:
        return ""


def extract_plain_text(file_bytes: bytes) -> str:
    for encoding in ("utf-8", "gbk", "gb18030"):
        try:
            return file_bytes.decode(encoding).strip()
        except Exception:
            continue
    return file_bytes.decode("utf-8", errors="ignore").strip()


def read_png_size(file_bytes: bytes) -> str:
    if len(file_bytes) >= 24 and file_bytes[:8] == b"\x89PNG\r\n\x1a\n":
        width = int.from_bytes(file_bytes[16:20], "big")
        height = int.from_bytes(file_bytes[20:24], "big")
        return f"{width}x{height}"
    return ""


def read_jpeg_size(file_bytes: bytes) -> str:
    try:
        index = 2
        while index + 9 < len(file_bytes):
            if file_bytes[index] != 0xFF:
                index += 1
                continue
            marker = file_bytes[index + 1]
            length = int.from_bytes(file_bytes[index + 2:index + 4], "big")
            if marker in (0xC0, 0xC1, 0xC2, 0xC3):
                height = int.from_bytes(file_bytes[index + 5:index + 7], "big")
                width = int.from_bytes(file_bytes[index + 7:index + 9], "big")
                return f"{width}x{height}"
            index += 2 + max(length, 2)
    except Exception:
        return ""
    return ""


def find_tesseract_command() -> str:
    if TESSERACT_CMD and os.path.exists(TESSERACT_CMD):
        return TESSERACT_CMD

    command = shutil.which("tesseract")
    if command:
        return command

    candidates = [
        r"C:\Program Files\Tesseract-OCR\tesseract.exe",
        r"D:\Program Files\Tesseract-OCR\tesseract.exe",
        os.path.expandvars(r"%LOCALAPPDATA%\Programs\Tesseract-OCR\tesseract.exe"),
    ]
    for candidate in candidates:
        if os.path.exists(candidate):
            return candidate
    return ""


def get_image_suffix(mime_type: str) -> str:
    normalized = mime_type.lower()
    if "png" in normalized:
        return ".png"
    if "webp" in normalized:
        return ".webp"
    if "bmp" in normalized:
        return ".bmp"
    return ".jpg"


def clean_ocr_text(text: str) -> str:
    text = text.replace("\r", "\n")
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    lines = [line.strip() for line in text.split("\n")]
    return "\n".join(line for line in lines if line).strip()


def run_tesseract_ocr(file_bytes: bytes, mime_type: str) -> tuple[str, str]:
    command = find_tesseract_command()
    if not command:
        return "", "本机未配置 OCR 引擎，请安装 Tesseract 或设置 TESSERACT_CMD。"

    suffix = get_image_suffix(mime_type)
    temp_path = ""
    try:
        with tempfile.NamedTemporaryFile(delete=False, suffix=suffix) as temp_file:
            temp_file.write(file_bytes)
            temp_path = temp_file.name

        base_args = [command, temp_path, "stdout", "--psm", "6"]
        lang_list = []
        if OCR_LANG:
            lang_list.append(OCR_LANG)
        if "eng" not in lang_list:
            lang_list.append("eng")

        last_error = ""
        for lang in lang_list:
            args = base_args + ["-l", lang]
            completed = subprocess.run(
                args,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="ignore",
                timeout=25,
            )
            output = clean_ocr_text(completed.stdout)
            if completed.returncode == 0 and output:
                return output[:6000], ""
            stderr = clean_ocr_text(completed.stderr)
            last_error = stderr or f"OCR 执行失败，退出码 {completed.returncode}"

        return "", last_error or "未识别到可用文字。"
    except subprocess.TimeoutExpired:
        return "", "OCR 识别超时。"
    except Exception as error:
        return "", f"OCR 识别失败：{str(error)}"
    finally:
        if temp_path and os.path.exists(temp_path):
            try:
                os.remove(temp_path)
            except Exception:
                pass


def run_rapid_ocr(file_bytes: bytes, mime_type: str) -> tuple[str, str]:
    global _rapid_ocr_engine
    temp_path = ""
    try:
        from rapidocr import RapidOCR

        if _rapid_ocr_engine is None:
            _rapid_ocr_engine = RapidOCR()

        suffix = get_image_suffix(mime_type)
        with tempfile.NamedTemporaryFile(delete=False, suffix=suffix) as temp_file:
            temp_file.write(file_bytes)
            temp_path = temp_file.name

        result = _rapid_ocr_engine(temp_path)
        texts = getattr(result, "txts", None) or []
        scores = getattr(result, "scores", None) or []
        lines = []
        for index, value in enumerate(texts):
            score = float(scores[index]) if index < len(scores) else 1.0
            text = str(value).strip()
            if text and score >= 0.45:
                lines.append(text)
        output = clean_ocr_text("\n".join(lines))
        if output:
            return output, ""
        return "", "RapidOCR 未识别到可用文字。"
    except Exception as error:
        return "", f"RapidOCR 识别失败：{str(error)}"
    finally:
        if temp_path and os.path.exists(temp_path):
            try:
                os.remove(temp_path)
            except Exception:
                pass


def run_image_ocr(file_bytes: bytes, mime_type: str) -> tuple[str, str]:
    rapid_text, rapid_error = run_rapid_ocr(file_bytes, mime_type)
    if rapid_text:
        return rapid_text, ""

    tesseract_text, tesseract_error = run_tesseract_ocr(file_bytes, mime_type)
    if tesseract_text:
        return tesseract_text, ""

    errors = [value for value in (rapid_error, tesseract_error) if value]
    return "", "；".join(errors) or "未识别到可用文字。"


def get_image_info(file_bytes: bytes, mime_type: str) -> str:
    size_text = read_png_size(file_bytes)
    if not size_text:
        size_text = read_jpeg_size(file_bytes)
    if not size_text:
        try:
            from PIL import Image
            image = Image.open(BytesIO(file_bytes))
            size_text = f"{image.width}x{image.height}"
        except Exception:
            size_text = "未知分辨率"

    ocr_text, ocr_error = run_image_ocr(file_bytes, mime_type)
    info = [
        f"图片类型：{mime_type or 'image'}",
        f"分辨率：{size_text}",
        f"文件大小：{round(len(file_bytes) / 1024, 1)} KB",
    ]
    if ocr_text:
        info.append("OCR识别文本：")
        info.append(ocr_text)
    else:
        info.append(f"OCR识别文本：未识别到可用文字。原因：{ocr_error}")
    return "\n".join(info)


def extract_pdf_text(file_bytes: bytes) -> tuple[str, str]:
    try:
        import pymupdf
    except Exception:
        return "", "缺少 PyMuPDF，请执行 pip install -r requirements.txt。"

    document = None
    try:
        document = pymupdf.open(stream=file_bytes, filetype="pdf")
        page_count = document.page_count
        if page_count <= 0:
            return "", "PDF 中没有可读取的页面。"

        read_page_count = min(page_count, max(PDF_MAX_PAGES, 1))
        if read_page_count == page_count:
            page_indices = list(range(page_count))
        elif read_page_count == 1:
            page_indices = [0]
        else:
            page_indices = sorted({
                round(index * (page_count - 1) / (read_page_count - 1))
                for index in range(read_page_count)
            })
        text_pages = []
        for page_index in page_indices:
            page_text = clean_ocr_text(document[page_index].get_text("text", sort=True))
            if page_text:
                text_pages.append(f"第 {page_index + 1} 页：\n{page_text}")

        native_text = "\n\n".join(text_pages).strip()
        if len(native_text) >= 40:
            coverage = "全部页面" if len(page_indices) == page_count else f"{len(page_indices)} 个代表页面"
            note = f"PDF 共 {page_count} 页，已读取{coverage}文本层。"
            return f"{note}\n\n{native_text[:PDF_MAX_CHARS]}", ""

        ocr_pages = []
        ocr_errors = []
        for page_index in page_indices:
            pixmap = document[page_index].get_pixmap(dpi=PDF_RENDER_DPI, alpha=False)
            page_text, page_error = run_image_ocr(pixmap.tobytes("png"), "image/png")
            if page_text:
                ocr_pages.append(f"第 {page_index + 1} 页：\n{page_text}")
            elif page_error:
                ocr_errors.append(f"第 {page_index + 1} 页：{page_error}")

        ocr_text = "\n\n".join(ocr_pages).strip()
        if ocr_text:
            coverage = "全部页面" if len(page_indices) == page_count else f"{len(page_indices)} 个代表页面"
            note = f"PDF 共 {page_count} 页，文本层为空，已对{coverage}执行 OCR。"
            return f"{note}\n\n{ocr_text[:PDF_MAX_CHARS]}", ""

        error_text = "；".join(ocr_errors[:2]) or "OCR 未识别到可用文字。"
        return "", f"PDF 文本层为空，且 OCR 失败：{error_text}"
    except Exception as error:
        return "", f"PDF 解析失败：{str(error)}"
    finally:
        if document is not None:
            document.close()


def extract_attachment_content(name: str, mime_type: str, file_bytes: bytes) -> tuple[str, str]:
    lower_name = name.lower()
    if lower_name.endswith(".docx"):
        return extract_docx_text(file_bytes), "docx"
    if lower_name.endswith(".txt") or lower_name.endswith(".md"):
        return extract_plain_text(file_bytes), "text"
    if mime_type.startswith("image/") or lower_name.endswith((".png", ".jpg", ".jpeg", ".webp", ".bmp")):
        return get_image_info(file_bytes, mime_type), "image"
    if lower_name.endswith(".pdf") or mime_type == "application/pdf":
        pdf_text, pdf_error = extract_pdf_text(file_bytes)
        if pdf_text:
            return pdf_text, "pdf"
        return f"PDF 附件《{name}》正文提取失败：{pdf_error}", "pdf"
    return f"附件文件名：{name}，类型：{mime_type or '未知'}，大小：{round(len(file_bytes) / 1024, 1)} KB。", "unknown"


def build_attachment_summary_prompt(name: str, mime_type: str, kind: str, content: str) -> str:
    limited_content = content[:30000]
    return f"""
你是一个专业的办公文档分析助手。请把附件的全部正文视为一个完整文档，理解后归纳，不要逐页复述。根据真实内容输出严格 JSON。
不要输出 markdown，不要解释，不要补充多余文本。

输出格式：
{{
  "summary": "用三到五句话概括文档目的、核心内容、重要结论及适用对象或行动要求",
  "points": ["关键点1", "关键点2", "关键点3"],
  "risk": "涉及隐私、审批、金额、时间节点、外部资料等风险提示；没有就写无明显风险",
  "keywords": ["关键词", "关键词", "关键词"]
}}

要求：
1. 先判断文档的实际用途和类型，再按整份文档的逻辑归纳：说明/手册关注用途、核心能力、使用方式和限制；通知关注事项、对象、时间、地点和动作；报告关注目标、方法、发现和结论；方案关注目标、步骤、分工和交付物；合同或审批材料关注主体、义务、金额、期限和风险。不要机械套用某一种类型。
2. summary 建议 100 到 220 个中文字符，必须跨段落、跨页面综合概括。禁止使用“第1页主要说明”“第2页介绍”等页码流水账，禁止简单拼接原文，禁止用文件名重复充当摘要。
3. points 返回 3 到 6 条，每条只表达一个独立且有信息量的结论，建议 18 到 70 个中文字符。各条之间必须去重，不要照抄标题、目录、页眉页脚、宣传口号、疑问句或被截断的句子。
4. 优先保留有实际价值的信息：明确功能、规则、数据、对象、时间地点、责任分工、操作步骤、结论、限制和异常。原文没有的内容不得推测或补造。
5. risk 只能依据正文中真实出现的隐私、权限、金额、审批、期限、外部资料或安全事项判断；没有明确风险就写“无明显风险”，不要生成放之四海皆准的空泛提醒。
6. keywords 返回 4 到 8 个短语，使用文档中的标准概念；不要返回完整句子、文件扩展名，也不要同时返回互相包含的重复词，例如“文件管理”和“华为文件管理”只保留更准确的一项。
7. 图片优先依据 OCR 文本总结；没有可用 OCR 文本时，只说明可确认的图片类型和元信息。若正文提取失败或信息不足，要明确说明，不得编造。
8. 返回内容必须是合法 JSON。

附件名称：{name}
MIME 类型：{mime_type}
附件类型：{kind}
附件正文开始：
{limited_content}
附件正文结束。
""".strip()


def extract_pdf_page_sections(content: str) -> list[tuple[int, str]]:
    sections = []
    pattern = re.compile(
        r"第\s*(\d+)\s*页[：:]\s*(.*?)(?=\n\s*第\s*\d+\s*页[：:]|\Z)",
        flags=re.S,
    )
    for match in pattern.finditer(content):
        page_text = match.group(2).strip()
        if page_text:
            sections.append((int(match.group(1)), page_text))
    return sections


def clean_attachment_lines(content: str) -> list[str]:
    lines = []
    for raw_line in re.split(r"[\r\n]+", content):
        line = re.sub(r"^[\s•*\-]+", "", raw_line).strip()
        if not line or re.match(r"^PDF 共 \d+ 页", line) or re.match(r"^第 \d+ 页[：:]?$", line):
            continue
        if line not in lines:
            lines.append(line)
    return lines


def fallback_attachment_summary(name: str, kind: str, content: str) -> str:
    lines = clean_attachment_lines(content)

    informative_lines = [
        line for line in lines
        if len(line) >= 14 and not re.match(r"^\d+[.、]\s*[^，。；：:]{1,16}$", line)
    ]
    if not informative_lines:
        informative_lines = lines

    summary_parts = []
    summary_length = 0
    for line in informative_lines:
        summary_parts.append(line.rstrip("。；;"))
        summary_length += len(line)
        if summary_length >= 220 or len(summary_parts) >= 5:
            break
    summary = "；".join(summary_parts)[:420].strip("；;，,")
    if summary and summary[-1] not in "。！？!?":
        summary += "。"
    if not summary:
        summary = f"附件《{name}》已成功读取，但未提取到足够的正文用于生成摘要。"

    points = []
    for line in lines:
        point = re.sub(r"^\d+[.、]\s*", "", line).strip()
        if len(point) >= 4 and point not in points and point not in summary_parts:
            points.append(point[:100])
        if len(points) >= 6:
            break
    if len(points) < 3:
        for line in informative_lines:
            point = line[:100]
            if point not in points:
                points.append(point)
            if len(points) >= 4:
                break

    keyword_candidates = [
        "文件管理", "文件查看", "本地存储", "外部存储", "云端存储", "附件预览",
        "版本联调", "邮件模块", "消息模块", "通讯录", "业务审批", "日程模块",
        "个人信息", "权限控制", "预算", "合同", "验收", "风险",
    ]
    keywords = []
    base_name = os.path.splitext(name)[0].strip()
    if base_name:
        keywords.append(base_name)
    for candidate in keyword_candidates:
        if candidate in content and candidate not in keywords:
            keywords.append(candidate)
        if len(keywords) >= 8:
            break
    if kind and kind not in keywords and len(keywords) < 4:
        keywords.append(kind.upper())

    if any(word in content for word in ("权限", "外部存储", "云端存储", "个人信息", "敏感")):
        risk = "内容涉及文件存储位置或访问权限，使用外部、云端存储及转发文件时，应确认授权范围并避免泄露敏感资料。"
    elif any(word in content for word in ("审批", "预算", "金额", "合同", "采购")):
        risk = "内容涉及审批或资金事项，执行前需核对金额、审批状态、责任人和相关材料的访问权限。"
    else:
        risk = "无明显风险"

    result = {
        "summary": summary,
        "points": points,
        "risk": risk,
        "keywords": keywords,
    }
    return json.dumps(result, ensure_ascii=False)


def normalize_attachment_summary_result(raw_text: str, name: str, kind: str, content: str) -> str:
    fallback = json.loads(fallback_attachment_summary(name, kind, content))
    parsed = extract_json_object(raw_text or "")
    if not isinstance(parsed, dict):
        return json.dumps(fallback, ensure_ascii=False)

    summary = str(parsed.get("summary", "")).strip()
    if len(summary) < 20:
        summary = fallback["summary"]
    points = normalize_list_value(parsed.get("points"), 8)
    if not points:
        points = fallback["points"]
    ai_keywords = normalize_list_value(parsed.get("keywords"), 8)
    keywords = []
    for keyword in ai_keywords + fallback["keywords"]:
        normalized_keyword = re.sub(r"[^A-Za-z0-9\u4e00-\u9fa5]", "", keyword).lower()
        if not normalized_keyword:
            continue
        duplicate = False
        for existing in keywords:
            normalized_existing = re.sub(r"[^A-Za-z0-9\u4e00-\u9fa5]", "", existing).lower()
            shorter, longer = sorted((normalized_keyword, normalized_existing), key=len)
            if shorter == longer or (len(shorter) >= 4 and shorter in longer):
                duplicate = True
                break
        if not duplicate:
            keywords.append(keyword)
        if len(keywords) >= 8:
            break
    risk = str(parsed.get("risk", "")).strip() or fallback["risk"]

    return json.dumps({
        "summary": summary[:720],
        "points": points,
        "risk": risk[:240],
        "keywords": keywords,
    }, ensure_ascii=False)


def call_deepseek_attachment_summary(name: str, mime_type: str, kind: str, content: str) -> str:
    prompt = build_attachment_summary_prompt(name, mime_type, kind, content)
    return post_chat(
        [
            {"role": "system", "content": "你是一个严格按 JSON 输出的办公附件识别与总结助手。"},
            {"role": "user", "content": prompt},
        ],
        0.2,
    )


@app.route("/", methods=["GET"])
def home():
    return f"AI server is running. provider={AI_PROVIDER}, model={LOCAL_LLM_MODEL if AI_PROVIDER == 'local' else DEEPSEEK_MODEL}"


@app.route("/ai_status", methods=["GET"])
def ai_status():
    return jsonify(
        {
            "success": True,
            "provider": AI_PROVIDER,
            "model": LOCAL_LLM_MODEL if AI_PROVIDER == "local" else DEEPSEEK_MODEL,
            "baseUrl": LOCAL_LLM_BASE_URL if AI_PROVIDER == "local" else DEEPSEEK_BASE_URL,
        }
    )


@app.route("/ocr_status", methods=["GET"])
def ocr_status():
    tesseract_available = bool(find_tesseract_command())
    try:
        import onnxruntime
        import rapidocr
        rapid_available = True
    except Exception:
        rapid_available = False

    available = rapid_available or tesseract_available
    engines = []
    if rapid_available:
        engines.append("RapidOCR")
    if tesseract_available:
        engines.append("Tesseract")
    message = f"OCR 引擎可用：{'、'.join(engines)}" if available else \
        "OCR 引擎未配置，请执行 pip install -r requirements.txt"
    return jsonify({
        "success": True,
        "available": available,
        "engines": engines,
        "lang": OCR_LANG,
        "message": message,
    })




def compact_mail_content_for_llm(content: str, max_chars: int = 9000) -> str:
    if len(content) <= max_chars:
        return content
    head_size = max_chars // 2
    tail_size = max_chars - head_size
    return content[:head_size] + "\n\n[content clipped for long-mail summary]\n\n" + content[-tail_size:]


def normalize_list_value(value, limit: int) -> list[str]:
    result = []
    if isinstance(value, list):
        source = value
    elif isinstance(value, str) and value.strip():
        source = re.split(r"[\n;；。]+", value)
    else:
        source = []
    for item in source:
        text = str(item).strip()
        text = re.sub(r"^[\-•*\d.、\s]+", "", text).strip()
        if text and text not in result:
            result.append(text[:80])
        if len(result) >= limit:
            break
    return result


def pick_keywords_from_text(text: str, subject: str) -> list[str]:
    candidates = [
        "\u9879\u76ee\u590d\u76d8", "\u95ee\u9898\u6574\u6539", "\u4e0b\u534a\u5e74\u89c4\u5212", "\u9879\u76ee\u63a8\u8fdb",
        "\u8de8\u90e8\u95e8\u534f\u540c", "\u5e02\u573a\u63a8\u5e7f", "\u7528\u6237\u8fd0\u8425", "\u6570\u636e\u590d\u76d8",
        "\u98ce\u9669\u7ba1\u63a7", "\u8d23\u4efb\u4eba", "\u9a8c\u6536\u6807\u51c6", "\u65f6\u95f4\u8282\u70b9",
        "\u6280\u672f\u90e8", "\u8fd0\u8425\u90e8", "\u5e02\u573a\u90e8", "\u4eba\u4e8b\u90e8", "\u8d22\u52a1\u90e8",
    ]
    merged = subject + "\n" + text
    result = [word for word in candidates if word in merged]
    for match in re.findall(r"[A-Za-z0-9\u4e00-\u9fa5]{2,18}(?:\u9879\u76ee|\u4f1a\u8bae|\u90e8\u95e8|\u4e2d\u5fc3|\u65b9\u6848|\u8ba1\u5212)", merged):
        if match not in result:
            result.append(match[:18])
        if len(result) >= 8:
            break
    return result[:8] or ["\u90ae\u4ef6\u603b\u7ed3", "\u5de5\u4f5c\u5b89\u6392"]


def split_cn_sentences(text: str) -> list[str]:
    normalized = re.sub(r"\s+", " ", text).strip()
    pieces = re.split(r"(?<=[\u3002\uff01\uff1f!?；;])", normalized)
    result = []
    for piece in pieces:
        piece = piece.strip()
        if len(piece) >= 12:
            result.append(piece)
        if len(result) >= 12:
            break
    return result


def fallback_mail_summary(subject: str, sender: str, content: str) -> dict:
    sentences = split_cn_sentences(content)
    summary_source = "".join(sentences[:3]) if sentences else content.strip()[:220]
    summary = summary_source[:260]
    if not summary:
        summary = f"\u8be5\u90ae\u4ef6\u6765\u81ea{sender or '\u672a\u77e5\u53d1\u4ef6\u4eba'}\uff0c\u4e3b\u9898\u4e3a\u300a{subject or '\u65e0\u4e3b\u9898'}\u300b\uff0c\u9700\u7ed3\u5408\u90ae\u4ef6\u6b63\u6587\u8fdb\u4e00\u6b65\u786e\u8ba4\u5177\u4f53\u4e8b\u9879\u3002"

    request_markers = ("请", "务必", "必须", "应当", "应于", "需要", "需在", "负责")
    action_words = (
        "准备", "完成", "提交", "上报", "回复", "反馈", "整改", "确认", "参加",
        "携带", "发送", "更新", "提供", "整理", "核对", "审批", "跟进", "关闭",
    )
    todos = []
    for sentence in split_cn_sentences(content):
        has_request = any(marker in sentence for marker in request_markers)
        has_action = any(action in sentence for action in action_words)
        if has_request and has_action:
            clean = sentence.strip(" \n\t,\uff0c\u3002\uff1b;")
            if clean and clean not in todos:
                todos.append(clean[:90])
        if len(todos) >= 4:
            break

    risk_words = ["\u98ce\u9669", "\u95ee\u9898", "\u6574\u6539", "\u5ef6\u671f", "\u6295\u8bc9", "\u8d22\u52a1", "\u9884\u7b97", "\u5ba1\u6279", "\u5408\u540c", "\u6743\u9650", "\u6570\u636e", "\u9690\u79c1", "\u654f\u611f"]
    hit_risks = [word for word in risk_words if word in content]
    if hit_risks:
        risk = "\u90ae\u4ef6\u5185\u5bb9\u6d89\u53ca" + "\u3001".join(hit_risks[:5]) + "\u7b49\u4e8b\u9879\uff0c\u8f6c\u53d1\u6216\u843d\u5730\u6267\u884c\u524d\u9700\u786e\u8ba4\u8d23\u4efb\u4eba\u3001\u65f6\u95f4\u8282\u70b9\u548c\u6743\u9650\u8303\u56f4\u3002"
    else:
        risk = "\u65e0\u660e\u663e\u98ce\u9669"

    rule_schedules = parse_schedules_by_segments(content)
    return {
        "summary": summary,
        "todos": todos,
        "risk": risk,
        "keywords": pick_keywords_from_text(content, subject),
        "schedule": rule_schedules,
    }


def normalize_mail_summary_result(raw_text: str, subject: str, sender: str, content: str) -> str:
    parsed = extract_json_object(raw_text or "")
    fallback = fallback_mail_summary(subject, sender, content)
    if not isinstance(parsed, dict):
        return json.dumps(fallback, ensure_ascii=False)

    summary = str(parsed.get("summary", "")).strip() or fallback["summary"]
    todos = normalize_list_value(parsed.get("todos"), 6) or fallback["todos"]
    keywords = normalize_list_value(parsed.get("keywords"), 8) or fallback["keywords"]
    risk = str(parsed.get("risk", "")).strip() or fallback["risk"]

    schedules = []
    schedule_value = parsed.get("schedule", [])
    if isinstance(schedule_value, list):
        for item in schedule_value:
            if isinstance(item, dict):
                title = str(item.get("title", "")).strip()
                day = str(item.get("date", "")).strip()
                start = str(item.get("startTime", "")).strip()
                end = str(item.get("endTime", "")).strip()
                if title and day and start and end:
                    schedules.append({"title": title, "date": day, "startTime": start, "endTime": end})
            if len(schedules) >= 4:
                break
    if not schedules:
        schedules = fallback["schedule"]

    normalized = {
        "summary": summary[:320],
        "todos": todos,
        "risk": risk[:220],
        "keywords": keywords,
        "schedule": schedules,
    }
    return json.dumps(normalized, ensure_ascii=False)


@app.route("/summarize", methods=["POST"])
def summarize():
    try:
        data = request.get_json(silent=True) or {}
        subject = data.get("subject", "")
        sender = data.get("sender", "")
        content = data.get("content", "")

        if not content.strip():
            return jsonify({"error": "content is required"}), 400

        masked_content = mask_sensitive_text(content)
        llm_content = compact_mail_content_for_llm(masked_content)
        try:
            ai_result = call_deepseek_mail_summary(subject, sender, llm_content)
            ai_result = repair_mail_summary_schedule(ai_result, masked_content)
            normalized_result = normalize_mail_summary_result(ai_result, subject, sender, masked_content)
        except Exception:
            normalized_result = json.dumps(fallback_mail_summary(subject, sender, masked_content), ensure_ascii=False)

        return jsonify(
            {
                "success": True,
                "masked": masked_content != content,
                "result": normalized_result,
            }
        )
    except Exception as error:
        return jsonify({"success": False, "error": str(error)}), 500


@app.route("/summarize_attachment", methods=["POST"])
def summarize_attachment():
    try:
        data = request.get_json(silent=True) or {}
        name = str(data.get("name", "")).strip()
        mime_type = str(data.get("mimeType", data.get("mime_type", ""))).strip()
        file_base64 = str(data.get("fileBase64", data.get("file_base64", ""))).strip()

        if not name:
            return jsonify({"success": False, "error": "name is required"}), 400
        if not file_base64:
            return jsonify({"success": False, "error": "fileBase64 is required"}), 400

        try:
            file_bytes = base64.b64decode(file_base64, validate=False)
        except Exception:
            return jsonify({"success": False, "error": "invalid fileBase64"}), 400

        if not file_bytes:
            return jsonify({"success": False, "error": "attachment file is empty"}), 400
        if len(file_bytes) > 8 * 1024 * 1024:
            return jsonify({"success": False, "error": "attachment is too large for AI summary"}), 400

        content, kind = extract_attachment_content(name, mime_type, file_bytes)
        if not content.strip():
            return jsonify({"success": False, "error": "attachment content cannot be extracted"}), 400

        safe_content = mask_sensitive_text(content)
        try:
            raw_result = call_deepseek_attachment_summary(name, mime_type, kind, safe_content)
            result = normalize_attachment_summary_result(raw_result, name, kind, safe_content)
        except Exception as error:
            app.logger.warning("Attachment summary model failed; fallback used: %s", error)
            result = fallback_attachment_summary(name, kind, safe_content)

        return jsonify({"success": True, "result": result})
    except Exception as error:
        return jsonify({"success": False, "error": str(error)}), 500


@app.route("/parse_schedule", methods=["POST"])
def parse_schedule():
    try:
        data = request.get_json(silent=True) or {}
        content = data.get("content", "")

        if not content.strip():
            return jsonify({"success": False, "error": "content is required"}), 400

        rule_result = parse_schedule_by_rules(content)
        if rule_result:
            return jsonify({"success": True, "result": json.dumps(rule_result, ensure_ascii=False)})

        deepseek_result = call_deepseek_schedule_parse(content)
        return jsonify({"success": True, "result": deepseek_result})
    except requests.exceptions.RequestException as error:
        return jsonify({"success": False, "error": f"DeepSeek request failed: {str(error)}"}), 500
    except Exception as error:
        return jsonify({"success": False, "error": str(error)}), 500


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8000, debug=True)
