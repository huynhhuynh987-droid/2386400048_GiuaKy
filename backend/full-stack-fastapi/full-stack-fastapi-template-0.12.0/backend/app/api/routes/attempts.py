from __future__ import annotations

import random
from decimal import Decimal

from fastapi import APIRouter, HTTPException, Query, status
from sqlmodel import select

from app.api.deps import SessionDep
from app.toeic_models import (
    AnswerOption,
    AnswerOptionPublic,
    AttemptResultPublic,
    AttemptSummaryPublic,
    Exam,
    ExamAttempt,
    ExamPart,
    PartScoreSummary,
    Passage,
    PassageImage,
    PassageImagePublic,
    PassagePublic,
    Question,
    QuestionReviewItem,
    ReadingGroup,
    SaveAnswerRequest,
    SaveAnswerResponse,
    StartAttemptRequest,
    StartAttemptResponse,
    Student,
    StudentAnswer,
    StudentExamPartPublic,
    StudentOptionPublic,
    StudentQuestionPublic,
    StudentReadingGroupPublic,
    SubmitAttemptRequest,
    utc_now_naive,
)

router = APIRouter(prefix="/attempts", tags=["attempts"])

OPTION_LABELS = ["A", "B", "C", "D"]


def _calc_toeic_reading_score(total_correct: int, total_questions: int) -> int:
    if total_questions <= 0 or total_correct <= 0:
        return 5
    ratio = total_correct / total_questions
    scaled = round((ratio * 495) / 5) * 5
    return max(5, min(495, int(scaled)))


def _get_or_create_student(
    session: SessionDep,
    student_code: str | None,
    full_name: str | None,
    email: str | None,
) -> Student:
    cleaned_code = (student_code or "").strip()
    if cleaned_code:
        existing = session.exec(
            select(Student).where(Student.StudentCode == cleaned_code)
        ).first()
        if existing:
            if full_name and full_name.strip() and existing.FullName != full_name.strip():
                existing.FullName = full_name.strip()
                session.add(existing)
                session.commit()
                session.refresh(existing)
            return existing

        safe_email = (email or "").strip() or f"{cleaned_code.lower()}@student.toeic.local"
        email_taken = session.exec(
            select(Student).where(Student.Email == safe_email)
        ).first()
        if email_taken:
            safe_email = f"{cleaned_code.lower()}_{random.randint(1000, 9999)}@student.toeic.local"

        student = Student(
            StudentCode=cleaned_code,
            FullName=(full_name or "").strip() or f"Sinh viên {cleaned_code}",
            Email=safe_email,
            PasswordHash="MOBILE_APP",
        )
        session.add(student)
        session.commit()
        session.refresh(student)
        return student

    default_student = session.exec(
        select(Student).order_by(Student.StudentID.asc())  # type: ignore[union-attr]
    ).first()
    if default_student:
        return default_student

    student = Student(
        StudentCode="2386400048",
        FullName="Sinh viên thi TOEIC",
        Email="2386400048@student.toeic.local",
        PasswordHash="MOBILE_APP",
    )
    session.add(student)
    session.commit()
    session.refresh(student)
    return student


def _build_student_question(
    session: SessionDep,
    question: Question,
) -> StudentQuestionPublic:
    options = list(
        session.exec(
            select(AnswerOption)
            .where(AnswerOption.QuestionID == question.QuestionID)
            .order_by(AnswerOption.DisplayOrder)
        ).all()
    )

    if question.ShuffleOptions and len(options) > 1:
        random.shuffle(options)

    public_options: list[StudentOptionPublic] = []
    for idx, opt in enumerate(options):
        display_label = (
            OPTION_LABELS[idx]
            if question.ShuffleOptions and idx < len(OPTION_LABELS)
            else opt.OptionLabel
        )
        public_options.append(
            StudentOptionPublic(
                OptionID=opt.OptionID,  # type: ignore[arg-type]
                OptionLabel=display_label,
                OptionContent=opt.OptionContent,
                DisplayOrder=idx + 1,
            )
        )

    return StudentQuestionPublic(
        QuestionID=question.QuestionID,  # type: ignore[arg-type]
        PartID=question.PartID,
        GroupID=question.GroupID,
        PassageID=question.PassageID,
        QuestionNumber=question.QuestionNumber,
        QuestionContent=question.QuestionContent,
        DisplayOrder=question.DisplayOrder,
        ShuffleOptions=question.ShuffleOptions,
        options=public_options,
    )


