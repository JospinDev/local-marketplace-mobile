import 'package:flutter/material.dart';

import '../network/etat_hors_ligne.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/formats.dart';

/// Bandeau annoncant que l'ecran montre une copie locale.
///
/// Il dit DEUX choses, et les deux comptent : que la connexion manque, et
/// de quand datent les donnees affichees. Un prix sans sa date laisse
/// croire qu'il est a jour ; quelqu'un pourrait se deplacer pour une
/// annonce vendue la veille.
///
/// Il disparait de lui-meme des qu'une requete aboutit : c'est le
/// resultat reel des appels qui fait foi, pas l'etat de la carte Wi-Fi.
class BandeauHorsLigne extends StatelessWidget {
  const BandeauHorsLigne({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<EtatHorsLigne>(
      valueListenable: etatHorsLigne,
      builder: (context, etat, _) {
        return AnimatedSize(
          duration: Mouvements.normal,
          curve: Mouvements.sortie,
          alignment: Alignment.topCenter,
          child: etat.actif
              ? _Bandeau(donneesDu: etat.donneesDu)
              : const SizedBox(width: double.infinity),
        );
      },
    );
  }
}

class _Bandeau extends StatelessWidget {
  const _Bandeau({required this.donneesDu});

  final DateTime? donneesDu;

  @override
  Widget build(BuildContext context) {
    final date = donneesDu;

    return Material(
      color: AppColors.alerte,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Espaces.md,
            vertical: Espaces.sm,
          ),
          child: Row(
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 17,
                color: Colors.white,
              ),
              const SizedBox(width: Espaces.sm),
              Expanded(
                child: Text(
                  date == null
                      ? 'Hors ligne — donnees enregistrees sur cet appareil'
                      : 'Hors ligne — donnees enregistrees '
                            '${Formats.depuis(date)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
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
