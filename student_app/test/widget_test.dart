import 'package:flutter_test/flutter_test.dart';

import 'package:student_app/main.dart';
import 'package:student_app/models/toeic_models.dart';

void main() {
  testWidgets('ToeicApp renders exam list header', (WidgetTester tester) async {
    await tester.pumpWidget(const ToeicApp());
    expect(find.text('TOEIC READING'), findsOneWidget);
    expect(find.text('Đề thi hiện có'), findsOneWidget);
  });

  test('StartAttemptSession flattens Part 5, 6, 7 questions in order', () {
    final session = StartAttemptSession.fromJson({
      'AttemptID': 1,
      'ExamID': 9,
      'ExamCode': '2386400048_TOEIC',
      'ExamName': 'TOEIC Reading - Test 2',
      'DurationMinutes': 75,
      'TotalQuestions': 2,
      'StudentID': 1,
      'StudentCode': '2386400048',
      'StudentName': 'Ngô Thị Minh Thư',
      'Status': 'InProgress',
      'parts': [
        {
          'PartID': 1,
          'ExamID': 9,
          'PartNumber': 5,
          'PartName': 'Part 5',
          'DisplayOrder': 1,
          'groups': [],
          'questions': [
            {
              'QuestionID': 101,
              'PartID': 1,
              'QuestionNumber': 101,
              'QuestionContent': 'Test Q101',
              'DisplayOrder': 1,
              'options': [
                {
                  'OptionID': 1,
                  'OptionLabel': 'A',
                  'OptionContent': 'she',
                  'DisplayOrder': 1,
                },
              ],
            },
          ],
        },
        {
          'PartID': 2,
          'ExamID': 9,
          'PartNumber': 6,
          'PartName': 'Part 6',
          'DisplayOrder': 2,
          'questions': [],
          'groups': [
            {
              'GroupID': 10,
              'PartID': 2,
              'GroupTitle': '131-134',
              'DisplayOrder': 1,
              'passages': [
                {
                  'PassageID': 20,
                  'GroupID': 10,
                  'PassageContent': 'Sample passage',
                  'DisplayOrder': 1,
                  'images': [],
                },
              ],
              'questions': [
                {
                  'QuestionID': 131,
                  'PartID': 2,
                  'GroupID': 10,
                  'PassageID': 20,
                  'QuestionNumber': 131,
                  'QuestionContent': 'Blank 131',
                  'DisplayOrder': 1,
                  'options': [],
                },
              ],
            },
          ],
        },
      ],
    });

    final flattened = session.flattenQuestions();
    expect(flattened.length, 2);
    expect(flattened[0].partNumber, 5);
    expect(flattened[0].question.questionNumber, 101);
    expect(flattened[1].partNumber, 6);
    expect(flattened[1].passages.length, 1);
    expect(flattened[1].question.questionNumber, 131);
  });
}
