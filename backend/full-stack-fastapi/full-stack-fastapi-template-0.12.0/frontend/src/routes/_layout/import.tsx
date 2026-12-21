import { useMutation, useQueryClient } from "@tanstack/react-query"
import { createFileRoute, Link } from "@tanstack/react-router"
import {
  AlertTriangle,
  CheckCircle2,
  Eye,
  FileUp,
  Loader2,
  Upload,
} from "lucide-react"
import { useRef, useState } from "react"
import { toast } from "sonner"

import { Button } from "@/components/ui/button"
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card"
import {
  type ImportExamResponse,
  importExamWord,
  type ParsedApiError,
  parseApiError,
} from "@/lib/toeicApi"

export const Route = createFileRoute("/_layout/import")({
  component: ImportExamPage,
  head: () => ({
    meta: [{ title: "Import đề thi Word - TOEIC Reading" }],
  }),
})

function ImportExamPage() {
  const queryClient = useQueryClient()
  const fileInputRef = useRef<HTMLInputElement | null>(null)
  const [selectedFile, setSelectedFile] = useState<File | null>(null)
  const [importResult, setImportResult] = useState<ImportExamResponse | null>(
    null,
  )
  const [importError, setImportError] = useState<ParsedApiError | null>(null)

  const importMutation = useMutation({
    mutationFn: (file: File) => importExamWord(file),
    onSuccess: (data) => {
      setImportError(null)
      setImportResult(data)
      toast.success(data.message || "Import đề thi thành công!")
      queryClient.invalidateQueries({ queryKey: ["exams"] })
      queryClient.invalidateQueries({ queryKey: ["statistics"] })
    },
    onError: (err) => {
      const parsed = parseApiError(err)
      setImportResult(null)
      setImportError(parsed)
      toast.error(parsed.message)
    },
  })

  const handleFileChange = (file: File | null) => {
    setImportResult(null)
    setImportError(null)
    if (!file) {
      setSelectedFile(null)
      return
    }
    if (!file.name.toLowerCase().endsWith(".docx")) {
      setSelectedFile(null)
      setImportError({
        message: "Chỉ hỗ trợ định dạng file Word (.docx).",
        details: [
          {
            location: "File",
            message: `File "${file.name}" không phải định dạng .docx.`,
          },
        ],
        isNetworkError: false,
      })
      return
    }
    setSelectedFile(file)
  }

  const handleUpload = () => {
    if (!selectedFile) {
      toast.error("Vui lòng chọn file .docx trước khi tải lên.")
      return
    }
    importMutation.mutate(selectedFile)
  }

  return (
    <div className="mx-auto max-w-3xl space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">
          Import đề thi từ file Word (.docx)
        </h1>
        <p className="mt-1 text-sm text-muted-foreground">
          Tải lên file Word đã gắn thẻ chuẩn TOEIC Reading (Part 5, Part 6, Part
          7). Hệ thống kiểm tra toàn bộ cấu trúc trước khi lưu vào SQL Server.
        </p>
      </div>

      <Card>
        <CardHeader>
          <CardTitle className="text-base">Chọn file đề thi</CardTitle>
          <CardDescription>
            Hỗ trợ cả định dạng thẻ có tiền tố mã sinh viên (ví dụ{" "}
            <code>[2386400048_EXAM]</code>) và thẻ chuẩn.
          </CardDescription>
        </CardHeader>
        <CardContent className="space-y-4">
          <div
            onClick={() => fileInputRef.current?.click()}
            onDragOver={(e) => e.preventDefault()}
            onDrop={(e) => {
              e.preventDefault()
              const dropped = e.dataTransfer.files?.[0] ?? null
              handleFileChange(dropped)
            }}
            className="flex cursor-pointer flex-col items-center justify-center rounded-xl border-2 border-dashed border-muted-foreground/30 bg-muted/20 px-6 py-10 text-center transition-colors hover:border-blue-500 hover:bg-blue-50/30 dark:hover:bg-blue-950/20"
          >
            <FileUp className="size-10 text-blue-600" />
            <p className="mt-3 text-sm font-medium">
              {selectedFile
                ? selectedFile.name
                : "Nhấn để chọn file hoặc kéo thả file .docx vào đây"}
            </p>
            <p className="mt-1 text-xs text-muted-foreground">
              {selectedFile
                ? `Dung lượng: ${(selectedFile.size / 1024).toFixed(1)} KB`
                : "Chỉ chấp nhận file Microsoft Word (.docx)"}
            </p>
            <input
              ref={fileInputRef}
              type="file"
              accept=".docx"
              className="hidden"
              onChange={(e) => handleFileChange(e.target.files?.[0] ?? null)}
            />
          </div>

          <div className="flex items-center justify-end gap-3">
            {selectedFile && (
              <Button
                variant="outline"
                disabled={importMutation.isPending}
                onClick={() => {
                  setSelectedFile(null)
                  setImportError(null)
                  setImportResult(null)
                  if (fileInputRef.current) {
                    fileInputRef.current.value = ""
                  }
                }}
              >
                Xóa chọn
              </Button>
            )}
            <Button
              disabled={!selectedFile || importMutation.isPending}
              onClick={handleUpload}
            >
              {importMutation.isPending ? (
                <>
                  <Loader2 className="mr-2 size-4 animate-spin" />
                  Đang tải lên & kiểm tra cấu trúc...
                </>
              ) : (
                <>
                  <Upload className="mr-2 size-4" />
                  Tải lên & Import đề thi
                </>
              )}
            </Button>
          </div>
        </CardContent>
      </Card>

      {/* Kết quả thành công */}
      {importResult && (
        <Card className="border-emerald-200 bg-emerald-50/60 dark:border-emerald-900 dark:bg-emerald-950/30">
          <CardHeader>
            <CardTitle className="flex items-center gap-2 text-base text-emerald-800 dark:text-emerald-300">
              <CheckCircle2 className="size-5" />
              {importResult.message}
            </CardTitle>
            <CardDescription className="text-emerald-700 dark:text-emerald-400">
              Dữ liệu đã được lưu an toàn vào SQL Server ở trạng thái Bản nháp (
              {importResult.status}).
            </CardDescription>
          </CardHeader>
          <CardContent className="space-y-4">
            <div className="grid grid-cols-2 gap-3 text-sm sm:grid-cols-4">
              <div className="rounded-lg border bg-background p-3">
                <p className="text-xs text-muted-foreground">Exam ID</p>
                <p className="font-mono font-bold">#{importResult.exam_id}</p>
              </div>
              <div className="rounded-lg border bg-background p-3">
                <p className="text-xs text-muted-foreground">Số Part</p>
                <p className="font-bold">{importResult.total_parts}</p>
              </div>
              <div className="rounded-lg border bg-background p-3">
                <p className="text-xs text-muted-foreground">Nhóm / Đoạn văn</p>
                <p className="font-bold">
                  {importResult.total_groups} / {importResult.total_passages}
                </p>
              </div>
              <div className="rounded-lg border bg-background p-3">
                <p className="text-xs text-muted-foreground">Tổng số câu</p>
                <p className="font-bold">{importResult.total_questions}</p>
              </div>
            </div>
            <div className="flex flex-wrap items-center justify-between gap-2 rounded-lg border bg-background p-3 text-sm">
              <div>
                <p className="font-semibold">{importResult.exam_name}</p>
                <p className="font-mono text-xs text-muted-foreground">
                  Mã đề: {importResult.exam_code}
                </p>
              </div>
              <Button asChild size="sm">
                <Link
                  to="/exams/$examId"
                  params={{ examId: String(importResult.exam_id) }}
                >
                  <Eye className="mr-1.5 size-4" />
                  Xem trước & Xuất bản
                </Link>
              </Button>
            </div>
          </CardContent>
        </Card>
      )}

      {/* Kết quả lỗi chi tiết từ backend */}
      {importError && (
        <Card className="border-red-200 bg-red-50/70 dark:border-red-900 dark:bg-red-950/30">
          <CardHeader>
            <CardTitle className="flex items-center gap-2 text-base text-red-800 dark:text-red-300">
              <AlertTriangle className="size-5" />
              Import thất bại — Không có dữ liệu nào được lưu
            </CardTitle>
            <CardDescription className="text-red-700 dark:text-red-400">
              {importError.message}
            </CardDescription>
          </CardHeader>
          {importError.details.length > 0 && (
            <CardContent>
              <ul className="space-y-2 text-sm">
                {importError.details.map((err, idx) => (
                  <li
                    key={`${err.location}-${idx}`}
                    className="rounded-lg border border-red-200 bg-background p-3 dark:border-red-900/60"
                  >
                    <span className="font-semibold text-red-700 dark:text-red-400">
                      {err.location}:{" "}
                    </span>
                    <span>{err.message}</span>
                  </li>
                ))}
              </ul>
            </CardContent>
          )}
        </Card>
      )}
    </div>
  )
}
