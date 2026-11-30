import 'package:flutter/foundation.dart';

/// Ce que l'application sait de sa propre connexion.
///
/// Elle ne le demande pas au systeme : savoir qu'une carte Wi-Fi est
/// associee ne dit pas que le serveur repond. Un hotspot sans credit, un
/// portail captif d'hotel ou un backend arrete donnent tous les trois une
/// connexion « active » et aucune reponse. Le seul fait qui compte est
/// donc le resultat de la DERNIERE requete reelle.
@immutable
class EtatHorsLigne {
  const EtatHorsLigne({this.actif = false, this.donneesDu});

  /// Vrai quand le dernier appel a ete servi depuis le cache.
  final bool actif;

  /// Date d'enregistrement des donnees affichees.
  final DateTime? donneesDu;

  @override
  bool operator ==(Object other) =>
      other is EtatHorsLigne &&
      other.actif == actif &&
      other.donneesDu == donneesDu;

  @override
  int get hashCode => Object.hash(actif, donneesDu);
}

/// Observable par l'interface, alimente par le client HTTP.
///
/// Un simple `ValueNotifier` plutot qu'un fournisseur Riverpod : le client
/// HTTP est construit avant l'arbre de widgets et ne doit rien savoir de
/// la couche de presentation.
final ValueNotifier<EtatHorsLigne> etatHorsLigne =
    ValueNotifier<EtatHorsLigne>(const EtatHorsLigne());
