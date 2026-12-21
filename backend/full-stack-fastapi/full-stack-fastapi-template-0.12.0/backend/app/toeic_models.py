from datetime import UTC, datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, Field as PydanticField, NaiveDatetime
from sqlalchemy import NVARCHAR, Numeric
from sqlmodel import Column, Field, SQLModel


def utc_now_naive() -> datetime:
    return datetime.now(UTC).replace(tzinfo=None)


# ============================================================================
# SQLModel Database Tables (mapped to existing TOEIC_Exam_Management schema)
# ============================================================================


class Exam(SQLModel, table=True):
    __tablename__ = "Exam"

    ExamID: int | None = Field(default=None, primary_key=True)
    ExamCode: str = Field(max_length=50)
    ExamName: str = Field(sa_column=Column(NVARCHAR(255), nullable=False))
    Description: str | None = Field(default=None, sa_column=Column(NVARCHAR(None), nullable=True))
    DurationMinutes: int
    TotalQuestions: int
    Status: str = Field(default="Draft", sa_column=Column(NVARCHAR(20), nullable=False))
    CreatedAt: NaiveDatetime = Field(default_factory=utc_now_naive)
    PublishedAt: NaiveDatetime | None = None


class ExamPart(SQLModel, table=True):
    __tablename__ = "ExamPart"

    PartID: int | None = Field(default=None, primary_key=True)
    ExamID: int = Field(foreign_key="Exam.ExamID")
    PartNumber: int
    PartName: str = Field(sa_column=Column(NVARCHAR(100), nullable=False))
    Instructions: str | None = Field(default=None, sa_column=Column(NVARCHAR(None), nullable=True))
    DisplayOrder: int
    ShuffleQuestions: bool = False
    ShuffleGroups: bool = False


class ReadingGroup(SQLModel, table=True):
    __tablename__ = "ReadingGroup"

    GroupID: int | None = Field(default=None, primary_key=True)
    PartID: int = Field(foreign_key="ExamPart.PartID")
    GroupTitle: str | None = Field(default=None, sa_column=Column(NVARCHAR(255), nullable=True))
    GroupContent: str | None = Field(default=None, sa_column=Column(NVARCHAR(None), nullable=True))
    DisplayOrder: int
    ShuffleQuestions: bool = False


class Passage(SQLModel, table=True):
    __tablename__ = "Passage"

    PassageID: int | None = Field(default=None, primary_key=True)
    GroupID: int = Field(foreign_key="ReadingGroup.GroupID")
    PassageTitle: str | None = Field(default=None, sa_column=Column(NVARCHAR(255), nullable=True))
    PassageContent: str = Field(sa_column=Column(NVARCHAR(None), nullable=False))
    DisplayOrder: int


class PassageImage(SQLModel, table=True):
    __tablename__ = "PassageImage"

    ImageID: int | None = Field(default=None, primary_key=True)
    PassageID: int = Field(foreign_key="Passage.PassageID")
    ImageUrl: str = Field(sa_column=Column(NVARCHAR(1000), nullable=False))
    ImageDescription: str | None = Field(default=None, sa_column=Column(NVARCHAR(500), nullable=True))
    DisplayOrder: int


class Question(SQLModel, table=True):
    __tablename__ = "Question"

    QuestionID: int | None = Field(default=None, primary_key=True)
    PartID: int = Field(foreign_key="ExamPart.PartID")
    GroupID: int | None = Field(default=None, foreign_key="ReadingGroup.GroupID")
    PassageID: int | None = Field(default=None, foreign_key="Passage.PassageID")
    QuestionNumber: int
    QuestionContent: str = Field(sa_column=Column(NVARCHAR(None), nullable=False))
    Hint: str | None = Field(default=None, sa_column=Column(NVARCHAR(None), nullable=True))
    DisplayOrder: int
    ShuffleQuestion: bool = False
    ShuffleOptions: bool = False
    CreatedAt: NaiveDatetime = Field(default_factory=utc_now_naive)


class AnswerOption(SQLModel, table=True):
    __tablename__ = "AnswerOption"

    OptionID: int | None = Field(default=None, primary_key=True)
    QuestionID: int = Field(foreign_key="Question.QuestionID")
    OptionLabel: str = Field(sa_column=Column(NVARCHAR(10), nullable=False))
    OptionContent: str = Field(sa_column=Column(NVARCHAR(None), nullable=False))
    IsCorrect: bool = False
    DisplayOrder: int


