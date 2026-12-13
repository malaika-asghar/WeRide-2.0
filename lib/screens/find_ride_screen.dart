
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import '../widgets/weride_bottom_nav.dart';

class FindRideScreen extends StatefulWidget {
  const FindRideScreen({super.key});

  @override
  State<FindRideScreen> createState() => _FindRideScreenState();
}

class _FindRideScreenState extends State<FindRideScreen> {
  // WeRide colour palette
  static const Color primary = Color(0xFF7C3AED);
  static const Color lavender = Color(0xFFEDE5FF);
  static const Color background = Color(0xFFF7F6FC);
  static const Color darkText = Color(0xFF17121F);
  static const Color mutedText = Color(0xFF777080);
  static const Color border = Color(0xFFE8E5EF);

  final TextEditingController pickupController =
      TextEditingController();

  final TextEditingController destinationController =
      TextEditingController();

  DateTime selectedDate = DateTime.now();
  TimeOfDay selectedTime =
      const TimeOfDay(hour: 8, minute: 0);

 List<dynamic> availableRides = [];
List<dynamic> allRides = [];

bool isLoading = false;
bool hasSearched = false;
String? errorMessage;

  @override
  void initState() {
    super.initState();
    fetchRides();
  }

  @override
  void dispose() {
    pickupController.dispose();
    destinationController.dispose();
    super.dispose();
  }

