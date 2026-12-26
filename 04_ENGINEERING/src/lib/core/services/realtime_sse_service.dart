import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class RealtimeSseEvent {
  final String type;
  final String orderId;
  final String darkStoreId;

  const RealtimeSseEvent({
    required this.type,
    this.orderId = '',
    this.darkStoreId = '',
  });
}

class RealtimeSseService {
  final String streamUrl;
  final void Function(RealtimeSseEvent event) onEvent;

  http.Client? _client;
  StreamSubscription<String>? _sub;
  Timer? _reconnectTimer;
  bool _disposed = false;

  RealtimeSseService({
    required this.streamUrl,
    required this.onEvent,
  });

  void start() {
    _disposed = false;
    _connect();
  }

  Future<void> _connect() async {
    if (_disposed) return;
    _cleanupConnection();

    try {
      _client = http.Client();
      final request = http.Request('GET', Uri.parse(streamUrl));
      request.headers['Accept'] = 'text/event-stream';
      request.headers['Cache-Control'] = 'no-cache';

      final response = await _client!.send(request);
      if (_disposed) return;
      if (response.statusCode != 200) {
        _scheduleReconnect();
        return;
      }

      _sub = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (line) {
          if (!line.startsWith('data:')) return;
          final rawJson = line.substring(5).trim();
          if (rawJson.isEmpty) return;
          try {
            final map = jsonDecode(rawJson) as Map<String, dynamic>;
            final type = map['type']?.toString() ?? '';
            if (type.isNotEmpty && type != 'connected') {
              onEvent(
                RealtimeSseEvent(
                  type: type,
                  orderId: map['order_id']?.toString() ?? '',
                  darkStoreId: map['dark_store_id']?.toString() ?? '',
                ),
              );
            }
          } catch (_) {}
        },
        onError: (_) => _scheduleReconnect(),
        onDone: _scheduleReconnect,
        cancelOnError: true,
      );
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_disposed) return;
    _cleanupConnection();
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 3), _connect);
  }

  void _cleanupConnection() {
    _sub?.cancel();
    _sub = null;
    _client?.close();
    _client = null;
  }

  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _cleanupConnection();
  }
}
