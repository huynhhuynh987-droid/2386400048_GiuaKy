from __future__ import annotations

from fastapi import APIRouter, File, HTTPException, Query, UploadFile, status
from sqlmodel import select

from app.api.deps import SessionDep
from app.services.word_import import (
    WordValidationError,
    parse_and_validate_docx,
    save_parsed_exam_transactional,
)
from app.toeic_models import (
    AnswerOption,
    AnswerOptionPublic,
    Exam,
    ExamDetailPublic,
    ExamPart,
    ExamPartPublic,
    ExamStatusUpdate,
    ExamSummaryPublic,
    ExamUpdate,
    ImportExamResponse,
    Passage,
    PassageImage,
    PassageImagePublic,
    PassagePublic,
    PassageUpdate,
    Question,
    QuestionPublic,
    QuestionUpdate,
    ReadingGroup,
    ReadingGroupPublic,
    utc_now_naive,
)

router = APIRouter(prefix="/exams", tags=["exams"])


def _build_question_public(session: SessionDep, question: Question) -> QuestionPublic:
    options = session.exec(
        select(AnswerOption)
        .where(AnswerOption.QuestionID == question.QuestionID)
        .order_by(AnswerOption.DisplayOrder)
    ).all()
    return QuestionPublic(
        QuestionID=question.QuestionID,  # type: ignore[arg-type]
        PartID=question.PartID,
        GroupID=question.GroupID,
        PassageID=question.PassageID,
        QuestionNumber=question.QuestionNumber,
        QuestionContent=question.QuestionContent,
        Hint=question.Hint,
        DisplayOrder=question.DisplayOrder,
        options=[
            AnswerOptionPublic(
                OptionID=o.OptionID,  # type: ignore[arg-type]
                OptionLabel=o.OptionLabel,
                OptionContent=o.OptionContent,
                IsCorrect=o.IsCorrect,
                DisplayOrder=o.DisplayOrder,
            )
            for o in options
        ],
    )


def _get_exam_or_404(session: SessionDep, exam_id: int) -> Exam:
    exam = session.get(Exam, exam_id)
    if not exam:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Không tìm thấy đề thi với ExamID = {exam_id}",
        )
    return exam


@router.post(
    "/import",
    response_model=ImportExamResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Import đề thi TOEIC Reading từ file Word (.docx)",
)
async def import_exam_from_word(
    session: SessionDep,
    file: UploadFile = File(...),
) -> ImportExamResponse:
    if not file.filename or not file.filename.lower().endswith(".docx"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail={
                "message": "Định dạng file không hợp lệ. Vui lòng tải lên file .docx.",
                "errors": [
                    {
                        "location": "File",
                        "message": "Chỉ hỗ trợ file Word (.docx).",
                    }
                ],
            },
        )

    file_bytes = await file.read()
    try:
        parsed = parse_and_validate_docx(file_bytes)
        exam, total_parts, total_groups, total_passages, total_questions = (
            save_parsed_exam_transactional(session, parsed)
        )
    except WordValidationError as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail={
                "message": "File đề thi có lỗi, không thể lưu dữ liệu.",
                "errors": [e.model_dump() for e in exc.errors],
            },
        )
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={
                "message": "Lỗi khi lưu dữ liệu vào SQL Server. Đã rollback toàn bộ transaction.",
                "error": str(exc),
            },
        )

    return ImportExamResponse(
        message="Import đề thi thành công.",
        exam_id=exam.ExamID,  # type: ignore[arg-type]
        exam_code=exam.ExamCode,
        exam_name=exam.ExamName,
        total_parts=total_parts,
        total_groups=total_groups,
        total_passages=total_passages,
        total_questions=total_questions,
        status=exam.Status,
    )


