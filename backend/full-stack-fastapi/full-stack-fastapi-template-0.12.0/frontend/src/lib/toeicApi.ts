import axios, { AxiosError } from "axios"

/**
 * Địa chỉ API tập trung.
 * - Khi để rỗng trong môi trường dev, Vite sẽ proxy /api -> http://127.0.0.1:8000.
 * - Có thể cấu hình trực tiếp qua biến môi trường VITE_API_URL trong file .env.
 */
export const API_BASE_URL = (import.meta.env.VITE_API_URL ?? "").replace(
  /\/$/,
  "",
)

export const toeicHttp = axios.create({
  baseURL: API_BASE_URL,
  timeout: 30000,
})

// ============================================================================
// Types matching Backend SQLModel / Pydantic Schemas
// ============================================================================

export type ExamStatus = "Draft" | "Published" | "Archived"

export interface ExamSummary {
  ExamID: number
  ExamCode: string
  ExamName: string
  Description: string | null
  DurationMinutes: number
  TotalQuestions: number
  Status: ExamStatus
  CreatedAt: string
  PublishedAt: string | null
}

export interface AnswerOption {
  OptionID: number
  OptionLabel: string
  OptionContent: string
  IsCorrect: boolean
  DisplayOrder: number
}

export interface Question {
  QuestionID: number
  PartID: number
  GroupID: number | null
  PassageID: number | null
  QuestionNumber: number
  QuestionContent: string
  Hint: string | null
  DisplayOrder: number
  options: AnswerOption[]
}

export interface PassageImage {
  ImageID: number
  ImageUrl: string
  ImageDescription: string | null
  DisplayOrder: number
}

export interface Passage {
  PassageID: number
  GroupID: number
  PassageTitle: string | null
  PassageContent: string
  DisplayOrder: number
  images: PassageImage[]
}

export interface ReadingGroup {
  GroupID: number
  PartID: number
  GroupTitle: string | null
  GroupContent: string | null
  DisplayOrder: number
  passages: Passage[]
  questions: Question[]
}

export interface ExamPart {
  PartID: number
  ExamID: number
  PartNumber: number
  PartName: string
  Instructions: string | null
  DisplayOrder: number
  groups: ReadingGroup[]
  questions: Question[]
}

export interface ExamDetail extends ExamSummary {
  parts: ExamPart[]
}

export interface ExamUpdatePayload {
  ExamCode?: string
  ExamName?: string
  Description?: string | null
  DurationMinutes?: number
}

export interface PassageUpdatePayload {
  PassageTitle?: string | null
  PassageContent?: string
}

export interface AnswerOptionUpdatePayload {
  OptionLabel: string
  OptionContent: string
  IsCorrect: boolean
}

export interface QuestionUpdatePayload {
  QuestionContent?: string
  Hint?: string | null
  QuestionNumber?: number
  options?: AnswerOptionUpdatePayload[]
}

export interface ImportErrorDetail {
  location: string
  message: string
}

export interface ImportExamResponse {
  message: string
  exam_id: number
  exam_code: string
  exam_name: string
  total_parts: number
  total_groups: number
  total_passages: number
  total_questions: number
  status: ExamStatus
}

export interface ExamStatItem {
  exam_id: number
  exam_code: string
  exam_name: string
  status: string
  attempt_count: number
  average_score: number | null
}

export interface TopWrongQuestionItem {
  question_id: number
  exam_id: number
  exam_code: string
  exam_name: string
  part_number: number
  question_number: number
  question_content: string
  total_attempts: number
  wrong_count: number
  wrong_rate: number
}

export interface AttemptSummaryItem {
  AttemptID: number
  ExamID: number
  ExamCode: string
  ExamName: string
  StudentID: number
  StudentCode: string
  StudentName: string
  StartTime: string
  SubmitTime: string | null
  DurationSeconds: number | null
  TotalQuestions: number
  TotalCorrect: number
  TotalIncorrect: number
  TotalUnanswered: number
  Score: number | null
  ToeicScaledScore: number
  Status: string
}

export interface ParsedApiError {
  message: string
  details: ImportErrorDetail[]
  isNetworkError: boolean
}

