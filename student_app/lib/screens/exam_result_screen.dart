import 'package:material_ui/material_ui.dart';

import '../models/toeic_models.dart';
import '../theme/app_theme.dart';

class ExamResultScreen extends StatefulWidget {
  final AttemptResult result;
  final VoidCallback? onRetake;

  const ExamResultScreen({
    super.key,
    required this.result,
    this.onRetake,
  });

  @override
  State<ExamResultScreen> createState() => _ExamResultScreenState();
}

class _ExamResultScreenState extends State<ExamResultScreen> {
  String _filter = 'all'; // all, correct, incorrect, unanswered

  String _formatDuration(int? seconds) {
    if (seconds == null || seconds < 0) return '--';
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '${mins}p ${secs.toString().padLeft(2, '0')}s';
  }

  List<QuestionReviewItem> get _filteredReviews {
    if (_filter == 'all') return widget.result.reviews;
    return widget.result.reviews.where((r) => r.status == _filter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final res = widget.result;
    final accuracy = res.score ??
        (res.totalQuestions > 0
            ? (res.totalCorrect / res.totalQuestions) * 100
            : 0.0);
    final isExpired = res.status == 'Expired';

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Kết quả bài thi',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Về danh sách đề thi',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // Hero Score Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primaryDark, AppColors.primary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: isExpired
                        ? Colors.red.shade400.withValues(alpha: 0.9)
                        : Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isExpired
                            ? Icons.timer_off_outlined
                            : Icons.check_circle_outline,
                        size: 16,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isExpired
                            ? 'Tự động thu bài khi hết giờ'
                            : 'Đã nộp bài & chấm điểm tự động',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  res.examName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${res.studentName} • ${res.studentCode}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${res.toeicScaledScore}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 48,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                    const Text(
                      ' / 495',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Điểm TOEIC Reading ước tính',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _HeroMeta(
                        label: 'Tỷ lệ đúng',
                        value: '${accuracy.toStringAsFixed(1)}%',
                      ),
                      Container(
                        width: 1,
                        height: 28,
                        color: Colors.white24,
                      ),
                      _HeroMeta(
                        label: 'Thời gian làm',
                        value: _formatDuration(res.durationSeconds),
                      ),
                      Container(
                        width: 1,
                        height: 28,
                        color: Colors.white24,
                      ),
                      _HeroMeta(
                        label: 'Tổng số câu',
                        value: '${res.totalQuestions}',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 3 Stat Cards: Correct, Incorrect, Unanswered
          Row(
            children: [
              Expanded(
                child: _ResultStatCard(
                  icon: Icons.check_circle_rounded,
                  label: 'Câu đúng',
                  count: res.totalCorrect,
                  color: AppColors.success,
                  bgColor: AppColors.successBg,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ResultStatCard(
                  icon: Icons.cancel_rounded,
                  label: 'Câu sai',
                  count: res.totalIncorrect,
                  color: AppColors.danger,
                  bgColor: AppColors.dangerBg,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ResultStatCard(
                  icon: Icons.remove_circle_outline_rounded,
                  label: 'Bỏ qua',
                  count: res.totalUnanswered,
                  color: AppColors.warning,
                  bgColor: AppColors.warningBg,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Part Breakdown Card
          if (res.partBreakdown.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.bar_chart_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Chi tiết theo từng phần',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ...res.partBreakdown.map((part) {
                      final ratio =
                          part.total > 0 ? part.correct / part.total : 0.0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  part.partName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  '${part.correct}/${part.total} đúng • ${part.incorrect} sai • ${part.unanswered} bỏ qua',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 8,
                                backgroundColor: AppColors.border,
                                color: ratio >= 0.7
                                    ? AppColors.success
                                    : ratio >= 0.4
                                        ? AppColors.primary
                                        : AppColors.danger,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 16),

          // Action buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.home_outlined, size: 18),
                  label: const Text('Về danh sách đề'),
                ),
              ),
              if (widget.onRetake != null) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: widget.onRetake,
                    icon: const Icon(Icons.replay_rounded, size: 18),
                    label: const Text('Làm lại đề này'),
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 24),

          // Question Review Section Header + Filters
          const Text(
            'Xem lại đáp án & giải thích',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterChipItem(
                  label: 'Tất cả (${res.reviews.length})',
                  selected: _filter == 'all',
                  onTap: () => setState(() => _filter = 'all'),
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: 'Đúng (${res.totalCorrect})',
                  selected: _filter == 'correct',
                  activeColor: AppColors.success,
                  onTap: () => setState(() => _filter = 'correct'),
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: 'Sai (${res.totalIncorrect})',
                  selected: _filter == 'incorrect',
                  activeColor: AppColors.danger,
                  onTap: () => setState(() => _filter = 'incorrect'),
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: 'Bỏ qua (${res.totalUnanswered})',
                  selected: _filter == 'unanswered',
                  activeColor: AppColors.warning,
                  onTap: () => setState(() => _filter = 'unanswered'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_filteredReviews.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'Không có câu hỏi nào trong mục này.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ),
              ),
            )
          else
            ..._filteredReviews.map((item) => _QuestionReviewCard(item: item)),
        ],
      ),
    );
  }
}

class _HeroMeta extends StatelessWidget {
  final String label;
  final String value;

  const _HeroMeta({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

class _ResultStatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final Color color;
  final Color bgColor;

  const _ResultStatCard({
    required this.icon,
    required this.label,
    required this.count,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: bgColor,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 8),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  const _FilterChipItem({
    required this.label,
    required this.selected,
    this.activeColor = AppColors.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: activeColor.withValues(alpha: 0.15),
      labelStyle: TextStyle(
        color: selected ? activeColor : AppColors.textSecondary,
        fontWeight: selected ? FontWeight.bold : FontWeight.w500,
        fontSize: 13,
      ),
      side: BorderSide(
        color: selected ? activeColor : AppColors.border,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
    );
  }
}

class _QuestionReviewCard extends StatelessWidget {
  final QuestionReviewItem item;

  const _QuestionReviewCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final Color statusColor;
    final Color statusBg;
    final String statusText;

    switch (item.status) {
      case 'correct':
        statusColor = AppColors.success;
        statusBg = AppColors.successBg;
        statusText = 'Đúng';
        break;
      case 'incorrect':
        statusColor = AppColors.danger;
        statusBg = AppColors.dangerBg;
        statusText = 'Sai';
        break;
      default:
        statusColor = AppColors.warning;
        statusBg = AppColors.warningBg;
        statusText = 'Bỏ qua';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Part ${item.partNumber} • Câu ${item.questionNumber}',
                    style: const TextStyle(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              item.questionContent,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                height: 1.45,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            ...item.options.map((opt) {
              final isSelected = opt.optionId == item.selectedOptionId;
              final isCorrect = opt.isCorrect;

              Color bg = Colors.transparent;
              Color border = AppColors.border;
              Color badgeBg = AppColors.background;
              Color badgeText = AppColors.textSecondary;
              IconData? trailingIcon;
              Color? trailingColor;

              if (isCorrect) {
                bg = AppColors.successBg.withValues(alpha: 0.55);
                border = AppColors.success;
                badgeBg = AppColors.success;
                badgeText = Colors.white;
                trailingIcon = Icons.check_circle_rounded;
                trailingColor = AppColors.success;
              } else if (isSelected && !isCorrect) {
                bg = AppColors.dangerBg.withValues(alpha: 0.65);
                border = AppColors.danger;
                badgeBg = AppColors.danger;
                badgeText = Colors.white;
                trailingIcon = Icons.cancel_rounded;
                trailingColor = AppColors.danger;
              }

              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: badgeBg,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        opt.optionLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: badgeText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          opt.optionContent,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    if (trailingIcon != null)
                      Icon(trailingIcon, color: trailingColor, size: 18),
                  ],
                ),
              );
            }),
            if (item.hint != null && item.hint!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.warningBg.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.lightbulb_outline_rounded,
                      size: 16,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Gợi ý: ${item.hint}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF92400E),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
