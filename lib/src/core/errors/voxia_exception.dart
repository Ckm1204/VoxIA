/// Base exception type for VoxIA package errors.
class VoxiaException implements Exception {
  VoxiaException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'VoxiaException(message: $message, cause: $cause)';
}