@router.get(
    "/",
    response_model=list[ExamSummaryPublic],
    summary="Danh sách đề thi (lọc theo trạng thái hoặc chỉ đề đã công bố)",
)
def list_exams(
    session: SessionDep,
    status_filter: str | None = Query(
        default=None,
        alias="status",
        description="Lọc theo trạng thái: Draft, Published, Archived",
    ),
    published_only: bool = Query(
        default=False,
        description="Chỉ lấy các đề thi đã công bố (có thể sử dụng)",
    ),
) -> list[ExamSummaryPublic]:
    stmt = select(Exam)
    if published_only:
        stmt = stmt.where(Exam.Status == "Published")
    elif status_filter:
        stmt = stmt.where(Exam.Status == status_filter)

    exams = session.exec(stmt.order_by(Exam.ExamID.desc())).all()  # type: ignore[union-attr]
    return [
        ExamSummaryPublic(
            ExamID=e.ExamID,  # type: ignore[arg-type]
            ExamCode=e.ExamCode,
            ExamName=e.ExamName,
            Description=e.Description,
            DurationMinutes=e.DurationMinutes,
            TotalQuestions=e.TotalQuestions,
            Status=e.Status,
            CreatedAt=e.CreatedAt,
            PublishedAt=e.PublishedAt,
        )
        for e in exams
    ]


@router.get(
    "/available",
    response_model=list[ExamSummaryPublic],
    summary="Danh sách đề thi đã công bố (có thể sử dụng để thi)",
)
def list_available_exams(session: SessionDep) -> list[ExamSummaryPublic]:
    return list_exams(session=session, published_only=True)


@router.get(
    "/{exam_id}",
    response_model=ExamDetailPublic,
    summary="Xem trước chi tiết đề thi (Part, đoạn văn, câu hỏi, đáp án)",
)
def get_exam_detail(session: SessionDep, exam_id: int) -> ExamDetailPublic:
    exam = _get_exam_or_404(session, exam_id)
    parts = session.exec(
        select(ExamPart)
        .where(ExamPart.ExamID == exam_id)
        .order_by(ExamPart.DisplayOrder)
    ).all()

    part_publics: list[ExamPartPublic] = []
    for part in parts:
        groups = session.exec(
            select(ReadingGroup)
            .where(ReadingGroup.PartID == part.PartID)
            .order_by(ReadingGroup.DisplayOrder)
        ).all()

        group_publics: list[ReadingGroupPublic] = []
        for group in groups:
            passages = session.exec(
                select(Passage)
                .where(Passage.GroupID == group.GroupID)
                .order_by(Passage.DisplayOrder)
            ).all()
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

            group_questions = session.exec(
                select(Question)
                .where(Question.GroupID == group.GroupID)
                .order_by(Question.DisplayOrder)
            ).all()
            group_publics.append(
                ReadingGroupPublic(
                    GroupID=group.GroupID,  # type: ignore[arg-type]
                    PartID=group.PartID,
                    GroupTitle=group.GroupTitle,
                    GroupContent=group.GroupContent,
                    DisplayOrder=group.DisplayOrder,
                    passages=passage_publics,
                    questions=[
                        _build_question_public(session, q) for q in group_questions
                    ],
                )
            )

        standalone_questions = session.exec(
            select(Question)
            .where(Question.PartID == part.PartID, Question.GroupID.is_(None))  # type: ignore[union-attr]
            .order_by(Question.DisplayOrder)
        ).all()

        part_publics.append(
            ExamPartPublic(
                PartID=part.PartID,  # type: ignore[arg-type]
                ExamID=part.ExamID,
                PartNumber=part.PartNumber,
                PartName=part.PartName,
                Instructions=part.Instructions,
                DisplayOrder=part.DisplayOrder,
                groups=group_publics,
                questions=[
                    _build_question_public(session, q) for q in standalone_questions
                ],
            )
        )

    return ExamDetailPublic(
        ExamID=exam.ExamID,  # type: ignore[arg-type]
        ExamCode=exam.ExamCode,
        ExamName=exam.ExamName,
        Description=exam.Description,
        DurationMinutes=exam.DurationMinutes,
        TotalQuestions=exam.TotalQuestions,
        Status=exam.Status,
        CreatedAt=exam.CreatedAt,
        PublishedAt=exam.PublishedAt,
        parts=part_publics,
    )


