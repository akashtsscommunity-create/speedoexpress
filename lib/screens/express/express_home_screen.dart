import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../models/google_location.dart';
import '../../models/booking.dart';
import '../../services/supabase_service.dart';
import '../../widgets/time_picker_dialog.dart';
import 'edit_location_screen.dart';
import '../../state/supabase_providers.dart';

// Provides the active bookings stream directly from the repository
final activeBookingsStreamProvider = StreamProvider.autoDispose<List<Booking>>((ref) {
  return ref.watch(supabaseRepositoryProvider).getActiveBookingsStream();
});

class Stop {
  final int id;
  GoogleLocation? location;
  bool showReceiverDetails;
  String receiverName;
  String receiverPhone;

  Stop({
    required this.id,
    this.location,
    this.showReceiverDetails = false,
    this.receiverName = '',
    this.receiverPhone = '',
  });
}

class ExpressHomeScreen extends ConsumerStatefulWidget {
  const ExpressHomeScreen({super.key});

  @override
  ConsumerState<ExpressHomeScreen> createState() => _ExpressHomeScreenState();
}

class _ExpressHomeScreenState extends ConsumerState<ExpressHomeScreen> with SingleTickerProviderStateMixin {
  String selectedCategory = 'Household or Personal Goods';
  bool scheduleLater = false;
  List<Stop> stops = [];
  GoogleLocation? source;
  DateTime? scheduledTime;

  bool showSenderDetails = false;
  VehicleType? selectedVehicle;
  late AnimationController _animationController;
  final ScrollController _vehicleScrollController = ScrollController();

  final Color primaryOrange = const Color(0xFFF05C14);
  final Color greenColor = const Color(0xFF00A651);
  final Color lightOrange = const Color(0xFFFFF7F2);
  final Color darkOrange = const Color(0xFFC24204);

  final List<String> categories = [
    'Household or Personal Goods',
    'General Commercial Material',
    'E-commerce',
    'Construction',
    'Fragile',
    'More'
  ];
  final List<String> allCategories = [
    'Household or Personal Goods',
    'General Commercial Material',
    'E-commerce',
    'Construction',
    'Fragile',
    'Bulk Goods / Stock Transfer',
    'Courier Shipment',
    'Electronics',
    'Furniture',
    'Medicines',
    'Food & Grocery',
    'Industrial Material',
  ];

