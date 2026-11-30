import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Une reponse conservee sur le telephone, avec sa date.
///
/// La date n'est pas un detail : elle est affichee. Montrer un prix sans
/// dire de quand il date, c'est laisser croire qu'il est a jour.
class EntreeCache {
  const EntreeCache({required this.donnees, required this.enregistreLe});

  final dynamic donnees;
  final DateTime enregistreLe;
}

/// Cache de lecture des reponses `GET`, pour consulter sans reseau.
///
/// Trois regles le gouvernent :
///
/// 1. **Cloisonnement par compte.** Les achats, les ventes et les messages
///    sont des donnees personnelles. Sans cloison, la personne suivante a
///    ouvrir l'application sur le meme telephone lirait l'historique de la
///    precedente. Chaque compte a son dossier ; la deconnexion le detruit.
/// 2. **Lecture seule.** Rien n'est jamais servi depuis le cache tant que
///    le serveur repond. Le cache n'entre en jeu que sur une panne
///    RESEAU — jamais sur un 403, un 404 ou un 500, qui sont des reponses
///    legitimes qu'il serait faux de masquer par une vieille copie.
/// 3. **Peremption.** Au demarrage, tout ce qui a plus de [peremption] est
///    efface. Un cache qui ne se vide jamais finit par occuper le disque
///    et par servir des donnees d'un autre age.
class CacheHorsLigne {
  CacheHorsLigne({this.peremption = const Duration(days: 7)});

  /// Age au-dela duquel une entree est jetee au demarrage.
  final Duration peremption;

  Directory? _racine;
  String _compte = 'invite';

  /// Les ecritures s'enchainent au lieu de se chevaucher.
  ///
  /// L'accueil declenche cinq appels en parallele ; sans cette file, cinq
  /// ecritures concurrentes se disputent le meme dossier, et sous Windows
  /// l'une d'elles peut ouvrir un fichier qu'une autre deplace. La file
  /// donne aussi un point d'attente net — [auRepos] — sans lequel on ne
  /// peut rien verifier de maniere deterministe.
  Future<void> _file = Future<void>.value();

  /// Vrai une fois le dossier pret. Avant cela, lire et ecrire ne font
  /// rien — l'application doit fonctionner meme si le disque refuse.
  bool get estPret => _racine != null;

  /// [base] n'est fourni que par les tests : la production interroge le
  /// systeme. Un dossier injectable evite d'avoir a simuler le greffon
  /// `path_provider` pour verifier une logique qui n'a rien de natif.
  Future<void> initialiser({Directory? base}) async {
    try {
      // `support` et non `documents` : ce dossier n'est pas expose a
      // l'utilisateur par les gestionnaires de fichiers, et n'est pas
      // sauvegarde dans le nuage. Une copie de donnees personnelles n'a
      // rien a faire dans une sauvegarde iCloud ou Google Drive.
      final dossier = base ?? await getApplicationSupportDirectory();
      final racine = Directory('${dossier.path}/cache_api');
      await racine.create(recursive: true);
      _racine = racine;
      unawaited(_purger());
    } catch (erreur) {
      debugPrint('[cache] indisponible : $erreur');
      _racine = null;
    }
  }

  /// Change de cloison. `null` = visiteur non connecte.
  void changerDeCompte(int? utilisateurId) {
    _compte = utilisateurId == null ? 'invite' : 'u$utilisateurId';
  }

  /// Efface les donnees du compte courant — appele a la deconnexion.
  Future<void> viderLeCompte() async {
    final dossier = _dossierCompte();
    if (dossier == null) return;
    try {
      if (dossier.existsSync()) await dossier.delete(recursive: true);
    } catch (erreur) {
      debugPrint('[cache] effacement impossible : $erreur');
    }
  }

  /// Attend que les ecritures en cours soient terminees.
  Future<void> auRepos() => _file;

  Future<void> ecrire(String cle, dynamic donnees) {
    _file = _file.then((_) => _ecrire(cle, donnees));
    return _file;
  }

  Future<void> _ecrire(String cle, dynamic donnees) async {
    final fichier = _fichier(cle);
    if (fichier == null) return;
    try {
      await fichier.parent.create(recursive: true);
      await fichier.writeAsString(
        jsonEncode({
          // La cle complete est reecrite dans le fichier : deux cles
          // differentes peuvent donner le meme nom de fichier, et on
          // preferera alors ignorer l'entree plutot que de servir la
          // reponse d'une autre requete.
          'cle': cle,
          'le': DateTime.now().toIso8601String(),
          'donnees': donnees,
        }),
      );
    } catch (erreur) {
      debugPrint('[cache] ecriture impossible : $erreur');
    }
  }

  Future<EntreeCache?> lire(String cle) async {
    final fichier = _fichier(cle);
    if (fichier == null || !fichier.existsSync()) return null;
    try {
      final brut = jsonDecode(await fichier.readAsString());
      if (brut is! Map || brut['cle'] != cle) return null;

      final date = DateTime.tryParse(brut['le']?.toString() ?? '');
      if (date == null) return null;

      return EntreeCache(donnees: brut['donnees'], enregistreLe: date);
    } catch (erreur) {
      debugPrint('[cache] lecture impossible : $erreur');
      return null;
    }
  }

  // ------------------------------------------------------------ interne
  Directory? _dossierCompte() {
    final racine = _racine;
    return racine == null ? null : Directory('${racine.path}/$_compte');
  }

  File? _fichier(String cle) {
    final dossier = _dossierCompte();
    return dossier == null ? null : File('${dossier.path}/${_nom(cle)}.json');
  }

  /// Nom de fichier court et stable, derive de la cle.
  ///
  /// Un chemin d'API contient `/`, `?` et `=`, interdits ou pieges dans un
  /// nom de fichier, et peut depasser la longueur permise une fois encode.
  /// On empreinte donc la cle — et comme une empreinte peut collisionner,
  /// la cle complete est verifiee a la lecture.
  static String _nom(String cle) {
    // FNV-1a 64 bits : court, rapide, sans dependance. Il ne s'agit pas
    // de securite, seulement de repartition.
    var empreinte = BigInt.parse('14695981039346656037');
    final premier = BigInt.parse('1099511628211');
    final masque = BigInt.parse('18446744073709551615');

    for (final octet in utf8.encode(cle)) {
      empreinte = (empreinte ^ BigInt.from(octet)) * premier & masque;
    }
    return empreinte.toRadixString(36);
  }

  Future<void> _purger() async {
    final racine = _racine;
    if (racine == null) return;
    final limite = DateTime.now().subtract(peremption);

    try {
      await for (final entite in racine.list(recursive: true)) {
        if (entite is! File) continue;
        if (entite.statSync().modified.isBefore(limite)) {
          await entite.delete();
        }
      }
    } catch (erreur) {
      debugPrint('[cache] purge incomplete : $erreur');
    }
  }
}
