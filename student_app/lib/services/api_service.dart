import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/toeic_models.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ToeicApiService {
  ToeicApiService._internal() {
    _baseUrl = _defaultBaseUrl();
  }

  static final ToeicApiService instance = ToeicApiService._internal();

  static String _defaultBaseUrl() {
    if (kIsWeb) {
      return 'http://127.0.0.1:8000';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  late String _baseUrl;
  bool _manualUrlOverride = false;
  String studentCode = '2386400048';
  String studentName = 'Ngô Thị Minh Thư';

  String get baseUrl => _baseUrl;

  void updateBaseUrl(String rawUrl) {
    final trimmed = rawUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isNotEmpty) {
      _baseUrl = trimmed.startsWith('http') ? trimmed : 'http://$trimmed';
      _manualUrlOverride = true;
    }
  }

  void updateStudentProfile({required String code, required String name}) {
    if (code.trim().isNotEmpty) {
      studentCode = code.trim();
    }
    if (name.trim().isNotEmpty) {
      studentName = name.trim();
    }
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final parsed = Uri.parse('$_baseUrl$path');
    if (query == null || query.isEmpty) return parsed;
    return parsed.replace(queryParameters: query);
  }

  Map<String, String> get _jsonHeaders => {
        'Content-Type': 'application/json; charset=utf-8',
        'Accept': 'application/json',
      };

  dynamic _decodeResponse(http.Response response) {
    final bodyText = utf8.decode(response.bodyBytes);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (bodyText.isEmpty) return null;
      return jsonDecode(bodyText);
    }

    String message = 'Lỗi máy chủ (HTTP ${response.statusCode})';
    try {
      final decoded = jsonDecode(bodyText);
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is String && detail.isNotEmpty) {
          message = detail;
        } else if (detail is Map<String, dynamic> &&
            detail['message'] != null) {
          message = detail['message'].toString();
        }
      }
    } catch (_) {
      // keep default message
    }
    throw ApiException(message, statusCode: response.statusCode);
  }

  Future<T> _safeCall<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException(
        'Kết nối tới máy chủ quá thời gian ($_baseUrl). Vui lòng kiểm tra FastAPI đang chạy.',
      );
    } catch (e) {
      throw ApiException(
        'Không thể kết nối tới backend ($_baseUrl). Hãy chắc chắn FastAPI đang chạy trên cổng 8000.\nChi tiết: $e',
      );
    }
  }

  Future<List<ExamSummary>> fetchAvailableExams() async {
    Future<List<ExamSummary>> attemptFetch() {
      return _safeCall(() async {
        final res = await http
            .get(_uri('/api/v1/exams/available'), headers: _jsonHeaders)
            .timeout(const Duration(seconds: 6));
        final data = _decodeResponse(res) as List<dynamic>;
        return data
            .map((e) => ExamSummary.fromJson(e as Map<String, dynamic>))
            .toList();
      });
    }

    try {
      return await attemptFetch();
    } on ApiException {
      if (!_manualUrlOverride &&
          !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android) {
        final fallback = _baseUrl.contains('10.0.2.2')
            ? 'http://127.0.0.1:8000'
            : 'http://10.0.2.2:8000';
        final previous = _baseUrl;
        _baseUrl = fallback;
        try {
          return await attemptFetch();
        } catch (_) {
          _baseUrl = previous;
          rethrow;
        }
      }
      rethrow;
    }
  }

  Future<StartAttemptSession> startAttempt({required int examId}) {
    return _safeCall(() async {
      final res = await http
          .post(
            _uri('/api/v1/attempts/start'),
            headers: _jsonHeaders,
            body: jsonEncode({
              'exam_id': examId,
              'student_code': studentCode,
              'full_name': studentName,
            }),
          )
          .timeout(const Duration(seconds: 20));
      final data = _decodeResponse(res) as Map<String, dynamic>;
      return StartAttemptSession.fromJson(data);
    });
  }

  Future<void> saveAnswer({
    required int attemptId,
    required int questionId,
    int? selectedOptionId,
  }) async {
    try {
      await http
          .put(
            _uri('/api/v1/attempts/$attemptId/answers'),
            headers: _jsonHeaders,
            body: jsonEncode({
              'question_id': questionId,
              'selected_option_id': selectedOptionId,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // Non-blocking background sync; final answers are always submitted together.
    }
  }

  Future<AttemptResult> submitAttempt({
    required int attemptId,
    required Map<int, int?> answers,
    bool autoSubmitted = false,
  }) {
    return _safeCall(() async {
      final answerList = answers.entries
          .map(
            (e) => {
              'question_id': e.key,
              'selected_option_id': e.value,
            },
          )
          .toList();
      final res = await http
          .post(
            _uri('/api/v1/attempts/$attemptId/submit'),
            headers: _jsonHeaders,
            body: jsonEncode({
              'answers': answerList,
              'auto_submitted': autoSubmitted,
            }),
          )
          .timeout(const Duration(seconds: 25));
      final data = _decodeResponse(res) as Map<String, dynamic>;
      return AttemptResult.fromJson(data);
    });
  }

  Future<List<AttemptSummary>> fetchAttempts({bool onlyCurrentStudent = false}) {
    return _safeCall(() async {
      final query = <String, String>{'limit': '30'};
      if (onlyCurrentStudent && studentCode.isNotEmpty) {
        query['student_code'] = studentCode;
      }
      final res = await http
          .get(_uri('/api/v1/attempts/', query), headers: _jsonHeaders)
          .timeout(const Duration(seconds: 15));
      final data = _decodeResponse(res) as List<dynamic>;
      return data
          .map((e) => AttemptSummary.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  Future<AttemptResult> fetchAttemptResult(int attemptId) {
    return _safeCall(() async {
      final res = await http
          .get(_uri('/api/v1/attempts/$attemptId'), headers: _jsonHeaders)
          .timeout(const Duration(seconds: 15));
      final data = _decodeResponse(res) as Map<String, dynamic>;
      return AttemptResult.fromJson(data);
    });
  }
}
