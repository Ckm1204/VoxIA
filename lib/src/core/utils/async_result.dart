/// Represents the result of an asynchronous operation.
sealed class AsyncResult<T> {
  const AsyncResult();

  R when<R>({
    required R Function(T data) success,
    required R Function(Object error, StackTrace stackTrace) failure,
  });

  bool get isSuccess => this is AsyncSuccess<T>;
  bool get isFailure => this is AsyncFailure<T>;
}

class AsyncSuccess<T> extends AsyncResult<T> {
  const AsyncSuccess(this.data);

  final T data;

  @override
  R when<R>({
    required R Function(T data) success,
    required R Function(Object error, StackTrace stackTrace) failure,
  }) => success(data);
}

class AsyncFailure<T> extends AsyncResult<T> {
  const AsyncFailure(this.error, this.stackTrace);

  final Object error;
  final StackTrace stackTrace;

  @override
  R when<R>({
    required R Function(T data) success,
    required R Function(Object error, StackTrace stackTrace) failure,
  }) => failure(error, stackTrace);
}
