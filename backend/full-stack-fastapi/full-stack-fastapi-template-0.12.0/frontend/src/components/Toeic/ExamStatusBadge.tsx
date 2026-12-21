import { AlertCircle, CheckCircle2, Clock, Archive } from "lucide-react"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import type { ExamStatus, ParsedApiError } from "@/lib/toeicApi"

export function ExamStatusBadge({ status }: { status: ExamStatus | string }) {
  if (status === "Published") {
    return (
      <Badge className="gap-1 bg-emerald-100 text-emerald-800 hover:bg-emerald-100 dark:bg-emerald-950 dark:text-emerald-300">
        <CheckCircle2 className="size-3" />
        Đã xuất bản
      </Badge>
    )
  }
  if (status === "Archived") {
    return (
      <Badge
        variant="secondary"
        className="gap-1 bg-slate-100 text-slate-700 dark:bg-slate-800 dark:text-slate-300"
      >
        <Archive className="size-3" />
        Lưu trữ
      </Badge>
    )
  }
  return (
    <Badge
      variant="outline"
      className="gap-1 border-amber-300 bg-amber-50 text-amber-800 dark:border-amber-800 dark:bg-amber-950 dark:text-amber-300"
    >
      <Clock className="size-3" />
      Bản nháp
    </Badge>
  )
}

export function BackendErrorAlert({
  error,
  onRetry,
}: {
  error: ParsedApiError
  onRetry?: () => void
}) {
  return (
    <div className="rounded-xl border border-red-200 bg-red-50 p-4 text-red-900 dark:border-red-900/60 dark:bg-red-950/40 dark:text-red-200">
      <div className="flex items-start justify-between gap-4">
        <div className="flex items-start gap-3">
          <AlertCircle className="mt-0.5 size-5 shrink-0 text-red-600 dark:text-red-400" />
          <div>
            <p className="font-semibold">Lỗi kết nối hoặc xử lý dữ liệu</p>
            <p className="mt-1 text-sm">{error.message}</p>
          </div>
        </div>
        {onRetry && (
          <Button variant="outline" size="sm" onClick={onRetry}>
            Thử lại
          </Button>
        )}
      </div>
    </div>
  )
}
