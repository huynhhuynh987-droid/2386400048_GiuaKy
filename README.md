# Hệ Thống Quản Lý & Thi Trắc Nghiệm TOEIC Reading (`2386400048_GiuaKy`)

> **Sinh viên thực hiện:** Ngô Thị Minh Thư — **MSSV:** `2386400048`

Dự án xây dựng một hệ thống **full-stack** phục vụ việc quản lý ngân hàng đề thi, tổ chức thi trực tuyến và chấm điểm tự động môn **TOEIC Reading (Part 5, Part 6, Part 7)**. Hệ thống gồm 3 thành phần chính kết nối đồng bộ qua REST API và cơ sở dữ liệu **SQL Server**:

1. **Backend API (FastAPI + SQLModel + SQL Server):** Xử lý import đề thi từ file Word (`.docx`), quản lý đề thi, trộn đề/đáp án, ghi nhận bài làm, chấm điểm tự động và thống kê kết quả.
2. **Web Quản Trị (React + TypeScript + Vite):** Dành cho giảng viên import đề Word, duyệt/chỉnh sửa câu hỏi & đoạn văn, xuất bản đề thi và xem báo cáo thống kê.
3. **Ứng Dụng Di Động (Flutter):** Dành cho sinh viên xem danh sách đề đã xuất bản, làm bài thi có đếm ngược thời gian thực, xem điểm quy đổi TOEIC Reading và tra cứu lịch sử/giải thích đáp án.

---

## Kiến Trúc Tổng Quan

```mermaid
flowchart LR
    Web["Web Quản Trị (React + Vite)\nGiảng viên"] -->|REST API /api/v1| API["Backend API (FastAPI)\nPort 8000"]
    Mobile["Student App (Flutter)\nSinh viên"] -->|REST API /api/v1| API
    API -->|SQLModel / pyodbc| DB[("SQL Server\nTOEIC_Exam_Management")]
```

---

## Các Chức Năng Chính

### 1. Backend API (`FastAPI` + `SQL Server`)
- **Import đề thi từ Word (`.docx`):**
  - Sử dụng `python-docx` để đọc và kiểm tra cấu trúc đề thi TOEIC Reading (Part 5, Part 6, Part 7), hỗ trợ cả bộ thẻ chuẩn lẫn thẻ có tiền tố mã sinh viên (ví dụ `[2386400048_EXAM]`).
  - Kiểm tra hợp lệ toàn bộ đề trước khi lưu; sử dụng transaction và tự động rollback nếu phát sinh lỗi, đồng thời trả về vị trí lỗi chi tiết.
- **Quản lý đề thi & nội dung:**
  - Xem danh sách đề thi (lọc theo trạng thái `Draft`, `Published`, `Archived` hoặc chỉ lấy đề đã công bố `/available`).
  - Xem chi tiết cấu trúc đề (`Exam` → `ExamPart` → `ReadingGroup` → `Passage` / `PassageImage` → `Question` → `AnswerOption`).
  - Chỉnh sửa thông tin đề thi, nội dung đoạn văn, câu hỏi, 4 phương án A–D và gợi ý (`Hint`).
  - Xuất bản (`publish`) / Hủy xuất bản (`unpublish`) đề thi.
- **Tổ chức thi & Chấm điểm tự động:**
  - Khởi tạo lượt thi (`/attempts/start`), hỗ trợ hoán vị nhóm đọc, câu hỏi và đáp án theo cấu hình đề.
  - Lưu tạm hoặc hủy lựa chọn đáp án trong quá trình làm bài (`/attempts/{id}/answers`).
  - Nộp bài & chấm điểm tự động (`/attempts/{id}/submit`), tính tỷ lệ đúng (%) và quy đổi sang thang điểm **TOEIC Reading (5 – 495)**, hỗ trợ đánh dấu trạng thái `Expired` khi tự động thu bài do hết giờ.
- **Thống kê:**
  - Tổng hợp số lượt làm bài và điểm trung bình theo từng đề thi (`/statistics/exams`).
  - Thống kê Top câu hỏi có tỷ lệ trả lời sai cao nhất (`/statistics/top-wrong-questions`).