@router.put(
    "/{exam_id}",
    response_model=ExamSummaryPublic,
    summary="Chỉnh sửa thông tin đề thi",
)
def update_exam(
    session: SessionDep,
    exam_id: int,
    exam_in: ExamUpdate,
) -> ExamSummaryPublic:
    exam = _get_exam_or_404(session, exam_id)
    update_data = exam_in.model_dump(exclude_unset=True)

    if "ExamCode" in update_data and update_data["ExamCode"] != exam.ExamCode:
        dup = session.exec(
            select(Exam).where(
                Exam.ExamCode == update_data["ExamCode"],
                Exam.ExamID != exam_id,
            )
        ).first()
        if dup:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail=f"Mã đề thi '{update_data['ExamCode']}' đã tồn tại.",
            )

    for key, value in update_data.items():
        setattr(exam, key, value)

    session.add(exam)
    session.commit()
    session.refresh(exam)

    return ExamSummaryPublic(
        ExamID=exam.ExamID,  # type: ignore[arg-type]
        ExamCode=exam.ExamCode,
        ExamName=exam.ExamName,
        Description=exam.Description,
        DurationMinutes=exam.DurationMinutes,
        TotalQuestions=exam.TotalQuestions,
        Status=exam.Status,
        CreatedAt=exam.CreatedAt,
        PublishedAt=exam.PublishedAt,
    )


@router.put(
    "/passages/{passage_id}",
    response_model=PassagePublic,
    summary="Chỉnh sửa tiêu đề và nội dung đoạn văn",
)
def update_passage(
    session: SessionDep,
    passage_id: int,
    passage_in: PassageUpdate,
) -> PassagePublic:
    passage = session.get(Passage, passage_id)
    if not passage:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Không tìm thấy đoạn văn với PassageID = {passage_id}",
        )

    update_data = passage_in.model_dump(exclude_unset=True)
    for key, value in update_data.items():
        setattr(passage, key, value)

    session.add(passage)
    session.commit()
    session.refresh(passage)

    return PassagePublic(
        PassageID=passage.PassageID,  # type: ignore[arg-type]
        GroupID=passage.GroupID,
        PassageTitle=passage.PassageTitle,
        PassageContent=passage.PassageContent,
        DisplayOrder=passage.DisplayOrder,
        images=[],
    )


@router.put(
    "/questions/{question_id}",
    response_model=QuestionPublic,
    summary="Chỉnh sửa nội dung câu hỏi và các đáp án",
)
def update_question(
    session: SessionDep,
    question_id: int,
    question_in: QuestionUpdate,
) -> QuestionPublic:
    question = session.get(Question, question_id)
    if not question:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Không tìm thấy câu hỏi với QuestionID = {question_id}",
        )

    if question_in.options is not None:
        labels = [opt.OptionLabel.strip().upper() for opt in question_in.options]
        if len(question_in.options) != 4 or set(labels) != {"A", "B", "C", "D"}:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Câu hỏi phải có đúng 4 lựa chọn A, B, C, D.",
            )
        correct_count = sum(1 for opt in question_in.options if opt.IsCorrect)
        if correct_count != 1:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Câu hỏi phải có đúng 1 đáp án đúng.",
            )

    try:
        if question_in.QuestionContent is not None:
            question.QuestionContent = question_in.QuestionContent
        if question_in.Hint is not None:
            question.Hint = question_in.Hint
        if question_in.QuestionNumber is not None:
            question.QuestionNumber = question_in.QuestionNumber
        session.add(question)

        if question_in.options is not None:
            existing_options = session.exec(
                select(AnswerOption).where(AnswerOption.QuestionID == question_id)
            ).all()
            existing_by_label = {
                opt.OptionLabel.upper(): opt for opt in existing_options
            }
            for order_idx, opt_in in enumerate(question_in.options, start=1):
                label = opt_in.OptionLabel.strip().upper()
                if label in existing_by_label:
                    opt_obj = existing_by_label[label]
                    opt_obj.OptionContent = opt_in.OptionContent
                    opt_obj.IsCorrect = opt_in.IsCorrect
                    opt_obj.DisplayOrder = order_idx
                    session.add(opt_obj)
                else:
                    session.add(
                        AnswerOption(
                            QuestionID=question_id,
                            OptionLabel=label,
                            OptionContent=opt_in.OptionContent,
                            IsCorrect=opt_in.IsCorrect,
                            DisplayOrder=order_idx,
                        )
                    )

        session.commit()
        session.refresh(question)
    except Exception as exc:
        session.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Lỗi khi cập nhật câu hỏi: {exc}",
        )

    return _build_question_public(session, question)


