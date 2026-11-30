import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';

/// Ecran de demarrage.
///
/// Il sert a quelque chose de precis : pendant que la scene apparait, on
/// relit le trousseau et on appelle `/me/` pour savoir si la session tient
/// toujours. L'attente n'est donc pas decorative — elle occupe exactement
/// le temps d'un aller-retour reseau.
///
/// Une duree plancher evite le clignotement quand la reponse arrive en
/// 80 ms : un ecran qui apparait et disparait aussitot donne une
/// impression de bug, pas de rapidite.
///
/// Le paysage est PEINT, pas importe. Une image de fond devrait exister en
/// plusieurs definitions, se deformerait entre un telephone etroit et une
/// tablette, et pesterait quelques centaines de kilo-octets au demarrage,
/// c'est-a-dire au moment ou l'application a le moins de temps a perdre.
/// Un trace vectoriel s'adapte a toutes les tailles et ne coute rien.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entree = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // La duree plancher est tenue par le notifieur, qui seul maitrise
      // le moment ou la phase change — donc le moment ou le routeur
      // quitte cet ecran.
      await ref.read(authProvider.notifier).demarrer();
      // La redirection est faite par le routeur, qui observe la phase.
    });
  }

  @override
  void dispose() {
    _entree.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.nuage,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.nuage, _Verts.ciel, _Verts.cielBas],
            stops: [0, 0.52, 1],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Le paysage occupe le bas de l'ecran, derriere tout le reste.
            const Positioned.fill(
              child: CustomPaint(painter: _PaysagePainter()),
            ),

            SafeArea(
              child: Column(
                children: [
                  const Spacer(flex: 22),

                  // Le logo officiel, celui de l'icone de l'application :
                  // une seule identite, du lanceur jusqu'a l'en-tete.
                  AnimatedBuilder(
                    animation: _entree,
                    builder: (context, enfant) {
                      final avancee = Curves.easeOutCubic.transform(
                        _entree.value,
                      );
                      return Opacity(
                        opacity: avancee,
                        child: Transform.translate(
                          offset: Offset(0, 16 * (1 - avancee)),
                          child: Transform.scale(
                            scale: 0.94 + 0.06 * avancee,
                            child: enfant,
                          ),
                        ),
                      );
                    },
                    child: FractionallySizedBox(
                      widthFactor: 0.78,
                      child: Image.asset(
                        'assets/branding/logo.png',
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                  ),

                  const SizedBox(height: Espaces.md),

                  // Le trait courbe sous le slogan : il ferme le bloc de
                  // texte et amorce la courbe des collines, juste dessous.
                  const SizedBox(
                    width: 132,
                    height: 10,
                    child: CustomPaint(painter: _TraitPainter()),
                  ).animate(delay: 500.ms).fadeIn(duration: 450.ms),

                  const Spacer(flex: 26),

                  // L'indicateur dit ce qui se passe vraiment : on verifie
                  // la session. Sans lui, l'attente passe pour un blocage.
                  const _Chargement()
                      .animate(delay: 650.ms)
                      .fadeIn(duration: 400.ms),

                  const Spacer(flex: 6),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Teintes de la scene, du ciel au premier plan.
///
/// Elles sont tirees du logo lui-meme : le vert du sac donne le premier
/// plan, ses eclaircissements successifs donnent les plans lointains.
abstract final class _Verts {
  static const Color ciel = Color(0xFFF2FBF4);
  static const Color cielBas = Color(0xFFDFF4E4);

  static const Color lointain = Color(0xFFCFEBD6);
  static const Color batiClair = Color(0xFFBCE3C6);
  static const Color batiSombre = Color(0xFFA2D5AF);
  static const Color median = Color(0xFF7CC98C);

  static const Color avantHaut = Color(0xFF35B45A);
  static const Color avantBas = Color(0xFF127A36);
}

/// Le paysage : collines, village, premier plan.
class _PaysagePainter extends CustomPainter {
  const _PaysagePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final l = size.width;
    final h = size.height;

    // Tout se mesure a partir de la ligne d'horizon plutot qu'a partir du
    // haut de l'ecran : la scene garde ainsi les memes proportions sur un
    // telephone court comme sur une tablette.
    final horizon = h * 0.68;
    final unite = h * 0.1;

    _nuages(canvas, l, horizon, unite);
    _collineLointaine(canvas, l, h, horizon, unite);
    _village(canvas, l, horizon, unite);
    _collineMediane(canvas, l, h, horizon, unite);
    _premierPlan(canvas, l, h, horizon, unite);
  }

  void _nuages(Canvas canvas, double l, double horizon, double unite) {
    final pinceau = Paint()..color = Colors.white.withValues(alpha: 0.72);
    void nuage(double x, double y, double echelle) {
      final r = unite * 0.3 * echelle;
      canvas.drawCircle(Offset(x, y), r, pinceau);
      canvas.drawCircle(Offset(x + r * 1.1, y + r * 0.15), r * 0.78, pinceau);
      canvas.drawCircle(Offset(x - r * 1.0, y + r * 0.2), r * 0.66, pinceau);
    }

    nuage(l * 0.18, horizon - unite * 2.3, 1);
    nuage(l * 0.79, horizon - unite * 2.8, 0.82);
  }

  void _collineLointaine(
    Canvas canvas,
    double l,
    double h,
    double horizon,
    double unite,
  ) {
    final chemin = Path()
      ..moveTo(0, horizon - unite * 0.2)
      ..quadraticBezierTo(
        l * 0.26,
        horizon - unite * 1.5,
        l * 0.54,
        horizon - unite * 0.9,
      )
      ..quadraticBezierTo(l * 0.8, horizon - unite * 0.3, l, horizon - unite)
      ..lineTo(l, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(chemin, Paint()..color = _Verts.lointain);
  }

  /// Le village : des volumes simples, jamais des details.
  ///
  /// A cette taille, une fenetre dessinee avec soin devient une tache. Ce
  /// qui doit se lire, c'est la silhouette : des toits, un clocher, des
  /// arbres — « une petite ville », reconnaissable en un dixieme de
  /// seconde.
  void _village(Canvas canvas, double l, double horizon, double unite) {
    final base = horizon + unite * 0.1;
    final clair = Paint()..color = _Verts.batiClair;
    final sombre = Paint()..color = _Verts.batiSombre;

    // x relatif, largeur relative, hauteur en unites, toit pointu ?
    const batiments = <(double, double, double, bool)>[
      (0.02, 0.085, 0.9, false),
      (0.12, 0.062, 1.25, true),
      (0.2, 0.095, 0.75, false),
      (0.44, 0.07, 1.15, true),
      (0.53, 0.105, 0.85, false),
      (0.66, 0.062, 1.2, true),
      (0.745, 0.11, 0.78, false),
      (0.88, 0.075, 1.05, true),
    ];

    for (final (xr, lr, hr, pointu) in batiments) {
      final x = l * xr;
      final largeur = l * lr;
      final hauteur = unite * hr;
      final pinceau = pointu ? sombre : clair;

      canvas.drawRect(
        Rect.fromLTRB(x, base - hauteur, x + largeur, base),
        pinceau,
      );

      if (pointu) {
        canvas.drawPath(
          Path()
            ..moveTo(x - largeur * 0.14, base - hauteur)
            ..lineTo(x + largeur * 0.5, base - hauteur - unite * 0.42)
            ..lineTo(x + largeur * 1.14, base - hauteur)
            ..close(),
          pinceau,
        );
      } else {
        // Toit plat legerement deborde : une corniche, qui suffit a
        // distinguer un immeuble d'une simple boite.
        canvas.drawRect(
          Rect.fromLTRB(
            x - largeur * 0.07,
            base - hauteur - unite * 0.1,
            x + largeur * 1.07,
            base - hauteur,
          ),
          sombre,
        );
      }
    }

    _clocher(canvas, l * 0.335, base, l, unite);
    for (final xr in <double>[0.085, 0.3, 0.395, 0.62, 0.705, 0.845, 0.96]) {
      _arbre(canvas, l * xr, base, unite);
    }
  }

  void _clocher(Canvas canvas, double x, double base, double l, double unite) {
    final pinceau = Paint()..color = _Verts.batiSombre;
    final largeur = l * 0.052;
    final hauteur = unite * 2;

    canvas.drawRect(
      Rect.fromLTRB(x, base - hauteur, x + largeur, base),
      pinceau,
    );
    canvas.drawPath(
      Path()
        ..moveTo(x - largeur * 0.18, base - hauteur)
        ..lineTo(x + largeur * 0.5, base - hauteur - unite * 0.85)
        ..lineTo(x + largeur * 1.18, base - hauteur)
        ..close(),
      pinceau,
    );
    // La nef, plus basse, posee contre la tour.
    canvas.drawRect(
      Rect.fromLTRB(x + largeur, base - unite * 0.85, x + largeur * 2.6, base),
      Paint()..color = _Verts.batiClair,
    );
  }

  void _arbre(Canvas canvas, double x, double base, double unite) {
    final pinceau = Paint()..color = _Verts.batiSombre;
    final rayon = unite * 0.3;
    canvas.drawRect(
      Rect.fromLTRB(
        x - unite * 0.045,
        base - unite * 0.55,
        x + unite * 0.045,
        base,
      ),
      pinceau,
    );
    canvas.drawCircle(Offset(x, base - unite * 0.72), rayon, pinceau);
    canvas.drawCircle(
      Offset(x - rayon * 0.62, base - unite * 0.5),
      rayon * 0.68,
      pinceau,
    );
    canvas.drawCircle(
      Offset(x + rayon * 0.62, base - unite * 0.5),
      rayon * 0.68,
      pinceau,
    );
  }

  void _collineMediane(
    Canvas canvas,
    double l,
    double h,
    double horizon,
    double unite,
  ) {
    final chemin = Path()
      ..moveTo(0, horizon + unite * 0.55)
      ..cubicTo(
        l * 0.3,
        horizon - unite * 0.1,
        l * 0.62,
        horizon + unite * 0.75,
        l,
        horizon - unite * 0.05,
      )
      ..lineTo(l, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(chemin, Paint()..color = _Verts.median);
  }

  void _premierPlan(
    Canvas canvas,
    double l,
    double h,
    double horizon,
    double unite,
  ) {
    final chemin = Path()
      ..moveTo(0, horizon + unite * 1.9)
      ..cubicTo(
        l * 0.34,
        horizon + unite * 0.55,
        l * 0.66,
        horizon + unite * 1.05,
        l,
        horizon + unite * 0.25,
      )
      ..lineTo(l, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      chemin,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_Verts.avantHaut, _Verts.avantBas],
        ).createShader(Rect.fromLTRB(0, horizon, l, h)),
    );
  }

  @override
  bool shouldRepaint(_PaysagePainter oldDelegate) => false;
}

/// Le trait courbe sous le slogan.
class _TraitPainter extends CustomPainter {
  const _TraitPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height * 0.2)
        ..quadraticBezierTo(
          size.width * 0.5,
          size.height * 1.25,
          size.width,
          size.height * 0.2,
        ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(
          colors: [_Verts.avantBas, _Verts.avantHaut, _Verts.avantBas],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_TraitPainter oldDelegate) => false;
}

/// L'anneau et son libelle, poses sur le premier plan vert.
class _Chargement extends StatelessWidget {
  const _Chargement();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 38,
          height: 38,
          child: CircularProgressIndicator(
            strokeWidth: 3.4,
            strokeCap: StrokeCap.round,
            color: Colors.white,
            backgroundColor: Colors.white.withValues(alpha: 0.28),
          ),
        ),
        const SizedBox(height: Espaces.md),
        const Text(
          'Chargement...',
          style: TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}
