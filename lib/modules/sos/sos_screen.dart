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

  final SupabaseClient _db = Supabase.instance.client;

  static const LatLng campusLocation = LatLng(3.25307, 101.73636);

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

      // The database generates sosID and timestamp using their defaults.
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
          })
          .select('sosID')
          .single();

      if (!mounted) return;

      setState(() {
        currentPosition = position;
        savedSosId = row['sosID']?.toString();
        isActivated = true;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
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
      await _db
          .from('SOSAlert')
          .update({'status': 'cancelled'})
          .eq('sosID', savedSosId!)
          .eq('user_id', user.id)
          .eq('status', 'active');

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
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 390, maxHeight: 680),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF990000),
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 15,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: isActivated
                ? _buildActivatedContent()
                : _buildConfirmationContent(),
          ),
        ),
      ),
    );
  }

  // CONFIRMATION CONTENT
  Widget _buildConfirmationContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 5),
        const Text(
          'SOS Confirmation',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Do you want to activate SOS and share your '
          'location with OSEM?',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 20),
        _buildMap(),
        const SizedBox(height: 12),
        const Text(
          'Your current location will be requested after confirmation.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70, fontSize: 10),
        ),
        if (errorMessage != null) ...[
          const SizedBox(height: 12),
          _buildError(),
        ],
        const SizedBox(height: 20),
        if (isLoading)
          const Column(
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(height: 10),
              Text(
                'Retrieving location and saving SOS alert...',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white),
              ),
            ],
          )
        else
          Row(
            children: [
              Expanded(
                child: _buildButton(
                  'Confirm',
                  const Color(0xFFCC0000),
                  _confirmSos,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildButton(
                  'Cancel SOS',
                  AppColors.darkGreen,
                  _cancelSos,
                ),
              ),
            ],
          ),
      ],
    );
  }

  // ACTIVATED CONTENT
  Widget _buildActivatedContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 5),
        const Icon(Icons.check_circle, color: Colors.white, size: 42),
        const SizedBox(height: 10),
        const Text(
          'SOS Saved',
          style: TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Your emergency location and SOS alert have been saved '
          'to SecureU. OSEM can view the alert once its trusted '
          'monitoring connection is configured.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 12, height: 1.5),
        ),
        const SizedBox(height: 20),
        _buildMap(),
        const SizedBox(height: 15),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.location_on, color: AppColors.teal),
                  SizedBox(width: 6),
                  Text(
                    'Captured GPS Location',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Latitude: ${currentPosition!.latitude}',
                style: const TextStyle(fontSize: 10),
              ),
              const SizedBox(height: 5),
              Text(
                'Longitude: ${currentPosition!.longitude}',
                style: const TextStyle(fontSize: 10),
              ),
              const SizedBox(height: 5),
              Text(
                'Accuracy: ${currentPosition!.accuracy.toStringAsFixed(1)} metres',
                style: const TextStyle(fontSize: 10),
              ),
              if (savedSosId != null) ...[
                const SizedBox(height: 8),
                Text(
                  'SOS ID: $savedSosId',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (errorMessage != null) ...[
          const SizedBox(height: 12),
          _buildError(),
        ],
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: _buildButton(
            isLoading ? 'Cancelling...' : 'Cancel SOS',
            AppColors.darkGreen,
            _cancelSos,
          ),
        ),
      ],
    );
  }

  // MAP PREVIEW
  Widget _buildMap() {
    final mapCenter = currentPosition == null
        ? campusLocation
        : LatLng(currentPosition!.latitude, currentPosition!.longitude);

    return SizedBox(
      height: 190,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: FlutterMap(
          options: MapOptions(initialCenter: mapCenter, initialZoom: 16),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.secure_u',
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: mapCenter,
                  width: 45,
                  height: 45,
                  child: const Icon(
                    Icons.location_pin,
                    color: Color(0xFFB00020),
                    size: 40,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ERROR MESSAGE
  Widget _buildError() {
    return Container(
      padding: const EdgeInsets.all(10),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        errorMessage!,
        style: const TextStyle(color: Colors.red, fontSize: 11),
        textAlign: TextAlign.center,
      ),
    );
  }

  // REUSABLE BUTTON
  Widget _buildButton(String title, Color color, VoidCallback onTap) {
    return SizedBox(
      height: 43,
      child: ElevatedButton(
        onPressed: isLoading ? null : onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          disabledBackgroundColor: color.withValues(alpha: 0.6),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
