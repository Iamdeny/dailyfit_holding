import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/phone_formatter.dart';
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
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isPhoneValid = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _onPhoneChanged(String value) {
    final valid = PhoneUtils.normalize(value).length == 11;
    if (valid != _isPhoneValid) {
      setState(() {
        _isPhoneValid = valid;
      });
    }
  }

  String? _validatePhone(String? value) {
    final normalized = PhoneUtils.normalize(value ?? '');
    if (normalized.isEmpty || normalized == '7') {
      return 'Введите номер телефона';
    }
    if (normalized.length < 11) {
      return 'Введите номер полностью: +7 (914) 000-00-00';
    }
    return null;
  }

  void _submit({required bool isRegister}) {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final phone = _phoneController.text.trim();
    if (isRegister) {
      context.read<AuthBloc>().add(
            AuthSignUpRequested(
              email: phone,
              password: _nameController.text.trim(),
            ),
          );
    } else {
      context.read<AuthBloc>().add(
            AuthSignInRequested(email: phone, password: ''),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('DailyFood Auth')),
      body: BlocConsumer<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthFailure) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message.replaceFirst('Exception: ', '')),
                backgroundColor: Colors.red.shade700,
              ),
            );
          }
        },
        builder: (context, state) {
          if (state is AuthLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is Authenticated) {
            return const CatalogPage();
          }

          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'DailyFood',
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Введите номер телефона для входа или регистрации',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 32),
                      TextFormField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Ваше имя (для регистрации)',
                          hintText: 'Например, Денис',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [
                          RuPhoneInputFormatter(),
                        ],
                        onTap: () {
                          if (_phoneController.text.isEmpty) {
                            _phoneController.text = '+7 (';
                            _phoneController.selection =
                                TextSelection.collapsed(
                              offset: _phoneController.text.length,
                            );
                          }
                        },
                        onChanged: _onPhoneChanged,
                        validator: _validatePhone,
                        decoration: const InputDecoration(
                          labelText: 'Номер телефона',
                          hintText: '+7 (914) 000-00-00',
                          prefixIcon: Icon(Icons.phone_android),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isPhoneValid
                                  ? () => _submit(isRegister: false)
                                  : null,
                              child: const Text('Войти'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isPhoneValid
                                  ? () => _submit(isRegister: true)
                                  : null,
                              child: const Text('Регистрация'),
                            ),
                          ),
                        ],
                      ),
                    ],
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
