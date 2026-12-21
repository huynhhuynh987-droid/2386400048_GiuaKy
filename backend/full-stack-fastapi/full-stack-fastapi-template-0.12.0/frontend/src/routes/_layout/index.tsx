import { useQuery } from "@tanstack/react-query"
import { createFileRoute, Link } from "@tanstack/react-router"
import {
  Award,
  BarChart3,
  BookOpen,
  CheckCircle2,
  Clock,
  FileText,
  Loader2,
  Upload,
  Users,
} from "lucide-react"

import {
  BackendErrorAlert,
  ExamStatusBadge,
} from "@/components/Toeic/ExamStatusBadge"
import { Button } from "@/components/ui/button"
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card"
import {
  getExamStatistics,
  listExams,
  parseApiError,
} from "@/lib/toeicApi"

export const Route = createFileRoute("/_layout/")({
  component: DashboardPage,
  head: () => ({
    meta: [{ title: "Tổng quan - Quản lý thi TOEIC Reading" }],
  }),
})

function DashboardPage() {
  const examsQuery = useQuery({
    queryKey: ["exams"],
    queryFn: () => listExams(),
  })

  const statsQuery = useQuery({
    queryKey: ["statistics", "exams"],
    queryFn: getExamStatistics,
  })

  const isLoading = examsQuery.isLoading || statsQuery.isLoading
  const error = examsQuery.error || statsQuery.error

  const exams = examsQuery.data ?? []
  const stats = statsQuery.data ?? []

  const totalExams = exams.length
  const publishedExams = exams.filter((e) => e.Status === "Published").length
  const totalAttempts = stats.reduce((acc, s) => acc + s.attempt_count, 0)

  const statsWithScores = stats.filter(
    (s) => s.attempt_count > 0 && s.average_score !== null,
  )
  const overallAvgScore =
    statsWithScores.length > 0
      ? (
          statsWithScores.reduce(
            (acc, s) => acc + (s.average_score ?? 0) * s.attempt_count,
            0,
          ) /
          statsWithScores.reduce((acc, s) => acc + s.attempt_count, 0)
        ).toFixed(1)
      : null

  const maxAttempts = Math.max(1, ...stats.map((s) => s.attempt_count))

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-center">
        <div>
          <h1 className="text-2xl font-bold tracking-tight">
            Tổng quan hệ thống TOEIC Reading
          </h1>
          <p className="mt-1 text-sm text-muted-foreground">
            Theo dõi đề thi, trạng thái xuất bản và kết quả làm bài thực tế từ
            SQL Server.
          </p>
        </div>
        <div className="flex gap-2">
          <Button asChild variant="outline">
            <Link to="/exams">
              <FileText className="mr-2 size-4" />
              Quản lý đề thi
            </Link>
          </Button>
          <Button asChild>
            <Link to="/import">
              <Upload className="mr-2 size-4" />
              Import đề Word
            </Link>
          </Button>
        </div>
      </div>

      {error && (
        <BackendErrorAlert
          error={parseApiError(error)}
          onRetry={() => {
            examsQuery.refetch()
            statsQuery.refetch()
          }}
        />
      )}

      {isLoading ? (
        <div className="flex items-center justify-center rounded-xl border bg-card py-16">
          <Loader2 className="mr-2 size-5 animate-spin text-blue-600" />
          <span className="text-sm text-muted-foreground">
            Đang tải dữ liệu từ backend...
          </span>
        </div>
      ) : (
        <>
          {/* KPI Cards */}
          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
            <Card>
              <CardHeader className="flex flex-row items-center justify-between pb-2">
                <CardTitle className="text-sm font-medium text-muted-foreground">
                  Tổng số đề thi
                </CardTitle>
                <BookOpen className="size-4 text-blue-600" />
              </CardHeader>
              <CardContent>
                <div className="text-3xl font-bold">{totalExams}</div>
                <p className="mt-1 text-xs text-muted-foreground">
                  Đề thi trong SQL Server
                </p>
              </CardContent>
            </Card>

            <Card>
              <CardHeader className="flex flex-row items-center justify-between pb-2">
                <CardTitle className="text-sm font-medium text-muted-foreground">
                  Đề đã xuất bản
                </CardTitle>
                <CheckCircle2 className="size-4 text-emerald-600" />
              </CardHeader>
              <CardContent>
                <div className="text-3xl font-bold text-emerald-600">
                  {publishedExams}
                </div>
                <p className="mt-1 text-xs text-muted-foreground">
                  Sẵn sàng cho sinh viên thi
                </p>
              </CardContent>
            </Card>

            <Card>
              <CardHeader className="flex flex-row items-center justify-between pb-2">
                <CardTitle className="text-sm font-medium text-muted-foreground">
                  Tổng lượt thi
                </CardTitle>
                <Users className="size-4 text-indigo-600" />
              </CardHeader>
              <CardContent>
                <div className="text-3xl font-bold">{totalAttempts}</div>
                <p className="mt-1 text-xs text-muted-foreground">
                  {totalAttempts === 0
                    ? "Chưa có lượt làm bài thực tế"
                    : "Tổng lượt nộp bài"}
                </p>
              </CardContent>
            </Card>

            <Card>
              <CardHeader className="flex flex-row items-center justify-between pb-2">
                <CardTitle className="text-sm font-medium text-muted-foreground">
                  Điểm trung bình
                </CardTitle>
                <Award className="size-4 text-amber-600" />
              </CardHeader>
              <CardContent>
                <div className="text-3xl font-bold">
                  {overallAvgScore !== null ? overallAvgScore : "—"}
                </div>
                <p className="mt-1 text-xs text-muted-foreground">
                  {overallAvgScore !== null
                    ? "Trung bình cộng tất cả lượt thi"
                    : "Chưa có dữ liệu điểm"}
                </p>
              </CardContent>
            </Card>
          </div>

          {/* Chart + Recent Exams */}
          <div className="grid gap-6 lg:grid-cols-2">
            {/* Biểu đồ thống kê */}
            <Card>
              <CardHeader>
                <CardTitle className="flex items-center gap-2 text-base">
                  <BarChart3 className="size-4 text-blue-600" />
                  Thống kê lượt thi theo đề
                </CardTitle>
                <CardDescription>
                  Dữ liệu thực tế từ bảng ExamAttempt
                </CardDescription>
              </CardHeader>
              <CardContent>
                {stats.length === 0 ? (
                  <p className="py-8 text-center text-sm text-muted-foreground">
                    Chưa có đề thi nào trong hệ thống.
                  </p>
                ) : totalAttempts === 0 ? (
                  <div className="rounded-lg border border-dashed bg-muted/30 p-8 text-center">
                    <BarChart3 className="mx-auto size-8 text-muted-foreground/60" />
                    <p className="mt-2 text-sm font-medium">
                      Chưa có dữ liệu lượt thi
                    </p>
                    <p className="mt-1 text-xs text-muted-foreground">
                      Biểu đồ sẽ tự động hiển thị khi sinh viên bắt đầu làm bài
                      trên ứng dụng thi.
                    </p>
                  </div>
                ) : (
                  <div className="space-y-4">
                    {stats.map((item) => {
                      const pct = Math.round(
                        (item.attempt_count / maxAttempts) * 100,
                      )
                      return (
                        <div key={item.exam_id} className="space-y-1.5">
                          <div className="flex items-center justify-between text-sm">
                            <span className="truncate font-medium">
                              {item.exam_name}
                            </span>
                            <span className="shrink-0 text-xs text-muted-foreground">
                              {item.attempt_count} lượt • ĐTB:{" "}
                              {item.average_score ?? "—"}
                            </span>
                          </div>
                          <div className="h-3 w-full overflow-hidden rounded-full bg-muted">
                            <div
                              className="h-full rounded-full bg-blue-600 transition-all"
                              style={{ width: `${pct}%` }}
                            />
                          </div>
                        </div>
                      )
                    })}
                  </div>
                )}
              </CardContent>
            </Card>

            {/* Danh sách đề thi gần đây */}
            <Card>
              <CardHeader className="flex flex-row items-center justify-between">
                <div>
                  <CardTitle className="text-base">
                    Danh sách đề thi gần đây
                  </CardTitle>
                  <CardDescription>
                    Nhấn vào đề thi để xem trước hoặc chỉnh sửa
                  </CardDescription>
                </div>
                <Button asChild variant="ghost" size="sm">
                  <Link to="/exams">Xem tất cả</Link>
                </Button>
              </CardHeader>
              <CardContent>
                {exams.length === 0 ? (
                  <p className="py-8 text-center text-sm text-muted-foreground">
                    Chưa có đề thi nào. Hãy import file Word để bắt đầu.
                  </p>
                ) : (
                  <div className="space-y-3">
                    {exams.slice(0, 5).map((exam) => (
                      <Link
                        key={exam.ExamID}
                        to="/exams/$examId"
                        params={{ examId: String(exam.ExamID) }}
                        className="flex items-center justify-between rounded-lg border p-3 transition-colors hover:bg-muted/50"
                      >
                        <div className="min-w-0 pr-3">
                          <p className="truncate font-medium">
                            {exam.ExamName}
                          </p>
                          <div className="mt-1 flex flex-wrap items-center gap-3 text-xs text-muted-foreground">
                            <span>Mã: {exam.ExamCode}</span>
                            <span className="flex items-center gap-1">
                              <Clock className="size-3" />
                              {exam.DurationMinutes} phút
                            </span>
                            <span>{exam.TotalQuestions} câu</span>
                          </div>
                        </div>
                        <ExamStatusBadge status={exam.Status} />
                      </Link>
                    ))}
                  </div>
                )}
              </CardContent>
            </Card>
          </div>
        </>
      )}
    </div>
  )
}
