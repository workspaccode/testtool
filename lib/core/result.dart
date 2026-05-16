sealed class Result<T, E> {
  const Result();
}

class Ok<T, E> extends Result<T, E> {
  const Ok(this.value);
  final T value;
}

class Err<T, E> extends Result<T, E> {
  const Err(this.error, [this.stackTrace]);
  final E error;
  final StackTrace? stackTrace;
}
