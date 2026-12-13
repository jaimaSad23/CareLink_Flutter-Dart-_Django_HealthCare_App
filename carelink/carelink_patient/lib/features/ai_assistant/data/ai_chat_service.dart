import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/network/api_config.dart';
import '../../../core/network/session_http.dart';
import '../../../core/network/auth_session.dart';
import '../domain/chat_message.dart';

class AIChatException implements Exception {
  const AIChatException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract final class AIChatService {
  static Uri _uri(String suffix, [Map<String, String>? params]) =>
      Uri.parse('${ApiConfig.baseUrl}/api/ai-chat/$suffix')
          .replace(queryParameters: params);

  static Map<String, dynamic> _decode(http.Response response) {
    Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw AIChatException(
        'CareLink returned an unexpected response. Please try again.',
      );
    }
    if (response.statusCode != 200 || data is! Map<String, dynamic>) {
      final detail = data is Map ? data['detail'] ?? data['error'] : null;
      throw AIChatException(
        detail?.toString() ??
            'CareLink could not complete your request. Please try again.',
      );
    }
    return data;
  }

  static Map<String, dynamic> _actions(Object? raw) =>
      raw is Map ? Map<String, dynamic>.from(raw) : {};

  static List<MedicineItem>? _medicines(Object? raw) => raw is List
      ? raw
            .map(
              (m) => MedicineItem.fromJson(Map<String, dynamic>.from(m as Map)),
            )
            .toList()
      : null;

  static Future<List<ChatSessionSummary>> fetchSessions() async {
    final response = await SessionHttp.shared
        .get(_uri('sessions/'))
        .timeout(const Duration(seconds: 20));
    final data = _decode(response);
    return (data['sessions'] as List)
        .map(
          (s) =>
              ChatSessionSummary.fromJson(Map<String, dynamic>.from(s as Map)),
        )
        .toList()
      ..sort((a, b) {
        final recent = b.updatedAt.compareTo(a.updatedAt);
        if (recent != 0) return recent;
        final created = b.createdAt.compareTo(a.createdAt);
        return created != 0 ? created : b.id.compareTo(a.id);
      });
  }

  static Future<List<ChatMessage>> fetchHistory(String sessionId) async {
    final response = await SessionHttp.shared
        .get(_uri('history/', {'session_id': sessionId}))
        .timeout(const Duration(seconds: 20));
    final data = _decode(response);
    return (data['messages'] as List).map((raw) {
      final m = Map<String, dynamic>.from(raw as Map);
      return ChatMessage(
        id: m['id'].toString(),
        sender: m['role'] == 'user'
            ? MessageSender.user
            : MessageSender.assistant,
        text: m['text']?.toString() ?? '',
        timestamp:
            DateTime.tryParse(m['created_at']?.toString() ?? '') ??
            DateTime.now(),
        hasAttachment: m['has_attachment'] == true,
        medicines: _medicines(m['medicines']),
        actions: _actions(m['actions']),
        doctorRecommendation: m['doctor_recommendation']?.toString(),
        sessionId: sessionId,
      );
    }).toList();
  }

  static Future<void> deleteSession(String sessionId) async {
    _decode(
      await SessionHttp.shared
          .delete(_uri('sessions/', {'session_id': sessionId}))
          .timeout(const Duration(seconds: 20)),
    );
  }

  static Future<ChatMessage> sendMessage({
    required String query,
    File? attachment,
    String? sessionId,
  }) async {
    final epoch = AuthSession.generation;
    final request = http.MultipartRequest('POST', _uri(''));
    request.headers['Accept'] = 'application/json';
    request.fields['query'] = query;
    if (sessionId != null) request.fields['session_id'] = sessionId;
    if (attachment != null) {
      if (await attachment.length() > 8 * 1024 * 1024) {
        throw const AIChatException('Choose an image smaller than 8 MB.');
      }
      request.files.add(
        await http.MultipartFile.fromPath('file', attachment.path),
      );
    }
    // The backend, not the phone, determines the patient ID.
    AuthSession.check(epoch);
    final response = await SessionHttp.shared
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 90));
    final data = _decode(response);
    if (data['actions_version'] != 2) {
      throw const AIChatException(
        'An application update is required to use interactive chat features.',
      );
    }
    return ChatMessage(
      id: data['message_id'].toString(),
      sender: MessageSender.assistant,
      text: data['reply'] as String,
      timestamp:
          DateTime.tryParse(data['created_at']?.toString() ?? '') ??
          DateTime.now(),
      medicines: _medicines(data['medicines']),
      actions: _actions(data['actions']),
      doctorRecommendation: data['doctor_recommendation']?.toString(),
      sessionId: data['session_id'] as String,
    );
  }
}
