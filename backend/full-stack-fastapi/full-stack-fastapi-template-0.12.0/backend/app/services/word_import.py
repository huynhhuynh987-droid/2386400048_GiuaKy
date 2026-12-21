from __future__ import annotations

import io
import re
from dataclasses import dataclass, field

from docx import Document
from sqlmodel import Session, select

from app.toeic_models import (
    AnswerOption,
    Exam,
    ExamPart,
    ImportErrorDetail,
    Passage,
    Question,
    ReadingGroup,
)

TAG_PATTERN = re.compile(r"^\[([A-Za-z0-9_\s]+)\]\s*(.*)$")
LEADING_NUMBER_PATTERN = re.compile(r"^(\d+)\s*[.):\-]?\s*(.*)$")
STUDENT_PREFIX_PATTERN = re.compile(r"^(\d+)_(.+)$")

VALID_TAGS = {
    # Legacy / generic tags
    "EXAM_CODE",
    "EXAM_NAME",
    "DESCRIPTION",
    "DURATION",
    "PART",
    "PART 5",
    "PART 6",
    "PART 7",
    "PART_NAME",
    "INSTRUCTIONS",
    "GROUP",
    "GROUP_TITLE",
    "GROUP_CONTENT",
    "END_GROUP",
    "PASSAGE",
    "PASSAGE_TITLE",
    "END_PASSAGE",
    "QUESTION",
    "Q",
    "A",
    "B",
    "C",
    "D",
    "ANSWER",
    "CORRECT",
    "HINT",
    # Student-prefixed TOEIC Word tags (after stripping "<student_id>_")
    "EXAM",
    "TIME",
    "TOTAL",
    "DIRECTIONS",
    "SHUFFLE_Q",
    "CONTENT",
    "ANS",
    "SHUFFLE_A",
    "END_Q",
    "END_PART",
    "INTRO",
    "END_EXAM",
}


class WordValidationError(Exception):
    def __init__(self, errors: list[ImportErrorDetail]) -> None:
        self.errors = errors
        super().__init__("File Word không hợp lệ")


@dataclass
class ParsedOption:
    label: str
    content: str
    line_num: int


@dataclass
class ParsedQuestion:
    question_number: int | None
    content: str
    line_num: int
    hint: str | None = None
    shuffle_question: bool = False
    shuffle_options: bool = False
    options: list[ParsedOption] = field(default_factory=list)
    answer_labels: list[str] = field(default_factory=list)
    passage_index: int | None = None


@dataclass
class ParsedPassage:
    title: str | None = None
    content_lines: list[str] = field(default_factory=list)
    line_num: int = 0

    @property
    def content(self) -> str:
        return "\n".join(line for line in self.content_lines if line.strip()).strip()


@dataclass
class ParsedGroup:
    title: str | None = None
    content: str | None = None
    shuffle_questions: bool = False
    line_num: int = 0
    passages: list[ParsedPassage] = field(default_factory=list)
    questions: list[ParsedQuestion] = field(default_factory=list)


@dataclass
class ParsedPart:
    part_number: int
    part_name: str
    instructions: str | None = None
    shuffle_questions: bool = False
    line_num: int = 0
    groups: list[ParsedGroup] = field(default_factory=list)
    questions: list[ParsedQuestion] = field(default_factory=list)


@dataclass
class ParsedExam:
    exam_code: str = ""
    exam_name: str = ""
    description: str | None = None
    duration_minutes: int | None = None
    expected_total_questions: int | None = None
    parts: list[ParsedPart] = field(default_factory=list)


def _parse_yes_no(value: str) -> bool | None:
    norm = value.strip().upper()
    if norm in {"YES", "TRUE", "1"}:
        return True
    if norm in {"NO", "FALSE", "0"}:
        return False
    return None


def _derive_exam_code(exam_name: str, prefix: str | None) -> str:
    slug = re.sub(r"[^A-Za-z0-9]+", "_", exam_name).strip("_").upper()
    if prefix:
        code = f"{prefix}_{slug}"
    else:
        code = slug
    return code[:50] if code else "TOEIC_EXAM"