@router.patch(
    "/{exam_id}/publish",
    response_model=ExamSummaryPublic,
    summary="Công bố đề thi",
)
def publish_exam(session: SessionDep, exam_id: int) -> ExamSummaryPublic:
    exam = _get_exam_or_404(session, exam_id)
    if exam.TotalQuestions <= 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Không thể công bố đề thi chưa có câu hỏi.",
        )

    exam.Status = "Published"
    exam.PublishedAt = utc_now_naive()
    session.add(exam)
    session.commit()
    session.refresh(exam)

    return ExamSummaryPublic(
        ExamID=exam.ExamID,  # type: ignore[arg-type]
        ExamCode=exam.ExamCode,
        ExamName=exam.ExamName,
        Description=exam.Description,
        DurationMinutes=exam.DurationMinutes,
        TotalQuestions=exam.TotalQuestions,
        Status=exam.Status,
        CreatedAt=exam.CreatedAt,
        PublishedAt=exam.PublishedAt,
    )


@router.patch(
    "/{exam_id}/unpublish",
    response_model=ExamSummaryPublic,
    summary="Hủy công bố đề thi (chuyển về Draft)",
)
def unpublish_exam(session: SessionDep, exam_id: int) -> ExamSummaryPublic:
    exam = _get_exam_or_404(session, exam_id)
    exam.Status = "Draft"
    exam.PublishedAt = None
    session.add(exam)
    session.commit()
    session.refresh(exam)

    return ExamSummaryPublic(
        ExamID=exam.ExamID,  # type: ignore[arg-type]
        ExamCode=exam.ExamCode,
        ExamName=exam.ExamName,
        Description=exam.Description,
        DurationMinutes=exam.DurationMinutes,
        TotalQuestions=exam.TotalQuestions,
        Status=exam.Status,
        CreatedAt=exam.CreatedAt,
        PublishedAt=exam.PublishedAt,
    )


@router.patch(
    "/{exam_id}/status",
    response_model=ExamSummaryPublic,
    summary="Cập nhật trạng thái đề thi (Draft, Published, Archived)",
)
def update_exam_status(
    session: SessionDep,
    exam_id: int,
    status_in: ExamStatusUpdate,
) -> ExamSummaryPublic:
    exam = _get_exam_or_404(session, exam_id)
    exam.Status = status_in.Status
    if status_in.Status == "Published":
        if exam.TotalQuestions <= 0:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Không thể công bố đề thi chưa có câu hỏi.",
            )
        exam.PublishedAt = utc_now_naive()
    elif status_in.Status == "Draft":
        exam.PublishedAt = None

    session.add(exam)
    session.commit()
    session.refresh(exam)

    return ExamSummaryPublic(
        ExamID=exam.ExamID,  # type: ignore[arg-type]
        ExamCode=exam.ExamCode,
        ExamName=exam.ExamName,
        Description=exam.Description,
        DurationMinutes=exam.DurationMinutes,
        TotalQuestions=exam.TotalQuestions,
        Status=exam.Status,
        CreatedAt=exam.CreatedAt,
        PublishedAt=exam.PublishedAt,
    )
