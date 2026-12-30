final _since = Stopwatch()..start();

/// A browser has no App Lock, so any steady timer will do.
Duration sinceBoot() => _since.elapsed;
