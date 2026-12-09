/// The number of the calendar day [date] falls on, in its own time zone:
/// whole numbers that grow by one per day.
int calendarDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// Today's [calendarDay] by the device clock.
int today() => calendarDay(DateTime.now());