class Student(SQLModel, table=True):
    __tablename__ = "Student"

    StudentID: int | None = Field(default=None, primary_key=True)
    StudentCode: str = Field(max_length=50)
    FullName: str = Field(sa_column=Column(NVARCHAR(150), nullable=False))
    Email: str = Field(max_length=255)
    PasswordHash: str = Field(sa_column=Column(NVARCHAR(255), nullable=False))
    CreatedAt: NaiveDatetime = Field(default_factory=utc_now_naive)


class ExamAttempt(SQLModel, table=True):
    __tablename__ = "ExamAttempt"

    AttemptID: int | None = Field(default=None, primary_key=True)
    ExamID: int = Field(foreign_key="Exam.ExamID")
    StudentID: int = Field(foreign_key="Student.StudentID")
    StartTime: NaiveDatetime
    SubmitTime: NaiveDatetime | None = None
    DurationSeconds: int | None = None
    TotalCorrect: int = 0
    TotalIncorrect: int = 0
    TotalUnanswered: int = 0
    Score: Decimal | None = Field(
        default=None, sa_column=Column(Numeric(10, 2), nullable=True)
    )
    Status: str = Field(max_length=20)


class StudentAnswer(SQLModel, table=True):
    __tablename__ = "StudentAnswer"

    StudentAnswerID: int | None = Field(default=None, primary_key=True)
    AttemptID: int = Field(foreign_key="ExamAttempt.AttemptID")
    QuestionID: int = Field(foreign_key="Question.QuestionID")
    SelectedOptionID: int | None = Field(
        default=None, foreign_key="AnswerOption.OptionID"
    )
    IsCorrect: bool | None = None
    AnsweredAt: NaiveDatetime | None = None


# ============================================================================
# API Request / Response Schemas
# ============================================================================


class AnswerOptionPublic(BaseModel):
    OptionID: int
    OptionLabel: str
    OptionContent: str
    IsCorrect: bool
    DisplayOrder: int


class QuestionPublic(BaseModel):
    QuestionID: int
    PartID: int
    GroupID: int | None = None
    PassageID: int | None = None
    QuestionNumber: int
    QuestionContent: str
    Hint: str | None = None
    DisplayOrder: int
    options: list[AnswerOptionPublic] = []


class PassageImagePublic(BaseModel):
    ImageID: int
    ImageUrl: str
    ImageDescription: str | None = None
    DisplayOrder: int


class PassagePublic(BaseModel):
    PassageID: int
    GroupID: int
    PassageTitle: str | None = None
    PassageContent: str
    DisplayOrder: int
    images: list[PassageImagePublic] = []


class ReadingGroupPublic(BaseModel):
    GroupID: int
    PartID: int
    GroupTitle: str | None = None
    GroupContent: str | None = None
    DisplayOrder: int
    passages: list[PassagePublic] = []
    questions: list[QuestionPublic] = []


class ExamPartPublic(BaseModel):
    PartID: int
    ExamID: int
    PartNumber: int
    PartName: str
    Instructions: str | None = None
    DisplayOrder: int
    groups: list[ReadingGroupPublic] = []
    questions: list[QuestionPublic] = []


class ExamSummaryPublic(BaseModel):
    ExamID: int
    ExamCode: str
    ExamName: str
    Description: str | None = None
    DurationMinutes: int
    TotalQuestions: int
    Status: str
    CreatedAt: datetime
    PublishedAt: datetime | None = None


class ExamDetailPublic(ExamSummaryPublic):
    parts: list[ExamPartPublic] = []


class ExamUpdate(BaseModel):
    ExamCode: str | None = PydanticField(default=None, min_length=1, max_length=50)
    ExamName: str | None = PydanticField(default=None, min_length=1, max_length=255)
    Description: str | None = None
    DurationMinutes: int | None = PydanticField(default=None, gt=0)


class ExamStatusUpdate(BaseModel):
    Status: Literal["Draft", "Published", "Archived"]


class AnswerOptionUpdate(BaseModel):
    OptionLabel: str = PydanticField(min_length=1, max_length=10)
    OptionContent: str = PydanticField(min_length=1)
    IsCorrect: bool


class QuestionUpdate(BaseModel):
    QuestionContent: str | None = PydanticField(default=None, min_length=1)
    Hint: str | None = None
    QuestionNumber: int | None = PydanticField(default=None, gt=0)
    options: list[AnswerOptionUpdate] | None = None


