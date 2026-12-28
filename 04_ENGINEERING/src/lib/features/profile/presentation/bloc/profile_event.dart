abstract class ProfileEvent {
  const ProfileEvent();
}

class LoadProfileOrders extends ProfileEvent {
  final bool silent;
  const LoadProfileOrders({this.silent = false});
}

class RepeatProfileOrder extends ProfileEvent {
  final Map<String, dynamic> order;
  const RepeatProfileOrder(this.order);
}

class ClearProfileFeedback extends ProfileEvent {
  const ClearProfileFeedback();
}
