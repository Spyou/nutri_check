/// Consecutive days with at least one logged meal, ending today.
/// Today not being logged yet does not break the streak.
int currentStreak(Iterable<DateTime> loggedDays, DateTime today) {
  final days = {for (final d in loggedDays) DateTime(d.year, d.month, d.day)};
  // Step by calendar day, not by 24 hours, so clock changes can't skip a day.
  DateTime day(int ago) => DateTime(today.year, today.month, today.day - ago);

  int ago = days.contains(day(0)) ? 0 : 1;
  int streak = 0;
  while (days.contains(day(ago))) {
    streak++;
    ago++;
  }
  return streak;
}

/// The longest run of consecutive logged days.
int bestStreak(Iterable<DateTime> loggedDays) {
  var best = 0;
  for (final d in loggedDays) {
    final run = currentStreak(loggedDays, d);
    if (run > best) best = run;
  }
  // O(n²) over at most a year of days, sort once if that grows
  return best;
}
