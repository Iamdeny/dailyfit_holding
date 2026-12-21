import 'package:flutter/services.dart';

class TimeHmFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Если пользователь удаляет символы (Backspace) — не мешаем стирать
    if (newValue.text.length < oldValue.text.length) {
      return newValue;
    }

    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // Если первая цифра часа >= 3 (например, 5 или 8), сразу дополняем нулём -> 05, 08
    if (int.parse(digits[0]) >= 3) {
      digits = '0$digits';
    }

    // Проверяем вторую цифру часа (если первая == 2, вторая не может быть > 3)
    if (digits.length >= 2 && digits[0] == '2' && int.parse(digits[1]) > 3) {
      digits = digits.substring(0, 1);
    }

    // Проверяем первую цифру минут (не может быть > 5)
    if (digits.length >= 3 && int.parse(digits[2]) > 5) {
      digits = digits.substring(0, 2);
    }

    final clamped = digits.length > 4 ? digits.substring(0, 4) : digits;

    final buf = StringBuffer();
    for (int i = 0; i < clamped.length; i++) {
      if (i == 2) buf.write(':');
      buf.write(clamped[i]);
    }

    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  /// Нормализует ввод вида "5:30" или "05:30" в строгий формат "05:30".
  /// Возвращает null, если время некорректно или неполное.
  static String? normalizeAndValidate(String raw) {
    final trimmed = raw.trim();
    final parts = trimmed.split(':');
    if (parts.length != 2 || parts[1].length < 2) return null;

    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    if (h < 0 || h > 23 || m < 0 || m > 59) return null;

    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }
}
