import 'package:meta/meta.dart';

/// Captures the answer produced for a question during a session.
@immutable
class ResponseRecord {
  ResponseRecord({
    required this.questionId,
    required this.response,
    required this.recordedAt,
    this.duration,
    Map<String, Object?> additionalData = const <String, Object?>{},
  }) : additionalData = Map<String, Object?>.unmodifiable(additionalData);

  final String questionId;
  final String response;
  final Duration? duration;
  final DateTime recordedAt;
  final Map<String, Object?> additionalData;

  Map<String, Object?> toJson() => <String, Object?>{
        'questionId': questionId,
        'response': response,
        'durationMs': duration?.inMilliseconds,
        'recordedAt': recordedAt.toIso8601String(),
        'additionalData': additionalData,
      };

  factory ResponseRecord.fromJson(Map<String, Object?> json) {
    final durationMs = json['durationMs'] as int?;
    final rawAdditional = json['additionalData'];

    return ResponseRecord(
      questionId: json['questionId']! as String,
      response: json['response']! as String,
      duration: durationMs != null ? Duration(milliseconds: durationMs) : null,
      recordedAt: DateTime.parse(json['recordedAt']! as String),
      additionalData: rawAdditional is Map
          ? rawAdditional.map(
              (key, value) => MapEntry(key.toString(), value as Object?),
            )
          : const <String, Object?>{},
    );
  }
}
