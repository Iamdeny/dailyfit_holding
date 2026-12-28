import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

//refactoring
import 'core/theme/wolt_colors.dart';
import 'admin/models/admin_models.dart';
import 'admin/services/admin_api.dart';
import 'admin/screens/dark_stores_tab.dart';
import 'admin/screens/team_tab.dart';
import 'admin/screens/insights_tab.dart';
import 'admin/screens/catalog_tab.dart';
import 'admin/screens/orders_tab.dart';
import 'core/widgets/ru_phone_field.dart';
import 'core/widgets/wolt_toast.dart';

void main() {
  runApp(const DailyFoodAdminApp());
}

class DailyFoodAdminApp extends StatelessWidget {
  const DailyFoodAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Северокат — Админ-панель',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: WoltColors.background,
        colorScheme: ColorScheme.fromSeed(seedColor: WoltColors.primary),
        useMaterial3: true,
      ),
      home: const AdminLoginScreen(),
    );
  }
}

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => AdminLoginScreenState();
}

class AdminLoginScreenState extends State<AdminLoginScreen> {
  final TextEditingController phoneCtrl =
      TextEditingController(text: '+7 (914) 258-37-60');
  final TextEditingController codeCtrl = TextEditingController();
  final AdminApi api = AdminApi();
  bool isLoading = false;
  bool isPhoneComplete = true;
  bool codeSent = false;
  String? errorText;

  @override
  void initState() {
    super.initState();
    phoneCtrl.addListener(_onPhoneChanged);
  }

  void _onPhoneChanged() {
    final digits = RuPhoneField.extractDigits(phoneCtrl.text);
    final complete = digits.length == 11;
    if (complete != isPhoneComplete) {
      setState(() => isPhoneComplete = complete);
    }
  }

  @override
  void dispose() {
    phoneCtrl.removeListener(_onPhoneChanged);
    phoneCtrl.dispose();
    codeCtrl.dispose();
    super.dispose();
  }

  Future<void> handleLogin() async {
    final cleanPhone = RuPhoneField.extractDigits(phoneCtrl.text);
    if (cleanPhone.length != 11 || !cleanPhone.startsWith('7')) {
      setState(() {
        errorText = 'Введите корректный номер телефона РФ (11 цифр)';
      });
      return;
    }

    setState(() {
      isLoading = true;
      errorText = null;
    });
    try {
      if (!codeSent) {
        final devCode = await api.requestOtp(cleanPhone);
        if (!mounted) return;
        setState(() {
          codeSent = true;
          if (devCode != null && devCode.isNotEmpty) {
            codeCtrl.text = devCode;
          }
        });
        return;
      }

      if (codeCtrl.text.trim().length < 4) {
        setState(() => errorText = 'Введите 4-значный код подтверждения');
        return;
      }

      await api.verifyOtp(cleanPhone, codeCtrl.text);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => AdminShellScreen(api: api)),
      );
    } catch (e) {
      setState(() => errorText = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Container(
          width: 400,
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: WoltColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: WoltColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                        color: WoltColors.primary,
                        borderRadius: BorderRadius.circular(8)),
                    child: const Text('Северокат',
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 10),
                  const Text('Merchant Portal',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: WoltColors.textSecondary)),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Панель управления',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('Вход для администратора сети дарксторов',
                  style: TextStyle(color: WoltColors.textSecondary)),
              const SizedBox(height: 20),
              RuPhoneField(
                controller: phoneCtrl,
                labelText: 'Телефон администратора',
              ),
              if (codeSent) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: codeCtrl,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 4,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 10),
                  decoration: InputDecoration(
                    counterText: '',
                    labelText: '4-значный код подтверждения',
                    hintText: '••••',
                    filled: true,
                    fillColor: WoltColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
              if (errorText != null) ...[
                const SizedBox(height: 12),
                Text(errorText!,
                    style: const TextStyle(color: Colors.red, fontSize: 13)),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: WoltColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed:
                      (isLoading || !isPhoneComplete) ? null : handleLogin,
                  child: isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : Text(codeSent ? 'Подтвердить и войти' : 'Получить код',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdminShellScreen extends StatefulWidget {
  final AdminApi api;
  const AdminShellScreen({super.key, required this.api});

  @override
  State<AdminShellScreen> createState() => AdminShellScreenState();
}

class AdminShellScreenState extends State<AdminShellScreen> {
  int navIndex = 2; // Открываем сразу Каталог и остатки
  List<DarkStoreModel> stores = [];
  String? selectedStoreId;
  bool isLoadingStores = true;

  @override
  void initState() {
    super.initState();
    loadStores();
  }

  Future<void> loadStores() async {
    setState(() => isLoadingStores = true);
    try {
      final list = await widget.api.fetchDarkStores();
      setState(() {
        stores = list;
        if (stores.isNotEmpty &&
            (selectedStoreId == null ||
                !stores.any((s) => s.id == selectedStoreId))) {
          selectedStoreId = stores.first.id;
        }
        isLoadingStores = false;
      });
    } catch (e) {
      setState(() => isLoadingStores = false);
      if (mounted) {
        showWoltToast(
          context,
          e.toString().replaceAll('Exception: ', ''),
          icon: Icons.error_outline,
          iconColor: WoltColors.statusOffText,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 240,
            color: WoltColors.surface,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                          color: WoltColors.primary,
                          borderRadius: BorderRadius.circular(8)),
                      child: const Text('Северокат',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                    ),
                    const SizedBox(width: 8),
                    const Text('Merchant',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: WoltColors.textSecondary)),
                  ],
                ),
                const SizedBox(height: 28),
                buildNavButton(0, Icons.storefront_outlined, 'Дарксторы'),
                const SizedBox(height: 8),
                buildNavButton(1, Icons.inventory_2_outlined, 'Меню и остатки'),
                const SizedBox(height: 8),
                buildNavButton(2, Icons.badge_outlined, 'Команда'),
                const SizedBox(height: 8),
                buildNavButton(3, Icons.receipt_long_outlined, 'Заказы'),
                const SizedBox(height: 8),
                buildNavButton(4, Icons.insights_outlined, 'Аналитика'),
              ],
            ),
          ),
          const VerticalDivider(width: 1, color: WoltColors.border),
          Expanded(
            child: isLoadingStores
                ? const Center(child: CircularProgressIndicator())
                : navIndex == 0
                    ? DarkStoresTab(
                        api: widget.api, stores: stores, onChanged: loadStores)
                    : navIndex == 1
                        ? WoltCatalogTab(
                            api: widget.api,
                            stores: stores,
                            selectedStoreId: selectedStoreId,
                            onSelectStore: (id) =>
                                setState(() => selectedStoreId = id),
                          )
                        : navIndex == 2
                            ? TeamTab(api: widget.api, stores: stores)
                            : navIndex == 3
                                ? OrdersLiveTab(api: widget.api, stores: stores)
                                : InsightsTab(api: widget.api, stores: stores),
          ),
        ],
      ),
    );
  }

  Widget buildNavButton(int index, IconData icon, String label) {
    final active = navIndex == index;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => navIndex = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: active ? WoltColors.primaryLight : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon,
                color: active ? WoltColors.primary : WoltColors.textSecondary,
                size: 22),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontWeight: active ? FontWeight.bold : FontWeight.w500,
                color: active ? WoltColors.primary : WoltColors.textMain,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
