
import 'package:flutter/material.dart';
import '../core/theme.dart';

class WeRideBottomNav extends StatelessWidget {
  final int currentIndex;

  const WeRideBottomNav({
    super.key,
    required this.currentIndex,
  });

  static const List<String> _routes = [
    '/home',
    '/find',
    '/offer',
    '/trips',
    '/profile',
  ];

  static const List<IconData> _icons = [
    Icons.home_outlined,
    Icons.search_rounded,
    Icons.add_circle_outline_rounded,
    Icons.receipt_long_outlined,
    Icons.person_outline_rounded,
  ];

  static const List<String> _labels = [
    'Home',
    'Find',
    'Offer',
    'My Trips',
    'Profile',
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: WeRideColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 18,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(_routes.length, (index) {
            final selected = currentIndex == index;

            return Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  if (!selected) {
                    Navigator.pushReplacementNamed(
                      context,
                      _routes[index],
                    );
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _icons[index],
                        color: selected
                            ? WeRideColors.primary
                            : WeRideColors.textSecondary,
                        size: 23,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _labels[index],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: selected
                              ? WeRideColors.primary
                              : WeRideColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
