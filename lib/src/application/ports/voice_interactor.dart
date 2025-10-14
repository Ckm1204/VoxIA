import '../../domain/entities/question.dart';
import '../../domain/entities/response_record.dart';

/// Defines the contract for any conversational agent that can ask questions
/// and capture spoken answers.
abstract class VoiceInteractor {
  Future<void> openSession({
    required String sessionId,
    String? systemPrompt,
  });

  Future<ResponseRecord> conductTurn({
    required String sessionId,
    required Question question,
  });

  Future<void> closeSession({required String sessionId});
}
