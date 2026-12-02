import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/repsi_palette.dart';
import '../../../../shared/widgets/repsi_button.dart';
import '../../../../shared/widgets/repsi_card.dart';
import '../../../personal/data/personal_repository.dart';
import '../../../personal/providers/personal_provider.dart';

/// Pure-Dart GPS math helpers (also unit-tested).
class GpsTrackerMath {
  static double haversineMeters(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371000.0;
    final dLat = _rad(lat2 - lat1);
    final dLon = _rad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat1)) * math.cos(_rad(lat2)) * math.sin(dLon / 2) * math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  static double _rad(double deg) => deg * (math.pi / 180.0);

  static String formatDuration(int seconds) {
    final hrs = seconds ~/ 3600;
    final mins = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;
    if (hrs > 0) {
      return '${hrs.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  static String formatPaceSecPerKm(int? secPerKm) {
    if (secPerKm == null || secPerKm <= 0 || secPerKm > 3600) return '--:--';
    final mins = secPerKm ~/ 60;
    final secs = secPerKm % 60;
    return '$mins:${secs.toString().padLeft(2, '0')} /km';
  }

  static int estimateCalories({required String activityType, required double distanceKm, required int durationSeconds}) {
    final hours = durationSeconds / 3600.0;
    final perKm = switch (activityType) {
      'walking' => 52.0,
      'hiking' => 68.0,
      'cycling' => 28.0,
      _ => 65.0, // running / jogging
    };
    if (distanceKm > 0.05) return (distanceKm * perKm).round();
    final perHour = switch (activityType) {
      'walking' => 240.0,
      'cycling' => 420.0,
      _ => 520.0,
    };
    return (hours * perHour).round();
  }
}

class RunningTrackerView extends ConsumerStatefulWidget {
  final String initialActivityType;

  const RunningTrackerView({super.key, this.initialActivityType = 'walking'});

  @override
  ConsumerState<RunningTrackerView> createState() => _RunningTrackerViewState();
}

class _RunningTrackerViewState extends ConsumerState<RunningTrackerView> {
  static const _activityOptions = [
    ('walking', 'Walk', LucideIcons.footprints),
    ('running', 'Run', LucideIcons.zap),
    ('jogging', 'Jog', LucideIcons.activity),
    ('hiking', 'Hike', LucideIcons.mountain),
    ('cycling', 'Cycle', LucideIcons.bike),
  ];

  late String _activityType = widget.initialActivityType;
  final MapController _mapController = MapController();

  bool _recording = false;
  bool _paused = false;
  bool _saving = false;
  int _secondsElapsed = 0;
  double _distanceMeters = 0.0;
  double _elevationGainM = 0.0;
  double? _lastAltitude;
  int? _currentPaceSecPerKm;
  int? _bestPaceSecPerKm;
  DateTime? _startedAt;
  DateTime? _lastPointAt;
  String _gpsStatus = 'Ready to track';
  String? _permissionIssue;

