import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query"
import { createFileRoute, Link } from "@tanstack/react-router"
import {
  ArrowLeft,
  BookOpen,
  CheckCircle2,
  Clock,
  Eye,
  EyeOff,
  HelpCircle,
  Loader2,
  Pencil,
  Search,
  XCircle,
} from "lucide-react"
import { useState } from "react"
import { toast } from "sonner"

import {
  BackendErrorAlert,
  ExamStatusBadge,
} from "@/components/Toeic/ExamStatusBadge"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card"
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs"
import { Textarea } from "@/components/ui/textarea"
import {
  getExamDetail,
  type Passage,
  parseApiError,
  publishExam,
  type Question,
  unpublishExam,
  updateExam,
  updatePassage,
  updateQuestion,
} from "@/lib/toeicApi"

export const Route = createFileRoute("/_layout/exams/$examId")({
  component: ExamDetailPage,
  head: () => ({
    meta: [{ title: "Chi tiết đề thi - TOEIC Reading" }],
  }),
})

function QuestionCard({
  question,
  showAnswers,
  onEdit,
}: {
  question: Question
  showAnswers: boolean
  onEdit: (q: Question) => void
}) {
  return (
    <div className="rounded-xl border bg-card p-4 shadow-xs">
      <div className="flex items-start justify-between gap-3">
        <div className="space-y-1">
          <div className="flex items-center gap-2">
            <Badge variant="secondary" className="font-mono">
              Câu {question.QuestionNumber}
            </Badge>
          </div>
          <p className="pt-1 text-sm font-medium leading-relaxed whitespace-pre-line">
            {question.QuestionContent}
          </p>
        </div>
        <Button
          variant="outline"
          size="sm"
          onClick={() => onEdit(question)}
          className="shrink-0"
        >
          <Pencil className="mr-1.5 size-3.5" />
          Sửa câu hỏi
        </Button>
      </div>

      <div className="mt-3 grid gap-2 sm:grid-cols-2">
        {question.options.map((opt) => {
          const highlightCorrect = showAnswers && opt.IsCorrect
          return (
            <div
              key={opt.OptionID}
              className={`flex items-start gap-2 rounded-lg border px-3 py-2 text-sm ${
                highlightCorrect
                  ? "border-emerald-300 bg-emerald-50 text-emerald-900 dark:border-emerald-800 dark:bg-emerald-950/40 dark:text-emerald-200"
                  : "bg-muted/20"
              }`}
            >
              <span
                className={`mt-0.5 flex size-5 shrink-0 items-center justify-center rounded-full text-xs font-bold ${
                  highlightCorrect
                    ? "bg-emerald-600 text-white"
                    : "bg-muted text-muted-foreground"
                }`}
              >
                {opt.OptionLabel}
              </span>
              <span className="flex-1">{opt.OptionContent}</span>
              {highlightCorrect && (
                <CheckCircle2 className="mt-0.5 size-4 shrink-0 text-emerald-600" />
              )}
            </div>
          )
        })}
      </div>

      {showAnswers && question.Hint && (
        <div className="mt-3 flex items-start gap-2.5 rounded-lg border border-amber-200/80 bg-amber-50/80 px-3.5 py-2.5 text-sm leading-relaxed text-amber-950 dark:border-amber-900/60 dark:bg-amber-950/30 dark:text-amber-200">
          <HelpCircle className="mt-0.5 size-4 shrink-0 text-amber-600" />
          <span className="font-sans">
            <strong className="font-semibold">Gợi ý:</strong> {question.Hint}
          </span>
        </div>
      )}
    </div>
  )
}

