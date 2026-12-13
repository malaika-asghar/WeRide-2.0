

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../core/theme.dart';
import '../widgets/weride_bottom_nav.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool isSendingSOS = false;
  int unreadCount = 0;
  bool isRefreshing = false;

  List<Map<String, dynamic>> upcomingJourneys = [];
  bool isLoadingJourneys = true;
  String? journeysError;

  @override
  void initState() {
    super.initState();
    fetchUnreadCount();
    fetchUpcomingJourneys();
  }

  // FETCH UNREAD NOTIFICATIONS
  Future<void> fetchUnreadCount() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final token = await user.getIdToken(true);
      if (token == null) return;

      final response = await http.get(
        Uri.parse('http://127.0.0.1:8000/notifications'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode != 200) return;

      final data = jsonDecode(response.body);

      if (!mounted) return;

      setState(() {
        unreadCount = data['unread_count'] ?? 0;
      });
    } catch (e) {
      debugPrint('UNREAD COUNT ERROR: $e');
    }
  }

  // FETCH UPCOMING JOINED AND OFFERED RIDES
  Future<void> fetchUpcomingJourneys() async {
    if (!mounted) return;

    setState(() {
      isLoadingJourneys = true;
      journeysError = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please log in to view your journeys.');
      }

      final token = await user.getIdToken(true);

      if (token == null) {
        throw Exception('Could not authenticate your account.');
      }

      final headers = {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      };

      final responses = await Future.wait([
        http.get(
          Uri.parse('http://127.0.0.1:8000/bookings'),
          headers: headers,
        ),
        http.get(
          Uri.parse('http://127.0.0.1:8000/my-rides'),
          headers: headers,
        ),
      ]);

      if (responses[0].statusCode != 200 ||
          responses[1].statusCode != 200) {
        throw Exception('Could not load your upcoming journeys.');
      }

      final bookings = jsonDecode(responses[0].body) as List;
      final offers = jsonDecode(responses[1].body) as List;

      final List<Map<String, dynamic>> journeys = [];
      final now = DateTime.now();

      // JOINED RIDES
      for (final item in bookings) {
        final ride = Map<String, dynamic>.from(item);

        final departure = DateTime.tryParse(
          ride['departure_time'].toString(),
        )?.toLocal();

        final bookingStatus =
            ride['booking_status']?.toString() ?? 'confirmed';

        final rideStatus =
            ride['ride_status']?.toString() ?? 'active';

        if (departure != null &&
            departure.isAfter(now) &&
            bookingStatus == 'confirmed' &&
            rideStatus == 'active') {
          journeys.add({
            ...ride,
            '_type': 'Joined',
            '_departure': departure,
          });
        }
      }

      // OFFERED RIDES
      for (final item in offers) {
        final ride = Map<String, dynamic>.from(item);

        final departure = DateTime.tryParse(
          ride['departure_time'].toString(),
        )?.toLocal();

        final status = ride['status']?.toString() ?? 'active';

        if (departure != null &&
            departure.isAfter(now) &&
            status == 'active') {
          journeys.add({
            ...ride,
            '_type': 'Offered',
            '_departure': departure,
          });
        }
      }

      // SORT BY DEPARTURE TIME
      journeys.sort(
        (a, b) => (a['_departure'] as DateTime)
            .compareTo(b['_departure'] as DateTime),
      );

      if (!mounted) return;

      setState(() {
        upcomingJourneys = journeys;
        isLoadingJourneys = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        journeysError =
            e.toString().replaceFirst('Exception: ', '');
        isLoadingJourneys = false;
      });
    }
  }

  // SOS EMERGENCY
  Future<void> sendSOS() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Emergency SOS'),
        content: const Text(
          'Are you sure you want to trigger an SOS alert? '
          'This will record an emergency alert in the WeRide system.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Send SOS'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      isSendingSOS = true;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please log in again.');
      }

      final token = await user.getIdToken(true);

      if (token == null) {
        throw Exception('Could not authenticate your account.');
      }

      final response = await http.post(
        Uri.parse('http://127.0.0.1:8000/sos'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'ride_id': null,
          'message': 'Emergency SOS alert triggered',
        }),
      );

      final data = response.body.isNotEmpty
          ? jsonDecode(response.body)
          : {};

      if (response.statusCode != 201) {
        final message = data is Map
            ? data['detail']?.toString() ?? 'Could not send SOS alert.'
            : 'Could not send SOS alert.';

        throw Exception(message);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('SOS alert recorded successfully.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isSendingSOS = false;
        });
      }
    }
  }

  // REFRESH HOME
  Future<void> refreshHome() async {
    if (isRefreshing) return;

    setState(() {
      isRefreshing = true;
    });

    await Future.wait([
      fetchUnreadCount(),
      fetchUpcomingJourneys(),
    ]);

    if (!mounted) return;

    setState(() {
      isRefreshing = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Home screen refreshed.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  // OPEN NOTIFICATIONS
  Future<void> openNotifications() async {
    await Navigator.pushNamed(context, '/notifications');

    if (mounted) {
      fetchUnreadCount();
    }
  }

  // OPTIONS MENU
  void handleMenuSelection(String value) {
    switch (value) {
      case 'profile':
        Navigator.pushNamed(context, '/profile');
        break;

      case 'notifications':
        openNotifications();
        break;

      case 'refresh':
        refreshHome();
        break;
    }
  }

  // BUILD UPCOMING JOURNEY CARD
  Widget buildJourneyCard(Map<String, dynamic> journey) {
    final departure = journey['_departure'] as DateTime;
    final isOffered = journey['_type'] == 'Offered';

    final date =
        '${departure.day}/${departure.month}/${departure.year}';

    final hour =
        departure.hour % 12 == 0 ? 12 : departure.hour % 12;

    final minute = departure.minute.toString().padLeft(2, '0');
    final period = departure.hour >= 12 ? 'PM' : 'AM';

    final time = '$hour:$minute $period';

    final route =
        '${journey['origin'] ?? 'Unknown'} → ${journey['destination'] ?? 'Unknown'}';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WeRideColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isOffered
                    ? Icons.directions_car_rounded
                    : Icons.airline_seat_recline_normal,
                color: WeRideColors.primary,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  isOffered ? 'Your offered ride' : 'Your booked ride',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: WeRideColors.textPrimary,
                    fontSize: 14,
                  ),
                ),
              ),
              Text(
                isOffered ? 'OFFERED' : 'BOOKED',
                style: const TextStyle(
                  color: WeRideColors.primary,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            route,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: WeRideColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.calendar_month_outlined,
                size: 16,
                color: WeRideColors.textSecondary,
              ),
              const SizedBox(width: 5),
              Text(
                date,
                style: const TextStyle(
                  fontSize: 12,
                  color: WeRideColors.textSecondary,
                ),
              ),
              const SizedBox(width: 14),
              const Icon(
                Icons.access_time,
                size: 16,
                color: WeRideColors.textSecondary,
              ),
              const SizedBox(width: 5),
              Text(
                time,
                style: const TextStyle(
                  fontSize: 12,
                  color: WeRideColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Fuel contribution: Rs. ${journey['price_per_seat'] ?? 0}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: WeRideColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WeRideColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // HEADER
              Row(
                children: [
                  Container(
                    height: 43,
                    width: 43,
                    decoration: BoxDecoration(
                      color: WeRideColors.primary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.directions_car_filled_rounded,
                      color: Colors.white,
                      size: 25,
                    ),
                  ),
                  const SizedBox(width: 11),
                  const Text(
                    'WeRide',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      color: WeRideColors.textPrimary,
                    ),
                  ),
                  const Spacer(),

                  // OPTIONS MENU
                  PopupMenuButton<String>(
                    onSelected: handleMenuSelection,
                    icon: const Icon(
                      Icons.more_vert_rounded,
                      color: WeRideColors.textPrimary,
                    ),
                    tooltip: 'More options',
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    color: Colors.white,
                    itemBuilder: (context) => [
                      const PopupMenuItem<String>(
                        value: 'profile',
                        child: Row(
                          children: [
                            Icon(
                              Icons.person_outline_rounded,
                              color: WeRideColors.primary,
                              size: 21,
                            ),
                            SizedBox(width: 12),
                            Text('My Profile'),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'notifications',
                        child: Row(
                          children: [
                            const Icon(
                              Icons.notifications_none_rounded,
                              color: WeRideColors.primary,
                              size: 21,
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text('Notifications'),
                            ),
                            if (unreadCount > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  unreadCount > 99
                                      ? '99+'
                                      : '$unreadCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const PopupMenuDivider(),
                      PopupMenuItem<String>(
                        value: 'refresh',
                        enabled: !isRefreshing,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.refresh_rounded,
                              color: WeRideColors.primary,
                              size: 21,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              isRefreshing ? 'Refreshing...' : 'Refresh',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 32),

              // WELCOME
              const Text(
                'Hello, Student!',
                style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  color: WeRideColors.textPrimary,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Where would you like to go today?',
                style: TextStyle(
                  fontSize: 14,
                  color: WeRideColors.textSecondary,
                ),
              ),

              const SizedBox(height: 25),

              // FIND RIDE CARD
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: WeRideColors.border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.035),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Find a ride',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: WeRideColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Find students travelling along your route.',
                      style: TextStyle(
                        fontSize: 13,
                        color: WeRideColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 22),
                    _LocationField(
                      icon: Icons.radio_button_checked,
                      label: 'PICKUP LOCATION',
                      hint: 'Select pickup location on the next screen',
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 11),
                      child: Container(
                        height: 22,
                        width: 1.5,
                        color: WeRideColors.border,
                      ),
                    ),
                    _LocationField(
                      icon: Icons.location_on_rounded,
                      label: 'DESTINATION',
                      hint: 'Select destination on the next screen',
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pushNamed(context, '/find');
                        },
                        icon: const Icon(Icons.search_rounded),
                        label: const Text('Search Rides'),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // OFFER RIDE
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Travel together',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: WeRideColors.textPrimary,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pushNamed(context, '/offer');
                    },
                    child: const Text('Offer a ride'),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  Navigator.pushNamed(context, '/offer');
                },
                child: Container(
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: WeRideColors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        height: 53,
                        width: 53,
                        decoration: BoxDecoration(
                          color: WeRideColors.lavender,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.add_road_rounded,
                          color: WeRideColors.primary,
                          size: 27,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Offer a Ride',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: WeRideColors.textPrimary,
                              ),
                            ),
                            SizedBox(height: 5),
                            Text(
                              'Share your journey with fellow students.',
                              style: TextStyle(
                                fontSize: 12,
                                color: WeRideColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                        color: WeRideColors.primary,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 25),

              // SMART MATCHING
              Container(
                padding: const EdgeInsets.all(19),
                decoration: BoxDecoration(
                  color: WeRideColors.lavender,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.route_rounded,
                      size: 34,
                      color: WeRideColors.primary,
                    ),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Smart Route Matching',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: WeRideColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 5),
                          Text(
                            'Explore available rides and find journeys that match your route.',
                            style: TextStyle(
                              fontSize: 12,
                              color: WeRideColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 25),

              // SOS EMERGENCY CARD
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(19),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.red.shade200,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.shield_rounded,
                          color: Colors.red.shade700,
                          size: 27,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Emergency Assistance',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: WeRideColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Use SOS to record an emergency alert in the WeRide system.',
                      style: TextStyle(
                        fontSize: 12,
                        color: WeRideColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 49,
                      child: ElevatedButton.icon(
                        onPressed: isSendingSOS ? null : sendSOS,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade700,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: Colors.red.shade200,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        icon: isSendingSOS
                            ? const SizedBox(
                                height: 19,
                                width: 19,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.sos_rounded),
                        label: Text(
                          isSendingSOS
                              ? 'Sending Alert...'
                              : 'SOS Emergency',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Simulated feature: does not contact emergency services.',
                      style: TextStyle(
                        fontSize: 10,
                        color: WeRideColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 27),

              // UPCOMING JOURNEYS
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Your journeys',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: WeRideColors.textPrimary,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pushNamed(context, '/trips');
                    },
                    child: const Text('View all'),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              if (isLoadingJourneys)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(25),
                    child: CircularProgressIndicator(
                      color: WeRideColors.primary,
                    ),
                  ),
                )
              else if (journeysError != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: WeRideColors.border),
                  ),
                  child: Column(
                    children: [
                      Text(
                        journeysError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: WeRideColors.textSecondary,
                        ),
                      ),
                      TextButton(
                        onPressed: fetchUpcomingJourneys,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                )
              else if (upcomingJourneys.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 25,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: WeRideColors.border),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.directions_car_outlined,
                        size: 37,
                        color: WeRideColors.primaryLight,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'No upcoming journeys',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: WeRideColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Your booked and offered rides will appear here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: WeRideColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Column(
                  children: [
                    ...upcomingJourneys
                        .take(2)
                        .map((journey) => buildJourneyCard(journey)),
                  ],
                ),

              const SizedBox(height: 15),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const WeRideBottomNav(
        currentIndex: 0,
      ),
    );
  }
}

// LOCATION FIELD
class _LocationField extends StatelessWidget {
  final IconData icon;
  final String label;
  final String hint;

  const _LocationField({
    required this.icon,
    required this.label,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 22,
          color: WeRideColors.primary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: WeRideColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                hint,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: WeRideColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
