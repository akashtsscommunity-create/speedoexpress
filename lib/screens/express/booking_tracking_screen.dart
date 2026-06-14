import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';
import '../../services/speedo_api_client.dart';
import '../../services/booking_tracking_service.dart';
import '../../models/booking.dart';
import '../../models/driver_telemetry.dart';
import '../../core/theme/app_colors.dart';

class BookingTrackingScreen extends StatefulWidget {
  final SpeedoApiClient apiClient;
  final BookingTrackingService trackingService;

  const BookingTrackingScreen({
    Key? key,
    required this.apiClient,
    required this.trackingService,
  }) : super(key: key);

  @override
  State<BookingTrackingScreen> createState() => _BookingTrackingScreenState();
}

class _BookingTrackingScreenState extends State<BookingTrackingScreen> with SingleTickerProviderStateMixin {
  Booking? _currentBooking;
  bool _isLoading = false;
  String _statusMessage = "Ready to request booking";
  DriverTelemetry? _driverLocation;
  late MapController _mapController;

  // Controllers for testing custom coordinates/details
  final TextEditingController _vehicleTypeController = TextEditingController(text: 'Tata Ace');
  final TextEditingController _pickupAddressController = TextEditingController(text: 'Bengaluru Center, Karnataka');
  final TextEditingController _dropoffAddressController = TextEditingController(text: 'Bengaluru Suburbs, Karnataka');
  final TextEditingController _pickupLatController = TextEditingController(text: '12.9716');
  final TextEditingController _pickupLngController = TextEditingController(text: '77.5946');
  final TextEditingController _dropoffLatController = TextEditingController(text: '12.9300');
  final TextEditingController _dropoffLngController = TextEditingController(text: '77.5600');
  final TextEditingController _distanceController = TextEditingController(text: '8000');

  // Animation controller for the radar scanning effect
  late AnimationController _radarController;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    // Listen to telemetry updates from driver
    widget.trackingService.driverTelemetryStream.listen((telemetry) {
      if (mounted) {
        setState(() {
          _driverLocation = telemetry;
          _statusMessage = "Driver matched & streaming live telemetry!";
          _radarController.stop();
        });
        
        // Center map to driver coordinates
        _mapController.move(
          LatLng(telemetry.latitude, telemetry.longitude),
          _mapController.camera.zoom,
        );
      }
    });

