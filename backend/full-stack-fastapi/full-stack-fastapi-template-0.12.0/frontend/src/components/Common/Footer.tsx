export function Footer() {
  const currentYear = new Date().getFullYear()

  return (
    <footer className="border-t bg-background px-6 py-4">
      <div className="flex flex-col items-center justify-between gap-2 text-sm text-muted-foreground sm:flex-row">
        <p>Hệ thống Quản lý Thi TOEIC Reading — Giai đoạn 3 ({currentYear})</p>
        <p className="text-xs">FastAPI + SQL Server + React</p>
      </div>
    </footer>
  )
}
