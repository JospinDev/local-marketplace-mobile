import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace_burundi/core/network/api_client.dart';
import 'package:marketplace_burundi/core/network/api_exception.dart';
import 'package:marketplace_burundi/core/network/etat_hors_ligne.dart';
import 'package:marketplace_burundi/core/storage/cache_hors_ligne.dart';
import 'package:marketplace_burundi/core/storage/token_store.dart';

/// Adaptateur sous le client HTTP : il decide ce que « le reseau » repond.
///
/// Tester le mode hors ligne en coupant une vraie connexion n'est pas
/// reproductible. Ce qu'on veut verifier n'est pas le reseau, c'est la
/// DECISION prise selon le type d'echec.
class _Reseau implements HttpClientAdapter {
  _Reseau(this.repondre);

  Future<ResponseBody> Function(RequestOptions options) repondre;
  int appels = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? flux,
    Future<void>? annulation,
  ) {
    appels++;
    return repondre(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object donnees, {int code = 200}) => ResponseBody.fromString(
  jsonEncode(donnees),
  code,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

Future<ResponseBody> _coupure(RequestOptions options) =>
    Future<ResponseBody>.error(
      DioException.connectionError(
        requestOptions: options,
        reason: 'reseau indisponible',
      ),
    );

void main() {
  late Directory dossier;
  late CacheHorsLigne cache;

  setUp(() async {
    dossier = await Directory.systemTemp.createTemp('cache_test');
    cache = CacheHorsLigne();
    await cache.initialiser(base: dossier);
    etatHorsLigne.value = const EtatHorsLigne();
  });

  tearDown(() async {
    await cache.auRepos();
    // Les ecritures du cache sont detachees de la reponse : l'une d'elles
    // peut tenir encore un fichier au moment du nettoyage. Sous Windows,
    // supprimer un dossier dont un fichier est ouvert echoue — on
    // reessaie, puis on abandonne : un dossier temporaire oublie ne fait
    // echouer personne, un test instable si.
    for (var essai = 0; essai < 20; essai++) {
      try {
        if (!dossier.existsSync()) return;
        await dossier.delete(recursive: true);
        return;
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    }
  });

  ApiClient client(_Reseau reseau) {
    final dio = Dio()..httpClientAdapter = reseau;
    return ApiClient(jetons: TokenStore(), dio: dio, cache: cache);
  }

  group('cache', () {
    test('relit ce qui a ete ecrit', () async {
      await cache.ecrire('/public/products/', {'total': 3});
      final entree = await cache.lire('/public/products/');

      expect(entree, isNotNull);
      expect((entree!.donnees as Map)['total'], 3);
    });

    test('une cle inconnue ne renvoie rien', () async {
      expect(await cache.lire('/jamais/vu/'), isNull);
    });

    test('chaque compte a sa cloison', () async {
      // Sur un telephone partage, l'historique d'achats de l'un ne doit
      // jamais etre relu par l'autre.
      cache.changerDeCompte(1);
      await cache.ecrire('/sales/', {'achats': 'de Jean'});

      cache.changerDeCompte(2);
      expect(await cache.lire('/sales/'), isNull);

      cache.changerDeCompte(1);
      expect(await cache.lire('/sales/'), isNotNull);
    });

    test('la deconnexion efface le compte courant, pas les autres', () async {
      cache.changerDeCompte(1);
      await cache.ecrire('/sales/', {'achats': 'de Jean'});
      cache.changerDeCompte(2);
      await cache.ecrire('/sales/', {'achats': 'de Marie'});

      await cache.viderLeCompte();

      expect(await cache.lire('/sales/'), isNull);
      cache.changerDeCompte(1);
      expect(await cache.lire('/sales/'), isNotNull);
    });

    test('sans dossier, ecrire et lire ne plantent pas', () async {
      // Disque plein ou refuse : l'application doit continuer sans cache,
      // pas s'arreter.
      final sansDisque = CacheHorsLigne();
      await sansDisque.ecrire('/x/', {'a': 1});
      expect(await sansDisque.lire('/x/'), isNull);
      expect(sansDisque.estPret, isFalse);
    });
  });

  group('repli du client HTTP', () {
    test('une reponse reussie est conservee', () async {
      final reseau = _Reseau((_) async => _json({'id': 7}));
      await client(reseau).get('/public/products/7/');

      // L'ecriture est detachee de la reponse : on ne fait pas attendre
      // l'ecran pour un acces disque. On attend donc explicitement.
      await cache.auRepos();
      final entree = await cache.lire('/public/products/7/');
      expect(entree, isNotNull);
      expect((entree!.donnees as Map)['id'], 7);
    });

    test('coupure reseau : la copie locale est servie', () async {
      final reseau = _Reseau((_) async => _json({'id': 7, 'titre': 'Riz'}));
      final api = client(reseau);
      await api.get('/public/products/7/');
      await cache.auRepos();

      reseau.repondre = _coupure;
      final donnees = await api.get('/public/products/7/');

      expect((donnees as Map)['titre'], 'Riz');
      expect(etatHorsLigne.value.actif, isTrue);
      expect(etatHorsLigne.value.donneesDu, isNotNull);
    });

    test('coupure sans copie : l erreur remonte', () async {
      final api = client(_Reseau(_coupure));

      await expectLater(
        api.get('/public/products/99/'),
        throwsA(isA<ApiException>()),
      );
      expect(etatHorsLigne.value.actif, isFalse);
    });

    test('un 404 n est JAMAIS masque par le cache', () async {
      // Le point le plus important : une annonce supprimee doit
      // disparaitre. Servir la copie locale la ferait vivre indefiniment.
      final reseau = _Reseau((_) async => _json({'id': 7}));
      final api = client(reseau);
      await api.get('/public/products/7/');
      await cache.auRepos();

      reseau.repondre = (_) async => _json({'detail': 'absente'}, code: 404);

      await expectLater(
        api.get('/public/products/7/'),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'code', 404),
        ),
      );
      expect(etatHorsLigne.value.actif, isFalse);
    });

    test('un 403 n est pas masque non plus', () async {
      final reseau = _Reseau((_) async => _json({'ok': true}));
      final api = client(reseau);
      await api.get('/sales/');
      await cache.auRepos();

      reseau.repondre = (_) async => _json({'detail': 'interdit'}, code: 403);

      await expectLater(api.get('/sales/'), throwsA(isA<ApiException>()));
    });

    test('le retour du reseau efface la banniere', () async {
      final reseau = _Reseau((_) async => _json({'id': 7}));
      final api = client(reseau);
      await api.get('/public/products/7/');
      await cache.auRepos();

      reseau.repondre = _coupure;
      await api.get('/public/products/7/');
      expect(etatHorsLigne.value.actif, isTrue);

      reseau.repondre = (_) async => _json({'id': 7});
      await api.get('/public/products/7/');
      expect(etatHorsLigne.value.actif, isFalse);
    });

    test('l ordre des parametres ne change pas la cle', () async {
      // `?page=2&q=riz` et `?q=riz&page=2` demandent la meme chose.
      final reseau = _Reseau((_) async => _json({'r': 1}));
      final api = client(reseau);
      await api.get('/search/', parametres: {'q': 'riz', 'page': 2});
      await cache.auRepos();

      reseau.repondre = _coupure;
      final donnees = await api.get(
        '/search/',
        parametres: {'page': 2, 'q': 'riz'},
      );

      expect((donnees as Map)['r'], 1);
    });

    test('sansCache : rien n est conserve', () async {
      final reseau = _Reseau((_) async => _json({'non_lues': 4}));
      final api = client(reseau);
      await api.get('/notifications/count/', sansCache: true);
      await cache.auRepos();

      expect(await cache.lire('/notifications/count/'), isNull);
    });
  });
}
