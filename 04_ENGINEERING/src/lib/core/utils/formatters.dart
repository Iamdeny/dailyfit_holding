extension DateTimeFormatX on DateTime {
  /// Форматирует время в строку `ЧЧ:ММ` (например, `19:30`)
  String toHm() {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Форматирует дату и время в строку `ДД.ММ ЧЧ:ММ`
  String toDayMonthHm() {
    final d = day.toString().padLeft(2, '0');
    final mo = month.toString().padLeft(2, '0');
    return '$d.$mo ${toHm()}';
  }
}

extension NumCurrencyX on num {
  /// Форматирует сумму в рублях без лишних нулей (например, `1250 ₽`)
  String toRub() => '${toStringAsFixed(0)} ₽';
}
