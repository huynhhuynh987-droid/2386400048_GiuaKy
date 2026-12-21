import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query"
import {
  createFileRoute,
  Link,
  Outlet,
  useMatch,
} from "@tanstack/react-router"
import {
  CheckCircle2,
  Eye,
  Loader2,
  Pencil,
  Search,
  Upload,
  XCircle,
} from "lucide-react"
import { useState } from "react"
import { toast } from "sonner"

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
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select"
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table"
import { Textarea } from "@/components/ui/textarea"
import {
  type ExamSummary,
  listExams,
  parseApiError,
  publishExam,
  unpublishExam,
  updateExam,
} from "@/lib/toeicApi"

export const Route = createFileRoute("/_layout/exams")({
  component: ExamsManagementPage,
  head: () => ({
    meta: [{ title: "Quản lý đề thi - TOEIC Reading" }],
  }),
})

function ExamsManagementPage() {
  const detailMatch = useMatch({
    from: "/_layout/exams/$examId",
    shouldThrow: false,
  })
  const queryClient = useQueryClient()
  const [search, setSearch] = useState("")
  const [statusFilter, setStatusFilter] = useState<string>("ALL")
  const [editingExam, setEditingExam] = useState<ExamSummary | null>(null)
  const [formCode, setFormCode] = useState("")
  const [formName, setFormName] = useState("")
  const [formDuration, setFormDuration] = useState("75")
  const [formDescription, setFormDescription] = useState("")

  const examsQuery = useQuery({
    queryKey: ["exams"],
    queryFn: () => listExams(),
    enabled: !detailMatch,
  })

  const publishMutation = useMutation({
    mutationFn: (examId: number) => publishExam(examId),
    onSuccess: (updated) => {
      toast.success(`Đã xuất bản đề "${updated.ExamName}"`)
      queryClient.invalidateQueries({ queryKey: ["exams"] })
      queryClient.invalidateQueries({ queryKey: ["statistics"] })
    },
    onError: (err) => {
      toast.error(parseApiError(err).message)
    },
  })

  const unpublishMutation = useMutation({
    mutationFn: (examId: number) => unpublishExam(examId),
    onSuccess: (updated) => {
      toast.success(`Đã hủy xuất bản đề "${updated.ExamName}"`)
      queryClient.invalidateQueries({ queryKey: ["exams"] })
      queryClient.invalidateQueries({ queryKey: ["statistics"] })
    },
    onError: (err) => {
      toast.error(parseApiError(err).message)
    },
  })

  const updateMutation = useMutation({
    mutationFn: ({
      examId,
      payload,
    }: {
      examId: number
      payload: {
        ExamCode: string
        ExamName: string
        DurationMinutes: number
        Description: string | null
      }
    }) => updateExam(examId, payload),
    onSuccess: (updated) => {
      toast.success(`Đã cập nhật thông tin đề "${updated.ExamName}"`)
      queryClient.invalidateQueries({ queryKey: ["exams"] })
      queryClient.invalidateQueries({ queryKey: ["exam", updated.ExamID] })
      setEditingExam(null)
    },
    onError: (err) => {
      toast.error(parseApiError(err).message)
    },
  })

  const openEditModal = (exam: ExamSummary) => {
    setEditingExam(exam)
    setFormCode(exam.ExamCode)
    setFormName(exam.ExamName)
    setFormDuration(String(exam.DurationMinutes))
    setFormDescription(exam.Description ?? "")
  }

  const handleSaveEdit = (e: React.FormEvent) => {
    e.preventDefault()
    if (!editingExam) return

    const duration = Number(formDuration)

    if (
      !formCode.trim() ||
      !formName.trim() ||
      !Number.isFinite(duration) ||
      duration <= 0
    ) {
      toast.error("Vui lòng nhập đầy đủ mã đề, tên đề và thời lượng > 0.")
      return
    }

    updateMutation.mutate({
      examId: editingExam.ExamID,
      payload: {
        ExamCode: formCode.trim(),
        ExamName: formName.trim(),
        DurationMinutes: duration,
        Description: formDescription.trim() || null,
      },
    })
  }

  const exams = examsQuery.data ?? []

  const filteredExams = exams.filter((exam) => {
    const matchesStatus =
      statusFilter === "ALL" || exam.Status === statusFilter
    const q = search.trim().toLowerCase()
    const matchesSearch =
      !q ||
      exam.ExamName.toLowerCase().includes(q) ||
      exam.ExamCode.toLowerCase().includes(q)

    return matchesStatus && matchesSearch
  })

  if (detailMatch) {
    return <Outlet />
  }

  return (
    <div className="min-w-0 space-y-6">
      <div className="flex flex-col justify-between gap-4 lg:flex-row lg:items-center">
        <div className="min-w-0">
          <h1 className="text-2xl font-bold tracking-tight">Quản lý đề thi</h1>
          <p className="mt-1 text-sm text-muted-foreground">
            Tìm kiếm, chỉnh sửa, xem trước và xuất bản các đề thi TOEIC Reading.
          </p>
        </div>

        <Button asChild className="w-full shrink-0 sm:w-auto">
          <Link to="/import">
            <Upload className="mr-2 size-4" />
            Import đề Word (.docx)
          </Link>
        </Button>
      </div>

      {examsQuery.error && (
        <BackendErrorAlert
          error={parseApiError(examsQuery.error)}
          onRetry={() => examsQuery.refetch()}
        />
      )}

      <Card className="min-w-0">
        <CardHeader>
          <div className="flex flex-col gap-4 xl:flex-row xl:items-center xl:justify-between">
            <div>
              <CardTitle className="text-base">Danh sách đề thi</CardTitle>
              <CardDescription>
                Tổng cộng {filteredExams.length} / {exams.length} đề thi
              </CardDescription>
            </div>

            <div className="flex min-w-0 flex-col gap-2 sm:flex-row sm:items-center">
              <div className="relative w-full sm:w-64">
                <Search className="absolute top-2.5 left-3 size-4 text-muted-foreground" />
                <Input
                  placeholder="Tìm theo tên hoặc mã đề..."
                  value={search}
                  onChange={(e) => setSearch(e.target.value)}
                  className="pl-9"
                />
              </div>

              <Select value={statusFilter} onValueChange={setStatusFilter}>
                <SelectTrigger className="w-full sm:w-44">
                  <SelectValue placeholder="Trạng thái" />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="ALL">Tất cả trạng thái</SelectItem>
                  <SelectItem value="Published">Đã xuất bản</SelectItem>
                  <SelectItem value="Draft">Bản nháp</SelectItem>
                  <SelectItem value="Archived">Lưu trữ</SelectItem>
                </SelectContent>
              </Select>
            </div>
          </div>
        </CardHeader>

        <CardContent className="min-w-0 px-4 sm:px-5">
          {examsQuery.isLoading ? (
            <div className="flex items-center justify-center py-12">
              <Loader2 className="mr-2 size-5 animate-spin text-blue-600" />
              <span className="text-sm text-muted-foreground">
                Đang tải danh sách đề thi...
              </span>
            </div>
          ) : filteredExams.length === 0 ? (
            <div className="py-12 text-center text-sm text-muted-foreground">
              Không tìm thấy đề thi phù hợp.
            </div>
          ) : (
            <div className="w-full min-w-0 overflow-x-auto">
              <Table className="w-full min-w-[820px] table-fixed">
                <TableHeader>
                  <TableRow>
                    <TableHead className="w-[6%] px-2">ID</TableHead>
                    <TableHead className="w-[22%] px-2">Mã đề</TableHead>
                    <TableHead className="w-[17%] px-2">Tên đề thi</TableHead>
                    <TableHead className="w-[9%] px-2 text-center">
                      Thời gian
                    </TableHead>
                    <TableHead className="w-[7%] px-2 text-center">
                      Số câu
                    </TableHead>
                    <TableHead className="w-[12%] px-2">
                      Trạng thái
                    </TableHead>
                    <TableHead className="w-[27%] px-2 text-right">
                      Thao tác
                    </TableHead>
                  </TableRow>
                </TableHeader>

                <TableBody>
                  {filteredExams.map((exam) => {
                    const isMutating =
                      (publishMutation.isPending &&
                        publishMutation.variables === exam.ExamID) ||
                      (unpublishMutation.isPending &&
                        unpublishMutation.variables === exam.ExamID)

                    return (
                      <TableRow key={exam.ExamID}>
                        <TableCell className="px-2 font-mono text-xs whitespace-nowrap">
                          #{exam.ExamID}
                        </TableCell>

                        <TableCell
                          title={exam.ExamCode}
                          className="min-w-0 overflow-hidden px-2 font-mono text-xs font-medium break-all"
                        >
                          {exam.ExamCode}
                        </TableCell>

                        <TableCell className="min-w-0 px-2 text-sm font-medium break-words">
                          <Link
                            to="/exams/$examId"
                            params={{ examId: String(exam.ExamID) }}
                            className="text-blue-700 hover:underline dark:text-blue-400"
                          >
                            {exam.ExamName}
                          </Link>
                        </TableCell>

                        <TableCell className="px-2 text-center text-sm whitespace-nowrap">
                          {exam.DurationMinutes} phút
                        </TableCell>

                        <TableCell className="px-2 text-center text-sm whitespace-nowrap">
                          {exam.TotalQuestions}
                        </TableCell>

                        <TableCell className="px-2 whitespace-nowrap">
                          <ExamStatusBadge status={exam.Status} />
                        </TableCell>

                        <TableCell className="px-2">
                          <div className="flex justify-end gap-1.5 whitespace-nowrap">
                            <Button
                              asChild
                              variant="outline"
                              size="sm"
                              className="h-8 px-2 text-xs"
                            >
                              <Link
                                to="/exams/$examId"
                                params={{ examId: String(exam.ExamID) }}
                              >
                                <Eye className="mr-1 size-3.5 shrink-0" />
                                Xem &amp; Sửa
                              </Link>
                            </Button>

                            <Button
                              variant="outline"
                              size="sm"
                              className="h-8 px-2 text-xs"
                              onClick={() => openEditModal(exam)}
                            >
                              <Pencil className="mr-1 size-3.5 shrink-0" />
                              Sửa đề
                            </Button>

                            {exam.Status === "Published" ? (
                              <Button
                                variant="outline"
                                size="sm"
                                disabled={isMutating}
                                onClick={() =>
                                  unpublishMutation.mutate(exam.ExamID)
                                }
                                className="h-8 px-2 text-xs text-amber-700 hover:text-amber-800"
                              >
                                {isMutating ? (
                                  <Loader2 className="mr-1 size-3.5 shrink-0 animate-spin" />
                                ) : (
                                  <XCircle className="mr-1 size-3.5 shrink-0" />
                                )}
                                Hủy xuất bản
                              </Button>
                            ) : (
                              <Button
                                size="sm"
                                disabled={isMutating}
                                onClick={() => publishMutation.mutate(exam.ExamID)}
                                className="h-8 px-2 text-xs"
                              >
                                {isMutating ? (
                                  <Loader2 className="mr-1 size-3.5 shrink-0 animate-spin" />
                                ) : (
                                  <CheckCircle2 className="mr-1 size-3.5 shrink-0" />
                                )}
                                Xuất bản
                              </Button>
                            )}
                          </div>
                        </TableCell>
                      </TableRow>
                    )
                  })}
                </TableBody>
              </Table>
            </div>
          )}
        </CardContent>
      </Card>

      <Dialog
        open={Boolean(editingExam)}
        onOpenChange={(open) => !open && setEditingExam(null)}
      >
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Chỉnh sửa thông tin đề thi</DialogTitle>
            <DialogDescription>
              Cập nhật thông tin chung của đề thi #{editingExam?.ExamID}
            </DialogDescription>
          </DialogHeader>

          <form onSubmit={handleSaveEdit} className="space-y-4">
            <div className="space-y-2">
              <Label htmlFor="exam-code">Mã đề thi</Label>
              <Input
                id="exam-code"
                value={formCode}
                onChange={(e) => setFormCode(e.target.value)}
                required
              />
            </div>

            <div className="space-y-2">
              <Label htmlFor="exam-name">Tên đề thi</Label>
              <Input
                id="exam-name"
                value={formName}
                onChange={(e) => setFormName(e.target.value)}
                required
              />
            </div>

            <div className="space-y-2">
              <Label htmlFor="exam-duration">Thời gian làm bài (phút)</Label>
              <Input
                id="exam-duration"
                type="number"
                min={1}
                value={formDuration}
                onChange={(e) => setFormDuration(e.target.value)}
                required
              />
            </div>

            <div className="space-y-2">
              <Label htmlFor="exam-desc">Mô tả</Label>
              <Textarea
                id="exam-desc"
                rows={3}
                value={formDescription}
                onChange={(e) => setFormDescription(e.target.value)}
                placeholder="Mô tả ngắn gọn về đề thi..."
              />
            </div>

            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setEditingExam(null)}
              >
                Hủy
              </Button>

              <Button type="submit" disabled={updateMutation.isPending}>
                {updateMutation.isPending && (
                  <Loader2 className="mr-2 size-4 animate-spin" />
                )}
                Lưu thay đổi
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </div>
  )
}