def _build_attempt_result(
    session: SessionDep,
    attempt: ExamAttempt,
) -> AttemptResultPublic:
    exam = session.get(Exam, attempt.ExamID)
    student = session.get(Student, attempt.StudentID)
    if not exam or not student:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Không tìm thấy thông tin đề thi hoặc sinh viên của lượt thi.",
        )

    parts = list(
        session.exec(
            select(ExamPart)
            .where(ExamPart.ExamID == exam.ExamID)
            .order_by(ExamPart.DisplayOrder)
        ).all()
    )

    saved_answers = session.exec(
        select(StudentAnswer).where(StudentAnswer.AttemptID == attempt.AttemptID)
    ).all()
    answer_by_q = {sa.QuestionID: sa for sa in saved_answers}

    part_breakdown: list[PartScoreSummary] = []
    reviews: list[QuestionReviewItem] = []

    for part in parts:
        part_questions = list(
            session.exec(
                select(Question)
                .where(Question.PartID == part.PartID)
                .order_by(Question.QuestionNumber, Question.DisplayOrder)
            ).all()
        )
        p_correct = 0
        p_incorrect = 0
        p_unanswered = 0

        for q in part_questions:
            options = list(
                session.exec(
                    select(AnswerOption)
                    .where(AnswerOption.QuestionID == q.QuestionID)
                    .order_by(AnswerOption.DisplayOrder)
                ).all()
            )
            opt_by_id = {opt.OptionID: opt for opt in options}
            correct_opt = next((opt for opt in options if opt.IsCorrect), None)

            sa = answer_by_q.get(q.QuestionID)  # type: ignore[arg-type]
            selected_opt_id = sa.SelectedOptionID if sa else None
            selected_opt = (
                opt_by_id.get(selected_opt_id) if selected_opt_id is not None else None
            )

            if selected_opt is None:
                q_status = "unanswered"
                is_correct = None
                p_unanswered += 1
            elif selected_opt.IsCorrect:
                q_status = "correct"
                is_correct = True
                p_correct += 1
            else:
                q_status = "incorrect"
                is_correct = False
                p_incorrect += 1

            reviews.append(
                QuestionReviewItem(
                    question_id=q.QuestionID,  # type: ignore[arg-type]
                    part_number=part.PartNumber,
                    question_number=q.QuestionNumber,
                    question_content=q.QuestionContent,
                    selected_option_id=selected_opt_id,
                    selected_option_label=selected_opt.OptionLabel
                    if selected_opt
                    else None,
                    correct_option_id=correct_opt.OptionID if correct_opt else None,
                    correct_option_label=correct_opt.OptionLabel
                    if correct_opt
                    else None,
                    is_correct=is_correct,
                    status=q_status,  # type: ignore[arg-type]
                    hint=q.Hint,
                    options=[
                        AnswerOptionPublic(
                            OptionID=opt.OptionID,  # type: ignore[arg-type]
                            OptionLabel=opt.OptionLabel,
                            OptionContent=opt.OptionContent,
                            IsCorrect=opt.IsCorrect,
                            DisplayOrder=opt.DisplayOrder,
                        )
                        for opt in options
                    ],
                )
            )

        part_breakdown.append(
            PartScoreSummary(
                part_number=part.PartNumber,
                part_name=part.PartName,
                total=len(part_questions),
                correct=p_correct,
                incorrect=p_incorrect,
                unanswered=p_unanswered,
            )
        )

    total_q = len(reviews) or exam.TotalQuestions
    scaled_score = _calc_toeic_reading_score(attempt.TotalCorrect, total_q)

    return AttemptResultPublic(
        AttemptID=attempt.AttemptID,  # type: ignore[arg-type]
        ExamID=exam.ExamID,  # type: ignore[arg-type]
        ExamCode=exam.ExamCode,
        ExamName=exam.ExamName,
        StudentID=student.StudentID,  # type: ignore[arg-type]
        StudentCode=student.StudentCode,
        StudentName=student.FullName,
        StartTime=attempt.StartTime,
        SubmitTime=attempt.SubmitTime,
        DurationSeconds=attempt.DurationSeconds,
        TotalQuestions=total_q,
        TotalCorrect=attempt.TotalCorrect,
        TotalIncorrect=attempt.TotalIncorrect,
        TotalUnanswered=attempt.TotalUnanswered,
        Score=float(attempt.Score) if attempt.Score is not None else None,
        ToeicScaledScore=scaled_score,
        Status=attempt.Status,
        part_breakdown=part_breakdown,
        reviews=reviews,
    )


