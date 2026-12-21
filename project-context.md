# Contexte projet Vinarium

Les faits propres à ce dépôt. La méthode de travail est dans [stack/rules/](stack/rules/) (paquet `@moifort/stack`) ;
ici, uniquement ce qui n'a de sens que pour Vinarium.

Règle : ce qui est une **règle** va dans le paquet `@moifort/stack`, ce qui est un **fait** reste ici.

## Environnements

| Environnement | Identifiant     | Notes                                                                                                                          |
| ------------- | --------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| Production    | `vinarium-prod` | Confirmé par `infra/terraform.tfvars`, `infra/backend.tf`, `ios/Vinarium/GoogleService-Info.plist`                             |
| Héritage      | `cave-a-vin`    | Ancien nom de projet, encore présent dans `.firebaserc` à la racine. Piège classique sur toute commande `gcloud` ou `firebase` |

Pour tout script firebase-admin : `GOOGLE_CLOUD_PROJECT=vinarium-prod`. L'identifiant par défaut
a besoin d'un projet de quota : `gcloud auth application-default set-quota-project vinarium-prod`.

Compte utilisateur unique en production : `KyTjMU39NBhfakGxExfqLmC5OYU2`.

## Comptes et consoles

- Consoles GCP, Firebase et Analytics : compte `thibaut@polyforms.co`. Forcer la sélection avec
  `?authuser=thibaut@polyforms.co` dans l'URL.
- Dépôt GitHub : `moifort/vinarium`, fusion en squash uniquement.

## Design

- Vinarium Board : https://claude.ai/artifact/A2GU9AgwrjxJM1c8Nb6jGA, artefact Design privé.
  Méthode dans [docs/board.md](docs/board.md).

## Analytique et supervision

- Propriété GA4 `548838755` (projet `vinarium-prod`), dans le compte Analytics `343114634`
  « Default Account for Firebase ». L'autre compte Analytics visible sur le gmail personnel
  agrège des sites sans rapport : ne rien y brancher.
- Exploration « Funnel d'activation » : `first_open` puis `onboarding_completed`, `bottle_added`,
  `cellar_stocked`, `purchase_completed`.
- Rapport hebdomadaire par courriel le vendredi. Il finissait en indésirable, un filtre a été
  posé.
- Envoi des sources et des cartes de correspondance au service de rapport d'erreurs : acquis et
  validé, ne pas redemander l'autorisation.
- Routine de relecture des montées de dépendances : `trig_01WTQJCmwsBLe8ZTbEPAw5pH`, un jour sur
  deux à 07:00 UTC.

## Appareils de test

- iPhone physique « TiPhone junior », UDID `00008130-000A2068029A001C`, signature de
  développement automatique, équipe `46C337T7YN`. Installation par `scripts/install-device.sh`,
  jamais sans accord.
- Simulateur de référence : iPhone 17, iOS 27.0.

## Accès serveur et données héritées

- Serveur maison CasaOS : `ssh casaos@192.168.1.199`, clé SSH configurée.
- Données de l'ancienne application mono-utilisateur sous `/DATA/AppData/cave-a-vin/db/`. Pas de
  `rsync` sur la machine : passer par `tar` au travers de SSH.
- Migration vers Firestore faite le 2026-07-02 (54 bouteilles). Copie locale de l'export dans
  `.data/casa-db/`, ignorée par git.
- L'adresse `192.168.0.165` vue dans `.env` est un autre service, pas cet accès.

## Certificats, clés et secrets GitHub

| Secret                                                                 | Rôle                                                                                        |
| ---------------------------------------------------------------------- | ------------------------------------------------------------------------------------------- |
| `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`                            | Clé App Store Connect `vinarium-ci` (`M7447599QX`, rôle Admin), téléversement et soumission |
| `IOS_DIST_CERT_P12`, `IOS_DIST_CERT_PASSWORD`, `IOS_PROVISION_PROFILE` | Signature manuelle de l'archive, expiration du certificat le **2027-07-15**                 |
| `IOS_GOOGLE_SERVICE_INFO_PLIST`                                        | Fichier de configuration Firebase, ignoré par git                                           |
| `APPLE_*`                                                              | Clé Sign in with Apple utilisée par Terraform. À ne pas confondre avec les `ASC_*`          |

Poser un secret sans l'exposer : `base64 -i <fichier> | tr -d '\n' | gh secret set NOM`.

## Emplacements des jetons

`NITRO_API_TOKEN` est répliqué dans `.env`, `ios/Vinarium/Shared/Secrets.swift` et
`ios/VinariumUITests/Support/TestSecrets.swift`. Les deux fichiers Swift sont ignorés par git et
ont un `.example` à côté. `SENTRY_AUTH_TOKEN` vit dans `.env`, jamais affiché ni committé.

## Décisions propres au projet

- **Liens universels d'invitation** : ils passent par `vinarium-prod.web.app`, pas par
  `vinarium.app`. Ce domaine est enregistré chez Namecheap sur un compte auquel Thibaut n'a pas
  accès, et son DNS pointe encore sur une IP de parking. Le host est centralisé dans
  `InvitationLink.host`. Tout changement d'entitlement exige une nouvelle version App Store.
