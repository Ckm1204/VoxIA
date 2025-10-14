import 'package:meta/meta.dart';

/// Represents a single prompt the questionnaire will ask.
@immutable
class Question {
  const Question({
    required this.id,
    required this.prompt,
    this.hint,
    this.metadata = const <String, Object?>{},
  });

  final String id;
  final String prompt;
  final String? hint;
  final Map<String, Object?> metadata;

  Question copyWith({
    String? prompt,
    String? hint,
    Map<String, Object?>? metadata,
  }) => Question(
        id: id,
        prompt: prompt ?? this.prompt,
        hint: hint ?? this.hint,
        metadata: metadata ?? this.metadata,
      );
}