    // Listen to driver disconnect events
    widget.trackingService.driverDisconnectStream.listen((driverId) {
      if (mounted) {
        setState(() {
          _statusMessage = "Driver has disconnected from live tracking.";
        });
      }
    });
  }

  Future<void> _requestRide() async {
    setState(() {
      _isLoading = true;
      _statusMessage = "Finding nearest drivers...";
      _driverLocation = null;
    });
    _radarController.repeat();

    try {
      final double pLat = double.parse(_pickupLatController.text);
      final double pLng = double.parse(_pickupLngController.text);
      final double dLat = double.parse(_dropoffLatController.text);
      final double dLng = double.parse(_dropoffLngController.text);
      final double dist = double.parse(_distanceController.text);

      // Create ride request via REST Client
      final booking = await widget.apiClient.createBooking(
        vehicleType: _vehicleTypeController.text,
        pickupAddress: _pickupAddressController.text,
        dropoffAddress: _dropoffAddressController.text,
        pickupLatitude: pLat,
        pickupLongitude: pLng,
        dropoffLatitude: dLat,
        dropoffLongitude: dLng,
        distanceMeters: dist,
      );

      setState(() {
        _currentBooking = booking;
        _statusMessage = "Ride created: ID ${booking.id}. Awaiting driver match...";
      });

      // Connect WebSocket to receive driver location updates (using booking details)
      final currentUserId = Supabase.instance.client.auth.currentUser?.id ?? "anonymous-user";
      widget.trackingService.connectToTrackingRoom(
        booking.id,
        currentUserId,
      );

    } catch (e) {
      setState(() {
        _statusMessage = "Booking failed: $e";
        _radarController.stop();
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _cancelRide() async {
    if (_currentBooking == null) return;
    setState(() {
      _isLoading = true;
      _statusMessage = "Cancelling booking...";
    });

    try {
      final updatedBooking = await widget.apiClient.cancelBooking(_currentBooking!.id);
      widget.trackingService.disconnect();
      setState(() {
        _currentBooking = updatedBooking;
        _driverLocation = null;
        _statusMessage = "Booking cancelled successfully.";
        _radarController.stop();
      });
    } catch (e) {
      setState(() {
        _statusMessage = "Cancellation failed: $e";
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _radarController.dispose();
    widget.trackingService.disconnect();
    _vehicleTypeController.dispose();
    _pickupAddressController.dispose();
    _dropoffAddressController.dispose();
    _pickupLatController.dispose();
    _pickupLngController.dispose();
    _dropoffLatController.dispose();
    _dropoffLngController.dispose();
    _distanceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double pLat = double.tryParse(_pickupLatController.text) ?? 12.9716;
    final double pLng = double.tryParse(_pickupLngController.text) ?? 77.5946;
    final double dLat = double.tryParse(_dropoffLatController.text) ?? 12.9300;
    final double dLng = double.tryParse(_dropoffLngController.text) ?? 77.5600;

    return Scaffold(
      backgroundColor: AppColors.appBackground,
      appBar: AppBar(
        title: const Text(
          'SpeedoExpress Live Tracking',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
        ),
        backgroundColor: AppColors.primaryOrange,
        foregroundColor: Colors.white,
        elevation: 4,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 800;
          return isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 4,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24.0),
                        child: _buildControlsColumn(pLat, pLng, dLat, dLng),
                      ),
                    ),
                    Expanded(
                      flex: 6,
                      child: _buildMapSection(pLat, pLng, dLat, dLng),
                    ),
                  ],
                )
              : SingleChildScrollView(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: _buildControlsColumn(pLat, pLng, dLat, dLng),
                      ),
                      SizedBox(
                        height: 400,
                        child: _buildMapSection(pLat, pLng, dLat, dLng),
                      ),
                    ],
                  ),
                );
        },
      ),
      floatingActionButton: _currentBooking != null
          ? FloatingActionButton(
              onPressed: () => context.push('/chat/${_currentBooking!.id}'),
              backgroundColor: AppColors.primaryOrange,
              child: const Icon(Icons.chat_bubble, color: Colors.white),
            )
          : null,
    );
  }

  Widget _buildControlsColumn(double pLat, double pLng, double dLat, double dLng) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Status Alert Card
        _buildStatusCard(),
        const SizedBox(height: 20),

        if (_radarController.isAnimating) ...[
          _buildRadarAnimationWidget(),
          const SizedBox(height: 20),
        ],

        if (_driverLocation != null) ...[
          _buildTelemetryTelemetryCard(),
          const SizedBox(height: 20),
        ],

        // Request Settings Card
        Card(
          elevation: 3,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Booking Parameters",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryOrange,
                  ),
                ),
                const Divider(height: 20),
                _buildTextField(_vehicleTypeController, "Vehicle Type"),
                _buildTextField(_pickupAddressController, "Pickup Address"),
                _buildTextField(_dropoffAddressController, "Dropoff Address"),
                Row(
                  children: [
                    Expanded(child: _buildTextField(_pickupLatController, "Pickup Lat")),
                    const SizedBox(width: 10),
                    Expanded(child: _buildTextField(_pickupLngController, "Pickup Lng")),
                  ],
                ),
                Row(
                  children: [
                    Expanded(child: _buildTextField(_dropoffLatController, "Dropoff Lat")),
                    const SizedBox(width: 10),
                    Expanded(child: _buildTextField(_dropoffLngController, "Dropoff Lng")),
                  ],
                ),
                _buildTextField(_distanceController, "Distance (Meters)"),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Action Buttons
        Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: (_isLoading || _radarController.isAnimating || _driverLocation != null)
                    ? null
                    : _requestRide,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryOrange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 2,
                ),
                child: _isLoading && _currentBooking == null
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Text(
                        "Create Booking Request",
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
              ),
            ),
            if (_currentBooking != null && _currentBooking!.status != 'cancelled') ...[
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _cancelRide,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 2,
                  ),
                  child: const Text(
                    "Cancel Ride",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ]
          ],
        ),
      ],
    );
  }

  Widget _buildTextField(TextEditingController controller, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.authFieldBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.primaryOrange, width: 2),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    final bool isActive = _currentBooking != null;
    return Card(
      elevation: 2,
      color: isActive ? Colors.orange.shade50 : Colors.blue.shade50,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Icon(
              isActive ? Icons.local_shipping_rounded : Icons.info_outline,
              color: isActive ? AppColors.primaryOrange : AppColors.blue,
              size: 28,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isActive ? "Active Booking Status" : "System Status",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isActive ? AppColors.primaryOrange : AppColors.darkBlue,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _statusMessage,
                    style: const TextStyle(fontSize: 13, color: Colors.black87),
                  ),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildRadarAnimationWidget() {
    return Center(
      child: AnimatedBuilder(
        animation: _radarController,
        builder: (context, child) {
          return Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primaryOrange.withOpacity(0.15),
            ),
            alignment: Alignment.center,
            child: Stack(
              alignment: Alignment.center,
              children: List.generate(3, (index) {
                final double progress = (_radarController.value + index / 3) % 1.0;
                return Container(
                  width: 120 * progress,
                  height: 120 * progress,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primaryOrange.withOpacity(1.0 - progress),
                      width: 2,
                    ),
                  ),
                );
              }),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTelemetryTelemetryCard() {
    return Card(
      elevation: 4,
      shadowColor: Colors.blue.withOpacity(0.2),
      color: Colors.blue.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.blue, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.wifi_tethering, color: AppColors.darkBlue),
                SizedBox(width: 8),
                Text(
                  "LIVE DRIVER TELEMETRY",
                  style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.darkBlue, letterSpacing: 0.5),
                ),
              ],
            ),
            const Divider(color: AppColors.blue, height: 16),
            Text(
              "Latitude: ${_driverLocation!.latitude.toStringAsFixed(6)}",
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
            const SizedBox(height: 4),
            Text(
              "Longitude: ${_driverLocation!.longitude.toStringAsFixed(6)}",
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  "Heading Angle: ${_driverLocation!.heading.toStringAsFixed(1)}°",
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                ),
                const SizedBox(width: 8),
                Transform.rotate(
                  angle: _driverLocation!.heading * (3.14159 / 180),
                  child: const Icon(Icons.navigation, color: AppColors.primaryOrange, size: 16),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapSection(double pLat, double pLng, double dLat, double dLng) {
    final LatLng pickup = LatLng(pLat, pLng);
    final LatLng dropoff = LatLng(dLat, dLng);

    // List of markers
    final List<Marker> markers = [
      // Pickup marker
      Marker(
        point: pickup,
        width: 40,
        height: 40,
        child: const Icon(
          Icons.location_on,
          color: AppColors.success,
          size: 35,
        ),
      ),
      // Dropoff marker
      Marker(
        point: dropoff,
        width: 40,
        height: 40,
        child: const Icon(
          Icons.flag_rounded,
          color: AppColors.primaryOrange,
          size: 35,
        ),
      ),
    ];

    if (_driverLocation != null) {
      markers.add(
        Marker(
          point: LatLng(_driverLocation!.latitude, _driverLocation!.longitude),
          width: 45,
          height: 45,
          child: Transform.rotate(
            angle: _driverLocation!.heading * (3.14159 / 180),
            child: const Icon(
              Icons.navigation,
              color: AppColors.darkBlue,
              size: 38,
            ),
          ),
        ),
      );
    }

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: _driverLocation != null
            ? LatLng(_driverLocation!.latitude, _driverLocation!.longitude)
            : pickup,
        initialZoom: 13,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.speedoexpress.app',
        ),
        MarkerLayer(markers: markers),
      ],
    );
  }
}
