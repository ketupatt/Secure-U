import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_colors.dart';

class SosScreen extends StatefulWidget {
  const SosScreen({super.key});

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> {
  bool isLoading = false;
  bool isActivated = false;

  Position? currentPosition;
  String? errorMessage;
  String? savedSosId;
  String? savedSosReference;
  String _currentStatus = 'active';
  DateTime? _estimatedArrivalAt;
  StreamSubscription<List<Map<String, dynamic>>>? _sosSubscription;

  final SupabaseClient _db = Supabase.instance.client;

  // GET GPS LOCATION
  Future<Position?> _getCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception('Please enable your location service.');
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission was not granted.');
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
  }

  // CAPTURE LOCATION AND SAVE THE SOS ALERT TO SUPABASE
  Future<void> _confirmSos() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final user = _db.auth.currentUser;
      if (user == null) {
        throw Exception('Please log in before activating SOS.');
      }

      final position = await _getCurrentLocation();

      if (position == null) {
        throw Exception('Unable to retrieve your current location.');
      }

      // The database generates the internal UUID, human-readable reference,
      // and timestamp. is_fyp_demo is required for the public FYP demo monitor.
      final row = await _db
          .from('SOSAlert')
          .insert({
            'user_id': user.id,
            'gpsLocation':
                '${position.latitude.toStringAsFixed(7)}, '
                '${position.longitude.toStringAsFixed(7)}',
            'latitude': position.latitude,
            'longitude': position.longitude,
            'accuracy_m': position.accuracy,
            'status': 'active',
            'is_fyp_demo': true,
          })
          .select('sosID, reference_code')
          .single();

      if (!mounted) return;

      setState(() {
        currentPosition = position;
        savedSosId = row['sosID']?.toString();
        savedSosReference = row['reference_code']?.toString();
        _currentStatus = 'active';
        _estimatedArrivalAt = null;
        isActivated = true;
        isLoading = false;
      });

      if (savedSosId != null) {
        _subscribeToSosUpdates(savedSosId!, user.id);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _subscribeToSosUpdates(String sosId, String userId) {
    _sosSubscription?.cancel();
    final updates = _db
        .from('SOSAlert')
        .stream(primaryKey: ['sosID'])
        .eq('sosID', sosId)
        .eq('user_id', userId);

    _sosSubscription = updates.listen(
      (rows) {
        if (!mounted || rows.isEmpty) return;
        final row = rows.first;
        final nextStatus = (row['status'] ?? 'active').toString();
        final etaText = row['estimated_arrival_at']?.toString();
        final eta = etaText == null ? null : DateTime.tryParse(etaText)?.toLocal();

        if (!mounted) return;
        setState(() {
          _currentStatus = nextStatus;
          _estimatedArrivalAt = eta;
          final reference = row['reference_code']?.toString();
          if (reference != null && reference.isNotEmpty) {
            savedSosReference = reference;
          }
        });
      },
      onError: (Object error) {
        debugPrint('SOS status realtime subscription failed: $error');
      },
    );
  }

  String _statusTitle() {
    switch (_currentStatus) {
      case 'acknowledged':
        return 'OSEM has acknowledged your SOS';
      case 'resolved':
        return 'Your SOS response is marked resolved';
      case 'cancelled':
        return 'This SOS alert was cancelled';
      default:
        return 'Your SOS alert is active';
    }
  }

  String _statusDescription() {
    switch (_currentStatus) {
      case 'acknowledged':
        return 'OSEM has received your emergency and is coordinating a response.';
      case 'resolved':
        return 'OSEM has marked this emergency response as resolved.';
      case 'cancelled':
        return 'This SOS alert is no longer active.';
      default:
        return 'Your emergency alert has been sent. Keep this screen available for response updates.';
    }
  }

  String _formatEta(DateTime value) {
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatMediumDate(value);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(value),
      alwaysUse24HourFormat: false,
    );
    return '$date · $time';
  }

