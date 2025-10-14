import '../entities/response_record.dart';

/// Defines how questionnaire answers are persisted locally.
abstract class ResponseRepository {
  Future<void> init();
  Future<void> saveResponse({
    required String sessionId,
    required ResponseRecord record,
  });

  Future<List<ResponseRecord>> loadResponses(String sessionId);
  Future<void> clearSession(String sessionId);
}