def _extract_paragraphs(file_bytes: bytes) -> list[tuple[int, str]]:
    try:
        doc = Document(io.BytesIO(file_bytes))
    except Exception as exc:
        raise WordValidationError(
            [
                ImportErrorDetail(
                    location="File",
                    message=f"Không thể đọc file Word (.docx): {exc}",
                )
            ]
        ) from exc

    lines: list[tuple[int, str]] = []
    for idx, para in enumerate(doc.paragraphs, start=1):
        text = para.text.strip()
        if text:
            lines.append((idx, text))
    return lines


def parse_and_validate_docx(file_bytes: bytes) -> ParsedExam:
    lines = _extract_paragraphs(file_bytes)
    if not lines:
        raise WordValidationError(
            [
                ImportErrorDetail(
                    location="File",
                    message="File Word rỗng, không có nội dung đề thi.",
                )
            ]
        )

    errors: list[ImportErrorDetail] = []
    exam = ParsedExam()
    detected_prefix: str | None = None

    current_part: ParsedPart | None = None
    current_group: ParsedGroup | None = None
    current_passage: ParsedPassage | None = None
    current_question: ParsedQuestion | None = None
    pending_passage_title: str | None = None
    exam_ended = False
    seen_parts: set[int] = set()

    def close_question() -> None:
        nonlocal current_question
        current_question = None

    def close_passage() -> None:
        nonlocal current_passage
        current_passage = None

    def close_group() -> None:
        nonlocal current_group, pending_passage_title
        close_passage()
        close_question()
        pending_passage_title = None
        current_group = None

    def close_part() -> None:
        nonlocal current_part
        close_group()
        current_part = None

    for line_num, text in lines:
        loc = f"Đoạn {line_num}"
        match = TAG_PATTERN.match(text)

        if exam_ended:
            errors.append(
                ImportErrorDetail(
                    location=loc,
                    message=f"Nội dung xuất hiện sau thẻ kết thúc đề thi [END_EXAM]: '{text}'",
                )
            )
            continue

        if not match:
            # Continuation line for passage, question content, or group intro
            if current_question is not None and not current_question.options:
                if current_question.content:
                    current_question.content = f"{current_question.content}\n{text}".strip()
                else:
                    current_question.content = text
            elif current_passage is not None:
                current_passage.content_lines.append(text)
            elif current_group is not None and current_group.content is not None:
                current_group.content = f"{current_group.content}\n{text}".strip()
            else:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Nội dung không nằm trong thẻ đánh dấu hợp lệ: '{text}'",
                    )
                )
            continue

        raw_tag_full = match.group(1).strip().upper()
        value = match.group(2).strip()

        # Strip optional "<student_id>_" prefix (e.g. "2386400048_PART" -> "PART")
        raw_tag = raw_tag_full
        prefix_match = STUDENT_PREFIX_PATTERN.match(raw_tag_full)
        if prefix_match:
            if detected_prefix is None:
                detected_prefix = prefix_match.group(1)
            raw_tag = prefix_match.group(2).strip()

        # Normalize tags like [QUESTION 101] or [Q 101]
        question_num_from_tag: int | None = None
        if raw_tag.startswith("QUESTION ") or raw_tag.startswith("Q "):
            parts_tag = raw_tag.split(maxsplit=1)
            raw_tag = parts_tag[0]
            if parts_tag[1].isdigit():
                question_num_from_tag = int(parts_tag[1])
            else:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Số thứ tự câu hỏi trong thẻ [{match.group(1)}] không hợp lệ.",
                    )
                )
                continue

        if raw_tag not in VALID_TAGS:
            errors.append(
                ImportErrorDetail(
                    location=loc,
                    message=f"Thẻ đánh dấu không hợp lệ hoặc sai cấu trúc: '[{match.group(1)}]'",
                )
            )
            continue

        # --- Exam Metadata ---
        if raw_tag == "EXAM_CODE":
            if not value:
                errors.append(
                    ImportErrorDetail(
                        location=loc, message="Thẻ [EXAM_CODE] không được để trống."
                    )
                )
            exam.exam_code = value
            continue

        if raw_tag in {"EXAM_NAME", "EXAM"}:
            if not value:
                errors.append(
                    ImportErrorDetail(
                        location=loc, message=f"Thẻ [{match.group(1)}] không được để trống."
                    )
                )
            exam.exam_name = value
            continue

        if raw_tag == "DESCRIPTION":
            exam.description = value
            continue

        if raw_tag in {"DURATION", "TIME"}:
            try:
                dur = int(value)
                if dur <= 0:
                    raise ValueError
                exam.duration_minutes = dur
            except ValueError:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Thời lượng [{match.group(1)}] phải là số nguyên dương (nhận được: '{value}').",
                    )
                )
            continue

        if raw_tag == "TOTAL":
            try:
                total_q = int(value)
                if total_q <= 0:
                    raise ValueError
                exam.expected_total_questions = total_q
            except ValueError:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Tổng số câu [{match.group(1)}] phải là số nguyên dương (nhận được: '{value}').",
                    )
                )
            continue

        if raw_tag == "END_EXAM":
            close_part()
            exam_ended = True
            continue

        # --- Part ---
        if raw_tag in {"PART", "PART 5", "PART 6", "PART 7"}:
            close_part()
            if raw_tag == "PART":
                try:
                    part_num = int(value.split()[0]) if value else -1
                except ValueError:
                    part_num = -1
                part_name_default = f"Part {part_num}"
            else:
                part_num = int(raw_tag.split()[1])
                part_name_default = value if value else f"Part {part_num}"

            if part_num not in {5, 6, 7}:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"PartNumber không hợp lệ (chỉ chấp nhận Part 5, 6, 7): '{text}'",
                    )
                )
                current_part = None
                continue

            if part_num in seen_parts:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Part {part_num} bị khai báo trùng lặp.",
                    )
                )
            seen_parts.add(part_num)
            current_part = ParsedPart(
                part_number=part_num,
                part_name=part_name_default,
                line_num=line_num,
            )
            exam.parts.append(current_part)
            continue

        if raw_tag == "END_PART":
            if current_part is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Thẻ [{match.group(1)}] không khớp với thẻ [PART] mở trước đó.",
                    )
                )
            else:
                close_part()
            continue

        if raw_tag == "PART_NAME":
            if current_part is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message="Thẻ [PART_NAME] phải nằm sau thẻ [PART ...].",
                    )
                )
            elif value:
                current_part.part_name = value
            continue

        if raw_tag in {"INSTRUCTIONS", "DIRECTIONS"}:
            if current_part is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Thẻ [{match.group(1)}] phải nằm sau thẻ [PART ...].",
                    )
                )
            else:
                current_part.instructions = value
            continue

        if raw_tag == "SHUFFLE_Q":
            flag = _parse_yes_no(value)
            if flag is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Giá trị [{match.group(1)}] phải là YES hoặc NO (nhận được: '{value}').",
                    )
                )
                continue
            if current_question is not None:
                current_question.shuffle_question = flag
            elif current_group is not None:
                current_group.shuffle_questions = flag
            elif current_part is not None:
                current_part.shuffle_questions = flag
            else:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Thẻ [{match.group(1)}] phải nằm trong Part, Group hoặc Question.",
                    )
                )
            continue

        # --- Group ---
        if raw_tag == "GROUP":
            close_group()
            if current_part is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message="Thẻ [GROUP] phải nằm bên trong một Part.",
                    )
                )
                continue
            if current_part.part_number == 5:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message="Part 5 không được phép chứa [GROUP] hoặc đoạn văn.",
                    )
                )
                continue
            current_group = ParsedGroup(
                title=value or None,
                line_num=line_num,
            )
            current_part.groups.append(current_group)
            continue

        if raw_tag == "GROUP_TITLE":
            if current_group is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message="Thẻ [GROUP_TITLE] phải nằm bên trong [GROUP].",
                    )
                )
            else:
                current_group.title = value
            continue

        if raw_tag in {"GROUP_CONTENT", "INTRO"}:
            if current_group is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Thẻ [{match.group(1)}] phải nằm bên trong [GROUP].",
                    )
                )
            else:
                current_group.content = value
            continue

        if raw_tag == "END_GROUP":
            if current_group is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Thẻ [{match.group(1)}] không khớp với thẻ [GROUP] mở trước đó.",
                    )
                )
            else:
                close_group()
            continue

        # --- Passage ---
        if raw_tag == "PASSAGE":
            close_question()
            if current_part is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message="Thẻ [PASSAGE] phải nằm bên trong một Part.",
                    )
                )
                continue
            if current_part.part_number == 5:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message="Part 5 không được chứa đoạn văn [PASSAGE].",
                    )
                )
                continue
            if current_group is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message="Đoạn văn [PASSAGE] trong Part 6/7 phải nằm trong một [GROUP].",
                    )
                )
                continue
            current_passage = ParsedPassage(
                title=pending_passage_title,
                line_num=line_num,
            )
            pending_passage_title = None
            if value:
                current_passage.content_lines.append(value)
            current_group.passages.append(current_passage)
            continue

        if raw_tag == "PASSAGE_TITLE":
            if current_passage is not None:
                current_passage.title = value
            elif current_group is not None:
                pending_passage_title = value
            else:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message="Thẻ [PASSAGE_TITLE] phải nằm bên trong [GROUP] hoặc sau thẻ [PASSAGE].",
                    )
                )
            continue

        if raw_tag == "END_PASSAGE":
            if current_passage is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Thẻ [{match.group(1)}] không khớp với thẻ [PASSAGE] mở trước đó.",
                    )
                )
            else:
                close_passage()
            continue

        # --- Question ---
        if raw_tag in {"QUESTION", "Q"}:
            if current_part is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message="Câu hỏi phải nằm bên trong một Part ([PART 5], [PART 6], hoặc [PART 7]).",
                    )
                )
                continue

            if current_part.part_number in {6, 7} and current_group is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Câu hỏi trong Part {current_part.part_number} phải nằm trong một [GROUP] có đoạn văn.",
                    )
                )
                continue

            q_num = question_num_from_tag
            q_content = value
            if q_num is None:
                num_match = LEADING_NUMBER_PATTERN.match(value)
                if num_match:
                    q_num = int(num_match.group(1))
                    q_content = num_match.group(2).strip()

            passage_idx: int | None = None
            if current_group is not None and current_group.passages:
                passage_idx = len(current_group.passages) - 1

            current_question = ParsedQuestion(
                question_number=q_num,
                content=q_content,
                line_num=line_num,
                passage_index=passage_idx,
            )
            if current_group is not None:
                current_group.questions.append(current_question)
            else:
                current_part.questions.append(current_question)
            continue

        if raw_tag == "CONTENT":
            if current_question is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Thẻ [{match.group(1)}] phải nằm bên trong một câu hỏi.",
                    )
                )
            else:
                current_question.content = value
            continue

        if raw_tag == "END_Q":
            if current_question is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Thẻ [{match.group(1)}] không khớp với thẻ [Q] mở trước đó.",
                    )
                )
            else:
                close_question()
            continue

        # --- Options A, B, C, D ---
        if raw_tag in {"A", "B", "C", "D"}:
            if current_question is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Đáp án [{match.group(1)}] xuất hiện trước thẻ câu hỏi.",
                    )
                )
                continue
            current_question.options.append(
                ParsedOption(label=raw_tag, content=value, line_num=line_num)
            )
            continue

        # --- Answer / Correct ---
        if raw_tag in {"ANSWER", "CORRECT", "ANS"}:
            if current_question is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Thẻ [{match.group(1)}] xuất hiện trước thẻ câu hỏi.",
                    )
                )
                continue
            tokens = [t.strip().upper() for t in re.split(r"[,;\s]+", value) if t.strip()]
            if not tokens:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message="Thẻ đáp án đúng không được để trống.",
                    )
                )
            else:
                current_question.answer_labels.extend(tokens)
            continue

        # --- Hint ---
        if raw_tag == "HINT":
            if current_question is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Thẻ [{match.group(1)}] xuất hiện trước thẻ câu hỏi.",
                    )
                )
            else:
                current_question.hint = value
            continue

        # --- Shuffle options ---
        if raw_tag == "SHUFFLE_A":
            if current_question is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Thẻ [{match.group(1)}] xuất hiện trước thẻ câu hỏi.",
                    )
                )
                continue
            flag = _parse_yes_no(value)
            if flag is None:
                errors.append(
                    ImportErrorDetail(
                        location=loc,
                        message=f"Giá trị [{match.group(1)}] phải là YES hoặc NO (nhận được: '{value}').",
                    )
                )
            else:
                current_question.shuffle_options = flag
            continue

    # Derive ExamCode if file uses [EXAM] without explicit [EXAM_CODE]
    if not exam.exam_code and exam.exam_name:
        exam.exam_code = _derive_exam_code(exam.exam_name, detected_prefix)

    # --- Structural & Semantic Validations ---
    if not exam.exam_code:
        errors.append(
            ImportErrorDetail(
                location="Thông tin đề thi",
                message="Thiếu mã đề thi bắt buộc [EXAM_CODE] hoặc [EXAM].",
            )
        )
    if not exam.exam_name:
        errors.append(
            ImportErrorDetail(
                location="Thông tin đề thi",
                message="Thiếu tên đề thi bắt buộc [EXAM_NAME] hoặc [EXAM].",
            )
        )
    if exam.duration_minutes is None:
        errors.append(
            ImportErrorDetail(
                location="Thông tin đề thi",
                message="Thiếu thời lượng làm bài bắt buộc [DURATION] hoặc [TIME].",
            )
        )
    if not exam.parts:
        errors.append(
            ImportErrorDetail(
                location="Cấu trúc đề thi",
                message="Đề thi chưa có Part nào ([PART 5], [PART 6], hoặc [PART 7]).",
            )
        )

    all_questions: list[tuple[int, ParsedQuestion]] = []

    for part in exam.parts:
        if part.part_number == 5 and not part.questions:
            errors.append(
                ImportErrorDetail(
                    location=f"Part {part.part_number} (Đoạn {part.line_num})",
                    message="Part 5 không có câu hỏi nào.",
                )
            )
        if part.part_number in {6, 7} and not part.groups:
            errors.append(
                ImportErrorDetail(
                    location=f"Part {part.part_number} (Đoạn {part.line_num})",
                    message=f"Part {part.part_number} phải có ít nhất một [GROUP] chứa đoạn văn và câu hỏi.",
                )
            )

        for q in part.questions:
            all_questions.append((part.part_number, q))

        for g_idx, group in enumerate(part.groups, start=1):
            g_loc = f"Part {part.part_number} - Nhóm {g_idx} (Đoạn {group.line_num})"
            if not group.passages:
                errors.append(
                    ImportErrorDetail(
                        location=g_loc,
                        message="Nhóm đọc hiểu thiếu đoạn văn [PASSAGE].",
                    )
                )
            for p_idx, passage in enumerate(group.passages, start=1):
                if not passage.content:
                    errors.append(
                        ImportErrorDetail(
                            location=f"{g_loc} - Đoạn văn {p_idx} (Đoạn {passage.line_num})",
                            message="Nội dung đoạn văn [PASSAGE] không được để trống.",
                        )
                    )
            if not group.questions:
                errors.append(
                    ImportErrorDetail(
                        location=g_loc,
                        message="Nhóm đọc hiểu không có câu hỏi nào liên kết với đoạn văn.",
                    )
                )
            for q in group.questions:
                if group.passages and (
                    q.passage_index is None
                    or q.passage_index < 0
                    or q.passage_index >= len(group.passages)
                ):
                    errors.append(
                        ImportErrorDetail(
                            location=f"Câu hỏi (Đoạn {q.line_num})",
                            message="Liên kết giữa câu hỏi và đoạn văn không hợp lệ.",
                        )
                    )
                all_questions.append((part.part_number, q))

    if not all_questions:
        errors.append(
            ImportErrorDetail(
                location="Đề thi",
                message="Đề thi không có câu hỏi nào.",
            )
        )
    elif (
        exam.expected_total_questions is not None
        and len(all_questions) != exam.expected_total_questions
    ):
        errors.append(
            ImportErrorDetail(
                location="Tổng số câu",
                message=(
                    f"Tổng số câu hỏi thực tế ({len(all_questions)}) không khớp với "
                    f"giá trị [TOTAL] ({exam.expected_total_questions})."
                ),
            )
        )

    # Validate each question's content, options, answer, and sequential numbering
    expected_q_number: int | None = None
    for part_num, q in all_questions:
        q_label = (
            f"Câu {q.question_number}"
            if q.question_number is not None
            else f"Câu hỏi tại đoạn {q.line_num}"
        )
        q_loc = f"Part {part_num} - {q_label} (Đoạn {q.line_num})"

        if q.question_number is None or q.question_number <= 0:
            errors.append(
                ImportErrorDetail(
                    location=q_loc,
                    message="Câu hỏi thiếu số thứ tự hợp lệ (ví dụ: [QUESTION 101] hoặc [Q] 101).",
                )
            )
        else:
            if expected_q_number is None:
                expected_q_number = q.question_number + 1
            else:
                if q.question_number != expected_q_number:
                    errors.append(
                        ImportErrorDetail(
                            location=q_loc,
                            message=(
                                f"Sai thứ tự câu hỏi: mong đợi câu {expected_q_number} "
                                f"nhưng nhận được câu {q.question_number}."
                            ),
                        )
                    )
                expected_q_number = q.question_number + 1

        if not q.content.strip():
            errors.append(
                ImportErrorDetail(
                    location=q_loc,
                    message="Nội dung câu hỏi không được để trống.",
                )
            )

        # Check 4 options A, B, C, D
        labels = [opt.label for opt in q.options]
        if len(q.options) != 4 or set(labels) != {"A", "B", "C", "D"}:
            errors.append(
                ImportErrorDetail(
                    location=q_loc,
                    message=(
                        f"Câu hỏi phải có đúng 4 lựa chọn A, B, C, D "
                        f"(hiện có: {labels if labels else 'không có'})."
                    ),
                )
            )
        for opt in q.options:
            if not opt.content.strip():
                errors.append(
                    ImportErrorDetail(
                        location=f"{q_loc} - Đáp án [{opt.label}]",
                        message=f"Nội dung lựa chọn [{opt.label}] không được để trống.",
                    )
                )

        # Check exactly 1 valid correct answer
        if len(q.answer_labels) == 0:
            errors.append(
                ImportErrorDetail(
                    location=q_loc,
                    message="Thiếu đáp án đúng ([ANSWER] / [ANS]).",
                )
            )
        elif len(q.answer_labels) > 1:
            errors.append(
                ImportErrorDetail(
                    location=q_loc,
                    message=f"Câu hỏi có nhiều hơn 1 đáp án đúng: {', '.join(q.answer_labels)}.",
                )
            )
        elif q.answer_labels[0] not in {"A", "B", "C", "D"}:
            errors.append(
                ImportErrorDetail(
                    location=q_loc,
                    message=f"Đáp án đúng '{q.answer_labels[0]}' không hợp lệ (chỉ chấp nhận A, B, C, D).",
                )
            )

    if errors:
        raise WordValidationError(errors)

    return exam