@router.post(
    "/start",
    response_model=StartAttemptResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Bắt đầu lượt thi mới cho sinh viên (áp dụng hoán vị nếu đề thi cấu hình)",
)
def start_exam_attempt(
    session: SessionDep,
    payload: StartAttemptRequest,
) -> StartAttemptResponse:
    exam = session.get(Exam, payload.exam_id)
    if not exam:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Không tìm thấy đề thi với ExamID = {payload.exam_id}",
        )
    if exam.Status != "Published":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Đề thi này chưa được xuất bản để thi.",
        )

    student = _get_or_create_student(
        session=session,
        student_code=payload.student_code,
        full_name=payload.full_name,
        email=payload.email,
    )

    attempt = ExamAttempt(
        ExamID=exam.ExamID,  # type: ignore[arg-type]
        StudentID=student.StudentID,  # type: ignore[arg-type]
        StartTime=utc_now_naive(),
        TotalCorrect=0,
        TotalIncorrect=0,
        TotalUnanswered=exam.TotalQuestions,
        Status="InProgress",
    )
    session.add(attempt)
    session.commit()
    session.refresh(attempt)

    parts = list(
        session.exec(
            select(ExamPart)
            .where(ExamPart.ExamID == exam.ExamID)
            .order_by(ExamPart.DisplayOrder)
        ).all()
    )

    part_publics: list[StudentExamPartPublic] = []
    for part in parts:
        groups = list(
            session.exec(
                select(ReadingGroup)
                .where(ReadingGroup.PartID == part.PartID)
                .order_by(ReadingGroup.DisplayOrder)
            ).all()
        )
        if part.ShuffleGroups and len(groups) > 1:
            random.shuffle(groups)

        group_publics: list[StudentReadingGroupPublic] = []
        for group in groups:
            passages = list(
                session.exec(
                    select(Passage)
                    .where(Passage.GroupID == group.GroupID)
                    .order_by(Passage.DisplayOrder)
                ).all()
            )
            passage_publics: list[PassagePublic] = []
            for p in passages:
                images = session.exec(
                    select(PassageImage)
                    .where(PassageImage.PassageID == p.PassageID)
                    .order_by(PassageImage.DisplayOrder)
                ).all()
                passage_publics.append(
                    PassagePublic(
                        PassageID=p.PassageID,  # type: ignore[arg-type]
                        GroupID=p.GroupID,
                        PassageTitle=p.PassageTitle,
                        PassageContent=p.PassageContent,
                        DisplayOrder=p.DisplayOrder,
                        images=[
                            PassageImagePublic(
                                ImageID=img.ImageID,  # type: ignore[arg-type]
                                ImageUrl=img.ImageUrl,
                                ImageDescription=img.ImageDescription,
                                DisplayOrder=img.DisplayOrder,
                            )
                            for img in images
                        ],
                    )
                )

            group_questions = list(
                session.exec(
                    select(Question)
                    .where(Question.GroupID == group.GroupID)
                    .order_by(Question.DisplayOrder)
                ).all()
            )
            if group.ShuffleQuestions and len(group_questions) > 1:
                random.shuffle(group_questions)

            group_publics.append(
                StudentReadingGroupPublic(
                    GroupID=group.GroupID,  # type: ignore[arg-type]
                    PartID=group.PartID,
                    GroupTitle=group.GroupTitle,
                    GroupContent=group.GroupContent,
                    DisplayOrder=group.DisplayOrder,
                    passages=passage_publics,
                    questions=[
                        _build_student_question(session, q) for q in group_questions
                    ],
                )
            )

        standalone_questions = list(
            session.exec(
                select(Question)
                .where(Question.PartID == part.PartID, Question.GroupID.is_(None))  # type: ignore[union-attr]
                .order_by(Question.DisplayOrder)
            ).all()
        )
        if part.ShuffleQuestions and len(standalone_questions) > 1:
            random.shuffle(standalone_questions)

        part_publics.append(
            StudentExamPartPublic(
                PartID=part.PartID,  # type: ignore[arg-type]
                ExamID=part.ExamID,
                PartNumber=part.PartNumber,
                PartName=part.PartName,
                Instructions=part.Instructions,
                DisplayOrder=part.DisplayOrder,
                groups=group_publics,
                questions=[
                    _build_student_question(session, q) for q in standalone_questions
                ],
            )
        )

    return StartAttemptResponse(
        AttemptID=attempt.AttemptID,  # type: ignore[arg-type]
        ExamID=exam.ExamID,  # type: ignore[arg-type]
        ExamCode=exam.ExamCode,
        ExamName=exam.ExamName,
        DurationMinutes=exam.DurationMinutes,
        TotalQuestions=exam.TotalQuestions,
        StudentID=student.StudentID,  # type: ignore[arg-type]
        StudentCode=student.StudentCode,
        StudentName=student.FullName,
        StartTime=attempt.StartTime,
        Status=attempt.Status,
        parts=part_publics,
    )


