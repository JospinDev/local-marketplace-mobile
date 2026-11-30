import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formats.dart';
import '../../core/widgets/app_feedback.dart';
import '../catalogue/domain/produit.dart';

/// Partage d'une annonce : feuille du systeme, ou copie du lien.
///
/// Le lien vient du SERVEUR (`produit.lienPartage`) et n'est jamais
/// reconstitue ici. L'application ne connait que l'adresse par laquelle
/// elle-meme joint l'API — en developpement une adresse de reseau local,
/// en production parfois une adresse interne derriere un proxy. Un lien
/// bati sur cette adresse fonctionne pour celui qui partage et pour
/// personne d'autre.
///
/// Ce lien ouvre une page servie par le serveur, qui porte les balises
/// Open Graph de l'annonce. C'est ce qui fait apparaitre la photo et le
/// prix dans la conversation — WhatsApp, Messenger ou X lisent cette page
/// avec un robot, qui ne sait ni ouvrir l'application ni s'authentifier.
abstract final class PartageProduit {
  /// Ouvre le choix : partager, ou copier le lien.
  static Future<void> ouvrir(BuildContext context, Produit produit) async {
    final lien = produit.lienPartage;
    if (lien == null || lien.isEmpty) {
      AppFeedback.info(
        context,
        "Le partage n'est pas disponible pour cette annonce.",
      );
      return;
    }

    // `sharePositionOrigin` est lu AVANT d'ouvrir la feuille : apres, le
    // widget d'origine peut avoir disparu. Sur iPad, sans cette zone, la
    // feuille de partage n'a nulle part ou s'ancrer et le systeme leve
    // une exception.
    final origine = _zoneDOrigine(context);

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (feuille) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Espaces.lg,
                0,
                Espaces.lg,
                Espaces.sm,
              ),
              child: Row(
                children: [
                  const Icon(Icons.share_outlined, size: 20),
                  const SizedBox(width: Espaces.sm),
                  Expanded(
                    child: Text(
                      produit.titre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(feuille).textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
            ),
            _Choix(
              icone: Icons.ios_share_rounded,
              libelle: 'Partager',
              detail: 'WhatsApp, Messenger, SMS, e-mail...',
              onTap: () {
                Navigator.of(feuille).pop();
                partager(context, produit, origine: origine);
              },
            ),
            _Choix(
              icone: Icons.link_rounded,
              libelle: 'Copier le lien',
              detail: lien,
              onTap: () {
                Navigator.of(feuille).pop();
                copierLien(context, produit);
              },
            ),
            const SizedBox(height: Espaces.sm),
          ],
        ),
      ),
    );
  }

  /// Ouvre directement la feuille de partage du systeme.
  static Future<void> partager(
    BuildContext context,
    Produit produit, {
    Rect? origine,
  }) async {
    final lien = produit.lienPartage;
    if (lien == null || lien.isEmpty) return;

    try {
      await SharePlus.instance.share(
        ShareParams(
          text: messageDePartage(produit),
          subject: produit.titre,
          sharePositionOrigin: origine ?? _zoneDOrigine(context),
        ),
      );
    } catch (_) {
      // Aucune application de partage installee, ou refus du systeme :
      // on ne laisse pas l'utilisateur sans issue, on copie le lien.
      if (!context.mounted) return;
      await copierLien(context, produit);
    }
  }

  /// Copie le lien seul — pas le message : on colle souvent un lien dans
  /// un champ qui n'accepte qu'une adresse.
  static Future<void> copierLien(
    BuildContext context,
    Produit produit,
  ) async {
    final lien = produit.lienPartage;
    if (lien == null || lien.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: lien));
    if (!context.mounted) return;
    AppFeedback.succes(context, 'Lien copie.');
  }

  /// Le texte envoye : titre, prix, lieu, puis le lien.
  ///
  /// Le lien est en DERNIERE ligne, seul. Les messageries ne fabriquent
  /// l'apercu que pour un lien qu'elles reperent proprement ; colle au
  /// milieu d'une phrase, il est parfois tronque avec le texte.
  static String messageDePartage(Produit produit) {
    final lignes = <String>[
      produit.titre,
      Formats.montant(produit.prix, devise: produit.devise),
    ];
    if (produit.localisation != null && produit.localisation!.isNotEmpty) {
      lignes.add(produit.localisation!);
    }
    lignes
      ..add('')
      ..add(produit.lienPartage ?? '');
    return lignes.join('\n');
  }

  static Rect? _zoneDOrigine(BuildContext context) {
    final boite = context.findRenderObject();
    if (boite is! RenderBox || !boite.hasSize) return null;
    return boite.localToGlobal(Offset.zero) & boite.size;
  }
}

class _Choix extends StatelessWidget {
  const _Choix({
    required this.icone,
    required this.libelle,
    required this.detail,
    required this.onTap,
  });

  final IconData icone;
  final String libelle;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Espaces.lg,
          vertical: Espaces.md,
        ),
        child: Row(
          children: [
            Icon(icone, size: 22, color: AppColors.emeraude),
            const SizedBox(width: Espaces.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(libelle, style: theme.textTheme.titleSmall),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
