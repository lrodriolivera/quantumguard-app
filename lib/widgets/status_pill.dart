import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

enum DocStatus { signed, verified, uploaded, failed, unknown }

DocStatus parseDocStatus(String? status) => switch (status) {
      'signed' => DocStatus.signed,
      'verified' => DocStatus.verified,
      'uploaded' => DocStatus.uploaded,
      'failed' => DocStatus.failed,
      _ => DocStatus.unknown,
    };

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status, this.label});

  final DocStatus status;
  final String? label;

  (String text, Color color, IconData icon) get _config => switch (status) {
        DocStatus.signed => (
            label ?? 'Firmado',
            const Color(0xFF1B9E4B),
            Icons.check_circle
          ),
        DocStatus.verified => (
            label ?? 'Verificado',
            const Color(0xFF2743E0),
            Icons.verified_user
          ),
        DocStatus.uploaded => (
            label ?? 'Pendiente',
            const Color(0xFFC77800),
            Icons.schedule
          ),
        DocStatus.failed => (
            label ?? 'Fallido',
            const Color(0xFFD33030),
            Icons.error
          ),
        DocStatus.unknown => (label ?? '—', Colors.grey, Icons.help_outline),
      };

  @override
  Widget build(BuildContext context) {
    final (text, color, icon) = _config;
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class QuantumBadge extends StatelessWidget {
  const QuantumBadge({super.key, this.text = 'Quantum-Safe'});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.seed, AppTheme.accent],
        ),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.science, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}