@router.put(
    "/{attempt_id}/answers",
    response_model=SaveAnswerResponse,
    summary="Lưu tạm hoặc hủy lựa chọn đáp án của sinh viên trước khi nộp bài",
)
def save_student_answer(
    session: SessionDep,
    attempt_id: int,
    payload: SaveAnswerRequest,
) -> SaveAnswerResponse:
    attempt = session.get(ExamAttempt, attempt_id)
    if not attempt:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Không tìm thấy lượt thi AttemptID = {attempt_id}",
        )
    if attempt.Status != "InProgress":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Bài thi đã được nộp hoặc hết giờ, không thể thay đổi đáp án.",
        )

    question = session.get(Question, payload.question_id)
    if not question:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Không tìm thấy câu hỏi QuestionID = {payload.question_id}",
        )

    if payload.selected_option_id is not None:
        option = session.get(AnswerOption, payload.selected_option_id)
        if not option or option.QuestionID != question.QuestionID:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Đáp án không thuộc câu hỏi này.",
            )

    existing = session.exec(
        select(StudentAnswer).where(
            StudentAnswer.AttemptID == attempt_id,
            StudentAnswer.QuestionID == payload.question_id,
        )
    ).first()

    now = utc_now_naive()
    if existing:
        existing.SelectedOptionID = payload.selected_option_id
        existing.AnsweredAt = now if payload.selected_option_id is not None else None
        existing.IsCorrect = None
        session.add(existing)
    else:
        session.add(
            StudentAnswer(
                AttemptID=attempt_id,
                QuestionID=payload.question_id,
                SelectedOptionID=payload.selected_option_id,
                IsCorrect=None,
                AnsweredAt=now if payload.selected_option_id is not None else None,
            )
        )

    session.commit()

    answered_count = len(
        session.exec(
            select(StudentAnswer).where(
                StudentAnswer.AttemptID == attempt_id,
                StudentAnswer.SelectedOptionID.is_not(None),  # type: ignore[union-attr]
            )
        ).all()
    )

    return SaveAnswerResponse(
        attempt_id=attempt_id,
        question_id=payload.question_id,
        selected_option_id=payload.selected_option_id,
        answered_count=answered_count,
    )


