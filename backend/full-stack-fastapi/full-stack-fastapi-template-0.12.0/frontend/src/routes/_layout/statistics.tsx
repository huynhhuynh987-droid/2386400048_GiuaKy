import { useQuery } from "@tanstack/react-query"
import { createFileRoute } from "@tanstack/react-router"
import {
  AlertCircle,
  BarChart3,
  Clock,
  Loader2,
  TrendingDown,
  Users,
} from "lucide-react"

import {
  BackendErrorAlert,
  ExamStatusBadge,
} from "@/components/Toeic/ExamStatusBadge"
import { Badge } from "@/components/ui/badge"
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card"
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table"
import {
  getExamStatistics,
  getTopWrongQuestions,
  listRecentAttempts,
  parseApiError,
} from "@/lib/toeicApi"

export const Route = createFileRoute("/_layout/statistics")({
  component: StatisticsPage,
  head: () => ({
    meta: [{ title: "Thống kê kết quả - TOEIC Reading" }],
  }),
})

function StatisticsPage() {
  const examStatsQuery = useQuery({
    queryKey: ["statistics", "exams"],
    queryFn: getExamStatistics,
  })

  const topWrongQuery = useQuery({
    queryKey: ["statistics", "top-wrong-questions"],
    queryFn: () => getTopWrongQuestions(10),
  })

  const attemptsQuery = useQuery({
    queryKey: ["statistics", "recent-attempts"],
    queryFn: () => listRecentAttempts(20),
  })

  const isLoading =
    examStatsQuery.isLoading ||
    topWrongQuery.isLoading ||
    attemptsQuery.isLoading
  const error =
    examStatsQuery.error || topWrongQuery.error || attemptsQuery.error

  const examStats = examStatsQuery.data ?? []
  const topWrong = topWrongQuery.data ?? []
  const recentAttempts = attemptsQuery.data ?? []

  const totalAttempts = examStats.reduce((sum, e) => sum + e.attempt_count, 0)

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">
          Thống kê kết quả thi
        </h1>
        <p className="mt-1 text-sm text-muted-foreground">
          Số liệu được tổng hợp trực tiếp từ dữ liệu làm bài thực tế trong SQL
          Server (ExamAttempt & StudentAnswer).
        </p>
      </div>

      {error && (
        <BackendErrorAlert
          error={parseApiError(error)}
          onRetry={() => {
            examStatsQuery.refetch()
            topWrongQuery.refetch()
            attemptsQuery.refetch()
          }}
        />
      )}

      {isLoading ? (
        <div className="flex items-center justify-center rounded-xl border bg-card py-16">
          <Loader2 className="mr-2 size-5 animate-spin text-blue-600" />
          <span className="text-sm text-muted-foreground">
            Đang tải dữ liệu thống kê...
          </span>
        </div>
      ) : (
        <>
          {/* Thống kê theo đề thi */}
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2 text-base">
                <BarChart3 className="size-4 text-blue-600" />
                Số lượt thi & Điểm trung bình theo đề
              </CardTitle>
              <CardDescription>
                Tổng lượt thi toàn hệ thống: {totalAttempts} lượt
              </CardDescription>
            </CardHeader>
            <CardContent>
              {examStats.length === 0 ? (
                <p className="py-8 text-center text-sm text-muted-foreground">
                  Chưa có đề thi nào trong database.
                </p>
              ) : (
                <div className="overflow-x-auto">
                  <Table>
                    <TableHeader>
                      <TableRow>
                        <TableHead>Mã đề</TableHead>
                        <TableHead>Tên đề thi</TableHead>
                        <TableHead>Trạng thái</TableHead>
                        <TableHead className="text-center">
                          Số lượt thi
                        </TableHead>
                        <TableHead className="text-center">
                          Điểm trung bình
                        </TableHead>
                      </TableRow>
                    </TableHeader>
                    <TableBody>
                      {examStats.map((item) => (
                        <TableRow key={item.exam_id}>
                          <TableCell className="font-mono text-xs">
                            {item.exam_code}
                          </TableCell>
                          <TableCell className="font-medium">
                            {item.exam_name}
                          </TableCell>
                          <TableCell>
                            <ExamStatusBadge status={item.status} />
                          </TableCell>
                          <TableCell className="text-center font-semibold">
                            {item.attempt_count}
                          </TableCell>
                          <TableCell className="text-center">
                            {item.average_score !== null
                              ? item.average_score
                              : "—"}
                          </TableCell>
                        </TableRow>
                      ))}
                    </TableBody>
                  </Table>
                </div>
              )}

              {totalAttempts === 0 && examStats.length > 0 && (
                <div className="mt-4 flex items-center gap-3 rounded-lg border border-dashed bg-muted/30 p-4 text-sm text-muted-foreground">
                  <Users className="size-5 shrink-0 text-muted-foreground" />
                  <span>
                    Hiện tại chưa có lượt làm bài nào trong bảng{" "}
                    <code>ExamAttempt</code>, nên số lượt thi = 0 và điểm trung
                    bình chưa có dữ liệu.
                  </span>
                </div>
              )}
            </CardContent>
          </Card>

          {/* Top 10 câu hỏi sai nhiều nhất */}
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2 text-base">
                <TrendingDown className="size-4 text-red-600" />
                Top 10 câu hỏi có tỷ lệ trả lời sai cao nhất
              </CardTitle>
              <CardDescription>
                Dựa trên bảng StudentAnswer (IsCorrect = 0)
              </CardDescription>
            </CardHeader>
            <CardContent>
              {topWrong.length === 0 ? (
                <div className="rounded-xl border border-dashed bg-muted/30 p-10 text-center">
                  <AlertCircle className="mx-auto size-8 text-muted-foreground/60" />
                  <p className="mt-2 text-sm font-medium">
                    Chưa có dữ liệu trả lời câu hỏi
                  </p>
                  <p className="mt-1 text-xs text-muted-foreground">
                    Bảng <code>StudentAnswer</code> hiện chưa có bản ghi bài làm
                    thực tế để thống kê Top 10 câu sai nhiều nhất.
                  </p>
                </div>
              ) : (
                <div className="overflow-x-auto">
                  <Table>
                    <TableHeader>
                      <TableRow>
                        <TableHead className="w-12">#</TableHead>
                        <TableHead>Đề thi</TableHead>
                        <TableHead className="w-24">Part / Câu</TableHead>
                        <TableHead>Nội dung câu hỏi</TableHead>
                        <TableHead className="text-center">
                          Sai / Tổng
                        </TableHead>
                        <TableHead className="text-right">Tỷ lệ sai</TableHead>
                      </TableRow>
                    </TableHeader>
                    <TableBody>
                      {topWrong.map((q, idx) => (
                        <TableRow key={q.question_id}>
                          <TableCell className="font-mono font-bold">
                            {idx + 1}
                          </TableCell>
                          <TableCell className="text-xs">
                            <p className="font-medium">{q.exam_name}</p>
                            <p className="font-mono text-muted-foreground">
                              {q.exam_code}
                            </p>
                          </TableCell>
                          <TableCell>
                            <Badge variant="outline">
                              Part {q.part_number} • Câu {q.question_number}
                            </Badge>
                          </TableCell>
                          <TableCell className="max-w-md truncate text-sm">
                            {q.question_content}
                          </TableCell>
                          <TableCell className="text-center text-sm">
                            {q.wrong_count} / {q.total_attempts}
                          </TableCell>
                          <TableCell className="text-right font-semibold text-red-600">
                            {q.wrong_rate}%
                          </TableCell>
                        </TableRow>
                      ))}
                    </TableBody>
                  </Table>
                </div>
              )}
            </CardContent>
          </Card>
          {/* Lượt làm bài gần đây */}
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2 text-base">
                <Clock className="size-4 text-indigo-600" />
                Lịch sử nộp bài gần đây của sinh viên
              </CardTitle>
              <CardDescription>
                Cập nhật tự động khi sinh viên nộp bài trên ứng dụng di động
              </CardDescription>
            </CardHeader>
            <CardContent>
              {recentAttempts.length === 0 ? (
                <div className="rounded-xl border border-dashed bg-muted/30 p-8 text-center text-sm text-muted-foreground">
                  Chưa có lượt làm bài nào được ghi nhận.
                </div>
              ) : (
                <div className="overflow-x-auto">
                  <Table>
                    <TableHeader>
                      <TableRow>
                        <TableHead>Lượt thi</TableHead>
                        <TableHead>Sinh viên</TableHead>
                        <TableHead>Đề thi</TableHead>
                        <TableHead className="text-center">
                          Đúng / Sai / Bỏ qua
                        </TableHead>
                        <TableHead className="text-center">Điểm (%)</TableHead>
                        <TableHead className="text-center">
                          TOEIC Reading
                        </TableHead>
                        <TableHead>Trạng thái</TableHead>
                      </TableRow>
                    </TableHeader>
                    <TableBody>
                      {recentAttempts.map((att) => (
                        <TableRow key={att.AttemptID}>
                          <TableCell className="font-mono text-xs">
                            #{att.AttemptID}
                          </TableCell>
                          <TableCell>
                            <p className="text-sm font-medium">
                              {att.StudentName}
                            </p>
                            <p className="font-mono text-xs text-muted-foreground">
                              {att.StudentCode}
                            </p>
                          </TableCell>
                          <TableCell className="text-sm">
                            {att.ExamName}
                          </TableCell>
                          <TableCell className="text-center text-sm">
                            <span className="font-semibold text-emerald-600">
                              {att.TotalCorrect}
                            </span>
                            {" / "}
                            <span className="font-semibold text-red-600">
                              {att.TotalIncorrect}
                            </span>
                            {" / "}
                            <span className="text-muted-foreground">
                              {att.TotalUnanswered}
                            </span>
                          </TableCell>
                          <TableCell className="text-center font-semibold">
                            {att.Score !== null ? `${att.Score}%` : "—"}
                          </TableCell>
                          <TableCell className="text-center font-mono font-semibold text-blue-600">
                            {att.Status === "InProgress"
                              ? "—"
                              : `${att.ToeicScaledScore}/495`}
                          </TableCell>
                          <TableCell>
                            <Badge
                              variant={
                                att.Status === "Submitted"
                                  ? "default"
                                  : att.Status === "Expired"
                                    ? "destructive"
                                    : "secondary"
                              }
                            >
                              {att.Status === "Submitted"
                                ? "Đã nộp"
                                : att.Status === "Expired"
                                  ? "Hết giờ"
                                  : "Đang làm"}
                            </Badge>
                          </TableCell>
                        </TableRow>
                      ))}
                    </TableBody>
                  </Table>
                </div>
              )}
            </CardContent>
          </Card>
        </>
      )}
    </div>
  )
}
