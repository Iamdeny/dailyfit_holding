import 'package:flutter/material.dart';
import '../../core/theme/wolt_colors.dart';
import '../models/admin_models.dart';
import '../services/admin_api.dart';
import 'dart:async';
import 'staff_profile_drawer.dart';
import 'package:flutter/services.dart';
import '../../core/widgets/ru_phone_field.dart';

class TeamTab extends StatefulWidget {
  final AdminApi api;
  final List<DarkStoreModel> stores;

  const TeamTab({super.key, required this.api, required this.stores});

  @override
  State<TeamTab> createState() => TeamTabState();
}

class TeamTabState extends State<TeamTab> {
  List<AdminUserModel> users = [];
  bool isLoading = true;
  String roleFilter = 'all';
  AdminUserModel? selectedUser;
  Timer? pollTimer;

  @override
  void initState() {
    super.initState();
    loadUsers();
    pollTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) loadUsers(silent: true);
    });
  }

  @override
  void dispose() {
    pollTimer?.cancel();
    super.dispose();
  }

  Future<void> loadUsers({bool silent = false}) async {
    if (!silent) {
      setState(() => isLoading = true);
    }
    try {
      final list = await widget.api.fetchUsers();
      if (!mounted) return;
      setState(() {
        users = list;
        if (selectedUser != null) {
          final found = list.where((u) => u.id == selectedUser!.id);
          selectedUser = found.isNotEmpty ? found.first : null;
        }
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      if (!silent) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  int get pendingCount =>
      users.where((u) => u.role != 'customer' && !u.isActive).length;

  List<AdminUserModel> get filteredUsers {
    if (roleFilter == 'all') return users;
    if (roleFilter == 'pending') {
      return users.where((u) => u.role != 'customer' && !u.isActive).toList();
    }
    return users.where((u) => u.role == roleFilter).toList();
  }

  String storeNameById(String? id) {
    if (id == null || id.isEmpty) return 'Не привязан к складу';
    for (final s in widget.stores) {
      if (s.id == id) return s.name;
    }
    return 'Склад не найден';
  }

  String roleLabel(String role) {
    switch (role) {
      case 'admin':
        return 'Администратор';
      case 'picker':
        return 'Сборщик';
      case 'courier':
        return 'Курьер';
      default:
        return 'Клиент';
    }
  }

  String formatPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 11 &&
        (digits.startsWith('7') || digits.startsWith('8'))) {
      final p = digits.substring(1);
      return '+7 (${p.substring(0, 3)}) ${p.substring(3, 6)}-${p.substring(6, 8)}-${p.substring(8, 10)}';
    }
    return '+$digits';
  }

  void openStaffDialog({AdminUserModel? existing}) {
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '7');
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    String selectedRole = (existing != null && existing.role != 'customer')
        ? existing.role
        : 'picker';
    String? selectedStoreId = existing?.homeDarkStoreId ??
        (widget.stores.isNotEmpty ? widget.stores.first.id : null);
    bool isActive = existing?.isActive ?? true;
    bool isSaving = false;
    String? errorMessage;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: WoltColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            existing == null ? 'Новый сотрудник' : 'Редактировать доступ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RuPhoneField(
                  controller: phoneCtrl,
                  enabled: existing == null,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Имя сотрудника',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedRole,
                  decoration: InputDecoration(
                    labelText: 'Роль в системе',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: 'picker', child: Text('Сборщик (Picker)')),
                    DropdownMenuItem(
                        value: 'courier', child: Text('Курьер (Courier)')),
                    DropdownMenuItem(
                        value: 'admin', child: Text('Администратор (Admin)')),
                    DropdownMenuItem(
                        value: 'customer', child: Text('Клиент (Снять права)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedRole = v);
                  },
                ),
                if (selectedRole == 'picker' || selectedRole == 'courier') ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue:
                        widget.stores.any((s) => s.id == selectedStoreId)
                            ? selectedStoreId
                            : null,
                    decoration: InputDecoration(
                      labelText: 'Домашний даркстор',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    items: widget.stores
                        .map((s) =>
                            DropdownMenuItem(value: s.id, child: Text(s.name)))
                        .toList(),
                    onChanged: (v) => setDialogState(() => selectedStoreId = v),
                  ),
                ],
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Доступ к смене разрешен'),
                  activeThumbColor: WoltColors.primary,
                  value: isActive,
                  onChanged: (v) => setDialogState(() => isActive = v),
                ),
                if (errorMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(errorMessage!,
                      style: const TextStyle(
                          color: WoltColors.statusOffText, fontSize: 13)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('Отмена'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: WoltColors.primary,
                  foregroundColor: Colors.white),
              onPressed: isSaving
                  ? null
                  : () async {
                      final digits =
                          phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
                      final cleanPhone = digits.length == 10
                          ? '7$digits'
                          : (digits.length == 11 && digits.startsWith('8'))
                              ? '7${digits.substring(1)}'
                              : digits;

                      if (cleanPhone.length != 11 ||
                          !cleanPhone.startsWith('7')) {
                        setDialogState(() {
                          errorMessage =
                              'Введите корректный номер телефона РФ (11 цифр, начиная с 7)';
                        });
                        return;
                      }

                      setDialogState(() {
                        isSaving = true;
                        errorMessage = null;
                      });
                      try {
                        await widget.api.upsertStaff(
                          phone: phoneCtrl.text.trim(),
                          name: nameCtrl.text.trim(),
                          role: selectedRole,
                          isActive: isActive,
                          homeDarkStoreId: (selectedRole == 'picker' ||
                                  selectedRole == 'courier')
                              ? selectedStoreId
                              : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        await loadUsers();
                      } catch (e) {
                        setDialogState(() {
                          isSaving = false;
                          errorMessage =
                              e.toString().replaceAll('Exception: ', '');
                        });
                      }
                    },
              child: Text(isSaving ? 'Сохранение...' : 'Сохранить'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = filteredUsers;

    return Row(
      children: [
        Expanded(
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: WoltColors.surface,
              surfaceTintColor: Colors.transparent,
              title: const Text('Команда и доступы',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              actions: [
                IconButton(
                    icon: const Icon(Icons.refresh, color: WoltColors.primary),
                    onPressed: loadUsers),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: WoltColors.primary,
                        foregroundColor: Colors.white),
                    onPressed: () => openStaffDialog(),
                    icon: const Icon(Icons.person_add_alt_1, size: 18),
                    label: const Text('Добавить сотрудника'),
                  ),
                ),
              ],
            ),
            body: Column(
              children: [
                Container(
                  width: double.infinity,
                  color: WoltColors.surface,
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      buildFilterChip('Все (${users.length})', 'all'),
                      buildFilterChip('Заявки ($pendingCount)', 'pending'),
                      buildFilterChip('Сборщики', 'picker'),
                      buildFilterChip('Курьеры', 'courier'),
                      buildFilterChip('Администраторы', 'admin'),
                      buildFilterChip('Клиенты', 'customer'),
                    ],
                  ),
                ),
                const Divider(height: 1, color: WoltColors.border),
                Expanded(
                  child: isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : ListView.separated(
                          padding: const EdgeInsets.all(24),
                          itemCount: visible.length,
                          separatorBuilder: (ctx, idx) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final u = visible[index];
                            final isStaff = u.role != 'customer';
                            final isSelected = selectedUser?.id == u.id;
                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => setState(() => selectedUser = u),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: WoltColors.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected
                                        ? WoltColors.primary
                                        : WoltColors.border,
                                    width: isSelected ? 2 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: isStaff
                                            ? WoltColors.primaryLight
                                            : WoltColors.background,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        u.role == 'courier'
                                            ? Icons.delivery_dining_outlined
                                            : u.role == 'picker'
                                                ? Icons.shopping_bag_outlined
                                                : u.role == 'admin'
                                                    ? Icons
                                                        .admin_panel_settings_outlined
                                                    : Icons.person_outline,
                                        color: isStaff
                                            ? WoltColors.primary
                                            : WoltColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                u.name.isEmpty
                                                    ? 'Без имени'
                                                    : u.name,
                                                style: const TextStyle(
                                                    fontSize: 16,
                                                    fontWeight:
                                                        FontWeight.bold),
                                              ),
                                              if (isStaff && !u.isActive)
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 8,
                                                      vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFFFFF4E5),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            6),
                                                  ),
                                                  child: const Text(
                                                    'Ожидает активации',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: Color(0xFFB76E00),
                                                    ),
                                                  ),
                                                ),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: isStaff
                                                      ? WoltColors.primaryLight
                                                      : WoltColors.background,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  roleLabel(u.role),
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: isStaff
                                                        ? WoltColors.primary
                                                        : WoltColors
                                                            .textSecondary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${formatPhone(u.phone)}${u.role == 'picker' || u.role == 'courier' ? ' • ${storeNameById(u.homeDarkStoreId)}' : ''}',
                                            style: const TextStyle(
                                                fontSize: 13,
                                                color:
                                                    WoltColors.textSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Switch(
                                      value: u.isActive,
                                      activeThumbColor: WoltColors.primary,
                                      onChanged: (val) async {
                                        await widget.api.upsertStaff(
                                          phone: u.phone,
                                          name: u.name,
                                          role: u.role,
                                          isActive: val,
                                          homeDarkStoreId: u.homeDarkStoreId,
                                        );
                                        await loadUsers();
                                      },
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined,
                                          color: WoltColors.textSecondary),
                                      onPressed: () =>
                                          openStaffDialog(existing: u),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
        if (selectedUser != null) ...[
          const VerticalDivider(width: 1, color: WoltColors.border),
          SizedBox(
            width: 390,
            child: StaffProfileDrawer(
              key: ValueKey(selectedUser!.id),
              api: widget.api,
              user: selectedUser!,
              storeName: storeNameById(selectedUser!.homeDarkStoreId),
              onClose: () => setState(() => selectedUser = null),
              onEdit: () => openStaffDialog(existing: selectedUser!),
            ),
          ),
        ],
      ],
    );
  }

  Widget buildFilterChip(String label, String value) {
    final selected = roleFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: WoltColors.primary,
      labelStyle: TextStyle(
        color: selected ? Colors.white : WoltColors.textMain,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) => setState(() => roleFilter = value),
    );
  }
}