def save_parsed_exam_transactional(
    session: Session,
    parsed: ParsedExam,
    *,
    simulate_failure: bool = False,
) -> tuple[Exam, int, int, int, int]:
    """Lưu toàn bộ đề thi trong 1 transaction; rollback toàn bộ nếu có lỗi."""
    existing = session.exec(
        select(Exam).where(Exam.ExamCode == parsed.exam_code)
    ).first()
    if existing is not None:
        raise WordValidationError(
            [
                ImportErrorDetail(
                    location="EXAM_CODE",
                    message=f"Mã đề thi '{parsed.exam_code}' đã tồn tại trong hệ thống.",
                )
            ]
        )

    total_questions = sum(
        len(part.questions) + sum(len(g.questions) for g in part.groups)
        for part in parsed.parts
    )
    total_groups = sum(len(part.groups) for part in parsed.parts)
    total_passages = sum(
        sum(len(g.passages) for g in part.groups) for part in parsed.parts
    )

    try:
        exam = Exam(
            ExamCode=parsed.exam_code,
            ExamName=parsed.exam_name,
            Description=parsed.description,
            DurationMinutes=parsed.duration_minutes or 75,
            TotalQuestions=total_questions,
            Status="Draft",
        )
        session.add(exam)
        session.flush()

        for p_order, part_data in enumerate(parsed.parts, start=1):
            exam_part = ExamPart(
                ExamID=exam.ExamID,  # type: ignore[arg-type]
                PartNumber=part_data.part_number,
                PartName=part_data.part_name,
                Instructions=part_data.instructions,
                DisplayOrder=p_order,
                ShuffleQuestions=part_data.shuffle_questions,
            )
            session.add(exam_part)
            session.flush()

            # Standalone questions (Part 5)
            for q_order, q_data in enumerate(part_data.questions, start=1):
                _insert_question_and_options(
                    session=session,
                    part_id=exam_part.PartID,  # type: ignore[arg-type]
                    group_id=None,
                    passage_id=None,
                    q_data=q_data,
                    display_order=q_order,
                )

            # Reading groups & passages (Part 6 & 7)
            for g_order, group_data in enumerate(part_data.groups, start=1):
                reading_group = ReadingGroup(
                    PartID=exam_part.PartID,  # type: ignore[arg-type]
                    GroupTitle=group_data.title,
                    GroupContent=group_data.content,
                    DisplayOrder=g_order,
                    ShuffleQuestions=group_data.shuffle_questions,
                )
                session.add(reading_group)
                session.flush()

                passage_ids: list[int] = []
                for pas_order, pas_data in enumerate(group_data.passages, start=1):
                    passage = Passage(
                        GroupID=reading_group.GroupID,  # type: ignore[arg-type]
                        PassageTitle=pas_data.title,
                        PassageContent=pas_data.content,
                        DisplayOrder=pas_order,
                    )
                    session.add(passage)
                    session.flush()
                    passage_ids.append(passage.PassageID)  # type: ignore[arg-type]

                for q_order, q_data in enumerate(group_data.questions, start=1):
                    linked_passage_id = (
                        passage_ids[q_data.passage_index]
                        if q_data.passage_index is not None
                        and 0 <= q_data.passage_index < len(passage_ids)
                        else None
                    )
                    _insert_question_and_options(
                        session=session,
                        part_id=exam_part.PartID,  # type: ignore[arg-type]
                        group_id=reading_group.GroupID,
                        passage_id=linked_passage_id,
                        q_data=q_data,
                        display_order=q_order,
                    )

        if simulate_failure:
            raise RuntimeError("Lỗi giả lập trong quá trình lưu để kiểm thử rollback.")

        session.commit()
        session.refresh(exam)
        return exam, len(parsed.parts), total_groups, total_passages, total_questions
    except Exception:
        session.rollback()
        raise


def _insert_question_and_options(
    *,
    session: Session,
    part_id: int,
    group_id: int | None,
    passage_id: int | None,
    q_data: ParsedQuestion,
    display_order: int,
) -> None:
    question = Question(
        PartID=part_id,
        GroupID=group_id,
        PassageID=passage_id,
        QuestionNumber=q_data.question_number or display_order,
        QuestionContent=q_data.content,
        Hint=q_data.hint,
        DisplayOrder=display_order,
        ShuffleQuestion=q_data.shuffle_question,
        ShuffleOptions=q_data.shuffle_options,
    )
    session.add(question)
    session.flush()

    correct_label = q_data.answer_labels[0]
    for opt_order, opt_data in enumerate(q_data.options, start=1):
        option = AnswerOption(
            QuestionID=question.QuestionID,  # type: ignore[arg-type]
            OptionLabel=opt_data.label,
            OptionContent=opt_data.content,
            IsCorrect=(opt_data.label == correct_label),
            DisplayOrder=opt_order,
        )
        session.add(option)