  Future<String?> _showCategoryPicker() {
    return showDialog<String>(
      context: context,
      builder: (context) {
        String search = '';
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final filtered = allCategories
                .where((item) => item.toLowerCase().contains(search.toLowerCase()))
                .toList();

            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: SizedBox(
                width: 450,
                height: 500,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: "Search...",
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onChanged: (value) {
                          setDialogState(() => search = value);
                        },
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (_, index) {
                          final item = filtered[index];
                          return ListTile(
                            title: Text(item.tr(), style: const TextStyle(fontWeight: FontWeight.w600)),
                            onTap: () => Navigator.pop(context, item),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String? customCategory;
  double routeDistanceKm = 0;
  double routeDurationMin = 0;
  bool isLoadingRoute = false;

  // Backend Pricing Variables
  int? backendPricePaise;
  bool isCalculatingPrice = false;

  @override
  void initState() {
    super.initState();
    stops = [Stop(id: 1)];
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _animationController.dispose();
    _vehicleScrollController.dispose();
    super.dispose();
  }

  Future<void> _selectScheduleTime() async {
    final result = await showDialog<TimePickerDialogResult>(
      context: context,
      builder: (context) => const CustomTimePickerDialog(),
    );
    if (result != null) {
      setState(() {
        scheduledTime = result.untilUtc.toLocal();
      });
    }
  }

  Future<void> _fetchBackendPrice() async {
    if (routeDistanceKm <= 0 || selectedVehicle == null) {
      setState(() => backendPricePaise = null);
      return;
    }

    setState(() => isCalculatingPrice = true);
    try {
      final double distanceMeters = routeDistanceKm * 1000;
      final pricePaise = await ref.read(supabaseRepositoryProvider).calculatePrice(
        distanceMeters,
        selectedVehicle!.name,
      );
      if (mounted) {
        setState(() {
          backendPricePaise = pricePaise;
          isCalculatingPrice = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => isCalculatingPrice = false);
        // We will fallback to the local price if it fails
      }
    }
  }

  Future<void> _recalculateRouteIfNeeded({bool force = false}) async {
    final start = source;
    final end = stops.last.location;
    if (start != null && end != null && start.position != null && end.position != null) {
      if (!force && end.routeDistanceKm != null && end.routeDurationMin != null) {
        setState(() {
          routeDistanceKm = end.routeDistanceKm!;
          routeDurationMin = end.routeDurationMin!;
        });
        _fetchBackendPrice();
        return;
      }

      setState(() => isLoadingRoute = true);
      final scaffoldMessenger = ScaffoldMessenger.of(context);

      try {
        // Updated to use the Supabase edge function
        final route = await ref.read(supabaseRepositoryProvider).calculateRoute(
          pickupLat: start.position!.latitude,
          pickupLng: start.position!.longitude,
          dropLat: end.position!.latitude,
          dropLng: end.position!.longitude,
          vehicleType: selectedVehicle?.name,
        );

        if (mounted) {
          final distKm = route.distanceMeters / 1000;
          final durMin = route.durationSeconds / 60;

          setState(() {
            routeDistanceKm = distKm;
            routeDurationMin = durMin.toDouble();
            stops.last.location = end.copyWith(
              routeDistanceKm: distKm,
              routeDurationMin: durMin.toDouble(),
            );
          });

          _fetchBackendPrice();
        }
      } catch (e) {
        if (mounted) {
          scaffoldMessenger.showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.error_outline, color: Colors.white),
                  const SizedBox(width: 12),
                  Expanded(child: Text("failed_calculate_route".tr(args: [e.toString()]))),
                ],
              ),
              backgroundColor: Colors.red.shade400,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => isLoadingRoute = false);
        }
      }
    } else {
      setState(() {
        routeDistanceKm = 0.0;
        routeDurationMin = 0.0;
        backendPricePaise = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    context.locale; // Ensure rebuild on locale change
    final activeBookings = ref.watch(activeBookingsStreamProvider);

    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 100),
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTimelineSection(),
                    const Divider(height: 1, thickness: 1),
                    if (source != null && stops.last.location != null) ...[
                      _buildVehicleSection(),
                      const Divider(height: 1, thickness: 1),
                    ] else ...[
                      Container(
                        margin: const EdgeInsets.all(16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.orange.shade100),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.location_on_outlined),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'select_pickup_drop'.tr(),
                                style: const TextStyle(fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    _buildCategorySection(),
                    _buildScheduleToggle(),
                    _buildBottomSummary(),
                  ],
                ),
              ),
            ],
          ),
        ),
        activeBookings.when(
          data: (bookings) => bookings.isNotEmpty
              ? Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: _buildActiveDeliveriesIndicator(bookings),
          )
              : const SizedBox.shrink(),
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildActiveDeliveriesIndicator(List<Booking> bookings) {
    return GestureDetector(
      onTap: () {
        // Navigate to trackings or active deliveries screen
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 15,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(color: primaryOrange.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: lightOrange,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.local_shipping, color: primaryOrange, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "active_deliveries".tr(),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  Text(
                    "${bookings.length} ${bookings.length == 1 ? 'delivery'.tr() : 'deliveries'.tr()} in progress",
                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }

  String _formatDuration(double minutes) {
    if (minutes < 1) return "1_min".tr();
    final int mins = minutes.round();
    if (mins < 60) {
      return "mins_count".tr(args: [mins.toString()]);
    } else {
      final int hrs = mins ~/ 60;
      final int remainingMins = mins % 60;
      if (remainingMins == 0) {
        return "hrs_count".tr(args: [hrs.toString()]);
      }
      return "${"hrs_count".tr(args: [hrs.toString()])} ${"mins_count".tr(args: [remainingMins.toString()])}";
    }
  }

  Widget _buildTimelineSection() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          _buildTimelineItem(
            isFirst: true,
            isLast: false,
            dotColor: greenColor,
            location: source,
            label: "pickup_location".tr(),
            hintText: "where_pickup".tr(),
            onTap: () async {
              final loc = await Navigator.push<GoogleLocation>(
                context,
                MaterialPageRoute(builder: (_) => EditLocationScreen(initialValue: source?.areaDetails ?? "", mode: 1)),
              );
              if (loc != null) {
                setState(() => source = loc);
                _recalculateRouteIfNeeded(force: true);
              }
            },
            onClear: () => setState(() {
              source = null;
              routeDistanceKm = 0.0;
              routeDurationMin = 0.0;
              backendPricePaise = null;
            }),
            showDetails: showSenderDetails,
            onToggleDetails: () => setState(() => showSenderDetails = !showSenderDetails),
            detailsText: "sender_details".tr(),
            detailsHint: "add_sender_name_phone".tr(),
          ),

          _buildAddStopTimelineItem(),

          ...stops.asMap().entries.map((entry) {
            final index = entry.key;
            final stop = entry.value;
            final isLast = index == stops.length - 1;
            return _buildTimelineItem(
              isFirst: false,
              isLast: isLast,
              dotColor: isLast ? primaryOrange : Colors.orange[300]!,
              location: stop.location,
              label: isLast ? "drop_off_location".tr() : "${"stop".tr()} ${index + 1}",
              hintText: isLast ? "where_drop".tr() : "add_stop_location".tr(),
              onTap: () async {
                final loc = await Navigator.push<GoogleLocation>(
                  context,
                  MaterialPageRoute(builder: (_) => EditLocationScreen(
                    initialValue: stop.location?.areaDetails ?? "",
                    mode: 2,
                    pickupPosition: source?.position,
                  )),
                );
                if (loc != null) {
                  setState(() => stop.location = loc);
                  _recalculateRouteIfNeeded();
                }
              },
              onClear: () {
                if (stops.length > 1) {
                  setState(() => stops.removeAt(index));
                  _recalculateRouteIfNeeded(force: true);
                } else {
                  setState(() {
                    stop.location = null;
                    routeDistanceKm = 0.0;
                    routeDurationMin = 0.0;
                    backendPricePaise = null;
                  });
                }
              },
              showDetails: stop.showReceiverDetails,
              onToggleDetails: () => setState(() => stop.showReceiverDetails = !stop.showReceiverDetails),
              detailsText: "receiver_details".tr(),
              detailsHint: "add_receiver_name_phone".tr(),
              showDelete: !isLast && stops.length > 1,
              onDelete: () {
                setState(() => stops.removeAt(index));
                _recalculateRouteIfNeeded(force: true);
              },
            );
          }),
        ],
      ),
    );
  }

  Widget _buildTimelineItem({
    required bool isFirst,
    required bool isLast,
    required Color dotColor,
    required GoogleLocation? location,
    required String label,
    required String hintText,
    required VoidCallback onTap,
    required VoidCallback onClear,
    required bool showDetails,
    required VoidCallback onToggleDetails,
    required String detailsText,
    required String detailsHint,
    bool showDelete = false,
    VoidCallback? onDelete,
  }) {
    return Stack(
      children: [
        if (!isLast)
          Positioned(
            top: 30,
            bottom: 0,
            left: 7,
            child: Container(
              width: 2,
              color: Colors.grey[200],
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 16,
              child: Column(
                children: [
                  Container(
                    width: 16,
                    height: 16,
                    margin: const EdgeInsets.only(top: 14),
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: dotColor.withValues(alpha: 0.3),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: location != null ? primaryOrange.withValues(alpha: 0.3) : Colors.grey[200]!,
                          width: location != null ? 1.5 : 1,
                        ),
                        boxShadow: location != null
                            ? [
                          BoxShadow(
                            color: primaryOrange.withValues(alpha: 0.05),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          )
                        ]
                            : null,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            location != null ? Icons.location_on : Icons.add_location_alt,
                            size: 18,
                            color: location != null ? primaryOrange : Colors.grey[400],
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: GestureDetector(
                              onTap: onTap,
                              child: Text(
                                location?.areaDetails ?? hintText,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: location == null ? Colors.grey[500] : Colors.black87,
                                  fontWeight: location == null ? FontWeight.normal : FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          if (location != null) ...[
                            GestureDetector(
                              onTap: onClear,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                child: Icon(Icons.close, size: 16, color: Colors.grey[400]),
                              ),
                            ),
                          ],
                          if (showDelete)
                            GestureDetector(
                              onTap: onDelete,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                margin: const EdgeInsets.only(left: 4),
                                child: Icon(Icons.delete_outline, size: 16, color: Colors.red[300]),
                              ),
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 8),

                    GestureDetector(
                      onTap: onToggleDetails,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Row(
                          children: [
                            Icon(
                              showDetails ? Icons.people_alt : Icons.people_outline,
                              size: 14,
                              color: showDetails ? primaryOrange : Colors.grey[500],
                            ),
                            const SizedBox(width: 6),
                            Text(
                              detailsText,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: showDetails ? primaryOrange : Colors.grey[500],
                                  fontWeight: showDetails ? FontWeight.w500 : FontWeight.normal),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              showDetails ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                              size: 14,
                              color: showDetails ? primaryOrange : Colors.grey[500],
                            ),
                          ],
                        ),
                      ),
                    ),

                    if (showDetails)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(top: 8, left: 8, right: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[200]!),
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final useVertical = constraints.maxWidth < 280;
                            final nameField = TextField(
                              decoration: InputDecoration(
                                hintText: "full_name_hint".tr(),
                                hintStyle: TextStyle(fontSize: 12, color: Colors.grey[400]),
                                isDense: true,
                                border: InputBorder.none,
                                filled: true,
                                fillColor: Colors.white,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: Colors.grey[200]!),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: primaryOrange, width: 1.5),
                                ),
                              ),
                              style: const TextStyle(fontSize: 13),
                            );

                            final phoneField = TextField(
                              decoration: InputDecoration(
                                hintText: "phone_number_hint".tr(),
                                hintStyle: TextStyle(fontSize: 12, color: Colors.grey[400]),
                                isDense: true,
                                border: InputBorder.none,
                                filled: true,
                                fillColor: Colors.white,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: Colors.grey[200]!),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: primaryOrange, width: 1.5),
                                ),
                              ),
                              style: const TextStyle(fontSize: 13),
                              keyboardType: TextInputType.phone,
                            );

                            if (useVertical) {
                              return Column(
                                children: [
                                  nameField,
                                  const SizedBox(height: 10),
                                  phoneField,
                                ],
                              );
                            }

                            return Row(
                              children: [
                                Expanded(child: nameField),
                                const SizedBox(width: 12),
                                Expanded(child: phoneField),
                              ],
                            );
                          },
                        ),
                      ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAddStopTimelineItem() {
    return Stack(
      children: [
        Positioned(
          top: 0,
          bottom: 0,
          left: 7,
          child: Container(
            width: 2,
            color: Colors.grey[200],
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(width: 16),
            const SizedBox(width: 16),
            GestureDetector(
              onTap: () {
                setState(() {
                  stops.insert(stops.length - 1, Stop(id: DateTime.now().millisecondsSinceEpoch));
                });
                _animationController.forward().then((_) => _animationController.reset());
              },
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_circle_outline, size: 16, color: primaryOrange),
                    const SizedBox(width: 6),
                    Text(
                      "add_stop".tr(),
                      style: TextStyle(fontSize: 12, color: primaryOrange, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

 Widget _buildVehicleSection() {
   final vehiclesAsync = ref.watch(vehiclesProvider);

   return Padding(
     padding: const EdgeInsets.all(16),
     child: Column(
       crossAxisAlignment: CrossAxisAlignment.start,
       children: [
         Row(
           mainAxisAlignment:
           MainAxisAlignment.spaceBetween,
           children: [
             Text(
               "select_vehicle".tr(),
               style: const TextStyle(
                 fontWeight: FontWeight.bold,
                 fontSize: 16,
               ),
             ),
             if (!isLoadingRoute)
               Container(
                 padding: const EdgeInsets.symmetric(
                   horizontal: 10,
                   vertical: 6,
                 ),
                 decoration: BoxDecoration(
                   color: lightOrange,
                   borderRadius:
                   BorderRadius.circular(12),
                 ),
                 child: Row(
                   children: [
                     Icon(
                       Icons.route,
                       color: primaryOrange,
                       size: 14,
                     ),
                     const SizedBox(width: 4),
                     Text(
                       "${routeDistanceKm.toStringAsFixed(1)} km • ${_formatDuration(routeDurationMin)}",
                       style: TextStyle(
                         color: primaryOrange,
                         fontWeight: FontWeight.bold,
                         fontSize: 11,
                       ),
                     ),
                   ],
                 ),
               ),
           ],
         ),

         const SizedBox(height: 16),

         vehiclesAsync.when(
           loading: () => _buildVehicleSkeleton(),

           error: (error, _) => Container(
             width: double.infinity,
             padding: const EdgeInsets.all(20),
             decoration: BoxDecoration(
               color: Colors.red.shade50,
               borderRadius:
               BorderRadius.circular(12),
             ),
             child: Column(
               children: [
                 Icon(
                   Icons.error_outline,
                   color: Colors.red.shade400,
                 ),
                 const SizedBox(height: 8),
                 Text(
                   error.toString(),
                   textAlign: TextAlign.center,
                 ),
               ],
             ),
           ),

           data: (vehicles) {
             if (vehicles.isEmpty) {
               return Container(
                 width: double.infinity,
                 padding: const EdgeInsets.all(24),
                 decoration: BoxDecoration(
                   color: Colors.grey.shade100,
                   borderRadius:
                   BorderRadius.circular(12),
                 ),
                 child: Column(
                   children: [
                     Icon(
                       Icons.local_shipping_outlined,
                       color: Colors.grey.shade400,
                       size: 40,
                     ),
                     const SizedBox(height: 8),
                     const Text(
                       "No vehicles available",
                     ),
                   ],
                 ),
               );
             }

             if (selectedVehicle == null) {
               WidgetsBinding.instance
                   .addPostFrameCallback((_) {
                 if (mounted) {
                   setState(() {
                     selectedVehicle = vehicles.first;
                   });
                   _fetchBackendPrice();
                 }
               });
             }

             return ListView.separated(
               itemCount: vehicles.length,
               shrinkWrap: true,
               physics:
               const NeverScrollableScrollPhysics(),
               separatorBuilder:
                   (_, __) => const SizedBox(height: 12),
               itemBuilder: (context, index) {
                 final vehicle = vehicles[index];

                 final isSelected =
                     selectedVehicle!.id == vehicle.id;

                 final int displayPrice =
                 (isSelected &&
                     backendPricePaise !=
                         null)
                     ? (backendPricePaise! /
                     100)
                     .round()
                     : vehicle
                     .getCalculatedPrice(
                     routeDistanceKm);

                 return InkWell(
                   borderRadius:
                   BorderRadius.circular(18),
                   onTap: () {
                     setState(() {
                       selectedVehicle = vehicle;
                     });

                     _fetchBackendPrice();

                     HapticFeedback
                         .selectionClick();
                   },
                   child: AnimatedContainer(
                     duration:
                     const Duration(
                         milliseconds:
                         250),
                     padding:
                     const EdgeInsets.all(
                         14),
                     decoration:
                     BoxDecoration(
                       color: isSelected
                           ? const Color(
                           0xFFF5EFE7)
                           : Colors.white,
                       borderRadius:
                       BorderRadius
                           .circular(
                           18),
                       border:
                       Border.all(
                         color:
                         isSelected
                             ? primaryOrange
                             .withValues(
                             alpha:
                             0.25)
                             : Colors
                             .grey
                             .shade200,
                         width:
                         isSelected
                             ? 1.5
                             : 1,
                       ),
                       boxShadow:
                       isSelected
                           ? [
                         BoxShadow(
                           color: primaryOrange.withValues(
                               alpha:
                               0.08),
                           blurRadius:
                           12,
                           offset:
                           const Offset(
                               0,
                               4),
                         )
                       ]
                           : [],
                     ),
                     child: Row(
                       children: [
                         Container(
                           width: 58,
                           height: 58,
                           decoration:
                           BoxDecoration(
                             color:
                             lightOrange,
                             borderRadius:
                             BorderRadius
                                 .circular(
                                 14),
                           ),
                           child: Icon(
                             getVehicleIcon(
                               vehicle
                                   .iconName,
                             ),
                             color:
                             primaryOrange,
                             size: 30,
                           ),
                         ),

                         const SizedBox(
                             width: 14),

                         Expanded(
                           child: Column(
                             crossAxisAlignment:
                             CrossAxisAlignment
                                 .start,
                             children: [
                               Row(
                                 children: [
                                   Expanded(
                                     child:
                                     Text(
                                       vehicle
                                           .name,
                                       style:
                                       const TextStyle(
                                         fontSize:
                                         16,
                                         fontWeight:
                                         FontWeight
                                             .bold,
                                       ),
                                     ),
                                   ),

                                   if (isSelected)
                                     Container(
                                       padding:
                                       const EdgeInsets.symmetric(
                                         horizontal:
                                         8,
                                         vertical:
                                         4,
                                       ),
                                       decoration:
                                       BoxDecoration(
                                         color:
                                         greenColor,
                                         borderRadius:
                                         BorderRadius.circular(
                                             20),
                                       ),
                                       child:
                                       const Text(
                                         "Selected",
                                         style:
                                         TextStyle(
                                           color:
                                           Colors.white,
                                           fontSize:
                                           10,
                                           fontWeight:
                                           FontWeight.bold,
                                         ),
                                       ),
                                     ),
                                 ],
                               ),

                               const SizedBox(
                                   height: 4),

                               Text(
                                 vehicle
                                     .capacity,
                                 style:
                                 TextStyle(
                                   color: Colors
                                       .grey
                                       .shade600,
                                   fontSize:
                                   13,
                                 ),
                               ),

                               if (vehicle
                                   .description
                                   .isNotEmpty) ...[
                                 const SizedBox(
                                     height:
                                     4),
                                 Text(
                                   vehicle
                                       .description,
                                   style:
                                   TextStyle(
                                     color: Colors
                                         .grey
                                         .shade500,
                                     fontSize:
                                     11,
                                   ),
                                 ),
                               ],
                             ],
                           ),
                         ),

                         const SizedBox(
                             width: 12),

                         Column(
                           crossAxisAlignment:
                           CrossAxisAlignment
                               .end,
                           children: [
                             if (isCalculatingPrice &&
                                 isSelected)
                               const SizedBox(
                                 height: 22,
                                 width: 22,
                                 child:
                                 CircularProgressIndicator(
                                   strokeWidth:
                                   2,
                                 ),
                               )
                             else
                               Text(
                                 "₹$displayPrice",
                                 style:
                                 const TextStyle(
                                   fontSize:
                                   22,
                                   fontWeight:
                                   FontWeight
                                       .w800,
                                 ),
                               ),

                             const SizedBox(
                                 height: 2),

                             Text(
                               "estimated"
                                   .tr(),
                               style:
                               TextStyle(
                                 color: Colors
                                     .grey
                                     .shade500,
                                 fontSize:
                                 10,
                               ),
                             ),
                           ],
                         ),
                       ],
                     ),
                   ),
                 );
               },
             );
           },
         ),
       ],
     ),
   );
 }
/*  Widget _buildVehicleCard(VehicleType vehicle) {
    final isSelected = selectedVehicle == vehicle;

    // Fallback to local calculation for unselected vehicles,
    // display backend exact price for the currently selected vehicle
    final int displayPrice = (isSelected && backendPricePaise != null)
        ? (backendPricePaise! / 100).round()
        : vehicle.getCalculatedPrice(routeDistanceKm);

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        setState(() => selectedVehicle = vehicle);
        _fetchBackendPrice();
        HapticFeedback.selectionClick();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF5EFE7) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? primaryOrange.withValues(alpha: 0.2) : Colors.grey.shade200,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 4),
                ],
              ),
              child: Icon(vehicle.icon, color: primaryOrange, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    vehicle.name.tr(),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    vehicle.capacity.tr(),
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            isCalculatingPrice && isSelected
                ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2)
            )
                : Text(
              "₹$displayPrice",
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }*/
  IconData getVehicleIcon(String? iconName) {
    switch (iconName) {
      case 'electric_rickshaw':
        return Icons.electric_rickshaw;

      case 'local_shipping':
        return Icons.local_shipping;

      case 'airport_shuttle':
        return Icons.airport_shuttle;

      case 'fire_truck':
        return Icons.fire_truck;

      case 'bus_alert':
        return Icons.bus_alert;

      default:
        return Icons.local_shipping;
    }
  }
  Widget _buildVehicleSkeleton() {
    return Column(
      children: List.generate(3, (index) => AnimatedBuilder(
        animation: _animationController,
        builder: (context, child) {
          final double opacity = 0.3 + 0.4 * _animationController.value;
          return Opacity(
            opacity: opacity,
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.grey.shade100),
              ),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 100,
                          height: 16,
                          decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(4)),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: 60,
                          height: 12,
                          decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(4)),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 50,
                    height: 20,
                    decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(4)),
                  ),
                ],
              ),
            ),
          );
        },
      )),
    );
  }

  Widget _buildCategorySection() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "what_sending".tr(),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ...categories.map((cat) {
                final isSelected = selectedCategory == cat;

                return GestureDetector(
                  onTap: () async {
                    if (cat == "More") {
                      final selected = await _showCategoryPicker();
                      if (selected != null) {
                        setState(() {
                          selectedCategory = selected;
                          customCategory = selected;
                        });
                      }
                    } else {
                      setState(() => selectedCategory = cat);
                    }
                    HapticFeedback.lightImpact();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected ? primaryOrange : Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isSelected ? primaryOrange : Colors.grey[300]!,
                        width: isSelected ? 0 : 1,
                      ),
                      boxShadow: isSelected
                          ? [BoxShadow(color: primaryOrange.withValues(alpha: 0.2), blurRadius: 6)]
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          cat.tr(),
                          style: TextStyle(
                            fontSize: 12,
                            color: isSelected ? Colors.white : Colors.grey[600],
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                        if (cat == "More") ...[
                          const SizedBox(width: 4),
                          Icon(Icons.keyboard_arrow_down, size: 16, color: isSelected ? Colors.white : Colors.grey[600]),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),

              if (customCategory != null && !categories.contains(customCategory))
                GestureDetector(
                  onTap: () async {
                    final selected = await _showCategoryPicker();
                    if (selected != null) {
                      setState(() {
                        selectedCategory = selected;
                        customCategory = selected;
                      });
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: selectedCategory == customCategory ? primaryOrange : Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: primaryOrange),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          customCategory!.tr(),
                          style: TextStyle(
                            fontSize: 12,
                            color: selectedCategory == customCategory ? Colors.white : primaryOrange,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.keyboard_arrow_down,
                          size: 16,
                          color: selectedCategory == customCategory ? Colors.white : primaryOrange,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleToggle() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Colors.grey[50]!, Colors.white],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: primaryOrange.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.schedule, color: primaryOrange, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("schedule_later".tr(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                if (scheduleLater && scheduledTime != null)
                  Text(
                    "Scheduled for: ${_formatDateTime(scheduledTime!)}",
                    style: TextStyle(fontSize: 11, color: primaryOrange),
                  ),
              ],
            ),
          ),
          Switch(
            value: scheduleLater,
            onChanged: (val) {
              setState(() => scheduleLater = val);
              if (val) _selectScheduleTime();
            },
            activeColor: primaryOrange,
            activeTrackColor: primaryOrange.withValues(alpha: 0.3),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    return 'scheduled_at'.tr(args: [
      '${dateTime.day}/${dateTime.month}/${dateTime.year}',
      '${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}'
    ]);
  }

  Widget _buildBottomSummary() {
    final isRouteReady = source != null && stops.last.location != null && !isLoadingRoute;

    int price = 0;
    if (isRouteReady) {
      price = backendPricePaise != null
          ? (backendPricePaise! / 100).round()
          : (selectedVehicle?.getCalculatedPrice(routeDistanceKm) ?? 0);
    }

    final gst = (price * 0.05).round();
    final total = price + gst;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
        border: Border(top: BorderSide(color: Colors.grey[200]!)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: greenColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.wallet, color: greenColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("pay_wallet".tr(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      Text("get_cashback".tr(), style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: greenColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    "recommended".tr(),
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),

          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text("₹$price", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text("+ ₹$gst GST", style: TextStyle(color: Colors.grey[500], fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                    Text("total".tr() + ": ₹$total", style: TextStyle(color: Colors.grey[600], fontSize: 13, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text("incl_taxes".tr(), style: TextStyle(color: Colors.grey[400], fontSize: 10), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: (isRouteReady && !isCalculatingPrice)
                    ? () => _showBookingDialog(total)
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: greenColor,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey[300],
                  disabledForegroundColor: Colors.grey[600],
                  elevation: 0,
                  minimumSize: const Size(0, 43),
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: isCalculatingPrice
                    ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)
                )
                    : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.bolt, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      isRouteReady ? "${'book_now'.tr()} • ₹$total" : "book_now".tr(),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showBookingDialog(int total) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.check_circle, color: greenColor, size: 28),
            const SizedBox(width: 10),
            Text("confirm_booking".tr()),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("${"pickup".tr()}: ${source?.areaDetails ?? 'not_set'.tr()}"),
            const SizedBox(height: 8),
            Text("${"drop_off".tr()}: ${stops.last.location?.areaDetails ?? 'not_set'.tr()}"),
            const SizedBox(height: 8),
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("${"total_amount".tr()}:", style: const TextStyle(fontWeight: FontWeight.bold)),
                Text("₹$total", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: primaryOrange)),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("cancel".tr()),
          ),
          ElevatedButton(
            onPressed: () async {
              final scaffoldMessenger = ScaffoldMessenger.of(context);
              Navigator.pop(context); // Close the dialog

              try {
                final double distanceMeters = routeDistanceKm * 1000;
                final String vehicleName = selectedVehicle?.name ?? '3 Wheeler';

                // Uses the updated Supabase Repository
                final booking = await ref.read(supabaseRepositoryProvider).createBooking(
                  vehicleType: vehicleName,
                  pickupAddress: source?.areaDetails ?? '',
                  dropoffAddress: stops.last.location?.areaDetails ?? '',
                  pickupLatitude: source?.position?.latitude ?? 0.0,
                  pickupLongitude: source?.position?.longitude ?? 0.0,
                  dropoffLatitude: stops.last.location?.position?.latitude ?? 0.0,
                  dropoffLongitude: stops.last.location?.position?.longitude ?? 0.0,
                  distanceMeters: distanceMeters,
                  pricePaise: total * 100, // Converts final calculation to paise
                );

                if (mounted) {
                  scaffoldMessenger.showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          const Icon(Icons.check_circle, color: Colors.white),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'booking_confirmed_with_est'.tr(args: [total.toStringAsFixed(2)]),
                            ),
                          ),
                        ],
                      ),
                      backgroundColor: greenColor,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      duration: const Duration(seconds: 3),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  scaffoldMessenger.showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.white),
                          const SizedBox(width: 12),
                          Expanded(child: Text("${'error_prefix'.tr()}: $e")),
                        ],
                      ),
                      backgroundColor: Colors.red.shade400,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryOrange,
              foregroundColor: Colors.white,
            ),
            child: Text("confirm_pay".tr()),
          ),
        ],
      ),
    );
  }
}