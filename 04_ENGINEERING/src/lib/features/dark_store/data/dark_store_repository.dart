import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/models/dark_store.dart';

class DarkStoreRepository {
  final String baseUrl;
  final http.Client client;

  DarkStoreRepository({
    required this.baseUrl,
    http.Client? client,
  }) : client = client ?? http.Client();

  Future<DarkStore> findNearest({
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.parse(
      '$baseUrl/api/v1/dark-stores/resolve',
    ).replace(
      queryParameters: {
        'lat': latitude.toString(),
        'lon': longitude.toString(),
      },
    );

    final response = await client.get(uri);

    if (response.statusCode == 404) {
      try {
        final errJson = jsonDecode(response.body) as Map<String, dynamic>;
        final reason = errJson['reason']?.toString() ?? '';
        final msg = errJson['message']?.toString() ?? '';
        if (reason == 'paused') {
          throw Exception('Даркстор временно закрыт');
        }
        if (reason == 'closed') {
          throw Exception(
              msg.isNotEmpty ? msg : 'Даркстор сейчас закрыт по расписанию');
        }
      } catch (e) {
        if (e is Exception && e.toString().contains('Даркстор')) {
          rethrow;
        }
      }
      throw Exception(
        'По этому адресу доставка недоступна',
      );
    }

    if (response.statusCode != 200) {
      throw Exception(
        'Не удалось определить dark store',
      );
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;

    return DarkStore.fromJson(json);
  }
}
