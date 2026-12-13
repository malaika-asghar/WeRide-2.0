

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../core/theme.dart';
import '../widgets/weride_bottom_nav.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool isLoading = true;
  String? errorMessage;

  Map<String, dynamic>? profile;

  final String baseUrl = 'http://127.0.0.1:8000';

  @override
  void initState() {
    super.initState();
    fetchProfile();
  }

  Future<void> fetchProfile() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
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

      final response = await http.get(
        Uri.parse('$baseUrl/profiles/me'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = response.body.isNotEmpty
          ? jsonDecode(response.body)
          : {};

      if (response.statusCode != 200) {
        final message = data is Map
            ? data['detail']?.toString() ??
                'Could not load your profile.'
            : 'Could not load your profile.';

        throw Exception(message);
      }

      if (!mounted) return;

      setState(() {
        profile = Map<String, dynamic>.from(data);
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

  String getProfileValue(String key, String fallback) {
    final value = profile?[key]?.toString().trim();

    if (value == null || value.isEmpty || value == 'null') {
      return fallback;
    }

    return value;
  }

  String get accountType {
    final type = getProfileValue('account_type', '');

    switch (type.toLowerCase()) {
      case 'driver':
        return 'Driver';
      case 'passenger':
        return 'Passenger';
      case 'both':
        return 'Driver & Passenger';
      default:
        return 'Not selected yet';
    }
  }

  // Save edited profile details to the backend.
  // Returns null on success, or an error message on failure.
  Future<String?> updateProfile({
    required String fullName,
    required String phoneNumber,
    required String accountType,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        return 'Please log in again.';
      }

      final token = await user.getIdToken(true);

      if (token == null) {
        return 'Could not authenticate your account.';
      }

      final response = await http.patch(
        Uri.parse('$baseUrl/profiles/me'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'full_name': fullName,
          'phone_number': phoneNumber,
          'account_type': accountType,
        }),
      );

      final data = response.body.isNotEmpty
          ? jsonDecode(response.body)
          : {};

      if (response.statusCode != 200) {
        return data is Map
            ? data['detail']?.toString() ??
                'Could not update your profile.'
            : 'Could not update your profile.';
      }

      if (!mounted) return 'Please try again.';

      final updatedProfile = data['profile'];

      if (updatedProfile is Map) {
        setState(() {
          profile = Map<String, dynamic>.from(updatedProfile);
        });
      } else {
        await fetchProfile();
      }

      return null;
    } catch (e) {
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  Future<void> showEditProfileDialog() async {
    final nameController = TextEditingController(
      text: getProfileValue('full_name', ''),
    );

    final phoneController = TextEditingController(
      text: getProfileValue('phone_number', ''),
    );

    final formKey = GlobalKey<FormState>();

    String? selectedAccountType =
        getProfileValue('account_type', '').toLowerCase();

    if (!['driver', 'passenger', 'both']
        .contains(selectedAccountType)) {
      selectedAccountType = null;
    }

    bool isSaving = false;
    String? dialogError;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text(
                'Edit Profile',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: WeRideColors.textPrimary,
                ),
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter your full name.';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      TextFormField(
                        controller: phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number',
                          hintText: 'e.g. 03001234567',
                          prefixIcon: Icon(Icons.phone_outlined),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter your phone number.';
                          }

                          if (!RegExp(r'^\+?[0-9]{10,15}$')
                              .hasMatch(value.trim())) {
                            return 'Enter a valid phone number.';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      DropdownButtonFormField<String>(
                        initialValue: selectedAccountType,
                        decoration: const InputDecoration(
                          labelText: 'Account Type',
                          prefixIcon:
                              Icon(Icons.directions_car_outlined),
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'driver',
                            child: Text('Driver'),
                          ),
                          DropdownMenuItem(
                            value: 'passenger',
                            child: Text('Passenger'),
                          ),
                          DropdownMenuItem(
                            value: 'both',
                            child: Text('Driver & Passenger'),
                          ),
                        ],
                        onChanged: isSaving
                            ? null
                            : (value) {
                                setDialogState(() {
                                  selectedAccountType = value;
                                });
                              },
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please select an account type.';
                          }
                          return null;
                        },
                      ),

                      if (dialogError != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          dialogError!,
                          style: TextStyle(
                            color: Colors.red.shade700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),

                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) {
                            return;
                          }

                          setDialogState(() {
                            isSaving = true;
                            dialogError = null;
                          });

                          final error = await updateProfile(
                            fullName: nameController.text.trim(),
                            phoneNumber: phoneController.text.trim(),
                            accountType: selectedAccountType!,
                          );

                          if (!dialogContext.mounted) return;

                          if (error == null) {
                            Navigator.pop(dialogContext, true);
                          } else {
                            setDialogState(() {
                              isSaving = false;
                              dialogError = error;
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: WeRideColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: isSaving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    phoneController.dispose();

    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> signOut() async {
    try {
      await FirebaseAuth.instance.signOut();

      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/auth',
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to sign out. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final fullName = getProfileValue('full_name', 'Student Name');
    final email = getProfileValue(
      'email',
      'Not connected yet',
    );

    return Scaffold(
      backgroundColor: WeRideColors.background,

      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: WeRideColors.background,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: isLoading ? null : fetchProfile,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh profile',
          ),
        ],
      ),

      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: WeRideColors.primary,
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const CircleAvatar(
                    radius: 48,
                    backgroundColor: WeRideColors.lavender,
                    child: Icon(
                      Icons.person,
                      size: 48,
                      color: WeRideColors.primary,
                    ),
                  ),

                  const SizedBox(height: 14),

                  Text(
                    fullName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: WeRideColors.textPrimary,
                    ),
                  ),

                  const SizedBox(height: 5),

                  const Text(
                    'University Student',
                    style: TextStyle(
                      color: WeRideColors.textSecondary,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Edit Profile button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: profile == null
                          ? null
                          : showEditProfileDialog,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text(
                        'Edit Profile',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: WeRideColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  if (errorMessage != null) ...[
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 15),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: Colors.red.shade200,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            errorMessage!,
                            style: TextStyle(
                              color: Colors.red.shade800,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: fetchProfile,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  ],

                  _profileItem(
                    Icons.person_outline,
                    'Full Name',
                    getProfileValue(
                      'full_name',
                      'Not connected yet',
                    ),
                  ),

                  _profileItem(
                    Icons.email_outlined,
                    'University Email',
                    email,
                  ),

                  _profileItem(
                    Icons.phone_outlined,
                    'Phone Number',
                    getProfileValue(
                      'phone_number',
                      'Not added yet',
                    ),
                  ),

                  _profileItem(
                    Icons.school_outlined,
                    'University',
                    getProfileValue(
                      'university',
                      'The University of Lahore',
                    ),
                  ),

                  _profileItem(
                    Icons.directions_car_outlined,
                    'Account Type',
                    accountType,
                  ),

                  const SizedBox(height: 15),

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: signOut,
                      icon: const Icon(Icons.logout),
                      label: const Text(
                        'Sign Out',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(
                          color: Colors.red,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

      bottomNavigationBar: const WeRideBottomNav(
        currentIndex: 4,
      ),
    );
  }

  Widget _profileItem(
    IconData icon,
    String title,
    String value,
  ) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: WeRideColors.border),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: WeRideColors.primary,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: WeRideColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    color: WeRideColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