### 2. Web Quản Trị Giảng Viên (`React 19` + `TypeScript` + `Tailwind CSS`)
- **Dashboard tổng quan:** Theo dõi tổng số đề thi, số đề đã xuất bản, tổng lượt làm bài và điểm trung bình toàn hệ thống.
- **Import đề Word:** Kéo-thả hoặc chọn file `.docx`, hiển thị kết quả import hoặc danh sách lỗi định dạng cụ thể.
- **Quản lý & Xem trước đề thi:** Tìm kiếm, lọc trạng thái, xuất bản/hủy xuất bản; xem trước từng Part, bật/tắt hiển thị đáp án đúng và chỉnh sửa trực tiếp đoạn văn, câu hỏi, đáp án, gợi ý.
- **Trang thống kê:** Bảng điểm trung bình theo đề, Top 10 câu hỏi hay sai nhất và lịch sử các lượt làm bài gần đây.

### 3. Ứng Dụng Sinh Viên (`Flutter`)
- **Danh sách đề thi & Hồ sơ thí sinh:** Hiển thị các đề thi đang mở (`Published`), cho phép cập nhật MSSV/Họ tên và cấu hình linh hoạt địa chỉ Backend URL (tự động hỗ trợ Android Emulator `10.0.2.2:8000` và Localhost `127.0.0.1:8000`).
- **Màn hình làm bài (`ExamTakingScreen`):**
  - Hiển thị trực quan Part 5 (câu hỏi đơn) và Part 6–7 (nhóm câu hỏi kèm đoạn văn đơn/nhiều đoạn văn và hình ảnh minh họa).
  - Đồng hồ đếm ngược thời gian thực, cảnh báo khi còn **10 phút** và **5 phút**, tự động khóa đáp án và thu bài khi hết giờ.
  - Lưu tạm đáp án về server khi chọn; nhấn lại đáp án đang chọn để hủy lựa chọn.
  - Hỗ trợ gắn cờ xem lại (**Flag**), chuyển nhanh theo Part và bảng điều hướng câu hỏi (lọc: *Tất cả*, *Chưa làm*, *Đánh dấu*).
  - Cảnh báo số câu chưa hoàn thành trước khi nộp bài và hỗ trợ nhảy nhanh tới câu chưa làm.
- **Kết quả & Lịch sử thi (`ExamResultScreen`):**
  - Hiển thị điểm quy đổi TOEIC Reading (`/495`), tỷ lệ chính xác, thời gian làm bài, số câu đúng / sai / bỏ qua.
  - Phân tích kết quả theo từng Part bằng thanh tiến độ.
  - Xem lại chi tiết từng câu hỏi (lọc theo *Tất cả / Đúng / Sai / Bỏ qua*), đối chiếu đáp án đã chọn với đáp án đúng kèm gợi ý (`Hint`).
  - Tab **Lịch sử thi** cho phép xem lại chi tiết các lượt thi đã nộp.

---

## Cấu Trúc Thư Mục

```text
2386400048_GiuaKy/
├── backend/
│   └── full-stack-fastapi/
│       └── full-stack-fastapi-template-0.12.0/
│           ├── backend/                 # FastAPI Backend (Python, SQLModel, pyodbc, python-docx)
│           │   └── app/
│           │       ├── api/routes/      # exams.py, attempts.py, statistics.py, ...
│           │       ├── services/        # word_import.py (Parser & Validator file .docx)
│           │       └── toeic_models.py  # SQLModel tables & Pydantic schemas
│           └── frontend/                # Web Quản Trị Giảng Viên (React + TypeScript + Vite)
│               └── src/
│                   ├── lib/toeicApi.ts
│                   └── routes/_layout/  # index, import, exams, exams.$examId, statistics
├── student_app/                         # Ứng dụng di động sinh viên (Flutter)
│   └── lib/
│       ├── models/toeic_models.dart
│       ├── services/api_service.dart
│       ├── screens/                     # exam_list, exam_taking, exam_result
│       └── theme/app_theme.dart
├── froned/                              # Khởi tạo mẫu React + Vite ban đầu (chưa sử dụng cho bản chính)
└── README.md
```

