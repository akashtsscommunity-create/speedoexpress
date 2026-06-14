import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/driver_telemetry.dart';
import '../app/constant.dart';

class BookingTrackingService {
  final String wsBaseUrl; // e.g. ws://localhost:5001
  WebSocketChannel? _channel;

  // Stream Controllers for location updates and disconnection events
  final _telemetryController = StreamController<DriverTelemetry>.broadcast();
  final _driverDisconnectController = StreamController<String>.broadcast();

  BookingTrackingService({required this.wsBaseUrl});

  Stream<DriverTelemetry> get driverTelemetryStream => _telemetryController.stream;
  Stream<String> get driverDisconnectStream => _driverDisconnectController.stream;

  /// Connect to the live location room of a booking
  void connectToTrackingRoom(String bookingId, String userId) {
    final url = '$wsBaseUrl/ws/booking/$bookingId?userId=$userId';
    
    // Disconnect existing if any
    disconnect();

    _channel = WebSocketChannel.connect(Uri.parse(url));

    _channel!.stream.listen(
      (message) {
        try {
          final data = jsonDecode(message.toString());
          final type = data['type'];

          if (type == 'location_update') {
            final telemetry = DriverTelemetry.fromJson(data);
            _telemetryController.add(telemetry);
          } else if (type == 'participant_disconnect') {
            final disconnectedUserId = data['userId'] as String;
            _driverDisconnectController.add(disconnectedUserId);
          }
        } catch (e) {
          print('[WS Error] Failed parsing live tracking event: $e');
        }
      },
      onError: (error) {
        print('[WS Error] Connection error: $error');
      },
      onDone: () {
        print('[WS Info] Connection closed');
      },
    );
  }

  /// Disconnect from the room
  void disconnect() {
    _channel?.sink.close();
    _channel = null;
  }

  void dispose() {
    disconnect();
    _telemetryController.close();
    _driverDisconnectController.close();
  }
}

final bookingTrackingServiceProvider = Provider<BookingTrackingService>((ref) {
  final baseUrl = Constant.baseUrl;
  final wsUrl = baseUrl.replaceFirst('http://', 'ws://').replaceFirst('https://', 'wss://');
  return BookingTrackingService(wsBaseUrl: wsUrl);
});
