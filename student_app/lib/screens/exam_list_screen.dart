import 'package:material_ui/material_ui.dart';

import '../models/toeic_models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'exam_result_screen.dart';
import 'exam_taking_screen.dart';

class ExamListScreen extends StatefulWidget {
  const ExamListScreen({super.key});

  @override
  State<ExamListScreen> createState() => _ExamListScreenState();
}

class _ExamListScreenState extends State<ExamListScreen> {
  final _api = ToeicApiService.instance;

  int _tabIndex = 0; // 0: Đề thi, 1: Lịch sử thi
  bool _loadingExams = true;
  bool _loadingHistory = false;
  bool _startingExam = false;
  String? _examError;
  String? _historyError;

  List<ExamSummary> _exams = [];
  List<AttemptSummary> _attempts = [];

  @override
  void initState() {
    super.initState();
    _loadExams();
  }

  Future<void> _loadExams() async {
    setState(() {
      _loadingExams = true;
      _examError = null;
    });
    try {
      final list = await _api.fetchAvailableExams();
      if (!mounted) return;
      setState(() {
        _exams = list;
        _loadingExams = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _examError = e.toString();
        _loadingExams = false;
      });
    }
  }

  Future<void> _loadHistory() async {
    setState(() {
      _loadingHistory = true;
      _historyError = null;
    });
    try {
      final list = await _api.fetchAttempts();
      if (!mounted) return;
      setState(() {
        _attempts = list;
        _loadingHistory = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _historyError = e.toString();
        _loadingHistory = false;
      });
    }
  }

