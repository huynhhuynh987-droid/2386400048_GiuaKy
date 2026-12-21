import { Link } from "@tanstack/react-router"
import { BookOpenCheck } from "lucide-react"

import { cn } from "@/lib/utils"

interface LogoProps {
  variant?: "full" | "icon" | "responsive"
  className?: string
  asLink?: boolean
}

export function Logo({
  variant = "full",
  className,
  asLink = true,
}: LogoProps) {
  const content = (
    <div className={cn("flex items-center gap-2.5", className)}>
      <div className="flex size-8 shrink-0 items-center justify-center rounded-lg bg-blue-600 text-white shadow-sm">
        <BookOpenCheck className="size-4" />
      </div>
      {variant !== "icon" && (
        <div className="group-data-[collapsible=icon]:hidden">
          <p className="text-sm font-bold leading-none text-foreground">
            TOEIC Reading
          </p>
          <p className="mt-0.5 text-[11px] text-muted-foreground">
            Quản lý đề thi
          </p>
        </div>
      )}
    </div>
  )

  if (!asLink) {
    return content
  }

  return <Link to="/">{content}</Link>
}
