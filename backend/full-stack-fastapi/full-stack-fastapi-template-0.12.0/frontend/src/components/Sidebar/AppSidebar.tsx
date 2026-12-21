import { BarChart3, FileText, GraduationCap, Home, Upload } from "lucide-react"

import { SidebarAppearance } from "@/components/Common/Appearance"
import { Logo } from "@/components/Common/Logo"
import {
  Sidebar,
  SidebarContent,
  SidebarFooter,
  SidebarHeader,
} from "@/components/ui/sidebar"
import { type Item, Main } from "./Main"

const navItems: Item[] = [
  { icon: Home, title: "Tổng quan", path: "/" },
  { icon: FileText, title: "Quản lý đề thi", path: "/exams" },
  { icon: Upload, title: "Import đề Word", path: "/import" },
  { icon: BarChart3, title: "Thống kê kết quả", path: "/statistics" },
]

export function AppSidebar() {
  return (
    <Sidebar collapsible="icon">
      <SidebarHeader className="px-4 py-5 group-data-[collapsible=icon]:px-0 group-data-[collapsible=icon]:items-center">
        <Logo variant="responsive" />
      </SidebarHeader>
      <SidebarContent>
        <Main items={navItems} />
      </SidebarContent>
      <SidebarFooter>
        <SidebarAppearance />
        <div className="flex items-center gap-3 rounded-lg px-2 py-2 text-sm text-muted-foreground group-data-[collapsible=icon]:justify-center">
          <div className="flex size-8 shrink-0 items-center justify-center rounded-full bg-blue-600 text-white">
            <GraduationCap className="size-4" />
          </div>
          <div className="min-w-0 flex-1 group-data-[collapsible=icon]:hidden">
            <p className="truncate font-medium text-foreground">Giảng viên</p>
            <p className="truncate text-xs">TOEIC Reading</p>
          </div>
        </div>
      </SidebarFooter>
    </Sidebar>
  )
}

export default AppSidebar
