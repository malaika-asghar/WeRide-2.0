


import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';

class RideDetailsScreen extends StatefulWidget {
  const RideDetailsScreen({super.key});

  @override
  State<RideDetailsScreen> createState() => _RideDetailsScreenState();
}

class _RideDetailsScreenState extends State<RideDetailsScreen> {
  static const Color primary = Color(0xFF7C3AED);
  static const Color lavender = Color(0xFFEDE5FF);
  static const Color background = Color(0xFFF7F6FC);
  static const Color darkText = Color(0xFF17121F);
  static const Color mutedText = Color(0xFF777080);
  static const Color border = Color(0xFFE8E5EF);

  bool isBooking = false;

  Future<void> requestToJoin(Map<String, dynamic> ride) async {
    if (isBooking) return;

    setState(() {
      isBooking = true;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please log in before booking a ride.');
      }

      final token = await user.getIdToken(true);

      if (token == null) {
        throw Exception('Could not authenticate your account.');
      }

      final response = await http.post(
        Uri.parse('http://127.0.0.1:8000/bookings'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'ride_id': ride['id'].toString(),
          'seats_booked': 1,
        }),
      );

      final responseData = response.body.isNotEmpty
          ? jsonDecode(response.body)
          : {};

      if (response.statusCode == 201) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ride booked successfully!'),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.pop(context, true);
      } else {
        final message = responseData is Map
            ? responseData['detail']?.toString() ??
                'Booking failed. Please try again.'
            : 'Booking failed. Please try again.';

        throw Exception(message);
      }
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
          isBooking = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ride =
        ModalRoute.of(context)?.settings.arguments
            as Map<String, dynamic>?;

    if (ride == null) {
      return Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          title: const Text('Ride Details'),
          backgroundColor: background,
        ),
        body: const Center(
          child: Text('Ride information not available.'),
        ),
      );
    }

    final driverName =
        ride['driver_name']?.toString() ?? 'Student';

    final origin = ride['origin']?.toString() ?? 'Unknown';

    final destination =
        ride['destination']?.toString() ?? 'Unknown';

    final departure = DateTime.parse(
      ride['departure_time'].toString(),
    ).toLocal();

    final date =
        '${departure.day}/${departure.month}/${departure.year}';

    final time =
        TimeOfDay.fromDateTime(departure).format(context);

    final seats =
        ride['seats_available']?.toString() ?? '0';

    final price =
        ride['price_per_seat']?.toString() ?? '0';

    final initials = driverName
        .trim()
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map((part) => part[0])
        .take(2)
        .join()
        .toUpperCase();

    final noSeats = (int.tryParse(seats) ?? 0) <= 0;

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: darkText),
        title: const Text(
          'Ride Details',
          style: TextStyle(
            color: darkText,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // DRIVER PROFILE
              _card(
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 29,
                      backgroundColor: lavender,
                      child: Text(
                        initials,
                        style: const TextStyle(
                          color: primary,
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            driverName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: darkText,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Student driver',
                            style: TextStyle(
                              fontSize: 12,
                              color: mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: lavender,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'STUDENT',
                        style: TextStyle(
                          fontSize: 10,
                          color: primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 17),

              const Text(
                'Your journey',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: darkText,
                ),
              ),

              const SizedBox(height: 12),

              _card(
                child: Column(
                  children: [
                    _routePoint(
                      icon: Icons.radio_button_checked,
                      title: 'Pickup',
                      location: origin,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          height: 28,
                          width: 2,
                          color: border,
                        ),
                      ),
                    ),
                    _routePoint(
                      icon: Icons.location_on,
                      title: 'Destination',
                      location: destination,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 17),

              const Text(
                'Departure information',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: darkText,
                ),
              ),

              const SizedBox(height: 12),

              _card(
                child: Column(
                  children: [
                    _infoRow(
                      Icons.calendar_month,
                      'Travel date',
                      date,
                    ),
                    const Divider(color: border, height: 22),
                    _infoRow(
                      Icons.access_time,
                      'Departure time',
                      time,
                    ),
                    const Divider(color: border, height: 22),
                    _infoRow(
                      Icons.event_seat,
                      'Available seats',
                      '$seats seats',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 17),

              const Text(
                'Vehicle details',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: darkText,
                ),
              ),

              const SizedBox(height: 12),

              _card(
                child: _infoRow(
                  Icons.directions_car,
                  'Vehicle information',
                  'Not provided',
                ),
              ),

              const SizedBox(height: 17),

              // FARE
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: lavender,
                  borderRadius: BorderRadius.circular(19),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Fuel contribution',
                            style: TextStyle(
                              fontSize: 14,
                              color: darkText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: 5),
                          Text(
                            'Per passenger',
                            style: TextStyle(
                              fontSize: 12,
                              color: mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'Rs. $price',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: primary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 25),

              // BOOKING BUTTON
              SizedBox(
                height: 54,
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isBooking || noSeats
                      ? null
                      : () => requestToJoin(ride),
                  icon: isBooking
                      ? const SizedBox(
                          height: 19,
                          width: 19,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.directions_car),
                  label: Text(
                    isBooking
                        ? 'Booking...'
                        : noSeats
                            ? 'No Seats Available'
                            : 'Request to Join',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey.shade400,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                'Review your journey details before requesting to join.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: mutedText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: border),
      ),
      child: child,
    );
  }

  static Widget _routePoint({
    required IconData icon,
    required String title,
    required String location,
  }) {
    return Row(
      children: [
        Icon(icon, color: primary, size: 21),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  color: mutedText,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                location,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: darkText,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static Widget _infoRow(
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      children: [
        Icon(icon, color: primary, size: 21),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: mutedText,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: darkText,
            ),
          ),
        ),
      ],
    );
  }
}