export function parseApiError(error: unknown): ParsedApiError {
  if (error instanceof AxiosError) {
    if (!error.response) {
      return {
        message:
          "Không thể kết nối tới máy chủ backend (http://127.0.0.1:8000). Vui lòng kiểm tra FastAPI đang chạy.",
        details: [],
        isNetworkError: true,
      }
    }
    const data = error.response.data as
      | {
          detail?:
            | string
            | {
                message?: string
                errors?: ImportErrorDetail[]
                error?: string
              }
        }
      | undefined

    if (typeof data?.detail === "string") {
      return {
        message: data.detail,
        details: [],
        isNetworkError: false,
      }
    }
    if (data?.detail && typeof data.detail === "object") {
      return {
        message:
          data.detail.message ||
          data.detail.error ||
          "Đã xảy ra lỗi khi xử lý yêu cầu.",
        details: Array.isArray(data.detail.errors) ? data.detail.errors : [],
        isNetworkError: false,
      }
    }
    return {
      message: `Lỗi máy chủ (HTTP ${error.response.status}).`,
      details: [],
      isNetworkError: false,
    }
  }

  return {
    message:
      error instanceof Error ? error.message : "Đã xảy ra lỗi không xác định.",
    details: [],
    isNetworkError: false,
  }
}

// ============================================================================
// API Calls (12 endpoints)
// ============================================================================

export async function listExams(params?: {
  status?: string
  publishedOnly?: boolean
}): Promise<ExamSummary[]> {
  const res = await toeicHttp.get<ExamSummary[]>("/api/v1/exams/", {
    params: {
      ...(params?.status ? { status: params.status } : {}),
      ...(params?.publishedOnly ? { published_only: true } : {}),
    },
  })
  return res.data
}

export async function listAvailableExams(): Promise<ExamSummary[]> {
  const res = await toeicHttp.get<ExamSummary[]>("/api/v1/exams/available")
  return res.data
}

export async function getExamDetail(examId: number): Promise<ExamDetail> {
  const res = await toeicHttp.get<ExamDetail>(`/api/v1/exams/${examId}`)
  return res.data
}

export async function importExamWord(file: File): Promise<ImportExamResponse> {
  const formData = new FormData()
  formData.append("file", file)
  const res = await toeicHttp.post<ImportExamResponse>(
    "/api/v1/exams/import",
    formData,
    {
      headers: { "Content-Type": "multipart/form-data" },
      timeout: 60000,
    },
  )
  return res.data
}

export async function updateExam(
  examId: number,
  payload: ExamUpdatePayload,
): Promise<ExamSummary> {
  const res = await toeicHttp.put<ExamSummary>(
    `/api/v1/exams/${examId}`,
    payload,
  )
  return res.data
}

export async function updatePassage(
  passageId: number,
  payload: PassageUpdatePayload,
): Promise<Passage> {
  const res = await toeicHttp.put<Passage>(
    `/api/v1/exams/passages/${passageId}`,
    payload,
  )
  return res.data
}

export async function updateQuestion(
  questionId: number,
  payload: QuestionUpdatePayload,
): Promise<Question> {
  const res = await toeicHttp.put<Question>(
    `/api/v1/exams/questions/${questionId}`,
    payload,
  )
  return res.data
}

export async function publishExam(examId: number): Promise<ExamSummary> {
  const res = await toeicHttp.patch<ExamSummary>(
    `/api/v1/exams/${examId}/publish`,
  )
  return res.data
}

export async function unpublishExam(examId: number): Promise<ExamSummary> {
  const res = await toeicHttp.patch<ExamSummary>(
    `/api/v1/exams/${examId}/unpublish`,
  )
  return res.data
}

export async function updateExamStatus(
  examId: number,
  status: ExamStatus,
): Promise<ExamSummary> {
  const res = await toeicHttp.patch<ExamSummary>(
    `/api/v1/exams/${examId}/status`,
    { Status: status },
  )
  return res.data
}

export async function getExamStatistics(): Promise<ExamStatItem[]> {
  const res = await toeicHttp.get<ExamStatItem[]>("/api/v1/statistics/exams")
  return res.data
}

export async function getTopWrongQuestions(
  limit = 10,
): Promise<TopWrongQuestionItem[]> {
  const res = await toeicHttp.get<TopWrongQuestionItem[]>(
    "/api/v1/statistics/top-wrong-questions",
    { params: { limit } },
  )
  return res.data
}

export async function listRecentAttempts(
  limit = 20,
): Promise<AttemptSummaryItem[]> {
  const res = await toeicHttp.get<AttemptSummaryItem[]>("/api/v1/attempts/", {
    params: { limit },
  })
  return res.data
}
