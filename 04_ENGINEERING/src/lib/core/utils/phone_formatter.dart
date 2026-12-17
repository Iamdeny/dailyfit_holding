import 'package:flutter/services.dart';

class PhoneUtils {
  /// Приводит любой ввод ('8914...', '+7 (914)...', '914...') к единому виду '7XXXXXXXXXX'
  static String normalize(String input) {
    var digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';
    if (digits.startsWith('8')) {
      digits = '7${digits.substring(1)}';
    } else if (!digits.startsWith('7')) {
      digits = '7$digits';
    }
    return digits.length > 11 ? digits.substring(0, 11) : digits;
  }

  /// Форматирует номер для красивого вывода в профиле: +7 (914) 258-37-60
  static String formatDisplay(String? raw) {
    final normalized = normalize(raw ?? '');
    if (normalized.length != 11) return raw ?? '';
    return '+7 (${normalized.substring(1, 4)}) ${normalized.substring(4, 7)}-${normalized.substring(7, 9)}-${normalized.substring(9, 11)}';
  }
}

/// Маска ввода в стиле «Самоката»: автоматически держит +7 и расставляет скобки/дефисы
class RuPhoneInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Если пользователь стирает всё до пустоты — разрешаем очистить поле
    if (newValue.text.isEmpty) {
      return const TextEditingValue(text: '');
    }

    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');

    // Если пользователь начал ввод с '8' или '9' (без '7'), аккуратно нормализуем
    if (digits.startsWith('8')) {
      digits = '7${digits.substring(1)}';
    } else if (digits.isNotEmpty && !digits.startsWith('7')) {
      digits = '7$digits';
    }

    // Ограничиваем 11 цифрами (7 + 10 цифр номера)
    if (digits.length > 11) {
      digits = digits.substring(0, 11);
    }

    // Если осталась только '7' и пользователь нажал Backspace — очищаем поле
    if (digits == '7' && oldValue.text.length > newValue.text.length) {
      return const TextEditingValue(text: '');
    }

    final buffer = StringBuffer('+7');
    if (digits.length > 1) {
      buffer.write(' (${digits.substring(1, digits.length.clamp(1, 4))}');
    }
    if (digits.length >= 4) {
      buffer.write(') ');
    }
    if (digits.length > 4) {
      buffer.write(digits.substring(4, digits.length.clamp(4, 7)));
    }
    if (digits.length > 7) {
      buffer.write('-${digits.substring(7, digits.length.clamp(7, 9))}');
    }
    if (digits.length > 9) {
      buffer.write('-${digits.substring(9, digits.length.clamp(9, 11))}');
    }

    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