  // CLOSE THE DIALOG BEFORE ACTIVATION; AFTER ACTIVATION, CANCEL THE
  // STUDENT'S OWN ACTIVE ALERT IN THE DATABASE.
  Future<void> _cancelSos() async {
    if (!isActivated || savedSosId == null) {
      Navigator.of(context).pop();
      return;
    }

    final user = _db.auth.currentUser;
    if (user == null) {
      setState(() {
        errorMessage = 'Your session has expired. Please log in again.';
      });
      return;
    }

    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final updated = await _db
          .from('SOSAlert')
          .update({
            'status': 'cancelled',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('sosID', savedSosId!)
          .eq('user_id', user.id)
          .eq('status', 'active')
          .select('sosID')
          .maybeSingle();

      if (updated == null) {
        throw Exception('This SOS alert is no longer active. OSEM may already have acknowledged it.');
      }

      await _sosSubscription?.cancel();
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        errorMessage =
            'Could not cancel this SOS alert. It may already have been '
            'acknowledged by OSEM. ${e.toString()}';
      });
    }
  }

  @override
  void dispose() {
    _sosSubscription?.cancel();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    final dialogHeight = MediaQuery.sizeOf(context).height * 0.88;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 430,
          maxHeight: dialogHeight,
        ),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppColors.dashboardSurface,
            borderRadius: BorderRadius.circular(25),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.20),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildEmergencyHeader(),
              Flexible(
                fit: FlexFit.loose,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  child: isActivated
                      ? _buildActivatedContent()
                      : _buildConfirmationContent(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // RED EMERGENCY HEADER, WITH THE SAME VISUAL HIERARCHY AS THE OSEM WEB ALERT.
  Widget _buildEmergencyHeader() {
    final isTerminal =
        _currentStatus == 'resolved' || _currentStatus == 'cancelled';
    final isAcknowledged = _currentStatus == 'acknowledged';

    final colors = _currentStatus == 'cancelled'
        ? const [Color(0xFF687570), Color(0xFF4E5C57)]
        : isTerminal || isAcknowledged
            ? const [Color(0xFF126B60), Color(0xFF0D514A)]
            : const [Color(0xFFC12B3A), Color(0xFF921B2B)];

    final title = !isActivated
        ? 'Emergency SOS'
        : _currentStatus == 'acknowledged'
            ? 'SOS acknowledged'
            : _currentStatus == 'resolved'
                ? 'SOS response resolved'
                : _currentStatus == 'cancelled'
                    ? 'SOS alert cancelled'
                    : 'SOS alert sent';

    final subtitle = !isActivated
        ? 'Confirm your emergency to share your location with OSEM.'
        : _currentStatus == 'acknowledged'
            ? 'OSEM has received your alert and is coordinating a response.'
            : _currentStatus == 'resolved'
                ? 'OSEM has marked this emergency response as resolved.'
                : _currentStatus == 'cancelled'
                    ? 'This emergency alert is no longer active.'
                    : 'Your alert has been submitted. Keep this screen available for updates.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 14, 19),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.20),
              ),
            ),
            child: Icon(
              isAcknowledged || isTerminal
                  ? Icons.verified_user_rounded
                  : Icons.warning_amber_rounded,
              color: Colors.white,
              size: 27,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isActivated ? 'EMERGENCY RESPONSE' : 'PRIORITY EMERGENCY',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.35,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.90),
                    fontSize: 10.5,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (!isActivated || isTerminal)
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              tooltip: 'Close',
              visualDensity: VisualDensity.compact,
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.13),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.24),
                  ),
                ),
              ),
              icon: const Icon(Icons.close_rounded, size: 19),
            )
          else
            const SizedBox(width: 4),
        ],
      ),
    );
  }

  // CONFIRMATION STATE
  Widget _buildConfirmationContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildNoticeCard(
          icon: Icons.emergency_rounded,
          iconColor: const Color(0xFFB42332),
          background: const Color(0xFFFFF1F1),
          title: 'Use SOS only for a real emergency',
          description:
              'When you activate SOS, SecureU will request your current GPS '
              'location and submit an emergency alert to OSEM.',
        ),
        const SizedBox(height: 14),
        _buildLocationPreparationCard(),
        if (errorMessage != null) ...[
          const SizedBox(height: 14),
          _buildError(),
        ],
        const SizedBox(height: 16),
        if (isLoading)
          _buildLoadingState()
        else
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _cancelSos,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    foregroundColor: AppColors.dashboardInk,
                    side: const BorderSide(color: Color(0xFFDDE5E2)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Not now',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: _buildPrimaryButton(
                  label: 'Activate SOS',
                  icon: Icons.sos_rounded,
                  onPressed: _confirmSos,
                  color: const Color(0xFFB42332),
                ),
              ),
            ],
          ),
        const SizedBox(height: 11),
        const Text(
          'Your location is only requested when you confirm activation.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.dashboardMuted,
            fontSize: 9.5,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildLocationPreparationCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F8F7),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.dashboardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: AppColors.dashboardMint,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.my_location_rounded,
              color: AppColors.dashboardPrimary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GPS location sharing',
                  style: TextStyle(
                    color: AppColors.dashboardInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Your current coordinates and GPS accuracy will be attached to the alert.',
                  style: TextStyle(
                    color: AppColors.dashboardMuted,
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ACTIVATED STATE
  Widget _buildActivatedContent() {
    final statusColor = _statusColor();
    final isActive = _currentStatus == 'active';
    final isAcknowledged = _currentStatus == 'acknowledged';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStatusCard(statusColor),
        const SizedBox(height: 14),
        _buildReferenceCard(),
        const SizedBox(height: 14),
        _buildSectionLabel(
          'REPORTED LOCATION',
          trailing: currentPosition == null ? null : 'GPS captured',
        ),
        const SizedBox(height: 8),
        _buildMap(),
        const SizedBox(height: 12),
        _buildLocationDetails(),
        if (isAcknowledged && _estimatedArrivalAt != null) ...[
          const SizedBox(height: 14),
          _buildEtaCard(),
        ],
        if (errorMessage != null) ...[
          const SizedBox(height: 14),
          _buildError(),
        ],
        const SizedBox(height: 18),
        if (isActive)
          _buildPrimaryButton(
            label: isLoading ? 'Cancelling alert...' : 'Cancel SOS alert',
            icon: Icons.cancel_outlined,
            onPressed: _cancelSos,
            color: const Color(0xFFB42332),
            isOutlined: true,
          )
        else
          _buildPrimaryButton(
            label: 'Close',
            icon: Icons.check_rounded,
            onPressed: () => Navigator.of(context).pop(),
            color: AppColors.dashboardPrimary,
          ),
        const SizedBox(height: 10),
        if (isActive)
          const Text(
            'If you are still in danger, keep the alert active and remain somewhere safe if possible.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.dashboardMuted,
              fontSize: 9.5,
              height: 1.4,
            ),
          ),
      ],
    );
  }

  Widget _buildStatusCard(Color statusColor) {
    final isActive = _currentStatus == 'active';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.075),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.18),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isActive
                  ? Icons.notifications_active_rounded
                  : _currentStatus == 'acknowledged'
                      ? Icons.verified_rounded
                      : _currentStatus == 'resolved'
                          ? Icons.check_circle_rounded
                          : Icons.cancel_rounded,
              color: statusColor,
              size: 21,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _statusTitle(),
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _buildStatusBadge(statusColor),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  _statusDescription(),
                  style: const TextStyle(
                    color: AppColors.dashboardMuted,
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),
                if (isActive) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Waiting for OSEM to acknowledge your emergency.',
                    style: TextStyle(
                      color: AppColors.dashboardInk,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (_currentStatus == 'acknowledged') ...[
                  const SizedBox(height: 8),
                  const Text(
                    'OSEM is coordinating a response.',
                    style: TextStyle(
                      color: AppColors.dashboardInk,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(Color color) {
    final label = _currentStatus == 'active'
        ? 'ACTIVE'
        : _currentStatus == 'acknowledged'
            ? 'ACKNOWLEDGED'
            : _currentStatus == 'resolved'
                ? 'RESOLVED'
                : 'CANCELLED';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 8,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.35,
        ),
      ),
    );
  }

  Widget _buildReferenceCard() {
    final reference = savedSosReference ?? savedSosId ?? 'Pending';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.dashboardBorder),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.confirmation_number_outlined,
            color: AppColors.dashboardPrimary,
            size: 20,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'SOS reference number',
              style: TextStyle(
                color: AppColors.dashboardMuted,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Flexible(
            child: Text(
              reference,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: AppColors.dashboardInk,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String label, {String? trailing}) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.dashboardMuted,
            fontSize: 9,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
        const Spacer(),
        if (trailing != null)
          Row(
            children: [
              const Icon(
                Icons.my_location_rounded,
                color: AppColors.dashboardPrimary,
                size: 12,
              ),
              const SizedBox(width: 4),
              Text(
                trailing,
                style: const TextStyle(
                  color: AppColors.dashboardPrimary,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildLocationDetails() {
    final position = currentPosition;
    if (position == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.dashboardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.location_on_rounded,
                color: AppColors.dashboardPrimary,
                size: 18,
              ),
              SizedBox(width: 7),
              Text(
                'Captured GPS details',
                style: TextStyle(
                  color: AppColors.dashboardInk,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          _buildCoordinateRow(
            'Latitude',
            position.latitude.toStringAsFixed(6),
          ),
          const SizedBox(height: 7),
          _buildCoordinateRow(
            'Longitude',
            position.longitude.toStringAsFixed(6),
          ),
          const SizedBox(height: 7),
          _buildCoordinateRow(
            'GPS accuracy',
            '±${position.accuracy.toStringAsFixed(1)} metres',
          ),
        ],
      ),
    );
  }

  Widget _buildCoordinateRow(String label, String value) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.dashboardMuted,
              fontSize: 10,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.dashboardInk,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildEtaCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.dashboardMint,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.access_time_rounded,
            color: AppColors.dashboardPrimary,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Estimated arrival',
                  style: TextStyle(
                    color: AppColors.dashboardMuted,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _formatEta(_estimatedArrivalAt!),
                  style: const TextStyle(
                    color: AppColors.dashboardPrimaryDark,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // REAL GPS MAP IS SHOWN ONLY AFTER LOCATION HAS BEEN CAPTURED.
  // The confirmation state intentionally does not show a campus-centre pin
  // that could be mistaken for the student's actual location.
  Widget _buildMap() {
    final position = currentPosition;
    if (position == null) return const SizedBox.shrink();

    final mapCenter = LatLng(position.latitude, position.longitude);

    return Container(
      height: 185,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.dashboardBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D103F3A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              options: MapOptions(
                initialCenter: mapCenter,
                initialZoom: 16,
                minZoom: 13,
                maxZoom: 19,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.secure_u',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: mapCenter,
                      width: 48,
                      height: 54,
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFFB42332).withValues(alpha: 0.13),
                          shape: BoxShape.circle,
                        ),
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: const Color(0xFFB42332),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x33000000),
                                blurRadius: 7,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            left: 10,
            top: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.my_location_rounded,
                    color: AppColors.dashboardPrimary,
                    size: 12,
                  ),
                  SizedBox(width: 5),
                  Text(
                    'Your reported location',
                    style: TextStyle(
                      color: AppColors.dashboardInk,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 7,
            bottom: 5,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
              color: Colors.white.withValues(alpha: 0.85),
              child: const Text(
                '© OpenStreetMap contributors',
                style: TextStyle(
                  color: Color(0xFF52615D),
                  fontSize: 7,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoticeCard({
    required IconData icon,
    required Color iconColor,
    required Color background,
    required String title,
    required String description,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: iconColor.withValues(alpha: 0.12)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: iconColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  description,
                  style: const TextStyle(
                    color: AppColors.dashboardInk,
                    fontSize: 10,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5F4),
        borderRadius: BorderRadius.circular(15),
      ),
      child: const Row(
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Color(0xFFB42332),
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Getting your GPS location and sending the SOS alert...',
              style: TextStyle(
                color: AppColors.dashboardInk,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF2C9CD)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Color(0xFFB42332),
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              errorMessage!,
              style: const TextStyle(
                color: Color(0xFF8F1D2B),
                fontSize: 10,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryButton({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
    required Color color,
    bool isOutlined = false,
  }) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: isOutlined
          ? BorderSide(color: color.withValues(alpha: 0.30), width: 1.2)
          : BorderSide.none,
    );

    if (isOutlined) {
      return SizedBox(
        width: double.infinity,
        height: 50,
        child: OutlinedButton.icon(
          onPressed: isLoading ? null : onPressed,
          icon: Icon(icon, size: 18),
          label: Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: color,
            side: BorderSide(color: color.withValues(alpha: 0.30), width: 1.2),
            shape: shape,
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 50,
      child: FilledButton.icon(
        onPressed: isLoading ? null : onPressed,
        icon: Icon(icon, size: 18),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          disabledBackgroundColor: color.withValues(alpha: 0.55),
          elevation: 2,
          shadowColor: color.withValues(alpha: 0.22),
          shape: shape,
        ),
      ),
    );
  }

  Color _statusColor() {
    switch (_currentStatus) {
      case 'acknowledged':
        return const Color(0xFF14786D);
      case 'resolved':
        return const Color(0xFF23845A);
      case 'cancelled':
        return const Color(0xFF77827F);
      default:
        return const Color(0xFFB42332);
    }
  }
}
