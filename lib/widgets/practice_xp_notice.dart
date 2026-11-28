import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../services/firestore_service.dart';

class PracticeSaveStatus extends StatelessWidget {
  final bool isSaving;
  final String? errorMessage;
  final VoidCallback onRetry;

  const PracticeSaveStatus({
    super.key,
    required this.isSaving,
    required this.errorMessage,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    if (!isSaving && errorMessage == null) {
      return const SizedBox.shrink();
    }

    final hasError = errorMessage != null;
    final color = hasError ? AppColors.error : AppColors.primary;

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          if (isSaving)
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: color,
              ),
            )
          else
            Icon(Icons.cloud_off_rounded, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isSaving ? 'Guardando tu progreso...' : errorMessage!,
              style: TextStyle(
                color: context.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (hasError)
            TextButton(
              onPressed: onRetry,
              child: const Text('Reintentar'),
            ),
        ],
      ),
    );
  }
}

/// Aviso que aparece en las pantallas de práctica cuando el tope diario de XP
/// ha recortado la recompensa. Sin él, la sesión mostraría una cifra de XP que
/// no se ha sumado al total.
class PracticeXpCapNotice extends StatelessWidget {
  final PracticeXpResult? result;

  const PracticeXpCapNotice({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final capped = result;
    if (capped == null || !capped.wasCapped) {
      return const SizedBox.shrink();
    }

    final reachedLimit = capped.remainingToday <= 0;

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.warning.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.hourglass_bottom_rounded,
              color: AppColors.warning, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reachedLimit
                      ? 'Límite diario de práctica alcanzado'
                      : 'Has llegado al límite diario practicando',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Hoy ya sumaste el máximo de '
                  '${FirestoreService.dailyPracticeXpCap} XP por prácticas '
                  '(ganaste ${capped.grantedXp} de ${capped.requestedXp}). '
                  'Puedes seguir practicando y mantienes tu racha, pero para '
                  'sumar más XP hoy avanza con una lección nueva.',
                  style: TextStyle(
                    fontSize: 13,
                    color: context.textSecondary,
                    height: 1.35,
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
