from __future__ import annotations

from fastapi import APIRouter, Query
from sqlalchemy import Integer, and_, case, cast, func
from sqlmodel import select

from app.api.deps import SessionDep
from app.toeic_models import (
    Exam,
    ExamAttempt,
    ExamPart,
    ExamStatItem,
    Question,
    StudentAnswer,
    TopWrongQuestionItem,
)

router = APIRouter(prefix="/statistics", tags=["statistics"])


@router.get(
    "/exams",
    response_model=list[ExamStatItem],
    summary="Thống kê số lượt làm bài và điểm trung bình của từng đề thi",
)
def get_exam_statistics(session: SessionDep) -> list[ExamStatItem]:
    stmt = (
        select(
            Exam.ExamID,
            Exam.ExamCode,
            Exam.ExamName,
            Exam.Status,
            func.count(ExamAttempt.AttemptID).label("attempt_count"),
            func.avg(ExamAttempt.Score).label("average_score"),
        )
        .outerjoin(
            ExamAttempt,
            and_(
                ExamAttempt.ExamID == Exam.ExamID,
                ExamAttempt.Status.in_(["Submitted", "Expired"]),  # type: ignore[attr-defined]
            ),
        )
        .group_by(Exam.ExamID, Exam.ExamCode, Exam.ExamName, Exam.Status)
        .order_by(Exam.ExamID)
    )
    rows = session.exec(stmt).all()
    return [
        ExamStatItem(
            exam_id=row.ExamID,  # type: ignore[arg-type]
            exam_code=row.ExamCode,
            exam_name=row.ExamName,
            status=row.Status,
            attempt_count=int(row.attempt_count or 0),
            average_score=(
                round(float(row.average_score), 2)
                if row.average_score is not None
                else None
            ),
        )
        for row in rows
    ]


@router.get(
    "/top-wrong-questions",
    response_model=list[TopWrongQuestionItem],
    summary="Top 10 câu hỏi có tỷ lệ trả lời sai cao nhất",
)
def get_top_wrong_questions(
    session: SessionDep,
    limit: int = Query(default=10, ge=1, le=50),
) -> list[TopWrongQuestionItem]:
    total_expr = func.count(StudentAnswer.StudentAnswerID)
    wrong_expr = func.sum(
        case(
            (StudentAnswer.IsCorrect == False, 1),  # noqa: E712
            else_=0,
        )
    )
    wrong_rate_expr = (cast(wrong_expr, Integer) * 1.0) / func.nullif(total_expr, 0)

    stmt = (
        select(
            Question.QuestionID,
            Exam.ExamID,
            Exam.ExamCode,
            Exam.ExamName,
            ExamPart.PartNumber,
            Question.QuestionNumber,
            Question.QuestionContent,
            total_expr.label("total_attempts"),
            wrong_expr.label("wrong_count"),
            wrong_rate_expr.label("wrong_rate"),
        )
        .join(ExamPart, ExamPart.PartID == Question.PartID)
        .join(Exam, Exam.ExamID == ExamPart.ExamID)
        .join(StudentAnswer, StudentAnswer.QuestionID == Question.QuestionID)
        .where(StudentAnswer.IsCorrect.is_not(None))  # type: ignore[union-attr]
        .group_by(
            Question.QuestionID,
            Exam.ExamID,
            Exam.ExamCode,
            Exam.ExamName,
            ExamPart.PartNumber,
            Question.QuestionNumber,
            Question.QuestionContent,
        )
        .having(wrong_expr > 0)
        .order_by(wrong_rate_expr.desc(), wrong_expr.desc(), Question.QuestionID.asc())
        .limit(limit)
    )
    rows = session.exec(stmt).all()
    return [
        TopWrongQuestionItem(
            question_id=row.QuestionID,  # type: ignore[arg-type]
            exam_id=row.ExamID,  # type: ignore[arg-type]
            exam_code=row.ExamCode,
            exam_name=row.ExamName,
            part_number=row.PartNumber,
            question_number=row.QuestionNumber,
            question_content=row.QuestionContent,
            total_attempts=int(row.total_attempts or 0),
            wrong_count=int(row.wrong_count or 0),
            wrong_rate=round(float(row.wrong_rate or 0) * 100, 2),
        )
        for row in rows
    ]
