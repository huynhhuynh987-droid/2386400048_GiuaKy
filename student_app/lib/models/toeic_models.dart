class ExamSummary {
  final int examId;
  final String examCode;
  final String examName;
  final String? description;
  final int durationMinutes;
  final int totalQuestions;
  final String status;
  final DateTime? createdAt;
  final DateTime? publishedAt;

  const ExamSummary({
    required this.examId,
    required this.examCode,
    required this.examName,
    this.description,
    required this.durationMinutes,
    required this.totalQuestions,
    required this.status,
    this.createdAt,
    this.publishedAt,
  });

  factory ExamSummary.fromJson(Map<String, dynamic> json) {
    return ExamSummary(
      examId: (json['ExamID'] as num).toInt(),
      examCode: json['ExamCode']?.toString() ?? '',
      examName: json['ExamName']?.toString() ?? '',
      description: json['Description']?.toString(),
      durationMinutes: (json['DurationMinutes'] as num?)?.toInt() ?? 75,
      totalQuestions: (json['TotalQuestions'] as num?)?.toInt() ?? 0,
      status: json['Status']?.toString() ?? 'Draft',
      createdAt: json['CreatedAt'] != null
          ? DateTime.tryParse(json['CreatedAt'].toString())
          : null,
      publishedAt: json['PublishedAt'] != null
          ? DateTime.tryParse(json['PublishedAt'].toString())
          : null,
    );
  }
}

class StudentOption {
  final int optionId;
  final String optionLabel;
  final String optionContent;
  final int displayOrder;

  const StudentOption({
    required this.optionId,
    required this.optionLabel,
    required this.optionContent,
    required this.displayOrder,
  });

  factory StudentOption.fromJson(Map<String, dynamic> json) {
    return StudentOption(
      optionId: (json['OptionID'] as num).toInt(),
      optionLabel: json['OptionLabel']?.toString() ?? '',
      optionContent: json['OptionContent']?.toString() ?? '',
      displayOrder: (json['DisplayOrder'] as num?)?.toInt() ?? 0,
    );
  }
}

class StudentQuestion {
  final int questionId;
  final int partId;
  final int? groupId;
  final int? passageId;
  final int questionNumber;
  final String questionContent;
  final int displayOrder;
  final bool shuffleOptions;
  final List<StudentOption> options;

  const StudentQuestion({
    required this.questionId,
    required this.partId,
    this.groupId,
    this.passageId,
    required this.questionNumber,
    required this.questionContent,
    required this.displayOrder,
    required this.shuffleOptions,
    required this.options,
  });

