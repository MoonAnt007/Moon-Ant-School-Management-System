import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../core/app_constants.dart';

class DashboardTile extends StatelessWidget {
  final DashboardTileConfig config;
  final VoidCallback onTap;

  const DashboardTile({super.key, required this.config, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: config.color,
      borderRadius: BorderRadius.circular(16),
      elevation: 2,
      shadowColor: config.color.withValues(alpha: 0.55),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Stack(
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(config.icon, color: AppColors.white, size: 24),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    config.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.1,
                    ),
                  ),
                ],
              ),
              if (config.badge > 0)
                Positioned(
                  top: -2,
                  right: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 3)],
                    ),
                    child: Text(
                      '${config.badge}',
                      style: TextStyle(color: config.color, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
