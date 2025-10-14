import 'package:meta/meta.dart';
import 'package:uuid/uuid.dart';

import '../core/errors/voxia_exception.dart';
import '../core/utils/async_result.dart';
import '../domain/entities/questionnaire.dart';
import '../domain/entities/response_record.dart';
import '../domain/repositories/response_repository.dart';
import 'ports/voice_interactor.dart';

/// Manages the lifecycle of a voice-driven questionnaire session backed by
/// Gemini Live.
@immutable
class QuestionnaireOrchestrator {
  QuestionnaireOrchestrator({
    required this.voiceInteractor,
    required this.repository,
    Uuid? uuid,
    DateTime Function()? now,
  })  : _uuid = uuid ?? const Uuid(),
        _now = now ?? DateTime.now;

  final VoiceInteractor voiceInteractor;
  final ResponseRepository repository;
  final Uuid _uuid;
  final DateTime Function() _now;

  Future<AsyncResult<QuestionnaireSessionResult>> run({
    required Questionnaire questionnaire,
    String? systemPrompt,
    String? sessionId,
  }) async {
    final resolvedSessionId = sessionId ?? _uuid.v4();

    bool sessionOpened = false;
    try {
      final sessionStart = _now();
      await repository.init();
      await voiceInteractor.openSession(
        sessionId: resolvedSessionId,
        systemPrompt: systemPrompt,
      );
      sessionOpened = true;

      final capturedResponses = <ResponseRecord>[];

      for (final question in questionnaire.questions) {
        final record = await voiceInteractor.conductTurn(
          sessionId: resolvedSessionId,
          question: question,
        );
        capturedResponses.add(record);
        await repository.saveResponse(
          sessionId: resolvedSessionId,
          record: record,
        );
      }
      return AsyncSuccess<QuestionnaireSessionResult>(
        QuestionnaireSessionResult(
          sessionId: resolvedSessionId,
          questionnaireId: questionnaire.id,
          startedAt: sessionStart,
          completedAt: _now(),
          responses: capturedResponses,
        ),
      );
    } catch (error, stackTrace) {
      return AsyncFailure<QuestionnaireSessionResult>(error, stackTrace);
    } finally {
      if (sessionOpened) {
        await voiceInteractor.closeSession(sessionId: resolvedSessionId);
      }
    }
  }
}

/// Captures the final outcome of a questionnaire session.
class QuestionnaireSessionResult {
  QuestionnaireSessionResult({
    required this.sessionId,
    required this.questionnaireId,
    required this.startedAt,
    required this.completedAt,
    required List<ResponseRecord> responses,
  })  : responses = List<ResponseRecord>.unmodifiable(responses) {
    if (completedAt.isBefore(startedAt)) {
      throw VoxiaException('Session completion cannot be before the start time.');
    }
  }

  final String sessionId;
  final String questionnaireId;
  final DateTime startedAt;
  final DateTime completedAt;
  final List<ResponseRecord> responses;
}