  final List<LatLng> _route = [];
  final List<Map<String, dynamic>> _routePointsPayload = [];
  Timer? _timer;
  StreamSubscription<Position>? _positionSub;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(personalFitnessProvider.notifier).refreshAll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _positionSub?.cancel();
    super.dispose();
  }

  Future<bool> _ensureLocationPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        setState(() {
          _gpsStatus = 'Location disabled';
          _permissionIssue = 'Location services are turned off on your device. Enable GPS to record outdoor routes.';
        });
      }
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      if (!mounted) return false;
      final consent = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Location Permission for Activity Tracking'),
          content: const Text(
            'REPSI uses your GPS location only while you actively record a walk, run, hike, or ride. '
            'No location is collected when an activity is not running, and your routes are private by default.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not Now')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Continue')),
          ],
        ),
      );
      if (consent != true) return false;
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      if (mounted) {
        setState(() {
          _gpsStatus = 'Permission denied';
          _permissionIssue = 'Location permission is required to track outdoor distance and route.';
        });
      }
      return false;
    }

    if (permission == LocationPermission.deniedForever) {
      if (mounted) {
        setState(() {
          _gpsStatus = 'Permission blocked';
          _permissionIssue = 'Location permission was permanently denied. Enable it in Android App Settings.';
        });
      }
      return false;
    }

    if (mounted) {
      setState(() {
        _permissionIssue = null;
        _gpsStatus = 'Acquiring GPS…';
      });
    }
    return true;
  }

  Future<void> _startActivity() async {
    final ok = await _ensureLocationPermission();
    if (!ok) return;

    setState(() {
      _recording = true;
      _paused = false;
      _secondsElapsed = 0;
      _distanceMeters = 0.0;
      _elevationGainM = 0.0;
      _lastAltitude = null;
      _currentPaceSecPerKm = null;
      _bestPaceSecPerKm = null;
      _startedAt = DateTime.now();
      _lastPointAt = null;
      _route.clear();
      _routePointsPayload.clear();
      _gpsStatus = 'Acquiring GPS signal…';
    });

    _startTimersAndStream();
  }

  void _startTimersAndStream() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _paused || !_recording) return;
      setState(() => _secondsElapsed++);
    });

    _positionSub?.cancel();
    final LocationSettings locationSettings = (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
        ? AndroidSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 4,
            intervalDuration: const Duration(seconds: 2),
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'REPSI Activity Active',
              notificationText: 'Tracking your outdoor route and pace',
              enableWakeLock: true,
            ),
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 4,
          );

    _positionSub = Geolocator.getPositionStream(locationSettings: locationSettings).listen(
      _onPosition,
      onError: (_) {
        if (mounted) {
          setState(() => _gpsStatus = 'GPS signal interrupted');
        }
      },
    );
  }

  void _onPosition(Position pos) {
    if (!mounted || !_recording || _paused) return;
    // Ignore low-accuracy fixes (> 35 m) to avoid distance jumps indoors
    if (pos.accuracy > 35) {
      setState(() => _gpsStatus = 'Weak GPS (±${pos.accuracy.round()}m)');
      return;
    }

    final point = LatLng(pos.latitude, pos.longitude);
    final now = DateTime.now();

    setState(() {
      _gpsStatus = 'GPS Locked (±${pos.accuracy.round()}m)';
      if (_route.isNotEmpty) {
        final prev = _route.last;
        final segM = GpsTrackerMath.haversineMeters(prev.latitude, prev.longitude, point.latitude, point.longitude);
        if (segM >= 2.0 && segM < 150.0) {
          _distanceMeters += segM;
          if (_lastPointAt != null) {
            final dt = now.difference(_lastPointAt!).inSeconds;
            if (dt > 0 && segM > 1) {
              final pace = (dt / (segM / 1000.0)).round();
              if (pace >= 120 && pace <= 2400) {
                _currentPaceSecPerKm = pace;
                if (_bestPaceSecPerKm == null || pace < _bestPaceSecPerKm!) {
                  _bestPaceSecPerKm = pace;
                }
              }
            }
          }
        }
      }
      if (pos.altitude != 0 && _lastAltitude != null) {
        final gain = pos.altitude - _lastAltitude!;
        if (gain > 1.0 && gain < 40.0) {
          _elevationGainM += gain;
        }
      }
      if (pos.altitude != 0) _lastAltitude = pos.altitude;

      _route.add(point);
      _routePointsPayload.add({
        'lat': double.parse(pos.latitude.toStringAsFixed(6)),
        'lng': double.parse(pos.longitude.toStringAsFixed(6)),
        'ts': now.toUtc().toIso8601String(),
      });
      _lastPointAt = now;
    });

    try {
      _mapController.move(point, 16.0);
    } catch (_) {
      // Map controller may not be attached yet
    }
  }

  void _togglePause() {
    if (!_recording) return;
    setState(() {
      _paused = !_paused;
      _gpsStatus = _paused ? 'Paused' : 'Tracking resumed';
    });
  }

  Future<void> _cancelActivity() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard Activity?'),
        content: const Text('Are you sure you want to cancel and discard this recorded session?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep Tracking')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    _timer?.cancel();
    await _positionSub?.cancel();
    if (!mounted) return;
    setState(() {
      _recording = false;
      _paused = false;
      _secondsElapsed = 0;
      _distanceMeters = 0;
      _route.clear();
      _routePointsPayload.clear();
      _gpsStatus = 'Ready to track';
    });
  }

  Future<void> _finishActivity() async {
    if (_secondsElapsed < 5 && _distanceMeters < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Record at least a few seconds before finishing, or tap Cancel to discard.')),
      );
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Finish Activity?'),
        content: Text(
          'Distance: ${(_distanceMeters / 1000).toStringAsFixed(2)} km • '
          'Time: ${GpsTrackerMath.formatDuration(_secondsElapsed)}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Resume')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Finish & Review')),
        ],
      ),
    );
    if (confirm != true) return;

    _timer?.cancel();
    await _positionSub?.cancel();
    if (!mounted) return;
    setState(() {
      _recording = false;
      _paused = false;
    });

    await _showCompletionSheet();
  }

  Future<void> _showCompletionSheet() async {
    final defaultTitle = switch (_activityType) {
      'running' => 'Outdoor Run',
      'jogging' => 'Morning Jog',
      'hiking' => 'Outdoor Hike',
      'cycling' => 'Outdoor Ride',
      _ => 'Outdoor Walk',
    };
    final titleCtrl = TextEditingController(text: defaultTitle);
    final notesCtrl = TextEditingController();
    var isPrivate = true;

    final distKm = _distanceMeters / 1000.0;
    final avgPace = (distKm > 0.02 && _secondsElapsed > 0) ? (_secondsElapsed / distKm).round() : null;
    final calories = GpsTrackerMath.estimateCalories(
      activityType: _activityType,
      distanceKm: distKm,
      durationSeconds: _secondsElapsed,
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Activity Summary', style: AppTypography.headingMedium),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _SummaryStat(label: 'Distance', value: '${distKm.toStringAsFixed(2)} km'),
                    _SummaryStat(label: 'Duration', value: GpsTrackerMath.formatDuration(_secondsElapsed)),
                    _SummaryStat(label: 'Avg Pace', value: GpsTrackerMath.formatPaceSecPerKm(avgPace)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _SummaryStat(label: 'Est. Calories', value: '$calories kcal'),
                    _SummaryStat(label: 'Best Pace', value: GpsTrackerMath.formatPaceSecPerKm(_bestPaceSecPerKm)),
                    _SummaryStat(label: 'Elev. Gain', value: '${_elevationGainM.round()} m'),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Activity Title', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Notes (Optional)', border: OutlineInputBorder()),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: isPrivate,
                  onChanged: (v) => setSheet(() => isPrivate = v),
                  title: const Text('Keep activity & GPS route private'),
                ),
                const SizedBox(height: 12),
                RepsiButton(
                  text: _saving ? 'Saving…' : 'Save Activity',
                  isLoading: _saving,
                  isFullWidth: true,
                  onPressed: _saving
                      ? null
                      : () async {
                          setSheet(() => _saving = true);
                          final payload = {
                            'activity_type': _activityType == 'jogging' ? 'running' : _activityType,
                            if (_activityType == 'jogging') 'session_type': 'Jogging',
                            'title': titleCtrl.text.trim().isEmpty ? defaultTitle : titleCtrl.text.trim(),
                            'started_at': (_startedAt ?? DateTime.now()).toUtc().toIso8601String(),
                            'completed_at': DateTime.now().toUtc().toIso8601String(),
                            'duration_seconds': _secondsElapsed,
                            'distance_meters': double.parse(_distanceMeters.toStringAsFixed(1)),
                            if (avgPace != null) 'avg_pace_sec_per_km': avgPace,
                            'calories_kcal': calories.toDouble(),
                            'is_private': isPrivate,
                            if (notesCtrl.text.trim().isNotEmpty) 'notes': notesCtrl.text.trim(),
                            'metadata': {
                              if (_routePointsPayload.isNotEmpty) 'route_points': _routePointsPayload,
                              if (_bestPaceSecPerKm != null) 'best_pace_sec_per_km': _bestPaceSecPerKm,
                              'elevation_gain_m': _elevationGainM.round(),
                            },
                            'client_ref': 'gps-${DateTime.now().microsecondsSinceEpoch}',
                          };
                          final online = await ref.read(personalFitnessProvider.notifier).logActivity(payload);
                          if (!mounted) return;
                          setState(() {
                            _saving = false;
                            _secondsElapsed = 0;
                            _distanceMeters = 0;
                            _route.clear();
                            _routePointsPayload.clear();
                            _gpsStatus = 'Ready to track';
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                online
                                    ? 'Activity saved to your history!'
                                    : 'Saved offline — will sync automatically when online.',
                              ),
                            ),
                          );
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final personal = ref.watch(personalFitnessProvider);
    final outdoorActivities = personal.activities
        .where((a) => const {'walking', 'running', 'hiking', 'cycling'}.contains(a['activity_type']))
        .toList();

    final distKm = _distanceMeters / 1000.0;
    final avgPace = (distKm > 0.02 && _secondsElapsed > 0) ? (_secondsElapsed / distKm).round() : null;
    final calories = GpsTrackerMath.estimateCalories(
      activityType: _activityType,
      distanceKm: distKm,
      durationSeconds: _secondsElapsed,
    );

    final mapCenter = _route.isNotEmpty ? _route.last : const LatLng(13.0827, 80.2707);

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        elevation: 0,
        title: Text('Outdoor GPS Tracker', style: AppTypography.headingMedium.copyWith(color: p.text)),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: _recording ? AppColors.successSoft : p.surfaceSubtle,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  LucideIcons.navigation,
                  size: 13,
                  color: _recording ? AppColors.success : p.textSecondary,
                ),
                const SizedBox(width: 5),
                Text(
                  _gpsStatus,
                  style: AppTypography.caption.copyWith(
                    color: _recording ? AppColors.success : p.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 8, AppSpacing.pageHorizontalPadding, 28),
        children: [
          if (!_recording) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final opt in _activityOptions) ...[
                    ChoiceChip(
                      avatar: Icon(opt.$3, size: 15),
                      label: Text(opt.$2),
                      selected: _activityType == opt.$1,
                      onSelected: (_) => setState(() => _activityType = opt.$1),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_permissionIssue != null) ...[
            RepsiCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_permissionIssue!, style: AppTypography.bodySmall.copyWith(color: p.error)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                        onPressed: () => Geolocator.openLocationSettings(),
                        child: const Text('Location Settings'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                        onPressed: () => Geolocator.openAppSettings(),
                        child: const Text('App Permissions'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 220,
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(initialCenter: mapCenter, initialZoom: 15),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'app.repsi.mobile',
                  ),
                  if (_route.length >= 2)
                    PolylineLayer(
                      polylines: [
                        Polyline(points: _route, color: AppColors.primary, strokeWidth: 4.5),
                      ],
                    ),
                  if (_route.isNotEmpty)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _route.last,
                          width: 24,
                          height: 24,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.border),
            ),
            child: Column(
              children: [
                Text(
                  distKm.toStringAsFixed(2),
                  style: AppTypography.heading.copyWith(fontSize: 48, color: p.text, fontWeight: FontWeight.w800),
                ),
                Text('KILOMETERS', style: AppTypography.caption.copyWith(color: p.textMuted, letterSpacing: 1.2)),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _LiveMetric(label: 'Duration', value: GpsTrackerMath.formatDuration(_secondsElapsed)),
                    _LiveMetric(label: 'Pace', value: GpsTrackerMath.formatPaceSecPerKm(_currentPaceSecPerKm ?? avgPace)),
                    _LiveMetric(label: 'Avg Pace', value: GpsTrackerMath.formatPaceSecPerKm(avgPace)),
                    _LiveMetric(label: 'Est. kcal', value: '$calories'),
                  ],
                ),
                const SizedBox(height: 18),
                if (!_recording)
                  RepsiButton(
                    text: 'Start ${_activityOptions.firstWhere((o) => o.$1 == _activityType).$2}',
                    isFullWidth: true,
                    size: RepsiButtonSize.large,
                    leadingIcon: const Icon(LucideIcons.play, size: 18),
                    onPressed: _startActivity,
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _togglePause,
                          icon: Icon(_paused ? LucideIcons.play : LucideIcons.pause, size: 18),
                          label: Text(_paused ? 'Resume' : 'Pause'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                          onPressed: _finishActivity,
                          icon: const Icon(LucideIcons.flag, size: 18),
                          label: const Text('Finish'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Cancel',
                        onPressed: _cancelActivity,
                        icon: Icon(LucideIcons.x, color: p.error),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Recent Outdoor Activities', style: AppTypography.headingSmall.copyWith(color: p.text)),
          const SizedBox(height: 8),
          if (outdoorActivities.isEmpty)
            RepsiCard(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No outdoor walks or runs recorded yet. Tap Start above to track your first route with GPS.',
                style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
              ),
            )
          else
            for (final act in outdoorActivities.take(15))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: RepsiCard(
                  onTap: () => _openActivityDetail(act),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(12)),
                        child: const Icon(LucideIcons.footprints, color: AppColors.primary, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              act['title']?.toString() ?? 'Outdoor Activity',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelLarge.copyWith(color: p.text),
                            ),
                            Text(
                              '${act['performed_on']} • ${GpsTrackerMath.formatDuration((act['duration_seconds'] as num?)?.toInt() ?? 0)}',
                              style: AppTypography.caption.copyWith(color: p.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${(((act['distance_meters'] as num?)?.toDouble() ?? 0) / 1000).toStringAsFixed(2)} km',
                            style: AppTypography.labelLarge.copyWith(color: AppColors.primary),
                          ),
                          Text(
                            GpsTrackerMath.formatPaceSecPerKm((act['avg_pace_sec_per_km'] as num?)?.toInt()),
                            style: AppTypography.caption.copyWith(color: p.textSecondary),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _openActivityDetail(Map<String, dynamic> act) async {
    final id = act['id']?.toString();
    if (id == null) return;
    final meta = act['metadata'] is Map ? Map<String, dynamic>.from(act['metadata'] as Map) : const <String, dynamic>{};
    final rawRoute = meta['route_points'] as List? ?? const [];
    final pts = rawRoute
        .whereType<Map>()
        .map((m) => LatLng((m['lat'] as num).toDouble(), (m['lng'] as num).toDouble()))
        .toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(act['title']?.toString() ?? 'Activity', style: AppTypography.headingMedium),
            const SizedBox(height: 6),
            Text(
              '${act['performed_on']} • ${act['is_private'] == false ? 'Shared' : 'Private'}',
              style: AppTypography.caption,
            ),
            if (pts.length >= 2) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  height: 160,
                  child: FlutterMap(
                    options: MapOptions(initialCenter: pts.first, initialZoom: 15),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'app.repsi.mobile',
                      ),
                      PolylineLayer(polylines: [Polyline(points: pts, color: AppColors.primary, strokeWidth: 4)]),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _SummaryStat(
                  label: 'Distance',
                  value: '${(((act['distance_meters'] as num?)?.toDouble() ?? 0) / 1000).toStringAsFixed(2)} km',
                ),
                _SummaryStat(
                  label: 'Duration',
                  value: GpsTrackerMath.formatDuration((act['duration_seconds'] as num?)?.toInt() ?? 0),
                ),
                _SummaryStat(
                  label: 'Calories',
                  value: '${(act['calories_kcal'] as num?)?.round() ?? 0} kcal',
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (pts.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () async {
                  await ref.read(personalRepositoryProvider).updateActivity(id, {'clear_route': true});
                  await ref.read(personalFitnessProvider.notifier).refreshAll();
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                icon: const Icon(LucideIcons.shieldOff, size: 16),
                label: const Text('Delete GPS Route Data (Keep Stats)'),
              ),
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              onPressed: () async {
                await ref.read(personalRepositoryProvider).deleteActivity(id);
                await ref.read(personalFitnessProvider.notifier).refreshAll();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              icon: const Icon(LucideIcons.trash2, size: 16),
              label: const Text('Delete Activity'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveMetric extends StatelessWidget {
  final String label;
  final String value;
  const _LiveMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        Text(value, style: AppTypography.headingSmall.copyWith(color: p.text, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(label, style: AppTypography.caption.copyWith(color: p.textSecondary)),
      ],
    );
  }
}

class _SummaryStat extends StatelessWidget {
  final String label;
  final String value;
  const _SummaryStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: AppTypography.headingSmall.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(label, style: AppTypography.caption),
      ],
    );
  }
}