class PassageUpdate(BaseModel):
    PassageTitle: str | None = PydanticField(default=None, max_length=255)
    PassageContent: str | None = PydanticField(default=None, min_length=1)


class ImportErrorDetail(BaseModel):
    location: str
    message: str


class ImportExamResponse(BaseModel):
    message: str
    exam_id: int
    exam_code: str
    exam_name: str
    total_parts: int
    total_groups: int
    total_passages: int
    total_questions: int
    status: str


class ExamStatItem(BaseModel):
    exam_id: int
    exam_code: str
    exam_name: str
    status: str
    attempt_count: int
    average_score: float | None = None


class TopWrongQuestionItem(BaseModel):
    question_id: int
    exam_id: int
    exam_code: str
    exam_name: str
    part_number: int
    question_number: int
    question_content: str
    total_attempts: int
    wrong_count: int
    wrong_rate: float


# ============================================================================
# Student Exam Attempt & Auto-Grading Schemas
# ============================================================================


class StartAttemptRequest(BaseModel):
    exam_id: int
    student_code: str | None = PydanticField(default=None, max_length=50)
    full_name: str | None = PydanticField(default=None, max_length=150)
    email: str | None = PydanticField(default=None, max_length=255)


class StudentOptionPublic(BaseModel):
    OptionID: int
    OptionLabel: str
    OptionContent: str
    DisplayOrder: int


class StudentQuestionPublic(BaseModel):
    QuestionID: int
    PartID: int
    GroupID: int | None = None
    PassageID: int | None = None
    QuestionNumber: int
    QuestionContent: str
    DisplayOrder: int
    ShuffleOptions: bool = False
    options: list[StudentOptionPublic] = []


class StudentReadingGroupPublic(BaseModel):
    GroupID: int
    PartID: int
    GroupTitle: str | None = None
    GroupContent: str | None = None
    DisplayOrder: int
    passages: list[PassagePublic] = []
    questions: list[StudentQuestionPublic] = []


class StudentExamPartPublic(BaseModel):
    PartID: int
    ExamID: int
    PartNumber: int
    PartName: str
    Instructions: str | None = None
    DisplayOrder: int
    groups: list[StudentReadingGroupPublic] = []
    questions: list[StudentQuestionPublic] = []


class StartAttemptResponse(BaseModel):
    AttemptID: int
    ExamID: int
    ExamCode: str
    ExamName: str
    DurationMinutes: int
    TotalQuestions: int
    StudentID: int
    StudentCode: str
    StudentName: str
    StartTime: datetime
    Status: str
    parts: list[StudentExamPartPublic] = []


class AnswerSelectionItem(BaseModel):
    question_id: int
    selected_option_id: int | None = None


class SaveAnswerRequest(BaseModel):
    question_id: int
    selected_option_id: int | None = None


class SaveAnswerResponse(BaseModel):
    attempt_id: int
    question_id: int
    selected_option_id: int | None = None
    answered_count: int


class SubmitAttemptRequest(BaseModel):
    answers: list[AnswerSelectionItem] = []
    auto_submitted: bool = False


class PartScoreSummary(BaseModel):
    part_number: int
    part_name: str
    total: int
    correct: int
    incorrect: int
    unanswered: int


class QuestionReviewItem(BaseModel):
    question_id: int
    part_number: int
    question_number: int
    question_content: str
    selected_option_id: int | None = None
    selected_option_label: str | None = None
    correct_option_id: int | None = None
    correct_option_label: str | None = None
    is_correct: bool | None = None
    status: Literal["correct", "incorrect", "unanswered"]
    hint: str | None = None
    options: list[AnswerOptionPublic] = []


class AttemptSummaryPublic(BaseModel):
    AttemptID: int
    ExamID: int
    ExamCode: str
    ExamName: str
    StudentID: int
    StudentCode: str
    StudentName: str
    StartTime: datetime
    SubmitTime: datetime | None = None
    DurationSeconds: int | None = None
    TotalQuestions: int
    TotalCorrect: int
    TotalIncorrect: int
    TotalUnanswered: int
    Score: float | None = None
    ToeicScaledScore: int = 5
    Status: str


class AttemptResultPublic(AttemptSummaryPublic):
    part_breakdown: list[PartScoreSummary] = []
    reviews: list[QuestionReviewItem] = []
