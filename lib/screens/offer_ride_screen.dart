import 'package:flutter/material.dart';
import '../widgets/weride_bottom_nav.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
class OfferRideScreen extends StatefulWidget {
  const OfferRideScreen({super.key});

  @override
  State<OfferRideScreen> createState() => _OfferRideScreenState();
}

class _OfferRideScreenState extends State<OfferRideScreen> {
  static const Color primary = Color(0xFF7C3AED);
  static const Color lavender = Color(0xFFEDE5FF);
  static const Color background = Color(0xFFF7F6FC);
  static const Color darkText = Color(0xFF17121F);
  static const Color mutedText = Color(0xFF777080);
  static const Color border = Color(0xFFE8E5EF);

  final _formKey = GlobalKey<FormState>();

  final pickupController = TextEditingController();
  final destinationController = TextEditingController();
  final seatsController = TextEditingController();
  final costController = TextEditingController();

  DateTime selectedDate = DateTime.now();
  TimeOfDay selectedTime = const TimeOfDay(hour: 8, minute: 0);

  @override
  void dispose() {
    pickupController.dispose();
    destinationController.dispose();
    seatsController.dispose();
    costController.dispose();
    super.dispose();
  }

  Future<void> chooseDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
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

  Future<void> chooseTime() async {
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

 
Future<void> publishRide() async {
  // Validate form
  if (!_formKey.currentState!.validate()) {
    return;
  }

  // Prevent identical pickup and destination
  final origin = pickupController.text.trim();
  final destination = destinationController.text.trim();

  if (origin.toLowerCase() == destination.toLowerCase()) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pickup and destination cannot be the same.'),
      ),
    );
    return;
  }

  try {
    // Get logged-in Firebase user
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    // Get fresh Firebase ID token
    final token = await user.getIdToken(true);

    if (token == null) {
      throw Exception('Authentication failed. Please log in again.');
    }

    // Combine selected date and time
    final departureDateTime = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );

    // Send ride to FastAPI
    final response = await http.post(
      Uri.parse('http://127.0.0.1:8000/rides'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'origin': origin,
        'destination': destination,
        'departure_time': departureDateTime.toUtc().toIso8601String(),
        'seats_total': int.parse(seatsController.text.trim()),
        'price_per_seat': double.parse(costController.text.trim()),
        'notes': null,
      }),
    );

    if (!mounted) return;

    if (response.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ride published successfully!'),
        ),
      );
    } else {
      debugPrint('RIDE ERROR: ${response.statusCode}');
      debugPrint('RIDE RESPONSE: ${response.body}');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to publish ride (${response.statusCode}).',
          ),
        ),
      );
    }
  } catch (e) {
    if (!mounted) return;

    debugPrint('PUBLISH RIDE ERROR: $e');

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Something went wrong: $e'),
      ),
    );
  }
}


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: background,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: darkText),
        title: const Text(
          'Offer a Ride',
          style: TextStyle(
            color: darkText,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 35),
            children: [

              const Text(
                'Share your journey',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  color: darkText,
                ),
              ),

              const SizedBox(height: 6),

              const Text(
                'Offer available seats to fellow students travelling your way.',
                style: TextStyle(
                  fontSize: 13,
                  color: mutedText,
                ),
              ),

              const SizedBox(height: 22),

              // JOURNEY DETAILS
              _sectionCard(
                title: 'Journey details',
                subtitle: 'Where are you travelling?',
                children: [

                  _field(
                    controller: pickupController,
                    label: 'Starting point',
                    hint: 'Enter your pickup location',
                    icon: Icons.radio_button_checked,
                  ),

                  const SizedBox(height: 17),

                  _field(
                    controller: destinationController,
                    label: 'Destination',
                    hint: 'Where are you going?',
                    icon: Icons.location_on,
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // DEPARTURE DETAILS
              _sectionCard(
                title: 'Departure',
                subtitle: 'When will you be leaving?',
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _selectionBox(
                          icon: Icons.calendar_month,
                          label: 'DATE',
                          value:
                              '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                          onTap: chooseDate,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _selectionBox(
                          icon: Icons.access_time,
                          label: 'TIME',
                          value: selectedTime.format(context),
                          onTap: chooseTime,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // SEATS AND CONTRIBUTION
              _sectionCard(
                title: 'Ride information',
                subtitle: 'Tell students what you can offer.',
                children: [

                  _field(
                    controller: seatsController,
                    label: 'Available seats',
                    hint: 'e.g. 3',
                    icon: Icons.event_seat,
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter available seats';
                      }

                      final seats = int.tryParse(value.trim());

                      if (seats == null || seats <= 0) {
                        return 'Enter a valid number greater than zero';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 17),

                  _field(
                    controller: costController,
                    label: 'Estimated fuel contribution (Rs.)',
                    hint: 'e.g. 200',
                    icon: Icons.payments_outlined,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter the estimated contribution';
                      }

                      final cost = double.tryParse(value.trim());

                      if (cost == null || cost < 0) {
                        return 'Enter a valid non-negative amount';
                      }

                      return null;
                    },
                  ),
                ],
              ),

              const SizedBox(height: 22),

              // PUBLISH BUTTON
              SizedBox(
                height: 54,
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: publishRide,
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text(
                    'Publish Ride',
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
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                'Please make sure your journey details are accurate before publishing.',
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

      bottomNavigationBar: const WeRideBottomNav(
        currentIndex: 2,
      ),
    );
  }

  // Reusable section card
  Widget _sectionCard({
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: darkText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: mutedText,
            ),
          ),
          const SizedBox(height: 20),
          ...children,
        ],
      ),
    );
  }

  // Reusable text field
  Widget _field({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: darkText,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator: validator ??
              (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'This field is required';
                }
                return null;
              },
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 13,
              color: mutedText,
            ),
            prefixIcon: Icon(icon, color: primary, size: 20),
            filled: true,
            fillColor: background,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: primary,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.red),
            ),
          ),
        ),
      ],
    );
  }

  // Reusable date and time selector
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
        padding: const EdgeInsets.all(13),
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
                Icon(icon, color: primary, size: 17),
                const SizedBox(width: 6),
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
            const SizedBox(height: 9),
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
}
