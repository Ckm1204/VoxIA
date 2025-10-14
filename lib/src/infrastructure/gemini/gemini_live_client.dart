import 'dart:async';
import 'dart:typed_data';

/// Represents a low-level Gemini Live client capable of streaming audio
/// in both directions.
abstract class GeminiLiveClient {
  Future<void> connect({
    required String sessionId,
    String? systemPrompt,
  });

  Stream<GeminiLiveEvent> get events;

  Future<void> sendText(String text);
  Future<void> sendAudioChunk(Uint8List pcmChunk);
  Future<void> requestOutputAudio(String textPrompt);
  Future<void> close();
}

/// Marker base class for Gemini Live events.
sealed class GeminiLiveEvent {
  const GeminiLiveEvent();
}

class GeminiLiveTranscriptEvent extends GeminiLiveEvent {
  const GeminiLiveTranscriptEvent(this.transcript, {this.isFinal = true});

  final String transcript;
  final bool isFinal;
}

class GeminiLiveAudioEvent extends GeminiLiveEvent {
  const GeminiLiveAudioEvent(this.audioBytes);

  final Uint8List audioBytes;
}

class GeminiLiveErrorEvent extends GeminiLiveEvent {
  const GeminiLiveErrorEvent(this.error);

  final Object error;
}

class GeminiLiveSessionClosed extends GeminiLiveEvent {
  const GeminiLiveSessionClosed();
}
