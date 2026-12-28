import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/wolt_colors.dart';
import '../../core/widgets/ru_phone_field.dart';

class CourierAuthScreen extends StatefulWidget {
  final Future<String?> Function(String phone) onRequestOtp;
  final Future<void> Function(String phone, String code) onLogin;
  final Future<void> Function(String phone, String code, String name)
      onRegister;
  final Widget Function() onSuccessDestination;

  const CourierAuthScreen({
    super.key,
    required this.onRequestOtp,
    required this.onLogin,
    required this.onRegister,
    required this.onSuccessDestination,
  });

  @override
  State<CourierAuthScreen> createState() => CourierAuthScreenState();
}

class CourierAuthScreenState extends State<CourierAuthScreen> {
  bool isRegisterMode = false;
  bool agreedToTerms = true;
  bool isLoading = false;
  bool codeSent = false;
  String? errorMessage;
  String? successBanner;

  final phoneCtrl = TextEditingController(text: '7');
  final nameCtrl = TextEditingController();
  final codeCtrl = TextEditingController();

  @override
  void dispose() {
    phoneCtrl.dispose();
    nameCtrl.dispose();
    codeCtrl.dispose();
    super.dispose();
  }

  String normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';
    if (digits.length == 10) return '7$digits';
    if (digits.length == 11 && digits.startsWith('8')) {
      return '7${digits.substring(1)}';
    }
    return digits;
  }

  Future<void> handleSubmit({String? overridePhone}) async {
    final cleanPhone =
        overridePhone ?? RuPhoneField.extractDigits(phoneCtrl.text);

    if (cleanPhone.length != 11 || !cleanPhone.startsWith('7')) {
      setState(() {
        errorMessage = 'Введите корректный номер телефона РФ (11 цифр)';
      });
      return;
    }

    if (isRegisterMode && nameCtrl.text.trim().length < 2) {
      setState(() {
        errorMessage = 'Укажите ваше имя и фамилию';
      });
      return;
    }

    if (isRegisterMode && !agreedToTerms) {
      setState(() {
        errorMessage = 'Подтвердите согласие с условиями сервиса';
      });
      return;
    }

    setState(() {
      isLoading = true;
      errorMessage = null;
      successBanner = null;
    });

    try {
      // Шаг 1: запрос 4-значного OTP-кода
      if (!codeSent) {
        final devCode = await widget.onRequestOtp(cleanPhone);
        if (!mounted) return;
        setState(() {
          isLoading = false;
          codeSent = true;
          if (devCode != null && devCode.isNotEmpty) {
            codeCtrl.text = devCode;
            successBanner = 'Тестовый режим: код $devCode подставлен';
          } else {
            successBanner = 'Код отправлен на ваш номер телефона';
          }
        });
        return;
      }

      // Шаг 2: проверка 4-значного кода
      final code = codeCtrl.text.trim();
      if (code.length < 4) {
        setState(() {
          isLoading = false;
          errorMessage = 'Введите 4-значный код подтверждения';
        });
        return;
      }

      if (isRegisterMode) {
        await widget.onRegister(cleanPhone, code, nameCtrl.text.trim());
        if (!mounted) return;
        setState(() {
          isLoading = false;
          isRegisterMode = false;
          codeSent = false;
          codeCtrl.clear();
          successBanner =
              'Заявка зарегистрирована! Сообщите ваш номер управляющему даркстора для активации роли курьера, затем нажмите «Выйти на смену».';
        });
      } else {
        await widget.onLogin(cleanPhone, code);
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => widget.onSuccessDestination()),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Widget buildModeButton(String title, bool registerTab) {
    final active = isRegisterMode == registerTab;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          isRegisterMode = registerTab;
          codeSent = false;
          codeCtrl.clear();
          errorMessage = null;
          if (registerTab) successBanner = null;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? WoltColors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: active ? WoltColors.textMain : WoltColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WoltColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [WoltColors.primary, Color(0xFF007BB5)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.delivery_dining,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'DailyFood Partner',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  'Приложение для курьеров',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          isRegisterMode
                              ? 'Станьте курьером-партнёром в г. Мирный'
                              : 'Готовы выйти на линию?',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isRegisterMode
                              ? 'Заполните анкету за 30 секунд — ваш профиль сразу появится у администратора склада.'
                              : 'Быстрая доставка заказов из дарксторов по городу.',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: WoltColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: WoltColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: WoltColors.background,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              buildModeButton('Вход на смену', false),
                              buildModeButton('Регистрация', true),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (successBanner != null) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: WoltColors.statusReadyBg,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.check_circle,
                                    color: WoltColors.statusReadyText,
                                    size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    successBanner!,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: WoltColors.statusReadyText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (isRegisterMode) ...[
                          TextField(
                            controller: nameCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText: 'Имя и фамилия',
                              hintText: 'Например: Иван Петров',
                              prefixIcon: const Icon(Icons.badge_outlined),
                              filled: true,
                              fillColor: WoltColors.background,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        RuPhoneField(
                          controller: phoneCtrl,
                          filled: true,
                        ),
                        if (codeSent) ...[
                          const SizedBox(height: 14),
                          TextField(
                            controller: codeCtrl,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            maxLength: 4,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 10,
                            ),
                            decoration: InputDecoration(
                              counterText: '',
                              labelText: '4-значный код подтверждения',
                              hintText: '••••',
                              filled: true,
                              fillColor: WoltColors.background,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ],
                        if (isRegisterMode) ...[
                          const SizedBox(height: 12),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () =>
                                setState(() => agreedToTerms = !agreedToTerms),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: agreedToTerms,
                                  activeColor: WoltColors.primary,
                                  onChanged: (v) => setState(
                                      () => agreedToTerms = v ?? false),
                                ),
                                const Expanded(
                                  child: Text(
                                    'Согласен с правилами курьерской доставки и обработкой персональных данных',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: WoltColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: WoltColors.statusOffBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              errorMessage!,
                              style: const TextStyle(
                                color: WoltColors.statusOffText,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 52,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: WoltColors.primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: isLoading ? null : handleSubmit,
                            child: Text(
                              isLoading
                                  ? 'Подождите...'
                                  : !codeSent
                                      ? 'Получить код'
                                      : isRegisterMode
                                          ? 'Подтвердить заявку'
                                          : 'Подтвердить и выйти на смену',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        if (!isRegisterMode) ...[
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: isLoading
                                ? null
                                : () {
                                    phoneCtrl.text = '+7 (000) 000-00-07';
                                    handleSubmit(overridePhone: '70000000007');
                                  },
                            child: const Text(
                              'Быстрый вход для теста (Семён Семёныч)',
                              style: TextStyle(
                                fontSize: 12,
                                color: WoltColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
