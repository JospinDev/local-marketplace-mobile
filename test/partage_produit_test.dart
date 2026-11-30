import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace_burundi/features/catalogue/domain/produit.dart';
import 'package:marketplace_burundi/features/partage/partage_produit.dart';

/// Le message de partage se verifie ici, pas a l'ecran : il part chez des
/// tiers (WhatsApp, Messenger) ou plus personne ne peut le corriger.
void main() {
  Produit produit({String? lien}) => Produit(
    id: 12,
    titre: 'Telephone Tecno Spark 10',
    slug: 'telephone-tecno-spark-10',
    prix: 450000,
    localisation: 'Bujumbura, Rohero',
    lienPartage: lien,
  );

  test('le lien vient du serveur, jamais du client', () {
    final depuisJson = Produit.depuisJson(const {
      'id': 12,
      'titre': 'Telephone',
      'slug': 'telephone',
      'prix': '450000.00',
      'lien_partage': 'https://local-marketplace.bi/p/12/telephone/',
    });

    expect(
      depuisJson.lienPartage,
      'https://local-marketplace.bi/p/12/telephone/',
    );
  });

  test('serveur sans partage : le champ reste nul, pas vide', () {
    // Une chaine vide passerait les tests de presence et ferait partager
    // un message se terminant par du blanc.
    final depuisJson = Produit.depuisJson(const {
      'id': 12,
      'titre': 'Telephone',
      'slug': 'telephone',
      'prix': '450000.00',
    });

    expect(depuisJson.lienPartage, isNull);
  });

  test('le lien est seul sur la derniere ligne', () {
    // Colle au milieu d'une phrase, un lien n'est pas toujours reconnu
    // par les messageries : sans reconnaissance, pas de vignette.
    final message = PartageProduit.messageDePartage(
      produit(lien: 'https://local-marketplace.bi/p/12/'),
    );
    final lignes = message.split('\n');

    expect(lignes.last, 'https://local-marketplace.bi/p/12/');
    expect(lignes[lignes.length - 2], isEmpty);
  });

  test('le message porte le titre, le prix et le lieu', () {
    final message = PartageProduit.messageDePartage(
      produit(lien: 'https://local-marketplace.bi/p/12/'),
    );

    expect(message, contains('Telephone Tecno Spark 10'));
    expect(message, contains('450'));
    expect(message, contains('Bujumbura, Rohero'));
  });
}
