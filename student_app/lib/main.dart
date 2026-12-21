import 'package:material_ui/material_ui.dart';

import 'screens/exam_list_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const ToeicApp());
}

class ToeicApp extends StatelessWidget {
  const ToeicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'TOEIC Reading',
      theme: AppTheme.lightTheme,
      home: const ExamListScreen(),
    );
  }
}