function ExamDetailPage() {
  const { examId } = Route.useParams()
  const numericExamId = Number(examId)
  const queryClient = useQueryClient()

  const examQuery = useQuery({
    queryKey: ["exam", numericExamId],
    queryFn: () => getExamDetail(numericExamId),
    enabled: Number.isFinite(numericExamId) && numericExamId > 0,
  })

  // Search & preview controls
  const [searchQuery, setSearchQuery] = useState("")
  const [showAnswers, setShowAnswers] = useState(true)

  // Edit Exam State
  const [editExamOpen, setEditExamOpen] = useState(false)
  const [examCode, setExamCode] = useState("")
  const [examName, setExamName] = useState("")
  const [examDuration, setExamDuration] = useState("75")
  const [examDesc, setExamDesc] = useState("")

  // Edit Passage State
  const [editingPassage, setEditingPassage] = useState<Passage | null>(null)
  const [passageTitle, setPassageTitle] = useState("")
  const [passageContent, setPassageContent] = useState("")

  // Edit Question State
  const [editingQuestion, setEditingQuestion] = useState<Question | null>(null)
  const [qNumber, setQNumber] = useState("")
  const [qContent, setQContent] = useState("")
  const [qHint, setQHint] = useState("")
  const [qOptions, setQOptions] = useState<
    { OptionLabel: string; OptionContent: string; IsCorrect: boolean }[]
  >([])

  const invalidateAll = () => {
    queryClient.invalidateQueries({ queryKey: ["exam", numericExamId] })
    queryClient.invalidateQueries({ queryKey: ["exams"] })
    queryClient.invalidateQueries({ queryKey: ["statistics"] })
  }

  const publishMutation = useMutation({
    mutationFn: () => publishExam(numericExamId),
    onSuccess: () => {
      toast.success("Đã xuất bản đề thi.")
      invalidateAll()
    },
    onError: (err) => toast.error(parseApiError(err).message),
  })

  const unpublishMutation = useMutation({
    mutationFn: () => unpublishExam(numericExamId),
    onSuccess: () => {
      toast.success("Đã hủy xuất bản đề thi.")
      invalidateAll()
    },
    onError: (err) => toast.error(parseApiError(err).message),
  })

  const updateExamMutation = useMutation({
    mutationFn: () =>
      updateExam(numericExamId, {
        ExamCode: examCode.trim(),
        ExamName: examName.trim(),
        DurationMinutes: Number(examDuration),
        Description: examDesc.trim() || null,
      }),
    onSuccess: () => {
      toast.success("Đã lưu thông tin đề thi.")
      setEditExamOpen(false)
      invalidateAll()
    },
    onError: (err) => toast.error(parseApiError(err).message),
  })

  const updatePassageMutation = useMutation({
    mutationFn: () => {
      if (!editingPassage) throw new Error("No passage selected")
      return updatePassage(editingPassage.PassageID, {
        PassageTitle: passageTitle.trim() || null,
        PassageContent: passageContent.trim(),
      })
    },
    onSuccess: () => {
      toast.success("Đã cập nhật đoạn văn.")
      setEditingPassage(null)
      invalidateAll()
    },
    onError: (err) => toast.error(parseApiError(err).message),
  })

  const updateQuestionMutation = useMutation({
    mutationFn: () => {
      if (!editingQuestion) throw new Error("No question selected")
      return updateQuestion(editingQuestion.QuestionID, {
        QuestionNumber: Number(qNumber),
        QuestionContent: qContent.trim(),
        Hint: qHint.trim() || null,
        options: qOptions,
      })
    },
    onSuccess: () => {
      toast.success("Đã cập nhật câu hỏi và đáp án.")
      setEditingQuestion(null)
      invalidateAll()
    },
    onError: (err) => toast.error(parseApiError(err).message),
  })

  const openEditExam = () => {
    if (!examQuery.data) return
    setExamCode(examQuery.data.ExamCode)
    setExamName(examQuery.data.ExamName)
    setExamDuration(String(examQuery.data.DurationMinutes))
    setExamDesc(examQuery.data.Description ?? "")
    setEditExamOpen(true)
  }

  const openEditPassage = (passage: Passage) => {
    setEditingPassage(passage)
    setPassageTitle(passage.PassageTitle ?? "")
    setPassageContent(passage.PassageContent)
  }

  const openEditQuestion = (q: Question) => {
    setEditingQuestion(q)
    setQNumber(String(q.QuestionNumber))
    setQContent(q.QuestionContent)
    setQHint(q.Hint ?? "")
    setQOptions(
      q.options.map((o) => ({
        OptionLabel: o.OptionLabel,
        OptionContent: o.OptionContent,
        IsCorrect: o.IsCorrect,
      })),
    )
  }

  if (examQuery.isLoading) {
    return (
      <div className="flex items-center justify-center rounded-xl border bg-card py-20">
        <Loader2 className="mr-2 size-5 animate-spin text-blue-600" />
        <span className="text-sm text-muted-foreground">
          Đang tải chi tiết đề thi...
        </span>
      </div>
    )
  }

  if (examQuery.error) {
    return (
      <div className="space-y-4">
        <Button asChild variant="outline" size="sm">
          <Link to="/exams">
            <ArrowLeft className="mr-1.5 size-4" />
            Quay lại danh sách
          </Link>
        </Button>
        <BackendErrorAlert
          error={parseApiError(examQuery.error)}
          onRetry={() => examQuery.refetch()}
        />
      </div>
    )
  }

  const exam = examQuery.data
  if (!exam) return null

  const defaultTab = exam.parts[0]
    ? `part-${exam.parts[0].PartNumber}`
    : undefined

  return (
    <div className="space-y-6">
      {/* Top Bar */}
      <div className="flex flex-col justify-between gap-4 rounded-xl border bg-card p-5 shadow-xs lg:flex-row lg:items-center">
        <div className="space-y-2">
          <div className="flex flex-wrap items-center gap-2">
            <Button asChild variant="ghost" size="sm" className="-ml-2">
              <Link to="/exams">
                <ArrowLeft className="mr-1 size-4" />
                Danh sách đề thi
              </Link>
            </Button>
            <ExamStatusBadge status={exam.Status} />
            <span className="font-mono text-xs text-muted-foreground">
              #{exam.ExamID} • {exam.ExamCode}
            </span>
          </div>
          <h1 className="text-2xl font-bold tracking-tight">{exam.ExamName}</h1>
          <div className="flex flex-wrap items-center gap-4 text-sm text-muted-foreground">
            <span className="flex items-center gap-1.5">
              <Clock className="size-4" />
              {exam.DurationMinutes} phút
            </span>
            <span className="flex items-center gap-1.5">
              <BookOpen className="size-4" />
              {exam.TotalQuestions} câu hỏi ({exam.parts.length} Part)
            </span>
            {exam.Description && <span>• {exam.Description}</span>}
          </div>
        </div>

        <div className="flex flex-wrap gap-2">
          <Button variant="outline" onClick={openEditExam}>
            <Pencil className="mr-2 size-4" />
            Sửa thông tin đề
          </Button>
          {exam.Status === "Published" ? (
            <Button
              variant="outline"
              disabled={unpublishMutation.isPending}
              onClick={() => unpublishMutation.mutate()}
              className="text-amber-700 hover:text-amber-800"
            >
              {unpublishMutation.isPending ? (
                <Loader2 className="mr-2 size-4 animate-spin" />
              ) : (
                <XCircle className="mr-2 size-4" />
              )}
              Hủy xuất bản
            </Button>
          ) : (
            <Button
              disabled={publishMutation.isPending}
              onClick={() => publishMutation.mutate()}
            >
              {publishMutation.isPending ? (
                <Loader2 className="mr-2 size-4 animate-spin" />
              ) : (
                <CheckCircle2 className="mr-2 size-4" />
              )}
              Xuất bản đề thi
            </Button>
          )}
        </div>
      </div>

      {/* Search & Preview Mode Bar */}
      <div className="flex flex-col gap-3 rounded-xl border bg-card p-4 sm:flex-row sm:items-center sm:justify-between">
        <div className="relative w-full sm:max-w-md">
          <Search className="absolute top-2.5 left-3 size-4 text-muted-foreground" />
          <Input
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            placeholder="Tìm nhanh theo số câu (VD: 131), nội dung câu hỏi hoặc bài đọc..."
            className="pl-9"
          />
        </div>
        <Button
          type="button"
          variant="outline"
          size="sm"
          onClick={() => setShowAnswers((v) => !v)}
          className="shrink-0"
        >
          {showAnswers ? (
            <>
              <EyeOff className="mr-2 size-4" />
              Chế độ xem trước (ẩn đáp án)
            </>
          ) : (
            <>
              <Eye className="mr-2 size-4" />
              Chế độ rà soát (hiện đáp án &amp; gợi ý)
            </>
          )}
        </Button>
      </div>

      {/* Part Tabs */}
      {exam.parts.length === 0 ? (
        <Card>
          <CardContent className="py-12 text-center text-sm text-muted-foreground">
            Đề thi này chưa có Part nào.
          </CardContent>
        </Card>
      ) : (
        <Tabs defaultValue={defaultTab} className="space-y-4">
          <TabsList className="flex h-auto flex-wrap justify-start gap-1 p-1">
            {exam.parts.map((part) => {
              const count =
                part.questions.length +
                part.groups.reduce((acc, g) => acc + g.questions.length, 0)
              return (
                <TabsTrigger
                  key={part.PartID}
                  value={`part-${part.PartNumber}`}
                  className="px-4 py-2"
                >
                  {part.PartName} ({count} câu)
                </TabsTrigger>
              )
            })}
          </TabsList>

          {exam.parts.map((part) => {
            const keyword = searchQuery.trim().toLowerCase()
            const matchesQuestion = (q: Question) =>
              !keyword ||
              String(q.QuestionNumber).includes(keyword) ||
              q.QuestionContent.toLowerCase().includes(keyword) ||
              (q.Hint ?? "").toLowerCase().includes(keyword) ||
              q.options.some((o) =>
                o.OptionContent.toLowerCase().includes(keyword),
              )

            const filteredStandalone = part.questions.filter(matchesQuestion)
            const filteredGroups = part.groups.filter((group) => {
              if (!keyword) return true
              const groupMatches =
                (group.GroupTitle ?? "").toLowerCase().includes(keyword) ||
                (group.GroupContent ?? "").toLowerCase().includes(keyword) ||
                group.passages.some(
                  (p) =>
                    (p.PassageTitle ?? "").toLowerCase().includes(keyword) ||
                    p.PassageContent.toLowerCase().includes(keyword),
                )
              return groupMatches || group.questions.some(matchesQuestion)
            })

            return (
            <TabsContent
              key={part.PartID}
              value={`part-${part.PartNumber}`}
              className="space-y-4"
            >
              {part.Instructions && (
                <Card>
                  <CardHeader className="py-3">
                    <CardTitle className="text-sm font-semibold">
                      Hướng dẫn {part.PartName}
                    </CardTitle>
                    <CardDescription className="text-sm text-foreground/80">
                      {part.Instructions}
                    </CardDescription>
                  </CardHeader>
                </Card>
              )}

              {keyword &&
                filteredStandalone.length === 0 &&
                filteredGroups.length === 0 && (
                  <Card>
                    <CardContent className="py-10 text-center text-sm text-muted-foreground">
                      Không tìm thấy câu hỏi hoặc đoạn văn khớp với "{searchQuery}" trong {part.PartName}.
                    </CardContent>
                  </Card>
                )}

              {/* Part 5 standalone questions */}
              {filteredStandalone.length > 0 && (
                <div className="space-y-3">
                  {filteredStandalone.map((q) => (
                    <QuestionCard
                      key={q.QuestionID}
                      question={q}
                      showAnswers={showAnswers}
                      onEdit={openEditQuestion}
                    />
                  ))}
                </div>
              )}

              {/* Part 6 & 7 reading groups */}
              {filteredGroups.length > 0 && (
                <div className="space-y-6">
                  {filteredGroups.map((group) => (
                    <Card key={group.GroupID} className="overflow-hidden">
                      <CardHeader className="border-b bg-muted/30 py-3">
                        <div className="flex flex-wrap items-center justify-between gap-2">
                          <CardTitle className="text-base">
                            Nhóm câu {group.GroupTitle || `#${group.GroupID}`}
                          </CardTitle>
                          <Badge variant="outline">
                            {group.passages.length} đoạn văn •{" "}
                            {group.questions.length} câu hỏi
                          </Badge>
                        </div>
                        {group.GroupContent && (
                          <CardDescription className="text-foreground/80">
                            {group.GroupContent}
                          </CardDescription>
                        )}
                      </CardHeader>
                      <CardContent className="grid gap-6 p-5 lg:grid-cols-2">
                        {/* Passages column */}
                        <div className="space-y-4">
                          {group.passages.map((passage, pIdx) => (
                            <div
                              key={passage.PassageID}
                              className="rounded-xl border bg-muted/20 p-4"
                            >
                              <div className="mb-2 flex items-center justify-between gap-2">
                                <span className="text-xs font-semibold tracking-wide text-blue-700 uppercase dark:text-blue-400">
                                  {passage.PassageTitle ||
                                    `Đoạn văn ${pIdx + 1}`}
                                </span>
                                <Button
                                  variant="outline"
                                  size="sm"
                                  onClick={() => openEditPassage(passage)}
                                >
                                  <Pencil className="mr-1.5 size-3.5" />
                                  Sửa bài đọc
                                </Button>
                              </div>
                              <div className="text-sm leading-relaxed whitespace-pre-line">
                                {passage.PassageContent}
                              </div>
                            </div>
                          ))}
                        </div>

                        {/* Questions column */}
                        <div className="space-y-3">
                          {group.questions.map((q) => (
                            <QuestionCard
                              key={q.QuestionID}
                              question={q}
                              showAnswers={showAnswers}
                              onEdit={openEditQuestion}
                            />
                          ))}
                        </div>
                      </CardContent>
                    </Card>
                  ))}
                </div>
              )}
            </TabsContent>
            )
          })}
        </Tabs>
      )}

      {/* Modal: Sửa thông tin đề */}
      <Dialog open={editExamOpen} onOpenChange={setEditExamOpen}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Chỉnh sửa thông tin đề thi</DialogTitle>
            <DialogDescription>
              Lưu thay đổi trực tiếp vào SQL Server
            </DialogDescription>
          </DialogHeader>
          <form
            onSubmit={(e) => {
              e.preventDefault()
              updateExamMutation.mutate()
            }}
            className="space-y-4"
          >
            <div className="space-y-2">
              <Label>Mã đề thi</Label>
              <Input
                value={examCode}
                onChange={(e) => setExamCode(e.target.value)}
                required
              />
            </div>
            <div className="space-y-2">
              <Label>Tên đề thi</Label>
              <Input
                value={examName}
                onChange={(e) => setExamName(e.target.value)}
                required
              />
            </div>
            <div className="space-y-2">
              <Label>Thời gian làm bài (phút)</Label>
              <Input
                type="number"
                min={1}
                value={examDuration}
                onChange={(e) => setExamDuration(e.target.value)}
                required
              />
            </div>
            <div className="space-y-2">
              <Label>Mô tả</Label>
              <Textarea
                rows={3}
                value={examDesc}
                onChange={(e) => setExamDesc(e.target.value)}
              />
            </div>
            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setEditExamOpen(false)}
              >
                Hủy
              </Button>
              <Button type="submit" disabled={updateExamMutation.isPending}>
                {updateExamMutation.isPending && (
                  <Loader2 className="mr-2 size-4 animate-spin" />
                )}
                Lưu thay đổi
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      {/* Modal: Sửa bài đọc */}
      <Dialog
        open={Boolean(editingPassage)}
        onOpenChange={(open) => !open && setEditingPassage(null)}
      >
        <DialogContent className="sm:max-w-2xl">
          <DialogHeader>
            <DialogTitle>Chỉnh sửa bài đọc</DialogTitle>
            <DialogDescription>
              PassageID #{editingPassage?.PassageID}
            </DialogDescription>
          </DialogHeader>
          <form
            onSubmit={(e) => {
              e.preventDefault()
              if (!passageContent.trim()) {
                toast.error("Nội dung đoạn văn không được để trống.")
                return
              }
              updatePassageMutation.mutate()
            }}
            className="space-y-4"
          >
            <div className="space-y-2">
              <Label>Tiêu đề đoạn văn (tùy chọn)</Label>
              <Input
                value={passageTitle}
                onChange={(e) => setPassageTitle(e.target.value)}
              />
            </div>
            <div className="space-y-2">
              <Label>Nội dung đoạn văn</Label>
              <Textarea
                rows={10}
                value={passageContent}
                onChange={(e) => setPassageContent(e.target.value)}
                required
              />
            </div>
            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setEditingPassage(null)}
              >
                Hủy
              </Button>
              <Button type="submit" disabled={updatePassageMutation.isPending}>
                {updatePassageMutation.isPending && (
                  <Loader2 className="mr-2 size-4 animate-spin" />
                )}
                Lưu bài đọc
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      {/* Modal: Sửa câu hỏi */}
      <Dialog
        open={Boolean(editingQuestion)}
        onOpenChange={(open) => !open && setEditingQuestion(null)}
      >
        <DialogContent className="sm:max-w-2xl">
          <DialogHeader>
            <DialogTitle>
              Chỉnh sửa câu hỏi #{editingQuestion?.QuestionNumber}
            </DialogTitle>
            <DialogDescription>
              Cập nhật nội dung, gợi ý và 4 đáp án A, B, C, D
            </DialogDescription>
          </DialogHeader>
          <form
            onSubmit={(e) => {
              e.preventDefault()
              updateQuestionMutation.mutate()
            }}
            className="space-y-4"
          >
            <div className="grid grid-cols-4 gap-4">
              <div className="space-y-2">
                <Label>Số thứ tự</Label>
                <Input
                  type="number"
                  min={1}
                  value={qNumber}
                  onChange={(e) => setQNumber(e.target.value)}
                  required
                />
              </div>
              <div className="col-span-3 space-y-2">
                <Label>Gợi ý / Giải thích</Label>
                <Textarea
                  rows={2}
                  value={qHint}
                  onChange={(e) => setQHint(e.target.value)}
                  placeholder="Nhập gợi ý hoặc giải thích đáp án bằng tiếng Việt..."
                />
              </div>
            </div>
            <div className="space-y-2">
              <Label>Nội dung câu hỏi</Label>
              <Textarea
                rows={3}
                value={qContent}
                onChange={(e) => setQContent(e.target.value)}
                required
              />
            </div>

            <div className="space-y-2">
              <Label>4 lựa chọn A, B, C, D (chọn 1 đáp án đúng)</Label>
              <div className="space-y-2">
                {qOptions.map((opt, idx) => (
                  <div key={opt.OptionLabel} className="flex items-center gap-2">
                    <input
                      type="radio"
                      name="correct-option"
                      checked={opt.IsCorrect}
                      onChange={() =>
                        setQOptions((prev) =>
                          prev.map((item, i) => ({
                            ...item,
                            IsCorrect: i === idx,
                          })),
                        )
                      }
                      className="size-4 accent-emerald-600"
                    />
                    <span className="w-6 font-mono text-sm font-bold">
                      {opt.OptionLabel}.
                    </span>
                    <Input
                      value={opt.OptionContent}
                      onChange={(e) =>
                        setQOptions((prev) =>
                          prev.map((item, i) =>
                            i === idx
                              ? { ...item, OptionContent: e.target.value }
                              : item,
                          ),
                        )
                      }
                      required
                    />
                  </div>
                ))}
              </div>
            </div>

            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setEditingQuestion(null)}
              >
                Hủy
              </Button>
              <Button type="submit" disabled={updateQuestionMutation.isPending}>
                {updateQuestionMutation.isPending && (
                  <Loader2 className="mr-2 size-4 animate-spin" />
                )}
                Lưu câu hỏi
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </div>
  )
}
