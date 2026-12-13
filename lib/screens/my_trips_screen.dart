
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';

import '../widgets/weride_bottom_nav.dart';

class MyTripsScreen extends StatefulWidget {
  const MyTripsScreen({super.key});

  static const Color primary = Color(0xFF7C3AED);
  static const Color lavender = Color(0xFFEDE5FF);
  static const Color background = Color(0xFFF7F6FC);
  static const Color darkText = Color(0xFF17121F);
  static const Color mutedText = Color(0xFF777080);
  static const Color border = Color(0xFFE8E5EF);

  @override
  State<MyTripsScreen> createState() => _MyTripsScreenState();
}

class _MyTripsScreenState extends State<MyTripsScreen> {
  List<dynamic> joinedRides = [];
  List<dynamic> offeredRides = [];

  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    fetchMyTrips();
  }

  Future<void> fetchMyTrips() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please log in to view your trips.');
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

      if (responses[0].statusCode != 200) {
        throw Exception('Could not load your joined rides.');
      }

      if (responses[1].statusCode != 200) {
        throw Exception('Could not load your offered rides.');
      }

      final bookings =
          jsonDecode(responses[0].body) as List;

      final offers =
          jsonDecode(responses[1].body) as List;

      if (!mounted) return;

      setState(() {
        joinedRides = bookings;
        offeredRides = offers;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage =
            e.toString().replaceFirst('Exception: ', '');
        isLoading = false;
      });
    }
  }

  // CANCEL BOOKING
  Future<void> cancelBooking(String bookingId) async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please log in again.');
      }

      final token = await user.getIdToken(true);

      if (token == null) {
        throw Exception('Could not authenticate your account.');
      }

      final response = await http.patch(
        Uri.parse(
          'http://127.0.0.1:8000/bookings/$bookingId/cancel',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      final data = response.body.isNotEmpty
          ? jsonDecode(response.body)
          : {};

      if (response.statusCode != 200) {
        final message = data is Map
            ? data['detail']?.toString() ?? 'Cancellation failed.'
            : 'Cancellation failed.';

        throw Exception(message);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Booking cancelled. Seat restored successfully.',
          ),
          backgroundColor: Colors.green,
        ),
      );

      await fetchMyTrips();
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
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: MyTripsScreen.background,
        appBar: AppBar(
          backgroundColor: MyTripsScreen.background,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text(
            'My Trips',
            style: TextStyle(
              color: MyTripsScreen.darkText,
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            IconButton(
              onPressed: fetchMyTrips,
              icon: const Icon(
                Icons.refresh,
                color: MyTripsScreen.primary,
              ),
              tooltip: 'Refresh trips',
            ),
          ],
          bottom: const TabBar(
            labelColor: MyTripsScreen.primary,
            unselectedLabelColor: MyTripsScreen.mutedText,
            indicatorColor: MyTripsScreen.primary,
            indicatorWeight: 3,
            tabs: [
              Tab(
                icon: Icon(Icons.airline_seat_recline_normal),
                text: 'Joined Rides',
              ),
              Tab(
                icon: Icon(Icons.directions_car),
                text: 'Offered Rides',
              ),
            ],
          ),
        ),
        body: isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: MyTripsScreen.primary,
                ),
              )
            : errorMessage != null
                ? _ErrorView(
                    message: errorMessage!,
                    onRetry: fetchMyTrips,
                  )
                : TabBarView(
                    children: [
                      _JoinedRidesTab(
                        rides: joinedRides,
                        onCancel: cancelBooking,
                      ),
                      _OfferedRidesTab(rides: offeredRides),
                    ],
                  ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () async {
            await Navigator.pushNamed(context, '/offer');
            if (mounted) fetchMyTrips();
          },
          backgroundColor: MyTripsScreen.primary,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add),
          label: const Text('Offer a Ride'),
        ),
        bottomNavigationBar: const WeRideBottomNav(
          currentIndex: 3,
        ),
      ),
    );
  }
}

// JOINED RIDES
class _JoinedRidesTab extends StatelessWidget {
  final List<dynamic> rides;
  final Future<void> Function(String bookingId) onCancel;

  const _JoinedRidesTab({
    required this.rides,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
      children: [
        const _SectionHeading(
          title: 'Your joined rides',
          subtitle: 'Journeys you have booked',
        ),
        const SizedBox(height: 14),
        if (rides.isEmpty)
          const _EmptyState(
            icon: Icons.airline_seat_recline_normal,
            message: 'You have not booked any rides yet.',
          )
        else
          ...rides.map((item) {
            final ride = Map<String, dynamic>.from(item);

            final departure = DateTime.parse(
              ride['departure_time'].toString(),
            ).toLocal();

            final bookingStatus =
                ride['booking_status']?.toString() ?? 'confirmed';

            final rideStatus =
                ride['ride_status']?.toString() ?? 'active';

            String status;

            if (bookingStatus == 'cancelled') {
              status = 'Cancelled';
            } else if (rideStatus == 'completed') {
              status = 'Completed';
            } else if (rideStatus == 'cancelled') {
              status = 'Cancelled';
            } else {
              status = 'Confirmed';
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _TripCard(
                driver: ride['driver_name']?.toString() ?? 'Student',
                route:
                    '${ride['origin']} → ${ride['destination']}',
                date: _formatDate(departure),
                time: _formatTime(departure),
                contribution:
                    'Rs. ${ride['price_per_seat'] ?? 0}',
                status: status,
                seats: '${ride['seats_booked'] ?? 1}',
                bookingId: ride['booking_id']?.toString(),
                onCancel: onCancel,
              ),
            );
          }),
      ],
    );
  }
}

