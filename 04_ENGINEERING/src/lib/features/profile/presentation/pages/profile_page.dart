import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/phone_formatter.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../auth/presentation/pages/login_page.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Профиль'),
        centerTitle: true,
      ),
      body: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) {
          String displayName = 'Клиент DailyFood';
          String displayPhone = '';
          String displayId = '';

          if (state is Authenticated) {
            final user = state.user;
            final savedName =
                user.userMetadata?['name']?.toString().trim() ?? '';
            if (savedName.isNotEmpty) {
              displayName = savedName;
            }
            displayPhone = PhoneUtils.formatDisplay(user.phone);
            displayId = user.id;
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 40,
                  backgroundColor: Colors.orangeAccent,
                  child: Icon(Icons.person, size: 50, color: Colors.white),
                ),
                const SizedBox(height: 12),
                Text(
                  displayName,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold),
                ),
                if (displayPhone.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    displayPhone,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                ],
                if (displayId.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'ID: $displayId',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 24),
                const Divider(),
                ListTile(
                  leading:
                      const Icon(Icons.history, color: Colors.orangeAccent),
                  title: const Text('История заказов'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('История пока пуста')),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.location_on_outlined,
                      color: Colors.orangeAccent),
                  title: const Text('Мои адреса'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {},
                ),
                ListTile(
                  leading: const Icon(Icons.payment_outlined,
                      color: Colors.orangeAccent),
                  title: const Text('Способы оплаты'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {},
                ),
                const Divider(),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.exit_to_app),
                    label: const Text('Выйти из аккаунта'),
                    onPressed: () {
                      context.read<AuthBloc>().add(SignOutRequested());
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginPage()),
                        (route) => false,
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