  Future<void> _showStartConfirmation(ExamSummary exam) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                exam.examName,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Mã đề: ${exam.examCode}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _RuleRow(
                      icon: Icons.timer_outlined,
                      text:
                          'Thời gian làm bài: ${exam.durationMinutes} phút (đếm ngược thời gian thực).',
                    ),
                    const SizedBox(height: 8),
                    _RuleRow(
                      icon: Icons.quiz_outlined,
                      text:
                          'Số lượng: ${exam.totalQuestions} câu hỏi (Part 5, Part 6, Part 7).',
                    ),
                    const SizedBox(height: 8),
                    const _RuleRow(
                      icon: Icons.touch_app_outlined,
                      text:
                          'Có thể thay đổi hoặc nhấn lại để hủy lựa chọn trước khi nộp bài.',
                    ),
                    const SizedBox(height: 8),
                    const _RuleRow(
                      icon: Icons.lock_clock_outlined,
                      text:
                          'Khi hết giờ, hệ thống tự động khóa đáp án và thu bài.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Để sau'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Bắt đầu thi ngay'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true) {
      await _startExam(exam);
    }
  }

  Future<void> _startExam(ExamSummary exam) async {
    if (_startingExam) return;
    setState(() => _startingExam = true);

    try {
      final session = await _api.startAttempt(examId: exam.examId);
      if (!mounted) return;
      setState(() => _startingExam = false);

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ExamTakingScreen(session: session),
        ),
      );
      if (_tabIndex == 1) {
        _loadHistory();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _startingExam = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không thể bắt đầu bài thi: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<void> _openAttemptDetail(AttemptSummary attempt) async {
    if (attempt.status == 'InProgress') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lượt thi này chưa được nộp bài.')),
      );
      return;
    }

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final result = await _api.fetchAttemptResult(attempt.attemptId);
      if (!mounted) return;
      Navigator.of(context).pop();
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ExamResultScreen(result: result),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không tải được chi tiết kết quả: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<void> _openStudentProfileDialog() async {
    final codeCtrl = TextEditingController(text: _api.studentCode);
    final nameCtrl = TextEditingController(text: _api.studentName);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thông tin thí sinh'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(
                labelText: 'Mã sinh viên',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Họ và tên',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );

    if (saved == true) {
      setState(() {
        _api.updateStudentProfile(
          code: codeCtrl.text,
          name: nameCtrl.text,
        );
      });
    }
    codeCtrl.dispose();
    nameCtrl.dispose();
  }

  Future<void> _openServerSettingsDialog() async {
    final urlCtrl = TextEditingController(text: _api.baseUrl);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cấu hình địa chỉ Backend'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: urlCtrl,
              decoration: const InputDecoration(
                labelText: 'FastAPI Server URL',
                hintText: 'http://10.0.2.2:8000',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Chọn nhanh:',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  label: const Text('Android Emulator (10.0.2.2)'),
                  onPressed: () => urlCtrl.text = 'http://10.0.2.2:8000',
                ),
                ActionChip(
                  label: const Text('Localhost (127.0.0.1)'),
                  onPressed: () => urlCtrl.text = 'http://127.0.0.1:8000',
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Áp dụng'),
          ),
        ],
      ),
    );

    if (saved == true) {
      _api.updateBaseUrl(urlCtrl.text);
      _loadExams();
      if (_tabIndex == 1) _loadHistory();
    }
    urlCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'TOEIC READING',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: AppColors.primaryDark,
            letterSpacing: 0.4,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.dns_outlined),
            tooltip: 'Cấu hình Backend',
            onPressed: _openServerSettingsDialog,
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Tải lại',
            onPressed: _tabIndex == 0 ? _loadExams : _loadHistory,
          ),
        ],
      ),
      body: Stack(
        children: [
          _tabIndex == 0 ? _buildExamListTab() : _buildHistoryTab(),
          if (_startingExam)
            Container(
              color: Colors.black38,
              child: const Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 14),
                        Text(
                          'Đang chuẩn bị đề thi...',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primarySoft,
        onDestinationSelected: (idx) {
          setState(() => _tabIndex = idx);
          if (idx == 1) {
            _loadHistory();
          } else {
            _loadExams();
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.quiz_outlined),
            selectedIcon: Icon(Icons.quiz_rounded, color: AppColors.primary),
            label: 'Đề thi',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_rounded),
            selectedIcon:
                Icon(Icons.history_rounded, color: AppColors.primary),
            label: 'Lịch sử thi',
          ),
        ],
      ),
    );
  }

  Widget _buildExamListTab() {
    return RefreshIndicator(
      onRefresh: _loadExams,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        children: [
          // Student Greeting Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primaryDark, AppColors.primary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.school_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Xin chào, ${_api.studentName}!',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'MSSV: ${_api.studentCode} • Chọn đề TOEIC để bắt đầu',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _openStudentProfileDialog,
                  tooltip: 'Sửa thông tin sinh viên',
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          Row(
            children: [
              const Text(
                'Đề thi hiện có',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              if (!_loadingExams && _examError == null)
                Text(
                  '${_exams.length} đề thi',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          if (_loadingExams)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text(
                      'Đang tải danh sách đề thi từ máy chủ...',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          else if (_examError != null)
            _ErrorStateCard(
              message: _examError!,
              onRetry: _loadExams,
              onConfigure: _openServerSettingsDialog,
            )
          else if (_exams.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  children: [
                    Icon(
                      Icons.inbox_outlined,
                      size: 46,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Chưa có đề thi nào được xuất bản',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Giảng viên cần xuất bản đề thi trên trang quản trị để sinh viên có thể bắt đầu làm bài.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ..._exams.map((exam) => _ExamCard(
                  exam: exam,
                  onStart: () => _showStartConfirmation(exam),
                )),
        ],
      ),
    );
  }

  Widget _buildHistoryTab() {
    return RefreshIndicator(
      onRefresh: _loadHistory,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        children: [
          const Text(
            'Lịch sử làm bài',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Nhấn vào một lượt thi để xem chi tiết kết quả & giải thích.',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          if (_loadingHistory)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_historyError != null)
            _ErrorStateCard(
              message: _historyError!,
              onRetry: _loadHistory,
              onConfigure: _openServerSettingsDialog,
            )
          else if (_attempts.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  children: [
                    Icon(
                      Icons.history_toggle_off_rounded,
                      size: 46,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Chưa có lịch sử làm bài',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Hãy chọn một đề thi ở mục Đề thi để bắt đầu làm bài đầu tiên.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ..._attempts.map((att) {
              final isSubmitted =
                  att.status == 'Submitted' || att.status == 'Expired';
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () => _openAttemptDetail(att),
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                att.examName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15.5,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isSubmitted
                                    ? AppColors.successBg
                                    : AppColors.warningBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                att.status == 'Submitted'
                                    ? 'Đã nộp'
                                    : att.status == 'Expired'
                                        ? 'Hết giờ'
                                        : 'Đang làm',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: isSubmitted
                                      ? AppColors.success
                                      : AppColors.warning,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${att.studentName} (${att.studentCode}) • Lượt #${att.attemptId}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _MiniBadge(
                              label: 'Đúng ${att.totalCorrect}',
                              color: AppColors.success,
                              bg: AppColors.successBg,
                            ),
                            const SizedBox(width: 6),
                            _MiniBadge(
                              label: 'Sai ${att.totalIncorrect}',
                              color: AppColors.danger,
                              bg: AppColors.dangerBg,
                            ),
                            const SizedBox(width: 6),
                            _MiniBadge(
                              label: 'Bỏ qua ${att.totalUnanswered}',
                              color: AppColors.warning,
                              bg: AppColors.warningBg,
                            ),
                            const Spacer(),
                            if (isSubmitted)
                              Text(
                                '${att.toeicScaledScore}/495',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _ExamCard extends StatelessWidget {
  final ExamSummary exam;
  final VoidCallback onStart;

  const _ExamCard({
    required this.exam,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.successBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'ĐÃ XUẤT BẢN',
                    style: TextStyle(
                      color: AppColors.success,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  exam.examCode,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              exam.examName,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            if (exam.description != null &&
                exam.description!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                exam.description!,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                _InfoPill(
                  icon: Icons.timer_outlined,
                  text: '${exam.durationMinutes} phút',
                ),
                const SizedBox(width: 12),
                _InfoPill(
                  icon: Icons.quiz_outlined,
                  text: '${exam.totalQuestions} câu hỏi',
                ),
                const SizedBox(width: 12),
                const _InfoPill(
                  icon: Icons.layers_outlined,
                  text: 'Part 5-6-7',
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: onStart,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text(
                  'Bắt đầu làm bài',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoPill({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: AppColors.primary),
        const SizedBox(width: 5),
        Text(
          text,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _RuleRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _RuleRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              height: 1.4,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color bg;

  const _MiniBadge({
    required this.label,
    required this.color,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _ErrorStateCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onConfigure;

  const _ErrorStateCard({
    required this.message,
    required this.onRetry,
    required this.onConfigure,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.dangerBg.withValues(alpha: 0.45),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.danger.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.cloud_off_rounded, color: AppColors.danger),
                SizedBox(width: 8),
                Text(
                  'Không thể tải dữ liệu',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppColors.danger,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textPrimary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                ElevatedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Thử lại'),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: onConfigure,
                  icon: const Icon(Icons.dns_outlined, size: 18),
                  label: const Text('Đổi địa chỉ Server'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