// OFFERED RIDES
class _OfferedRidesTab extends StatelessWidget {
  final List<dynamic> rides;

  const _OfferedRidesTab({required this.rides});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
      children: [
        const _SectionHeading(
          title: 'Your published rides',
          subtitle: 'Journeys you have offered to students',
        ),
        const SizedBox(height: 14),
        if (rides.isEmpty)
          const _EmptyState(
            icon: Icons.directions_car,
            message: 'You have not offered any rides yet.',
          )
        else
          ...rides.map((item) {
            final ride = Map<String, dynamic>.from(item);

            final departure = DateTime.parse(
              ride['departure_time'].toString(),
            ).toLocal();

            final rideStatus =
                ride['status']?.toString() ?? 'active';

            String status;

            switch (rideStatus) {
              case 'completed':
                status = 'Completed';
                break;
              case 'cancelled':
                status = 'Cancelled';
                break;
              default:
                status = 'Published';
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _TripCard(
                driver: 'You',
                route:
                    '${ride['origin']} → ${ride['destination']}',
                date: _formatDate(departure),
                time: _formatTime(departure),
                contribution:
                    'Rs. ${ride['price_per_seat'] ?? 0}',
                status: status,
                offered: true,
                seats:
                    '${ride['seats_available'] ?? 0}/${ride['seats_total'] ?? 0}',
              ),
            );
          }),
      ],
    );
  }
}

// DATE FORMATTING
String _formatDate(DateTime date) {
  return '${date.day}/${date.month}/${date.year}';
}

String _formatTime(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour >= 12 ? 'PM' : 'AM';

  return '$hour:$minute $period';
}

// SECTION HEADING
class _SectionHeading extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionHeading({
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: MyTripsScreen.darkText,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 12,
            color: MyTripsScreen.mutedText,
          ),
        ),
      ],
    );
  }
}

// TRIP CARD
class _TripCard extends StatelessWidget {
  final String driver;
  final String route;
  final String date;
  final String time;
  final String contribution;
  final String status;
  final bool offered;
  final String seats;
  final String? bookingId;
  final Future<void> Function(String bookingId)? onCancel;

  const _TripCard({
    required this.driver,
    required this.route,
    required this.date,
    required this.time,
    required this.contribution,
    required this.status,
    this.offered = false,
    required this.seats,
    this.bookingId,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: MyTripsScreen.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: MyTripsScreen.lavender,
                child: Icon(
                  offered ? Icons.directions_car : Icons.person,
                  color: MyTripsScreen.primary,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  offered ? 'Your offered ride' : 'Driver: $driver',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: MyTripsScreen.darkText,
                  ),
                ),
              ),
              _StatusBadge(status: status),
            ],
          ),
          const SizedBox(height: 17),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.route,
                color: MyTripsScreen.primary,
                size: 19,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  route,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: MyTripsScreen.darkText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 15,
            runSpacing: 8,
            children: [
              _SmallInfo(
                icon: Icons.calendar_month,
                text: date,
              ),
              _SmallInfo(
                icon: Icons.access_time,
                text: time,
              ),
              _SmallInfo(
                icon: Icons.event_seat,
                text: offered
                    ? '$seats seats left/total'
                    : '$seats seat(s)',
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(color: MyTripsScreen.border),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Fuel contribution per seat',
                style: TextStyle(
                  fontSize: 12,
                  color: MyTripsScreen.mutedText,
                ),
              ),
              Text(
                contribution,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: MyTripsScreen.primary,
                ),
              ),
            ],
          ),

          // CANCEL BOOKING BUTTON
          if (!offered &&
              status == 'Confirmed' &&
              bookingId != null &&
              onCancel != null) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: OutlinedButton(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Cancel booking?'),
                      content: const Text(
                        'Are you sure you want to cancel this ride?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () =>
                              Navigator.pop(dialogContext, false),
                          child: const Text('Keep booking'),
                        ),
                        TextButton(
                          onPressed: () =>
                              Navigator.pop(dialogContext, true),
                          child: const Text(
                            'Cancel booking',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  );

                  if (confirmed == true) {
                    await onCancel!(bookingId!);
                  }
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Cancel Booking'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// SMALL INFO
class _SmallInfo extends StatelessWidget {
  final IconData icon;
  final String text;

  const _SmallInfo({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 16,
          color: MyTripsScreen.mutedText,
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: const TextStyle(
            fontSize: 12,
            color: MyTripsScreen.mutedText,
          ),
        ),
      ],
    );
  }
}

// STATUS BADGE
class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    Color badgeColor;
    Color textColor;

    switch (status) {
      case 'Confirmed':
      case 'Published':
        badgeColor = const Color(0xFFE4F5E9);
        textColor = const Color(0xFF238447);
        break;
      case 'Completed':
        badgeColor = MyTripsScreen.lavender;
        textColor = MyTripsScreen.primary;
        break;
      case 'Cancelled':
        badgeColor = const Color(0xFFFFE5E5);
        textColor = const Color(0xFFB42318);
        break;
      default:
        badgeColor = const Color(0xFFFFF2D9);
        textColor = const Color(0xFF9A6900);
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: badgeColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }
}

// EMPTY STATE
class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyState({
    required this.icon,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 35,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: MyTripsScreen.border),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 38,
            color: MyTripsScreen.primary,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: MyTripsScreen.mutedText,
            ),
          ),
        ],
      ),
    );
  }
}

// ERROR STATE
class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 40,
              color: Colors.red,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 15),
            ElevatedButton(
              onPressed: onRetry,
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}



