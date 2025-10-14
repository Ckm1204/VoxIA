import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/errors/voxia_exception.dart';
import 'gemini_live_client.dart';

/// WebSocket-backed implementation of [GeminiLiveClient].
///
/// This client follows the public Gemini Live API. The message schema mirrors
/// the official documentation as of October 2024. If Google evolves the schema,
/// adjust the serialization helpers accordingly.
class GeminiLiveWebSocketClient implements GeminiLiveClient {
  GeminiLiveWebSocketClient({
    required this.apiKey,
    this.model = 'gemini-1.5-flash-002',
    this.voiceName = 'Puck',
    this.baseUrl = 'wss://generativelanguage.googleapis.com',
    Duration connectTimeout = const Duration(seconds: 10),
  }) : _connectTimeout = connectTimeout;

  final String apiKey;
  final String model;
  final String voiceName;
  final String baseUrl;
  final Duration _connectTimeout;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _channelSubscription;
  final StreamController<GeminiLiveEvent> _eventController =
      StreamController<GeminiLiveEvent>.broadcast();

  @override
  Stream<GeminiLiveEvent> get events => _eventController.stream;

  @override
  Future<void> connect({
    required String sessionId,
    String? systemPrompt,
  }) async {
    if (_channel != null) {
      throw VoxiaException('Gemini Live session already active.');
    }

    final uri = Uri.parse(
      '$baseUrl/v1beta/models/$model:connect?key=$apiKey',
    );

    _channel = WebSocketChannel.connect(uri);

    final completer = Completer<void>();

    _channelSubscription = _channel!.stream.listen(
      _handleIncomingMessage,
      onError: (Object error, StackTrace stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
        if (!_eventController.isClosed) {
          _eventController.add(GeminiLiveErrorEvent(error));
        }
      },
      onDone: () {
        if (!_eventController.isClosed) {
          _eventController.add(const GeminiLiveSessionClosed());
        }
      },
      cancelOnError: true,
    );

    final setupPayload = _buildSetupPayload(
      systemPrompt: systemPrompt,
      sessionId: sessionId,
    );
    _channel!.sink.add(jsonEncode(setupPayload));

    scheduleMicrotask(() {
      if (!completer.isCompleted) {
        completer.complete();
      }
    });

    await completer.future.timeout(_connectTimeout, onTimeout: () {
      throw VoxiaException('Timed out waiting for Gemini Live connection.');
    });
  }

  @override
  Future<void> sendText(String text) async {
    _ensureActive();
    final payload = <String, Object?>{
      'input': <String, Object?>{
        'text': text,
      },
    };
    _channel!.sink.add(jsonEncode(payload));
  }

  @override
  Future<void> sendAudioChunk(Uint8List pcmChunk) async {
    _ensureActive();
    final payload = <String, Object?>{
      'input': <String, Object?>{
        'audio': <String, Object?>{
          'data': base64Encode(pcmChunk),
          'mimeType': 'audio/pcm;rate=16000',
        },
      },
    };
    _channel!.sink.add(jsonEncode(payload));
  }

  @override
  Future<void> requestOutputAudio(String textPrompt) async {
    _ensureActive();
    final payload = <String, Object?>{
      'response': <String, Object?>{
        'text': textPrompt,
        'modalities': const <String>['AUDIO', 'TEXT'],
      },
    };
    _channel!.sink.add(jsonEncode(payload));
  }

  @override
  Future<void> close() async {
    await _channelSubscription?.cancel();
    if (!_eventController.isClosed) {
      _eventController.add(const GeminiLiveSessionClosed());
      await _eventController.close();
    }
    await _channel?.sink.close();
    _channel = null;
  }

  void _handleIncomingMessage(dynamic message) {
    if (message is! String) {
      return;
    }

    final decoded = jsonDecode(message) as Map<String, Object?>;
    final eventType = decoded['event'] as String?;

    switch (eventType) {
      case 'response':
        _emitResponse(decoded);
        break;
      case 'error':
        final error = decoded['error'] ?? 'Unknown Gemini Live error';
        _eventController.add(GeminiLiveErrorEvent(error));
        break;
      default:
        // Best effort transcript extraction.
        final transcript = _extractTranscript(decoded);
        if (transcript != null) {
          _eventController.add(GeminiLiveTranscriptEvent(transcript));
        }
    }
  }

  Map<String, Object?> _buildSetupPayload({
    String? systemPrompt,
    required String sessionId,
  }) {
    final session = <String, Object?>{'clientSessionId': sessionId};
    if (systemPrompt != null && systemPrompt.isNotEmpty) {
      session['instructions'] = systemPrompt;
    }

    return <String, Object?>{
      'setup': <String, Object?>{
        'session': session,
        'model': model,
        'generationConfig': <String, Object?>{
          'responseModalities': const <String>['AUDIO', 'TEXT'],
          'speechConfig': <String, Object?>{'voiceName': voiceName},
        },
      },
    };
  }

  void _emitResponse(Map<String, Object?> payload) {
    final reply = payload['response'] as Map<String, Object?>?;
    if (reply == null) {
      return;
    }

    final transcript = _extractTranscript(reply);
    if (transcript != null) {
      _eventController.add(GeminiLiveTranscriptEvent(transcript));
    }

    final audioBase64 = _extractAudio(reply);
    if (audioBase64 != null) {
      final audioBytes = base64Decode(audioBase64);
      _eventController.add(GeminiLiveAudioEvent(audioBytes));
    }
  }

  String? _extractTranscript(Map<String, Object?> payload) {
    final text = payload['text'] as String?;
    if (text != null && text.isNotEmpty) {
      return text;
    }

    final candidates = payload['candidates'];
    if (candidates is List) {
      for (final candidate in candidates) {
        if (candidate is Map<String, Object?>) {
          final content = candidate['content'];
          if (content is Map<String, Object?>) {
            final parts = content['parts'];
            if (parts is List) {
              for (final part in parts) {
                if (part is Map<String, Object?>) {
                  final partText = part['text'] as String?;
                  if (partText != null && partText.isNotEmpty) {
                    return partText;
                  }
                }
              }
            }
          }
        }
      }
    }

    return null;
  }

  String? _extractAudio(Map<String, Object?> payload) {
    final audio = payload['audio'] as Map<String, Object?>?;
    if (audio != null) {
      final data = audio['data'] as String?;
      if (data != null && data.isNotEmpty) {
        return data;
      }
    }

    final modalities = payload['modalities'];
    if (modalities is Map<String, Object?>) {
      final audio = modalities['audio'] as Map<String, Object?>?;
      final data = audio?['data'] as String?;
      if (data != null && data.isNotEmpty) {
        return data;
      }
    }

    return null;
  }

  void _ensureActive() {
    if (_channel == null) {
      throw VoxiaException('Gemini Live connection not initialised.');
    }
  }
}
