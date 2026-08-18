import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/app_colors.dart';

/// The Moon Ant Technology brand mark, recoloured to the app's brand blue,
/// with the "Moon Ant" wordmark set in the app's own type below it.
class LogoBadge extends StatelessWidget {
  final double size;
  final bool showLabel;

  const LogoBadge({super.key, this.size = 110, this.showLabel = true});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/images/logo_icon.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
        ),
        if (showLabel) ...[
          SizedBox(height: size * 0.09),
          Text(
            'Moon Ant',
            style: GoogleFonts.nunito(
              fontSize: size * 0.15,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ],
    );
  }
}
