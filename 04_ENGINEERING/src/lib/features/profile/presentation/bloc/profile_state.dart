enum ProfileFeedbackType { none, info, error, navigateToCart }

class ProfileFeedback {
  final ProfileFeedbackType type;
  final String message;

  const ProfileFeedback({
    required this.type,
    this.message = '',
  });

  static const empty = ProfileFeedback(type: ProfileFeedbackType.none);
}

class ProfileState {
  final List<Map<String, dynamic>> orders;
  final bool isLoadingOrders;
  final bool isRepeating;
  final ProfileFeedback feedback;

  const ProfileState({
    this.orders = const [],
    this.isLoadingOrders = true,
    this.isRepeating = false,
    this.feedback = ProfileFeedback.empty,
  });

  int get uniqueBoughtCount {
    final ids = <String>{};
    for (final o in orders) {
      if (o['status']?.toString() == 'delivered') {
        final items = (o['items'] as List?) ?? const [];
        for (final it in items) {
          final pid = it['product_id']?.toString() ?? '';
          if (pid.isNotEmpty) ids.add(pid);
        }
      }
    }
    return ids.length;
  }

  ProfileState copyWith({
    List<Map<String, dynamic>>? orders,
    bool? isLoadingOrders,
    bool? isRepeating,
    ProfileFeedback? feedback,
  }) {
    return ProfileState(
      orders: orders ?? this.orders,
      isLoadingOrders: isLoadingOrders ?? this.isLoadingOrders,
      isRepeating: isRepeating ?? this.isRepeating,
      feedback: feedback ?? this.feedback,
    );
  }
}
