import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/data/auth_repository.dart';
import 'network/api_client.dart';
import 'storage/cache_hors_ligne.dart';
import 'storage/token_store.dart';

/// Fournisseurs partages par toute l'application.
///
/// Ils sont tous declares ici, et non dans chaque module : c'est ce qui
/// garantit qu'il n'existe QU'UN client HTTP et QU'UN coffre a jetons. Deux
/// clients voudraient dire deux rafraichissements concurrents, donc une
/// deconnexion aleatoire.

/// Coffre a jetons, initialise au demarrage par `main()`.
final tokenStoreProvider = Provider<TokenStore>((ref) {
  throw UnimplementedError(
    'tokenStoreProvider doit etre surcharge dans main() apres initialisation.',
  );
});

/// Cache de consultation hors ligne.
///
/// Contrairement au coffre a jetons, il a une valeur par defaut UTILISABLE
/// plutot qu'une exception : un cache non initialise ne lit ni n'ecrit
/// rien, et l'application fonctionne exactement comme avant. Un accessoire
/// absent ne doit pas faire tomber l'ecran qui s'en sert — c'est
/// precisement ce qui arrivait aux tests d'interface.
///
/// `main()` le remplace par l'instance deja initialisee sur le disque.
final cacheHorsLigneProvider = Provider<CacheHorsLigne>(
  (ref) => CacheHorsLigne(),
);

/// Client HTTP unique.
final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    jetons: ref.watch(tokenStoreProvider),
    cache: ref.watch(cacheHorsLigneProvider),
  );
});

/// Depot d'authentification (module 1).
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    api: ref.watch(apiClientProvider),
    jetons: ref.watch(tokenStoreProvider),
  );
});