@router.post(
    "/{attempt_id}/submit",
    response_model=AttemptResultPublic,
    summary="Nộp bài và chấm điểm tự động (lưu vào SQL Server)",
)
def submit_exam_attempt(
    session: SessionDep,
    attempt_id: int,
    payload: SubmitAttemptRequest,
) -> AttemptResultPublic:
    attempt = session.get(ExamAttempt, attempt_id)
    if not attempt:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Không tìm thấy lượt thi AttemptID = {attempt_id}",
        )

    # Idempotent: if already submitted, return graded result
    if attempt.Status in {"Submitted", "Expired"}:
        return _build_attempt_result(session, attempt)

    exam = session.get(Exam, attempt.ExamID)
    if not exam:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Không tìm thấy đề thi tương ứng.",
        )

    parts = list(
        session.exec(
            select(ExamPart)
            .where(ExamPart.ExamID == exam.ExamID)
            .order_by(ExamPart.DisplayOrder)
        ).all()
    )
    part_ids = [p.PartID for p in parts if p.PartID is not None]

    questions = list(
        session.exec(
            select(Question)
            .where(Question.PartID.in_(part_ids))  # type: ignore[attr-defined]
            .order_by(Question.QuestionNumber)
        ).all()
    )

    existing_rows = session.exec(
        select(StudentAnswer).where(StudentAnswer.AttemptID == attempt_id)
    ).all()
    existing_by_q = {row.QuestionID: row for row in existing_rows}

    submitted_map: dict[int, int | None] = {
        q_id: row.SelectedOptionID for q_id, row in existing_by_q.items()
    }
    for item in payload.answers:
        submitted_map[item.question_id] = item.selected_option_id

    now = utc_now_naive()
    total_correct = 0
    total_incorrect = 0
    total_unanswered = 0

    for q in questions:
        q_id = q.QuestionID
        if q_id is None:
            continue
        selected_opt_id = submitted_map.get(q_id)
        is_correct: bool | None = None

        if selected_opt_id is not None:
            opt = session.get(AnswerOption, selected_opt_id)
            if opt and opt.QuestionID == q_id:
                is_correct = bool(opt.IsCorrect)
                if is_correct:
                    total_correct += 1
                else:
                    total_incorrect += 1
            else:
                selected_opt_id = None
                total_unanswered += 1
        else:
            total_unanswered += 1

        existing_row = existing_by_q.get(q_id)
        if existing_row:
            existing_row.SelectedOptionID = selected_opt_id
            existing_row.IsCorrect = is_correct
            existing_row.AnsweredAt = (
                existing_row.AnsweredAt or now if selected_opt_id is not None else None
            )
            session.add(existing_row)
        else:
            session.add(
                StudentAnswer(
                    AttemptID=attempt_id,
                    QuestionID=q_id,
                    SelectedOptionID=selected_opt_id,
                    IsCorrect=is_correct,
                    AnsweredAt=now if selected_opt_id is not None else None,
                )
            )

    total_questions = len(questions) or exam.TotalQuestions
    score_value = (
        round((total_correct / total_questions) * 100.0, 2)
        if total_questions > 0
        else 0.0
    )
    elapsed_seconds = max(0, int((now - attempt.StartTime).total_seconds()))
    max_seconds = exam.DurationMinutes * 60
    if payload.auto_submitted and elapsed_seconds > max_seconds:
        elapsed_seconds = max_seconds

    attempt.SubmitTime = now
    attempt.DurationSeconds = elapsed_seconds
    attempt.TotalCorrect = total_correct
    attempt.TotalIncorrect = total_incorrect
    attempt.TotalUnanswered = total_unanswered
    attempt.Score = Decimal(f"{score_value:.2f}")
    attempt.Status = "Expired" if payload.auto_submitted else "Submitted"
    session.add(attempt)
    session.commit()
    session.refresh(attempt)

    return _build_attempt_result(session, attempt)


@router.get(
    "/",
    response_model=list[AttemptSummaryPublic],
    summary="Danh sách các lượt thi gần đây",
)
def list_attempts(
    session: SessionDep,
    exam_id: int | None = Query(default=None),
    student_code: str | None = Query(default=None),
    limit: int = Query(default=30, ge=1, le=200),
) -> list[AttemptSummaryPublic]:
    stmt = (
        select(ExamAttempt, Exam, Student)
        .join(Exam, Exam.ExamID == ExamAttempt.ExamID)
        .join(Student, Student.StudentID == ExamAttempt.StudentID)
    )
    if exam_id is not None:
        stmt = stmt.where(ExamAttempt.ExamID == exam_id)
    if student_code:
        stmt = stmt.where(Student.StudentCode == student_code.strip())

    rows = session.exec(
        stmt.order_by(ExamAttempt.AttemptID.desc()).limit(limit)  # type: ignore[union-attr]
    ).all()

    results: list[AttemptSummaryPublic] = []
    for attempt, exam, student in rows:
        total_q = exam.TotalQuestions
        results.append(
            AttemptSummaryPublic(
                AttemptID=attempt.AttemptID,  # type: ignore[arg-type]
                ExamID=exam.ExamID,  # type: ignore[arg-type]
                ExamCode=exam.ExamCode,
                ExamName=exam.ExamName,
                StudentID=student.StudentID,  # type: ignore[arg-type]
                StudentCode=student.StudentCode,
                StudentName=student.FullName,
                StartTime=attempt.StartTime,
                SubmitTime=attempt.SubmitTime,
                DurationSeconds=attempt.DurationSeconds,
                TotalQuestions=total_q,
                TotalCorrect=attempt.TotalCorrect,
                TotalIncorrect=attempt.TotalIncorrect,
                TotalUnanswered=attempt.TotalUnanswered,
                Score=float(attempt.Score) if attempt.Score is not None else None,
                ToeicScaledScore=_calc_toeic_reading_score(
                    attempt.TotalCorrect, total_q
                ),
                Status=attempt.Status,
            )
        )
    return results


@router.get(
    "/{attempt_id}",
    response_model=AttemptResultPublic,
    summary="Xem chi tiết kết quả một lượt thi đã nộp",
)
def get_attempt_result(
    session: SessionDep,
    attempt_id: int,
) -> AttemptResultPublic:
    attempt = session.get(ExamAttempt, attempt_id)
    if not attempt:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Không tìm thấy lượt thi AttemptID = {attempt_id}",
        )
    return _build_attempt_result(session, attempt)