---

## Công Nghệ Sử Dụng

| Thành phần | Công nghệ / Thư viện |
| :--- | :--- |
| **Backend** | Python 3.14, FastAPI, SQLModel, SQLAlchemy, Pydantic, `pyodbc`, `python-docx` |
| **Cơ sở dữ liệu** | Microsoft SQL Server (`TOEIC_Exam_Management`) |
| **Web Admin** | React 19, TypeScript, Vite, Tailwind CSS v4, TanStack Router, TanStack Query, Radix UI, Axios |
| **Mobile App** | Flutter (Dart SDK `^3.14.0`), `material_ui`, `http` |

---

## Các Endpoint API Chính (`/api/v1`)

| Nhóm | Method & Endpoint | Mô tả |
| :--- | :--- | :--- |
| **Đề thi** | `POST /api/v1/exams/import` | Import đề thi TOEIC Reading từ file Word (`.docx`) |
| | `GET /api/v1/exams/` | Lấy danh sách đề thi (hỗ trợ lọc `status`, `published_only`) |
| | `GET /api/v1/exams/available` | Lấy danh sách đề thi đã công bố cho sinh viên |
| | `GET /api/v1/exams/{exam_id}` | Xem chi tiết đề thi (Part, Group, Passage, Question, Option) |
| | `PUT /api/v1/exams/{exam_id}` | Cập nhật thông tin đề thi |
| | `PUT /api/v1/exams/passages/{passage_id}` | Chỉnh sửa đoạn văn |
| | `PUT /api/v1/exams/questions/{question_id}` | Chỉnh sửa câu hỏi, đáp án và gợi ý |
| | `PATCH /api/v1/exams/{exam_id}/publish` | Xuất bản đề thi |
| | `PATCH /api/v1/exams/{exam_id}/unpublish` | Hủy xuất bản đề thi (chuyển về `Draft`) |
| **Lượt thi** | `POST /api/v1/attempts/start` | Bắt đầu lượt thi mới (áp dụng trộn câu hỏi/đáp án nếu có) |
| | `PUT /api/v1/attempts/{attempt_id}/answers` | Lưu tạm hoặc hủy lựa chọn một câu hỏi |
| | `POST /api/v1/attempts/{attempt_id}/submit` | Nộp bài và chấm điểm tự động |
| | `GET /api/v1/attempts/` | Lấy lịch sử các lượt thi |
| | `GET /api/v1/attempts/{attempt_id}` | Xem chi tiết kết quả & giải thích của một lượt thi |
| **Thống kê** | `GET /api/v1/statistics/exams` | Thống kê số lượt thi & điểm trung bình theo đề |
| | `GET /api/v1/statistics/top-wrong-questions` | Top câu hỏi có tỷ lệ làm sai cao nhất |

---

## Hướng Dẫn Chạy Nhanh (Local Development)

### 1. Chạy Backend (FastAPI)
Di chuyển vào thư mục backend, cấu hình biến môi trường kết nối SQL Server trong file `.env`, sau đó khởi chạy server trên cổng `8000`:
```bash
cd backend/full-stack-fastapi/full-stack-fastapi-template-0.12.0/backend
fastapi dev app/main.py
```
- Swagger UI tài liệu API: `http://127.0.0.1:8000/docs`

### 2. Chạy Web Quản Trị (React + Vite)
```bash
cd backend/full-stack-fastapi/full-stack-fastapi-template-0.12.0/frontend
npm install
npm run dev
```
- Giao diện quản trị mặc định chạy tại: `http://localhost:5173`

### 3. Chạy Ứng Dụng Sinh Viên (Flutter)
```bash
cd student_app
flutter pub get
flutter run
```
- Mặc định app tự kết nối tới `http://10.0.2.2:8000` (trên Android Emulator) hoặc `http://127.0.0.1:8000` (trên Web/Desktop). Bạn cũng có thể đổi URL server trực tiếp ngay trên thanh tiêu đề của ứng dụng (biểu tượng máy chủ).