  // Fetch available rides from backend
  Future<void> fetchRides() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please log in to view available rides.');
      }

      final token = await user.getIdToken(true);

      if (token == null) {
        throw Exception('Could not obtain authentication token.');
      }

      final response = await http.get(
        Uri.parse('http://127.0.0.1:8000/rides'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data is! List) {
          throw Exception('Invalid rides response from server.');
        }

        if (!mounted) return;

        setState(() {
  allRides = data;
  availableRides = data;
  hasSearched = false;
});
      } else {
        throw Exception(
          'Server error ${response.statusCode}: ${response.body}',
        );
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // Display actual rides retrieved from backend
  Widget buildAvailableRides() {
    if (isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(
            color: primary,
          ),
        ),
      );
    }

    if (errorMessage != null) {
      return Center(
        child: Column(
          children: [
            Text(
              errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: fetchRides,
              child: const Text(
                'Try again',
                style: TextStyle(color: primary),
              ),
            ),
          ],
        ),
      );
    }

   if (availableRides.isEmpty) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Text(
        hasSearched
            ? 'No rides match your search.'
            : 'No available rides yet.',
        style: const TextStyle(
          color: mutedText,
          fontSize: 13,
        ),
      ),
    ),
  );
}

    return Column(
      children: availableRides.map<Widget>((ride) {
        final departure = DateTime.parse(
          ride['departure_time'].toString(),
        ).toLocal();

        final time =
            TimeOfDay.fromDateTime(departure).format(context);

        final driverName =
            (ride['driver_name'] ?? 'Student').toString();

        final initials = driverName
            .trim()
            .split(' ')
            .where((part) => part.isNotEmpty)
            .map((part) => part[0])
            .take(2)
            .join()
            .toUpperCase();

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _rideCard(
            context: context,
            ride: Map<String, dynamic>.from(ride),
            name: driverName,
            route:
                '${ride['origin']} → ${ride['destination']}',
            time: time,
            seats:
                '${ride['seats_available']} seats available',
            price: 'Rs. ${ride['price_per_seat']}',
            initials: initials,
          ),
        );
      }).toList(),
    );
  }

  // Swap pickup and destination
  void swapLocations() {
    final oldPickup = pickupController.text;

    setState(() {
      pickupController.text = destinationController.text;
      destinationController.text = oldPickup;
    });
  }

  // Open calendar
  Future<void> selectDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(
        const Duration(days: 365),
      ),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: primary,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: darkText,
            ),
          ),
          child: child!,
        );
      },
    );

    if (date != null) {
      setState(() {
        selectedDate = date;
      });
    }
  }

  // Open time selector
  Future<void> selectTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: selectedTime,
    );

    if (time != null) {
      setState(() {
        selectedTime = time;
      });
    }
  }

  // Validate search form and refresh rides
  void searchRides() {
  final pickup = pickupController.text.trim().toLowerCase();
  final destination =
      destinationController.text.trim().toLowerCase();

  if (pickup.isEmpty || destination.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Please enter both pickup and destination.'),
      ),
    );
    return;
  }

  if (pickup == destination) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pickup and destination cannot be the same.'),
      ),
    );
    return;
  }

  final selectedDateOnly = DateTime(
    selectedDate.year,
    selectedDate.month,
    selectedDate.day,
  );

  final selectedMinutes =
      selectedTime.hour * 60 + selectedTime.minute;

  final matchingRides = allRides.where((ride) {
    final origin =
        ride['origin'].toString().toLowerCase();

    final destinationName =
        ride['destination'].toString().toLowerCase();

    final departure = DateTime.parse(
      ride['departure_time'].toString(),
    ).toLocal();

    final rideDate = DateTime(
      departure.year,
      departure.month,
      departure.day,
    );

    final rideMinutes =
        departure.hour * 60 + departure.minute;

    final locationMatches =
        origin.contains(pickup) &&
        destinationName.contains(destination);

    final dateMatches =
        rideDate == selectedDateOnly;

    final timeMatches =
        rideMinutes >= selectedMinutes;

    return locationMatches && dateMatches && timeMatches;
  }).toList();

  setState(() {
    availableRides = matchingRides;
    hasSearched = true;
  });

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        '${matchingRides.length} matching ride(s) found.',
      ),
    ),
  );
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: background,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Find a Ride',
          style: TextStyle(
            color: darkText,
            fontWeight: FontWeight.bold,
          ),
        ),
        iconTheme: const IconThemeData(color: darkText),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Where are you going?',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  color: darkText,
                ),
              ),

              const SizedBox(height: 6),

              const Text(
                'Find students travelling in the same direction.',
                style: TextStyle(
                  fontSize: 13,
                  color: mutedText,
                ),
              ),

              const SizedBox(height: 22),

              // SEARCH FORM
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: border),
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
                      'Your journey',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: darkText,
                      ),
                    ),

                    const SizedBox(height: 18),

                    // PICKUP
                    _locationInput(
                      controller: pickupController,
                      label: 'PICKUP LOCATION',
                      hint: 'Enter your starting point',
                      icon: Icons.radio_button_checked,
                      iconColor: primary,
                    ),

                    Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: Row(
                        children: [
                          Container(
                            height: 25,
                            width: 1.5,
                            color: border,
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: swapLocations,
                            icon: const Icon(
                              Icons.swap_vert,
                              color: primary,
                            ),
                            tooltip: 'Swap locations',
                          ),
                        ],
                      ),
                    ),

                    // DESTINATION
                    _locationInput(
                      controller: destinationController,
                      label: 'DESTINATION',
                      hint: 'Where are you going?',
                      icon: Icons.location_on,
                      iconColor: primary,
                    ),

                    const SizedBox(height: 22),

                    // DATE AND TIME
                    const Text(
                      'TRAVEL DETAILS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                        color: mutedText,
                      ),
                    ),

                    const SizedBox(height: 10),

                    Row(
                      children: [
                        Expanded(
                          child: _selectionBox(
                            icon: Icons.calendar_month,
                            label: 'DATE',
                            value:
                                '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                            onTap: selectDate,
                          ),
                        ),

                        const SizedBox(width: 10),

                        Expanded(
                          child: _selectionBox(
                            icon: Icons.access_time,
                            label: 'TIME',
                            value: selectedTime.format(context),
                            onTap: selectTime,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    // SEARCH BUTTON
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: searchRides,
                        icon: const Icon(Icons.search),
                        label: const Text(
                          'Search Rides',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // AVAILABLE RIDES
              const Text(
                'Available rides',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: darkText,
                ),
              ),

              const SizedBox(height: 14),

              buildAvailableRides(),
            ],
          ),
        ),
      ),

      bottomNavigationBar: const WeRideBottomNav(
        currentIndex: 1,
      ),
    );
  }

  // Reusable location input
  Widget _locationInput({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required Color iconColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 13),
          child: Icon(icon, color: iconColor, size: 20),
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
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                  color: mutedText,
                ),
              ),
              TextField(
                controller: controller,
                style: const TextStyle(
                  fontSize: 14,
                  color: darkText,
                ),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: mutedText,
                  ),
                  border: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 9),
                ),
              ),
              const Divider(height: 1, color: border),
            ],
          ),
        ),
      ],
    );
  }

  // Reusable date/time selection box
  Widget _selectionBox({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: primary),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: mutedText,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: darkText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Reusable ride card
  Widget _rideCard({
    required BuildContext context,
    required String name,
    required String route,
    required String time,
    required String seats,
    required String price,
    required String initials,
    required Map<String, dynamic> ride,
  }) {
    return InkWell(
     onTap: () {
  Navigator.pushNamed(
    context,
    '/details',
    arguments: ride,
  );
},
      borderRadius: BorderRadius.circular(17),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: border),
        ),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: lavender,
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                const SizedBox(width: 11),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: darkText,
                        ),
                      ),
                      Text(
                        'Leaving at $time',
                        style: const TextStyle(
                          fontSize: 12,
                          color: mutedText,
                        ),
                      ),
                    ],
                  ),
                ),

                Text(
                  price,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: primary,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 15),
            const Divider(color: border),
            const SizedBox(height: 10),

            Row(
              children: [
                const Icon(
                  Icons.route,
                  color: primary,
                  size: 17,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    route,
                    style: const TextStyle(
                      fontSize: 12,
                      color: darkText,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 9),

            Row(
              children: [
                const Icon(
                  Icons.event_seat,
                  color: mutedText,
                  size: 17,
                ),
                const SizedBox(width: 8),
                Text(
                  seats,
                  style: const TextStyle(
                    fontSize: 12,
                    color: mutedText,
                  ),
                ),
                const Spacer(),
                const Text(
                  'View details',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: primary,
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  color: primary,
                  size: 18,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
