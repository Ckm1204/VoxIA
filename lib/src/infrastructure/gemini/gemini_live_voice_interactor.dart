import 'dart:async';
import 'dart:typed_data';

import '../../core/errors/voxia_exception.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/response_record.dart';
import '../../application/ports/voice_interactor.dart';
import 'gemini_live_client.dart';

typedef AudioStreamFactory = Future<Stream<Uint8List>> Function(Question question);
typedef AudioOutputHandler = Future<void> Function(Uint8List audioBytes);

/// VoiceInteractor implementation that bridges the high-level questionnaire flow
/// with the low-level Gemini Live streaming client.
class GeminiLiveVoiceInteractor implements VoiceInteractor {
  GeminiLiveVoiceInteractor({
    required GeminiLiveClient client,
    required AudioStreamFactory audioStreamFactory,
    required AudioOutputHandler audioOutputHandler,
    Duration turnTimeout = const Duration(seconds: 45),
    DateTime Function()? now,
  })  : _client = client,
        _audioStreamFactory = audioStreamFactory,
        _audioOutputHandler = audioOutputHandler,
        _turnTimeout = turnTimeout,
        _now = now ?? DateTime.now;

  final GeminiLiveClient _client;
  final AudioStreamFactory _audioStreamFactory;
  final AudioOutputHandler _audioOutputHandler;
  final Duration _turnTimeout;
  final DateTime Function() _now;

  StreamSubscription<GeminiLiveEvent>? _sessionSubscription;

  @override
  Future<void> openSession({
    required String sessionId,
    String? systemPrompt,
  }) async {
    await _client.connect(sessionId: sessionId, systemPrompt: systemPrompt);

    _sessionSubscription = _client.events.listen((event) {
      if (event is GeminiLiveAudioEvent) {
        unawaited(_audioOutputHandler(event.audioBytes));
      }
    });
  }

  @override
  Future<ResponseRecord> conductTurn({
    required String sessionId,
    required Question question,
  }) async {
    final startedAt = _now();
    final audioInput = await _audioStreamFactory(question);
  final transcriptCompleter = Completer<String>();
  late final StreamSubscription<GeminiLiveEvent> eventSubscription;
  late final StreamSubscription<Uint8List> audioInputSubscription;

    void completeWithError(Object error, StackTrace stackTrace) {
      if (!transcriptCompleter.isCompleted) {
        transcriptCompleter.completeError(error, stackTrace);
      }
    }

    eventSubscription = _client.events.listen((event) {
      if (event is GeminiLiveTranscriptEvent && event.isFinal) {
        if (!transcriptCompleter.isCompleted) {
          transcriptCompleter.complete(event.transcript);
        }
      } else if (event is GeminiLiveErrorEvent) {
        completeWithError(event.error, StackTrace.current);
      }
    }, onError: (Object error, StackTrace stackTrace) {
      completeWithError(error, stackTrace);
    });

    audioInputSubscription = audioInput.listen(
      _client.sendAudioChunk,
      onError: (Object error, StackTrace stackTrace) {
        completeWithError(error, stackTrace);
      },
    );

    final questionPrompt = _buildQuestionPrompt(question);
    await _client.sendText(questionPrompt);
    await _client.requestOutputAudio(question.prompt);

    try {
      final transcript = await transcriptCompleter.future
          .timeout(_turnTimeout, onTimeout: () {
        throw VoxiaException(
          'Gemini Live turn timed out waiting for user response to question ${question.id}.',
        );
      });

      return ResponseRecord(
        questionId: question.id,
        response: transcript,
        duration: _now().difference(startedAt),
        recordedAt: _now(),
        additionalData: question.metadata,
      );
    } finally {
      await audioInputSubscription.cancel();
      await eventSubscription.cancel();
    }
  }

  @override
  Future<void> closeSession({required String sessionId}) async {
    await _sessionSubscription?.cancel();
    await _client.close();
  }

  String _buildQuestionPrompt(Question question) {
    final buffer = StringBuffer('Ask the user the following question conversationally. ')
      ..write(question.prompt);
    if (question.hint != null && question.hint!.isNotEmpty) {
      buffer
        ..write(' Provide this hint if needed: ')
        ..write(question.hint);
    }

    return buffer.toString();
  }
}
