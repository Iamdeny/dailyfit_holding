import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/wolt_colors.dart';

class RuPhoneInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final oldDigits = oldValue.text.replaceAll(RegExp(r'\D'), '');
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');

    if (newValue.text.length < oldValue.text.length &&
        digits.length == oldDigits.length &&
        digits.isNotEmpty) {
      digits = digits.substring(0, digits.length - 1);
    }

    if (digits.isEmpty) {
      return const TextEditingValue(text: '');
    }

    if (oldValue.text.isEmpty && (digits == '8' || digits == '7')) {
      return const TextEditingValue(
        text: '+7 (',
        selection: TextSelection.collapsed(offset: 4),
      );
    }

    if (digits.startsWith('8')) {
      digits = '7${digits.substring(1)}';
    } else if (!digits.startsWith('7')) {
      digits = '7$digits';
    }

    if (digits.length > 11) {
      digits = digits.substring(0, 11);
    }

    final buf = StringBuffer('+7');
    if (digits.length > 1) {
      final p1 = digits.substring(1, digits.length.clamp(1, 4));
      buf.write(' ($p1');
      if (digits.length >= 4) {
        buf.write(')');
      }
    }
    if (digits.length > 4) {
      final p2 = digits.substring(4, digits.length.clamp(4, 7));
      buf.write(' $p2');
    }
    if (digits.length > 7) {
      final p3 = digits.substring(7, digits.length.clamp(7, 9));
      buf.write('-$p3');
    }
    if (digits.length > 9) {
      final p4 = digits.substring(9, digits.length.clamp(9, 11));
      buf.write('-$p4');
    }

    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class RuPhoneField extends StatefulWidget {
  final TextEditingController controller;
  final bool enabled;
  final String labelText;
  final bool filled;

  const RuPhoneField({
    super.key,
    required this.controller,
    this.enabled = true,
    this.labelText = 'Номер телефона',
    this.filled = false,
  });

  static String extractDigits(String text) {
    final digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';
    if (digits.startsWith('8')) {
      return '7${digits.substring(1)}';
    }
    if (!digits.startsWith('7')) {
      return '7$digits';
    }
    return digits;
  }

  static String formatInitial(String raw) {
    final digits = extractDigits(raw);
    if (digits.isEmpty) return '';
    return RuPhoneInputFormatter()
        .formatEditUpdate(
          TextEditingValue.empty,
          TextEditingValue(text: digits),
        )
        .text;
  }

  @override
  State<RuPhoneField> createState() => RuPhoneFieldState();
}

class RuPhoneFieldState extends State<RuPhoneField> {
  @override
  void initState() {
    super.initState();
    if (widget.controller.text.isNotEmpty) {
      widget.controller.text =
          RuPhoneField.formatInitial(widget.controller.text);
    }
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      enabled: widget.enabled,
      keyboardType: TextInputType.phone,
      inputFormatters: [RuPhoneInputFormatter()],
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      decoration: InputDecoration(
        labelText: widget.labelText,
        hintText: '+7 (914) 000-00-00',
        prefixIcon: const Icon(Icons.phone_iphone),
        suffixIcon: (widget.enabled && widget.controller.text.isNotEmpty)
            ? IconButton(
                icon: const Icon(Icons.close, size: 18),
                tooltip: 'Очистить',
                onPressed: () => widget.controller.clear(),
              )
            : null,
        filled: widget.filled,
        fillColor: widget.filled ? WoltColors.background : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: widget.filled
              ? BorderSide.none
              : const BorderSide(color: WoltColors.border),
        ),
      ),
    );
  }
}
