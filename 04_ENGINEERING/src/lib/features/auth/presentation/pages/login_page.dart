import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/wolt_colors.dart';
import '../../../../core/widgets/ru_phone_field.dart';
import '../../../../core/widgets/wolt_toast.dart';
import '../../../catalog/presentation/pages/catalog_page.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();

  bool _isPhoneValid = false;
  bool _codeSent = false;
  bool _isSendingCode = false;
  int _resendSeconds = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _phoneController.addListener(_onPhoneChanged);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phoneController.removeListener(_onPhoneChanged);
    _nameController.dispose();
    _phoneController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _onPhoneChanged() {
    final valid =
        RuPhoneField.extractDigits(_phoneController.text).length == 11;
    if (valid != _isPhoneValid && mounted) {
      setState(() {
        _isPhoneValid = valid;
      });
    }
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _resendSeconds = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        t.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  void _requestCode() {
    final digits = RuPhoneField.extractDigits(_phoneController.text);
    if (digits.length != 11) {
      showWoltToast(
        context,
        'Введите номер полностью: +7 (914) 000-00-00',
        icon: Icons.phone_android_outlined,
        iconColor: const Color(0xFFB76E00),
      );
      return;
    }

    setState(() => _isSendingCode = true);
    context.read<AuthBloc>().add(AuthOtpRequested(digits));
  }

  void _verifyCode() {
    final digits = RuPhoneField.extractDigits(_phoneController.text);
    final code = _codeController.text.trim();
    if (code.length < 4) {
      showWoltErrorToast(context, 'Введите 4-значный код подтверждения');
      return;
    }

    final name = _nameController.text.trim();
    if (name.isNotEmpty) {
      context.read<AuthBloc>().add(
            AuthSignUpRequested(
              email: digits,
              password: '$code|$name',
            ),
          );
    } else {
      context.read<AuthBloc>().add(
            AuthSignInRequested(email: digits, password: code),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WoltColors.background,
      body: BlocConsumer<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthFailure) {
            setState(() => _isSendingCode = false);
            showWoltErrorToast(context, state.message);
          } else if (state is AuthOtpSent) {
            setState(() {
              _isSendingCode = false;
              _codeSent = true;
            });
            _startTimer();
            if (state.devCode != null && state.devCode!.isNotEmpty) {
              _codeController.text = state.devCode!;
              showWoltToast(
                context,
                'Тестовый режим: код ${state.devCode} подставлен автоматически',
                icon: Icons.lock_open_rounded,
                iconColor: WoltColors.primary,
              );
            } else {
              showWoltToast(
                context,
                'Код отправлен на ваш номер телефона',
                icon: Icons.sms_outlined,
                iconColor: WoltColors.primary,
              );
            }
          }
        },
        builder: (context, state) {
          if (state is AuthLoading && !_isSendingCode) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is Authenticated) {
            return const CatalogPage();
          }

          return SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: WoltColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: WoltColors.border),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: WoltColors.primary,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'Северокат',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Быстрая доставка продуктов в г. Мирный',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: WoltColors.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 28),
                        RuPhoneField(
                          controller: _phoneController,
                          filled: true,
                        ),
                        if (!_codeSent) ...[
                          const SizedBox(height: 14),
                          TextField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText: 'Ваше имя (необязательно)',
                              hintText: 'Например, Денис',
                              prefixIcon: const Icon(Icons.person_outline),
                              filled: true,
                              fillColor: WoltColors.background,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            height: 50,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: WoltColors.primary,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: (_isPhoneValid && !_isSendingCode)
                                  ? _requestCode
                                  : null,
                              child: Text(
                                _isSendingCode
                                    ? 'Отправляем код...'
                                    : 'Получить код',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ] else ...[
                          const SizedBox(height: 16),
                          TextField(
                            controller: _codeController,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            maxLength: 4,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 12,
                            ),
                            decoration: InputDecoration(
                              counterText: '',
                              labelText: 'Код из звонка или SMS',
                              hintText: '••••',
                              filled: true,
                              fillColor: WoltColors.background,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            onChanged: (v) {
                              if (v.length == 4) _verifyCode();
                            },
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            height: 50,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: WoltColors.primary,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: _verifyCode,
                              child: const Text(
                                'Подтвердить и войти',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    _codeSent = false;
                                    _codeController.clear();
                                  });
                                },
                                child: const Text('Изменить номер'),
                              ),
                              TextButton(
                                onPressed:
                                    (_resendSeconds == 0 && !_isSendingCode)
                                        ? _requestCode
                                        : null,
                                child: Text(
                                  _resendSeconds > 0
                                      ? 'Повторно через $_resendSeconds с'
                                      : 'Отправить ещё раз',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
