import '../error/failures.dart';

sealed class Result<T> {
  const Result();

  bool get isSuccess => this is Ok<T>;
  bool get isFailure => this is Err<T>;

  T? get dataOrNull => switch (this) {
    Ok<T>(:final value) => value,
    _ => null,
  };

  Failure? get failureOrNull => switch (this) {
    Err<T>(:final failure) => failure,
    _ => null,
  };

  R fold<R>(
    R Function(T value) onSuccess,
    R Function(Failure failure) onFailure,
  ) {
    return switch (this) {
      Ok<T>(:final value) => onSuccess(value),
      Err<T>(:final failure) => onFailure(failure),
    };
  }
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;
}

final class Err<T> extends Result<T> {
  const Err(this.failure);
  final Failure failure;
}