- **Sept langues** : français source, plus anglais, allemand, espagnol, italien, portugais,
  japonais. Catalogue `ios/Vinarium/Resources/Localizable.xcstrings`, liste partagée côté serveur
  dans `server/domain/shared/language.ts`. Prix toujours stockés en euros, convertis à
  l'affichage.
- **Symboles d'onglets personnalisés** générés par `scripts/generate-tab-symbols.swift`. Ne jamais
  éditer les SVG committés. Contraintes du format : groupes `Ultralight-M`, `Regular-M`,
  `Black-M`, toutes les lignes guides requises dès qu'un groupe porte une transformation, et le
  moteur de rendu ignore les styles de trait et la règle de remplissage : les traits doivent être
  pré-étendus et les trous enroulés en sens inverse.
- **Écran de lancement** : fond `LaunchBackground` = anthracite `#26272C` (celui de l'ancienne icône aux capsules), seul
  affiché par l'écran de lancement système ; `LaunchCurtain` fait ensuite apparaître en fondu une
  surface de vin dessinée par un shader Metal compilé sur l'appareil : le Xcode de la machine n'a
  pas le Metal Toolchain (téléchargement à part, `xcodebuild -downloadComponent MetalToolchain`),
  un fichier `.metal` ferait échouer le build. L'étiquette du rideau ne porte plus l'icône (retirée
  le 15 novembre 2026, avec `LaunchIcon.imageset`). Le simulateur met en cache l'écran de lancement : désinstaller l'app pour en voir un
  nouveau.
- **Schéma GraphQL édité à la main** : `bun run generate:graphql` reformate tout le fichier et
  noie les vrais changements. On édite les changements sémantiques à la main et on vérifie
  l'équivalence en comparant les schémas triés lexicographiquement. Le binaire de génération du
  client iOS vient du checkout SwiftPM, il n'est pas dans le `PATH`. Les scalaires personnalisés
  édités à la main doivent être committés, sinon l'archive de la CI casse.
- **Exclusions du linter** : `shared/` (SDL généré), `server/system/changelog-content.ts`
  (gitignoré, régénéré au déploiement), `ios/Vinarium/Assets.xcassets/**`,
  `Localizable.xcstrings`.
- **Bornes de dépendances** imposées par la chaîne de déploiement en npm strict : `graphql < 17`,
  `firebase-admin < 14`. Garde-fou dans le job `deploy-deps` de `test-unit.yml`.

## Travaux en attente

- Écran Admin : le flag `admin: true` se pose à la main sur `user-profiles/<uid>` en console
  Firestore.
- **Abonnement obligatoire, à livrer avec la prochaine release (celle qui suit la 1.9).** Les
  commits `39b8e11f` à `a358f861` ne partent pas avant : pousser `main` publie les nouveaux tarifs
  sur le site et ferme le plan gratuit sur le serveur, alors que l'app en vente n'a pas l'écran
  d'abonnement. Le jour de la release, sur accord de Thibaut, dans cet ordre :
  1. mettre `FREE_PLAN_ENDED_AT` (serveur) à la date de la release ;
  2. notes de version françaises validées, push de `main`, tag ;
  3. recopier dans App Store Connect la note de validation de `ios/APP_STORE_LISTING.md` ;
  4. dès que la version est en vente, `scripts/appstore-prices.ts --apply` (4,99 €/mois,
     34,99 €/an, mois gratuit sur l'annuel ; les abonnés actuels gardent leur prix).

## Facturation

- Export BigQuery du compte de facturation `01B9B2-D51D23-1EF14D` :
  `vinarium-prod.billing_export.gcp_billing_export_v1_01B9B2_D51D23_1EF14D`, variable GitHub
  `GCP_BILLING_TABLE`. Il contient les lignes de tous les projets du compte (Shiori compris) :
  le serveur filtre sur son propre projet. Environ un jour de retard.
- Gemini y apparaît sous `service.description = 'Gemini API'`, sans ligne de crédit en usage
  prépayé ; l'infrastructure porte les crédits du niveau gratuit.
- Clé Gemini du serveur : clé « Vinarium server » du projet `vinarium-prod`
  (`74856748-4e74-41d4-9a7b-75c100003fb1`), limitée à `generativelanguage.googleapis.com`, posée
  dans le secret `GEMINI_API_KEY` le 2026-10-04. Avant, elle vivait dans le projet AI Studio
  partagé « Perso », hors de l'export : `FIRST_BILLED_MONTH` vaut `2026-10`, aucune comparaison
  avec un mois antérieur. L'ancienne clé « Perso » reste valide tant qu'elle n'est pas supprimée.
- `ASC_VENDOR_NUMBER` (`94007373`) est posé : les revenus App Store remontent.
- Sessions GA4 : `vinarium-runtime@vinarium-prod.iam.gserviceaccount.com` est Lecteur de la
  propriété `548838755` (accordé le 2026-10-04), variable GitHub `GA4_PROPERTY_ID` posée. Dans le
  navigateur intégré, la gestion des accès GA4 ne s'affiche qu'avec `?authuser=0` (l'adresse
  `authuser=thibaut@polyforms.co` laisse le panneau vide, réponse 401).
