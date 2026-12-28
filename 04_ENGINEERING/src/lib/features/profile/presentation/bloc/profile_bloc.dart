import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../cart/presentation/bloc/cart_event.dart';
import '../../../catalog/domain/catalog_repository.dart';
import '../../../orders/data/datasources/order_remote_data_source.dart';
import 'profile_event.dart';
import 'profile_state.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final OrderRemoteDataSource _ordersDataSource;
  final CatalogRepository _catalogRepository;
  final CartBloc _cartBloc;

  ProfileBloc({
    required OrderRemoteDataSource ordersDataSource,
    required CatalogRepository catalogRepository,
    required CartBloc cartBloc,
  })  : _ordersDataSource = ordersDataSource,
        _catalogRepository = catalogRepository,
        _cartBloc = cartBloc,
        super(const ProfileState()) {
    on<LoadProfileOrders>(_onLoadOrders);
    on<RepeatProfileOrder>(_onRepeatOrder);
    on<ClearProfileFeedback>(_onClearFeedback);
  }

  Future<void> _onLoadOrders(
    LoadProfileOrders event,
    Emitter<ProfileState> emit,
  ) async {
    if (!event.silent) {
      emit(state.copyWith(isLoadingOrders: true));
    }
    try {
      final list = await _ordersDataSource.listMyOrders();
      emit(state.copyWith(
        orders: list,
        isLoadingOrders: false,
      ));
    } catch (_) {
      emit(state.copyWith(isLoadingOrders: false));
    }
  }

  Future<void> _onRepeatOrder(
    RepeatProfileOrder event,
    Emitter<ProfileState> emit,
  ) async {
    if (state.isRepeating) return;
    final rawItems = (event.order['items'] as List?) ?? const [];
    if (rawItems.isEmpty) {
      emit(state.copyWith(
        feedback: const ProfileFeedback(
          type: ProfileFeedbackType.info,
          message: 'Состав заказа недоступен для повтора',
        ),
      ));
      return;
    }

    emit(state.copyWith(isRepeating: true));
    try {
      final catalog = await _catalogRepository.getFoodItems();
      final catalogMap = {for (final f in catalog) f.id: f};
      int addedCount = 0;

      for (final raw in rawItems) {
        final pid = raw['product_id']?.toString() ?? '';
        final qty = (raw['quantity'] as num?)?.toInt() ?? 1;
        final product = catalogMap[pid];
        if (product != null &&
            product.isAvailable &&
            product.availableQuantity > 0) {
          final allowed =
              qty > product.availableQuantity ? product.availableQuantity : qty;
          for (int i = 0; i < allowed; i++) {
            _cartBloc.add(AddFoodToCart(product));
          }
          addedCount += allowed;
        }
      }

      if (addedCount > 0) {
        emit(state.copyWith(
          isRepeating: false,
          feedback: const ProfileFeedback(
            type: ProfileFeedbackType.navigateToCart,
          ),
        ));
      } else {
        emit(state.copyWith(
          isRepeating: false,
          feedback: const ProfileFeedback(
            type: ProfileFeedbackType.info,
            message: 'Товары из этого заказа сейчас закончились на складе',
          ),
        ));
      }
    } catch (_) {
      emit(state.copyWith(
        isRepeating: false,
        feedback: const ProfileFeedback(
          type: ProfileFeedbackType.error,
          message: 'Не удалось повторить заказ',
        ),
      ));
    }
  }

  void _onClearFeedback(
    ClearProfileFeedback event,
    Emitter<ProfileState> emit,
  ) {
    if (state.feedback.type != ProfileFeedbackType.none) {
      emit(state.copyWith(feedback: ProfileFeedback.empty));
    }
  }
}
