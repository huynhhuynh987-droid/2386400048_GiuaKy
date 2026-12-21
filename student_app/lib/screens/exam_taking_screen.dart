import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/toeic_models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'exam_result_screen.dart';

class ExamTakingScreen extends StatefulWidget {
  final StartAttemptSession session;

  const ExamTakingScreen({
    super.key,
    required this.session,
  });

  @override
  State<ExamTakingScreen> createState() => _ExamTakingScreenState();
}

class _ExamTakingScreenState extends State<ExamTakingScreen> {
  late final List<ExamQuestionItem> _questions;
  final Map<int, int?> _selectedAnswers = {};
  final Set<int> _flaggedQuestionIds = {};
  final ScrollController _scrollController = ScrollController();

  int _currentIndex = 0;
  int _selectedPassageTab = 0;
  bool _passageExpanded = true;

  Timer? _timer;
  late int _remainingSeconds;
  bool _warned10Min = false;
  bool _warned5Min = false;
  bool _isLocked = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _questions = widget.session.flattenQuestions();
    _remainingSeconds = widget.session.durationMinutes * 60;
    _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _isLocked = true;
        });
        _handleAutoSubmitOnTimeout();
        return;
      }

      setState(() {
        _remainingSeconds -= 1;
      });

      if (!_warned10Min &&
          _remainingSeconds <= 600 &&
          _remainingSeconds > 300) {
        _warned10Min = true;
        _showTimeWarningSnack(
          'Còn 10 phút làm bài! Hãy kiểm tra lại các câu chưa trả lời.',
          AppColors.warning,
        );
      } else if (!_warned5Min && _remainingSeconds <= 300) {
        _warned5Min = true;
        _showTimeWarningSnack(
          'Cảnh báo: Chỉ còn dưới 5 phút! Hệ thống sẽ tự động thu bài khi hết giờ.',
          AppColors.danger,
        );
      }
    });
  }

  void _showTimeWarningSnack(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.alarm_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
        ),
      );
  }

  Future<void> _handleAutoSubmitOnTimeout() async {
    if (_isSubmitting) return;
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Hết thời gian làm bài! Đã khóa đáp án và tự động thu bài.',
            ),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
    await _submitExam(autoSubmitted: true);
  }

  int get _answeredCount =>
      _selectedAnswers.values.where((optId) => optId != null).length;

  int get _unansweredCount => _questions.length - _answeredCount;

  String get _formattedTimer {
    final mins = _remainingSeconds ~/ 60;
    final secs = _remainingSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  Color get _timerBgColor {
    if (_remainingSeconds <= 300) return AppColors.dangerBg;
    if (_remainingSeconds <= 600) return AppColors.warningBg;
    return AppColors.primarySoft;
  }

  Color get _timerTextColor {
    if (_remainingSeconds <= 300) return AppColors.danger;
    if (_remainingSeconds <= 600) return AppColors.warning;
    return AppColors.primaryDark;
  }

  void _goToQuestion(int index) {
    if (index < 0 || index >= _questions.length) return;
    final prevGroup = _questions[_currentIndex].groupId;
    final nextGroup = _questions[index].groupId;
    setState(() {
      _currentIndex = index;
      if (prevGroup != nextGroup) {
        _selectedPassageTab = 0;
        _passageExpanded = true;
      }
    });
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  void _selectOrToggleOption(int questionId, int optionId) {
    if (_isLocked || _isSubmitting) return;
    final current = _selectedAnswers[questionId];
    // Tapping the same option again cancels the selection (Hủy lựa chọn).
    final nextOptionId = current == optionId ? null : optionId;
    setState(() {
      _selectedAnswers[questionId] = nextOptionId;
    });
    ToeicApiService.instance.saveAnswer(
      attemptId: widget.session.attemptId,
      questionId: questionId,
      selectedOptionId: nextOptionId,
    );
  }

  void _clearSelection(int questionId) {
    if (_isLocked || _isSubmitting) return;
    setState(() {
      _selectedAnswers[questionId] = null;
    });
    ToeicApiService.instance.saveAnswer(
      attemptId: widget.session.attemptId,
      questionId: questionId,
      selectedOptionId: null,
    );
  }

  void _toggleFlag(int questionId) {
    setState(() {
      if (_flaggedQuestionIds.contains(questionId)) {
        _flaggedQuestionIds.remove(questionId);
      } else {
        _flaggedQuestionIds.add(questionId);
      }
    });
  }

  Future<void> _confirmAndSubmit() async {
    if (_isSubmitting) return;
    final unanswered = _unansweredCount;
    final flagged = _flaggedQuestionIds.length;

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.assignment_turned_in_outlined, color: AppColors.primary),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Xác nhận nộp bài',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DialogStatRow(
              label: 'Đã trả lời',
              value: '$_answeredCount / ${_questions.length} câu',
              valueColor: AppColors.primary,
            ),
            const SizedBox(height: 6),
            _DialogStatRow(
              label: 'Chưa hoàn thành',
              value: '$unanswered câu',
              valueColor:
                  unanswered > 0 ? AppColors.danger : AppColors.success,
            ),
            if (flagged > 0) ...[
              const SizedBox(height: 6),
              _DialogStatRow(
                label: 'Đang đánh dấu xem lại',
                value: '$flagged câu',
                valueColor: AppColors.warning,
              ),
            ],
            const SizedBox(height: 12),
            if (unanswered > 0)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.warningBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.warning,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Bạn còn $unanswered câu chưa chọn đáp án. Bạn có chắc chắn muốn nộp bài ngay bây giờ?',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF92400E),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      color: AppColors.success,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Bạn đã hoàn thành toàn bộ câu hỏi. Sẵn sàng nộp bài!',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.success,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        actions: [
          if (unanswered > 0)
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('jump_unanswered'),
              child: const Text('Tới câu chưa làm'),
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('cancel'),
            child: const Text('Tiếp tục làm'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop('submit'),
            child: const Text('Nộp bài'),
          ),
        ],
      ),
    );

    if (action == 'jump_unanswered') {
      final firstUnanswered = _questions.indexWhere(
        (item) => _selectedAnswers[item.question.questionId] == null,
      );
      if (firstUnanswered != -1) {
        _goToQuestion(firstUnanswered);
      }
      return;
    }

    if (action == 'submit') {
      await _submitExam(autoSubmitted: false);
    }
  }

  Future<void> _submitExam({required bool autoSubmitted}) async {
    if (_isSubmitting) return;
    _timer?.cancel();
    setState(() {
      _isLocked = true;
      _isSubmitting = true;
    });

    try {
      final fullAnswers = <int, int?>{};
      for (final item in _questions) {
        final qId = item.question.questionId;
        fullAnswers[qId] = _selectedAnswers[qId];
      }

      final result = await ToeicApiService.instance.submitAttempt(
        attemptId: widget.session.attemptId,
        answers: fullAnswers,
        autoSubmitted: autoSubmitted,
      );

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ExamResultScreen(result: result),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
      });
      final retry = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Lỗi khi nộp bài'),
          content: Text('$e\n\nVui lòng kiểm tra kết nối backend và thử lại.'),
          actions: [
            if (!autoSubmitted)
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Đóng'),
              ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Thử nộp lại'),
            ),
          ],
        ),
      );
      if (retry == true) {
        await _submitExam(autoSubmitted: autoSubmitted);
      } else if (!autoSubmitted && _remainingSeconds > 0) {
        setState(() {
          _isLocked = false;
        });
        _startCountdown();
      }
    }
  }

  Future<bool> _confirmExit() async {
    if (_isSubmitting) return false;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thoát bài thi?'),
        content: const Text(
          'Bài thi của bạn chưa được nộp. Nếu thoát lúc này, bạn sẽ không nhận được kết quả chấm điểm.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Ở lại làm bài'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Thoát'),
          ),
        ],
      ),
    );
    return leave == true;
  }

  void _openQuestionNavigator() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        String navFilter = 'all'; // all, unanswered, flagged
        return StatefulBuilder(
          builder: (context, setModalState) {
            final partNumbers = widget.session.parts
                .map((p) => p.partNumber)
                .toList();

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.72,
              minChildSize: 0.45,
              maxChildSize: 0.92,
              builder: (_, scrollCtrl) => Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 14, 8),
                    child: Row(
                      children: [
                        const Text(
                          'Bảng câu hỏi',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Đã làm $_answeredCount/${_questions.length}',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        _NavLegendDot(color: AppColors.primary, label: 'Đã làm'),
                        const SizedBox(width: 14),
                        _NavLegendDot(
                          color: AppColors.border,
                          label: 'Chưa làm',
                        ),
                        const SizedBox(width: 14),
                        _NavLegendDot(
                          color: AppColors.warning,
                          label: 'Đánh dấu',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: Text('Tất cả (${_questions.length})'),
                          selected: navFilter == 'all',
                          onSelected: (_) =>
                              setModalState(() => navFilter = 'all'),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text('Chưa làm ($_unansweredCount)'),
                          selected: navFilter == 'unanswered',
                          onSelected: (_) =>
                              setModalState(() => navFilter = 'unanswered'),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text('Đánh dấu (${_flaggedQuestionIds.length})'),
                          selected: navFilter == 'flagged',
                          onSelected: (_) =>
                              setModalState(() => navFilter = 'flagged'),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 18),
                  Expanded(
                    child: ListView(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      children: partNumbers.map((partNum) {
                        final partItems = _questions.where((item) {
                          if (item.partNumber != partNum) return false;
                          final qId = item.question.questionId;
                          if (navFilter == 'unanswered') {
                            return _selectedAnswers[qId] == null;
                          }
                          if (navFilter == 'flagged') {
                            return _flaggedQuestionIds.contains(qId);
                          }
                          return true;
                        }).toList();

                        if (partItems.isEmpty) return const SizedBox.shrink();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                'Part $partNum (${partItems.length} câu)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: partItems.map((item) {
                                final qId = item.question.questionId;
                                final answered = _selectedAnswers[qId] != null;
                                final flagged =
                                    _flaggedQuestionIds.contains(qId);
                                final isCurrent = item.index == _currentIndex;

                                Color bg = AppColors.background;
                                Color fg = AppColors.textPrimary;
                                Color border = AppColors.border;

                                if (answered) {
                                  bg = AppColors.primary;
                                  fg = Colors.white;
                                  border = AppColors.primary;
                                }
                                if (flagged) {
                                  border = AppColors.warning;
                                  if (!answered) {
                                    bg = AppColors.warningBg;
                                    fg = const Color(0xFF92400E);
                                  }
                                }
                                if (isCurrent) {
                                  border = AppColors.primaryDark;
                                }

                                return InkWell(
                                  onTap: () {
                                    Navigator.of(ctx).pop();
                                    _goToQuestion(item.index);
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    width: 44,
                                    height: 40,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: bg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: border,
                                        width: isCurrent || flagged ? 2 : 1,
                                      ),
                                    ),
                                    child: Text(
                                      '${item.question.questionNumber}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: fg,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 12),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.session.examName)),
        body: const Center(
          child: Text('Đề thi chưa có câu hỏi nào.'),
        ),
      );
    }

    final currentItem = _questions[_currentIndex];
    final currentQ = currentItem.question;
    final selectedOptId = _selectedAnswers[currentQ.questionId];
    final isFlagged = _flaggedQuestionIds.contains(currentQ.questionId);
    final progress = _questions.isNotEmpty
        ? _answeredCount / _questions.length
        : 0.0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldExit = await _confirmExit();
        if (shouldExit && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () async {
              final shouldExit = await _confirmExit();
              if (shouldExit && context.mounted) {
                Navigator.of(context).pop();
              }
            },
          ),
          titleSpacing: 0,
          title: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _timerBgColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _timerTextColor.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      size: 16,
                      color: _timerTextColor,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _formattedTimer,
                      style: TextStyle(
                        color: _timerTextColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Câu ${currentQ.questionNumber} / ${_questions.length}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                onPressed: _isSubmitting ? null : _confirmAndSubmit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Nộp bài',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(50),
            child: Column(
              children: [
                // Part switcher pills
                SizedBox(
                  height: 42,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    children: widget.session.parts.map((part) {
                      final partQuestions = _questions
                          .where((q) => q.partNumber == part.partNumber)
                          .toList();
                      final partAnswered = partQuestions
                          .where(
                            (q) =>
                                _selectedAnswers[q.question.questionId] != null,
                          )
                          .length;
                      final isCurrentPart =
                          currentItem.partNumber == part.partNumber;

                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: InkWell(
                          onTap: () {
                            if (partQuestions.isNotEmpty) {
                              _goToQuestion(partQuestions.first.index);
                            }
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isCurrentPart
                                  ? AppColors.primary
                                  : AppColors.background,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isCurrentPart
                                    ? AppColors.primary
                                    : AppColors.border,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Part ${part.partNumber}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: isCurrentPart
                                        ? Colors.white
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '$partAnswered/${partQuestions.length}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: isCurrentPart
                                        ? Colors.white70
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  backgroundColor: AppColors.border,
                  color: AppColors.primary,
                ),
              ],
            ),
          ),
        ),
        body: Column(
          children: [
            if (_remainingSeconds <= 300 && !_isLocked)
              Container(
                width: double.infinity,
                color: AppColors.dangerBg,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: const Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.danger,
                      size: 18,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Sắp hết giờ làm bài! Hệ thống sẽ tự động thu bài khi đồng hồ về 00:00.',
                        style: TextStyle(
                          color: AppColors.danger,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                children: [
                  // Reading Passage Card (Part 6 & Part 7)
                  if (currentItem.passages.isNotEmpty) ...[
                    _buildPassageCard(currentItem),
                    const SizedBox(height: 14),
                  ],

                  // Question Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Câu ${currentQ.questionNumber}',
                                  style: const TextStyle(
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                currentItem.partName,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const Spacer(),
                              if (selectedOptId != null && !_isLocked)
                                TextButton.icon(
                                  onPressed: () =>
                                      _clearSelection(currentQ.questionId),
                                  icon: const Icon(Icons.close, size: 16),
                                  label: const Text(
                                    'Hủy chọn',
                                    style: TextStyle(fontSize: 12.5),
                                  ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppColors.textSecondary,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                              IconButton(
                                onPressed: () =>
                                    _toggleFlag(currentQ.questionId),
                                tooltip: isFlagged
                                    ? 'Bỏ đánh dấu'
                                    : 'Đánh dấu xem lại',
                                icon: Icon(
                                  isFlagged
                                      ? Icons.bookmark_rounded
                                      : Icons.bookmark_border_rounded,
                                  color: isFlagged
                                      ? AppColors.warning
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _formatQuestionPrompt(currentItem),
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              height: 1.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 4 Options A, B, C, D
                          ...currentQ.options.map((opt) {
                            final isSelected = selectedOptId == opt.optionId;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: InkWell(
                                onTap: _isLocked || _isSubmitting
                                    ? null
                                    : () => _selectOrToggleOption(
                                          currentQ.questionId,
                                          opt.optionId,
                                        ),
                                borderRadius: BorderRadius.circular(14),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 140),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 13,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.primarySoft
                                        : AppColors.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.border,
                                      width: isSelected ? 2 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 28,
                                        height: 28,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? AppColors.primary
                                              : AppColors.background,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: isSelected
                                                ? AppColors.primary
                                                : AppColors.border,
                                          ),
                                        ),
                                        child: Text(
                                          opt.optionLabel,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: isSelected
                                                ? Colors.white
                                                : AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Padding(
                                          padding:
                                              const EdgeInsets.only(top: 3),
                                          child: Text(
                                            opt.optionContent,
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              height: 1.4,
                                              fontWeight: isSelected
                                                  ? FontWeight.w600
                                                  : FontWeight.normal,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (isSelected)
                                        const Padding(
                                          padding: EdgeInsets.only(left: 8),
                                          child: Icon(
                                            Icons.check_circle_rounded,
                                            color: AppColors.primary,
                                            size: 20,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),

                          const SizedBox(height: 4),
                          Text(
                            _isLocked
                                ? 'Đã hết giờ làm bài — không thể thay đổi đáp án.'
                                : 'Mẹo: Nhấn lại đáp án đang chọn để hủy lựa chọn.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _isLocked
                                  ? AppColors.danger
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _currentIndex > 0
                      ? () => _goToQuestion(_currentIndex - 1)
                      : null,
                  icon: const Icon(Icons.chevron_left, size: 20),
                  label: const Text('Trước'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: _openQuestionNavigator,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.grid_view_rounded,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$_answeredCount/${_questions.length} câu',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (_currentIndex < _questions.length - 1)
                  ElevatedButton.icon(
                    onPressed: () => _goToQuestion(_currentIndex + 1),
                    icon: const Text('Tiếp'),
                    label: const Icon(Icons.chevron_right, size: 20),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: _isSubmitting ? null : _confirmAndSubmit,
                    icon: const Icon(Icons.send_rounded, size: 16),
                    label: const Text('Nộp bài'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatQuestionPrompt(ExamQuestionItem item) {
    final content = item.question.questionContent.trim();
    if (content.isEmpty || content == '${item.question.questionNumber}') {
      return 'Chọn đáp án đúng nhất cho chỗ trống (${item.question.questionNumber}) trong đoạn văn trên:';
    }
    return content;
  }

  Widget _buildPassageCard(ExamQuestionItem item) {
    final passages = item.passages;
    final safeIdx = _selectedPassageTab.clamp(0, passages.length - 1);
    final activePassage = passages[safeIdx];

    return Card(
      color: const Color(0xFFFAFCFF),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _passageExpanded = !_passageExpanded),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.vertical(
                  top: const Radius.circular(15),
                  bottom: _passageExpanded
                      ? Radius.zero
                      : const Radius.circular(15),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.menu_book_rounded,
                    size: 18,
                    color: AppColors.primaryDark,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.groupTitle != null && item.groupTitle!.isNotEmpty
                              ? 'Bài đọc • Nhóm câu ${item.groupTitle}'
                              : 'Bài đọc ${item.partName}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        if (item.groupContent != null &&
                            item.groupContent!.trim().isNotEmpty)
                          Text(
                            item.groupContent!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Icon(
                    _passageExpanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AppColors.primaryDark,
                  ),
                ],
              ),
            ),
          ),
          if (_passageExpanded) ...[
            if (passages.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List.generate(passages.length, (i) {
                      final p = passages[i];
                      final selected = i == safeIdx;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(
                            p.passageTitle?.isNotEmpty == true
                                ? p.passageTitle!
                                : 'Đoạn văn ${i + 1}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          selected: selected,
                          onSelected: (_) =>
                              setState(() => _selectedPassageTab = i),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (activePassage.passageTitle != null &&
                      activePassage.passageTitle!.trim().isNotEmpty) ...[
                    Text(
                      activePassage.passageTitle!,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        activePassage.passageContent,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.55,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DialogStatRow extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _DialogStatRow({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary)),
        Text(
          value,
          style: TextStyle(fontWeight: FontWeight.bold, color: valueColor),
        ),
      ],
    );
  }
}

class _NavLegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _NavLegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
