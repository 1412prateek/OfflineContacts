/// Abstract clock for testable time-dependent logic (sync backoff, timestamps).
abstract class Clock {
  DateTime now();
}

class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now().toUtc();
}