  factory StudentQuestion.fromJson(Map<String, dynamic> json) {
    final rawOptions = (json['options'] as List<dynamic>? ?? []);
    return StudentQuestion(
      questionId: (json['QuestionID'] as num).toInt(),
      partId: (json['PartID'] as num).toInt(),
      groupId: (json['GroupID'] as num?)?.toInt(),
      passageId: (json['PassageID'] as num?)?.toInt(),
      questionNumber: (json['QuestionNumber'] as num).toInt(),
      questionContent: json['QuestionContent']?.toString() ?? '',
      displayOrder: (json['DisplayOrder'] as num?)?.toInt() ?? 0,
      shuffleOptions: json['ShuffleOptions'] == true,
      options: rawOptions
          .map((e) => StudentOption.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class PassageImage {
  final int imageId;
  final String imageUrl;
  final String? imageDescription;
  final int displayOrder;

  const PassageImage({
    required this.imageId,
    required this.imageUrl,
    this.imageDescription,
    required this.displayOrder,
  });

  factory PassageImage.fromJson(Map<String, dynamic> json) {
    return PassageImage(
      imageId: (json['ImageID'] as num).toInt(),
      imageUrl: json['ImageUrl']?.toString() ?? '',
      imageDescription: json['ImageDescription']?.toString(),
      displayOrder: (json['DisplayOrder'] as num?)?.toInt() ?? 0,
    );
  }
}

class Passage {
  final int passageId;
  final int groupId;
  final String? passageTitle;
  final String passageContent;
  final int displayOrder;
  final List<PassageImage> images;

  const Passage({
    required this.passageId,
    required this.groupId,
    this.passageTitle,
    required this.passageContent,
    required this.displayOrder,
    required this.images,
  });

  factory Passage.fromJson(Map<String, dynamic> json) {
    final rawImages = (json['images'] as List<dynamic>? ?? []);
    return Passage(
      passageId: (json['PassageID'] as num).toInt(),
      groupId: (json['GroupID'] as num).toInt(),
      passageTitle: json['PassageTitle']?.toString(),
      passageContent: json['PassageContent']?.toString() ?? '',
      displayOrder: (json['DisplayOrder'] as num?)?.toInt() ?? 0,
      images: rawImages
          .map((e) => PassageImage.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class StudentReadingGroup {
  final int groupId;
  final int partId;
  final String? groupTitle;
  final String? groupContent;
  final int displayOrder;
  final List<Passage> passages;
  final List<StudentQuestion> questions;

  const StudentReadingGroup({
    required this.groupId,
    required this.partId,
    this.groupTitle,
    this.groupContent,
    required this.displayOrder,
    required this.passages,
    required this.questions,
  });

  factory StudentReadingGroup.fromJson(Map<String, dynamic> json) {
    return StudentReadingGroup(
      groupId: (json['GroupID'] as num).toInt(),
      partId: (json['PartID'] as num).toInt(),
      groupTitle: json['GroupTitle']?.toString(),
      groupContent: json['GroupContent']?.toString(),
      displayOrder: (json['DisplayOrder'] as num?)?.toInt() ?? 0,
      passages: (json['passages'] as List<dynamic>? ?? [])
          .map((e) => Passage.fromJson(e as Map<String, dynamic>))
          .toList(),
      questions: (json['questions'] as List<dynamic>? ?? [])
          .map((e) => StudentQuestion.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class StudentExamPart {
  final int partId;
  final int examId;
  final int partNumber;
  final String partName;
  final String? instructions;
  final int displayOrder;
  final List<StudentReadingGroup> groups;
  final List<StudentQuestion> questions;

  const StudentExamPart({
    required this.partId,
    required this.examId,
    required this.partNumber,
    required this.partName,
    this.instructions,
    required this.displayOrder,
    required this.groups,
    required this.questions,
  });

  factory StudentExamPart.fromJson(Map<String, dynamic> json) {
    return StudentExamPart(
      partId: (json['PartID'] as num).toInt(),
      examId: (json['ExamID'] as num).toInt(),
      partNumber: (json['PartNumber'] as num).toInt(),
      partName: json['PartName']?.toString() ?? '',
      instructions: json['Instructions']?.toString(),
      displayOrder: (json['DisplayOrder'] as num?)?.toInt() ?? 0,
      groups: (json['groups'] as List<dynamic>? ?? [])
          .map((e) => StudentReadingGroup.fromJson(e as Map<String, dynamic>))
          .toList(),
      questions: (json['questions'] as List<dynamic>? ?? [])
          .map((e) => StudentQuestion.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Flattened item for smooth question-by-question navigation across Parts 5, 6, 7.
class ExamQuestionItem {
  final int index;
  final int partNumber;
  final String partName;
  final String? partInstructions;
  final int? groupId;
  final String? groupTitle;
  final String? groupContent;
  final List<Passage> passages;
  final StudentQuestion question;

  const ExamQuestionItem({
    required this.index,
    required this.partNumber,
    required this.partName,
    this.partInstructions,
    this.groupId,
    this.groupTitle,
    this.groupContent,
    required this.passages,
    required this.question,
  });
}

class StartAttemptSession {
  final int attemptId;
  final int examId;
  final String examCode;
  final String examName;
  final int durationMinutes;
  final int totalQuestions;
  final int studentId;
  final String studentCode;
  final String studentName;
  final DateTime? startTime;
  final String status;
  final List<StudentExamPart> parts;

  const StartAttemptSession({
    required this.attemptId,
    required this.examId,
    required this.examCode,
    required this.examName,
    required this.durationMinutes,
    required this.totalQuestions,
    required this.studentId,
    required this.studentCode,
    required this.studentName,
    this.startTime,
    required this.status,
    required this.parts,
  });

  factory StartAttemptSession.fromJson(Map<String, dynamic> json) {
    return StartAttemptSession(
      attemptId: (json['AttemptID'] as num).toInt(),
      examId: (json['ExamID'] as num).toInt(),
      examCode: json['ExamCode']?.toString() ?? '',
      examName: json['ExamName']?.toString() ?? '',
      durationMinutes: (json['DurationMinutes'] as num?)?.toInt() ?? 75,
      totalQuestions: (json['TotalQuestions'] as num?)?.toInt() ?? 0,
      studentId: (json['StudentID'] as num).toInt(),
      studentCode: json['StudentCode']?.toString() ?? '',
      studentName: json['StudentName']?.toString() ?? '',
      startTime: json['StartTime'] != null
          ? DateTime.tryParse(json['StartTime'].toString())
          : null,
      status: json['Status']?.toString() ?? 'InProgress',
      parts: (json['parts'] as List<dynamic>? ?? [])
          .map((e) => StudentExamPart.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  List<ExamQuestionItem> flattenQuestions() {
    final items = <ExamQuestionItem>[];
    var idx = 0;
    for (final part in parts) {
      for (final q in part.questions) {
        items.add(
          ExamQuestionItem(
            index: idx++,
            partNumber: part.partNumber,
            partName: part.partName,
            partInstructions: part.instructions,
            passages: const [],
            question: q,
          ),
        );
      }
      for (final group in part.groups) {
        for (final q in group.questions) {
          items.add(
            ExamQuestionItem(
              index: idx++,
              partNumber: part.partNumber,
              partName: part.partName,
              partInstructions: part.instructions,
              groupId: group.groupId,
              groupTitle: group.groupTitle,
              groupContent: group.groupContent,
              passages: group.passages,
              question: q,
            ),
          );
        }
      }
    }
    return items;
  }
}

class PartScoreSummary {
  final int partNumber;
  final String partName;
  final int total;
  final int correct;
  final int incorrect;
  final int unanswered;

  const PartScoreSummary({
    required this.partNumber,
    required this.partName,
    required this.total,
    required this.correct,
    required this.incorrect,
    required this.unanswered,
  });

  factory PartScoreSummary.fromJson(Map<String, dynamic> json) {
    return PartScoreSummary(
      partNumber: (json['part_number'] as num).toInt(),
      partName: json['part_name']?.toString() ?? '',
      total: (json['total'] as num?)?.toInt() ?? 0,
      correct: (json['correct'] as num?)?.toInt() ?? 0,
      incorrect: (json['incorrect'] as num?)?.toInt() ?? 0,
      unanswered: (json['unanswered'] as num?)?.toInt() ?? 0,
    );
  }
}

class AnswerOptionDetail {
  final int optionId;
  final String optionLabel;
  final String optionContent;
  final bool isCorrect;
  final int displayOrder;

  const AnswerOptionDetail({
    required this.optionId,
    required this.optionLabel,
    required this.optionContent,
    required this.isCorrect,
    required this.displayOrder,
  });

  factory AnswerOptionDetail.fromJson(Map<String, dynamic> json) {
    return AnswerOptionDetail(
      optionId: (json['OptionID'] as num).toInt(),
      optionLabel: json['OptionLabel']?.toString() ?? '',
      optionContent: json['OptionContent']?.toString() ?? '',
      isCorrect: json['IsCorrect'] == true,
      displayOrder: (json['DisplayOrder'] as num?)?.toInt() ?? 0,
    );
  }
}

class QuestionReviewItem {
  final int questionId;
  final int partNumber;
  final int questionNumber;
  final String questionContent;
  final int? selectedOptionId;
  final String? selectedOptionLabel;
  final int? correctOptionId;
  final String? correctOptionLabel;
  final bool? isCorrect;
  final String status; // correct, incorrect, unanswered
  final String? hint;
  final List<AnswerOptionDetail> options;

  const QuestionReviewItem({
    required this.questionId,
    required this.partNumber,
    required this.questionNumber,
    required this.questionContent,
    this.selectedOptionId,
    this.selectedOptionLabel,
    this.correctOptionId,
    this.correctOptionLabel,
    this.isCorrect,
    required this.status,
    this.hint,
    required this.options,
  });

  factory QuestionReviewItem.fromJson(Map<String, dynamic> json) {
    return QuestionReviewItem(
      questionId: (json['question_id'] as num).toInt(),
      partNumber: (json['part_number'] as num).toInt(),
      questionNumber: (json['question_number'] as num).toInt(),
      questionContent: json['question_content']?.toString() ?? '',
      selectedOptionId: (json['selected_option_id'] as num?)?.toInt(),
      selectedOptionLabel: json['selected_option_label']?.toString(),
      correctOptionId: (json['correct_option_id'] as num?)?.toInt(),
      correctOptionLabel: json['correct_option_label']?.toString(),
      isCorrect: json['is_correct'] as bool?,
      status: json['status']?.toString() ?? 'unanswered',
      hint: json['hint']?.toString(),
      options: (json['options'] as List<dynamic>? ?? [])
          .map((e) => AnswerOptionDetail.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class AttemptSummary {
  final int attemptId;
  final int examId;
  final String examCode;
  final String examName;
  final int studentId;
  final String studentCode;
  final String studentName;
  final DateTime? startTime;
  final DateTime? submitTime;
  final int? durationSeconds;
  final int totalQuestions;
  final int totalCorrect;
  final int totalIncorrect;
  final int totalUnanswered;
  final double? score;
  final int toeicScaledScore;
  final String status;

  const AttemptSummary({
    required this.attemptId,
    required this.examId,
    required this.examCode,
    required this.examName,
    required this.studentId,
    required this.studentCode,
    required this.studentName,
    this.startTime,
    this.submitTime,
    this.durationSeconds,
    required this.totalQuestions,
    required this.totalCorrect,
    required this.totalIncorrect,
    required this.totalUnanswered,
    this.score,
    required this.toeicScaledScore,
    required this.status,
  });

  factory AttemptSummary.fromJson(Map<String, dynamic> json) {
    return AttemptSummary(
      attemptId: (json['AttemptID'] as num).toInt(),
      examId: (json['ExamID'] as num).toInt(),
      examCode: json['ExamCode']?.toString() ?? '',
      examName: json['ExamName']?.toString() ?? '',
      studentId: (json['StudentID'] as num).toInt(),
      studentCode: json['StudentCode']?.toString() ?? '',
      studentName: json['StudentName']?.toString() ?? '',
      startTime: json['StartTime'] != null
          ? DateTime.tryParse(json['StartTime'].toString())
          : null,
      submitTime: json['SubmitTime'] != null
          ? DateTime.tryParse(json['SubmitTime'].toString())
          : null,
      durationSeconds: (json['DurationSeconds'] as num?)?.toInt(),
      totalQuestions: (json['TotalQuestions'] as num?)?.toInt() ?? 0,
      totalCorrect: (json['TotalCorrect'] as num?)?.toInt() ?? 0,
      totalIncorrect: (json['TotalIncorrect'] as num?)?.toInt() ?? 0,
      totalUnanswered: (json['TotalUnanswered'] as num?)?.toInt() ?? 0,
      score: (json['Score'] as num?)?.toDouble(),
      toeicScaledScore: (json['ToeicScaledScore'] as num?)?.toInt() ?? 5,
      status: json['Status']?.toString() ?? 'Submitted',
    );
  }
}

class AttemptResult extends AttemptSummary {
  final List<PartScoreSummary> partBreakdown;
  final List<QuestionReviewItem> reviews;

  const AttemptResult({
    required super.attemptId,
    required super.examId,
    required super.examCode,
    required super.examName,
    required super.studentId,
    required super.studentCode,
    required super.studentName,
    super.startTime,
    super.submitTime,
    super.durationSeconds,
    required super.totalQuestions,
    required super.totalCorrect,
    required super.totalIncorrect,
    required super.totalUnanswered,
    super.score,
    required super.toeicScaledScore,
    required super.status,
    required this.partBreakdown,
    required this.reviews,
  });

  factory AttemptResult.fromJson(Map<String, dynamic> json) {
    final summary = AttemptSummary.fromJson(json);
    return AttemptResult(
      attemptId: summary.attemptId,
      examId: summary.examId,
      examCode: summary.examCode,
      examName: summary.examName,
      studentId: summary.studentId,
      studentCode: summary.studentCode,
      studentName: summary.studentName,
      startTime: summary.startTime,
      submitTime: summary.submitTime,
      durationSeconds: summary.durationSeconds,
      totalQuestions: summary.totalQuestions,
      totalCorrect: summary.totalCorrect,
      totalIncorrect: summary.totalIncorrect,
      totalUnanswered: summary.totalUnanswered,
      score: summary.score,
      toeicScaledScore: summary.toeicScaledScore,
      status: summary.status,
      partBreakdown: (json['part_breakdown'] as List<dynamic>? ?? [])
          .map((e) => PartScoreSummary.fromJson(e as Map<String, dynamic>))
          .toList(),
      reviews: (json['reviews'] as List<dynamic>? ?? [])
          .map((e) => QuestionReviewItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
