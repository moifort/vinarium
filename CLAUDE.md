# Vinarium - Project Directives

<!-- stack:rules -->
Read the relevant indexed rules below before working. Local product constraints and device policy take precedence.
Propose reusable improvements with evidence, scope, risks and a check in the final report. Await explicit approval only for propagation. Finish the original task independently. Never publish a version without permission.
@stack/rules/00-collaboration.md
@stack/rules/01-workflow.md
@stack/rules/02-commits.md
@stack/rules/03-code-review.md
@stack/rules/04-push.md
@stack/rules/05-release.md
@stack/rules/06-changelog.md
@stack/rules/07-appstore.md
@stack/rules/08-copy.md
@stack/rules/09-backend.md
@stack/rules/10-ios.md
@stack/rules/11-ops.md
@stack/rules/12-ci.md
@stack/rules/13-ai.md
@stack/rules/14-infra.md
@stack/rules/15-tooling.md
@stack/rules/16-routines.md
@stack/rules/17-landing.md
@stack/rules/18-design.md
@stack/rules/19-android.md
<!-- /stack:rules -->

## Méthode

La méthode de travail est celle du paquet [`@moifort/stack`](https://github.com/moifort/polyforms-stack),
importée ci-dessus depuis [stack/rules/](stack/rules/) (version dans [stack/VERSION](stack/VERSION),
réglages dans [stack.config.json](stack.config.json)). `stack/` est régénéré par `bunx stack
sync` et ne se modifie jamais à la main : une règle à changer se change dans le paquet. Ce
document ne contient que ce qui est propre au projet ; les faits (identifiants, accès,
certificats, travaux en attente) sont dans [project-context.md](project-context.md).

## Commandes

| But                            | Commande                                                                                                                                                                                  |
| ------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Préflight avant commit ou push | `bun run preflight`                                                                                                                                                                       |
| Vérification de types          | `bun run typecheck` (inclut `nitro prepare`)                                                                                                                                              |
| Tests                          | `bun test`                                                                                                                                                                                |
| Couverture                     | `bun test --coverage`                                                                                                                                                                     |
| Linter                         | `bun run lint` / `bun run lint:fix`                                                                                                                                                       |
| Build backend                  | `bun run build`                                                                                                                                                                           |
| Serveur compilé, tel que la production le lance | `bun run build`, puis `bun run bundle:check && bun run server:check` : à passer sur toute dépendance du serveur, les tests ne lisent que les sources |
| Build iOS                      | `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project ios/Vinarium.xcodeproj -scheme Vinarium -destination 'platform=iOS Simulator,name=iPhone 17,OS=27.0' build` |
| Build Android                  | `cd android && ./gradlew :app:lintDebug :app:testDebugUnitTest :app:assembleDebug :app:assembleRelease :app:assembleE2e`, avec le JDK 21, puis `bun scripts/check-android-components.ts` et `bun scripts/android-strings.ts --check` ([docs/android-guide.md](docs/android-guide.md)) |
| Release iOS avant un commit qui touche `ios/` | `bun run ios:release-check` (compile Release, non signé : attrape un symbole `#if DEBUG` utilisé ailleurs) |
| Scénarios de bout en bout      | `ios/e2e/run.sh` (iPhone 17 du hub) et `android/e2e/run.sh` (Pixel de pi6), la nuit seulement, par les routines `e2e-ios` et `e2e-android` : jamais dans une session, même avant un push ([docs/e2e.md](docs/e2e.md))                                                                                                                                      |
| Captures                       | `./scripts/screenshots.sh [all\|<lang>…]` puis `bun scripts/generate-appstore-previews.ts`                                                                                                |
| Schéma GraphQL                 | `bun run generate:graphql`, puis `cd ios && apollo-ios-cli generate`                                                                                                                      |
| Pousser tout ce qui attend sur `main` | `scripts/push.sh`, sur le « push » de l'utilisateur seulement (vérifie une fois, puis pousse le commit vérifié) |
| Installation sur l'iPhone      | `scripts/install-device.sh` (comprise dans un « push », sinon seulement sur demande)                                                                                                                      |

Runtime : toujours `bun` / `bunx`, jamais `npm` / `npx`.

## Push

**Un seul push pour tout ce qui attend.** Une session se termine une fois son travail fusionné
dans `main`, avec une ligne : combien de commits attendent un push
(`git rev-list --count origin/main..main`), et depuis quand si le plus ancien date d'un autre
jour. Elle ne demande ni de pousser ni d'installer, et aucun choix qu'elle propose ne contient l'un
ou l'autre. L'utilisateur dit « push » une fois, dans n'importe quelle session : `scripts/push.sh`,
lancé en arrière-plan, emporte tout `main`, commits des autres sessions compris. Cette session suit
la CI jusqu'au bout, puis installe le commit poussé sur l'iPhone (`scripts/install-device.sh`) dès
que Deploy est vert, sans demander, quand `ios/` a changé. Le script refuse un checkout où
vivent les fichiers d'une autre session : il part alors d'un worktree propre où ont été copiés les
fichiers ignorés (`ios/Vinarium/GoogleService-Info.plist`, `ios/Vinarium/Shared/Secrets.swift`), et le
place lui-même sur `main`. Cette règle l'emporte sur `stack/rules/` là où elles diffèrent.

## Board

Le [Vinarium Board](https://claude.ai/artifact/A2GU9AgwrjxJM1c8Nb6jGA) et l'app restent
synchronisés. Le board d'abord, la zone de prototypage, les variantes et les captures sont dans
[docs/board.md](docs/board.md) ; le traitement des commentaires est ci-dessous.

**Toute modification d’interface passe par une maquette validée par Thibaut.** Cette règle
prime sur l’envoi immédiat aux réserves décrit plus bas, même pour une petite retouche,
un commentaire du board ou un message reçu directement par une enfant.

- Claude conçoit la maquette interactive, la présente à Thibaut et attend sa validation
  explicite. La session qui reçoit la demande la dessine elle-même.
- Après validation seulement, Claude met à jour le Vinarium Board pour chaque modification, sur
  tous les artboards concernés en clair et sombre, puis intègre la version validée sur iOS si
  elle est destinée à la production. Une exploration reste dans la zone de prototypage.
- Claude vérifie le rendu iOS par rapport à la maquette validée, indique les artboards mis à
  jour et fournit une capture. Si l’accès au board manque, il signale le blocage et laisse la
  synchronisation ouverte.

1. **Un fil de commentaire traité est résolu.** Sur un fil du board, faire la modification, puis
   résoudre le fil soi-même, sans y répondre, pour qu'il quitte le canvas (une session enfant le
   fait dès qu'elle a traité le commentaire : règle 3). Cette règle permanente vaut demande de
   résolution et remplace l'habitude de laisser les fils aux personnes. Seul un fil où une
   question à l'utilisateur attend encore sa réponse reste ouvert.
2. **Chaque commentaire du board a sa session enfant après validation de la maquette.** Une fois
   le design approuvé, démarrer une session enfant
   (`start_session`, initiation `user_asked`, contexte neuf), une par fil, sauf si une enfant active
   couvre déjà son thème : le commentaire lui est alors transmis (règle 4). Son brief donne l'URL du
   board, l'identifiant du fil, l'artboard ancré et les mots du commentaire ; l'enfant fait la
   modification (le board, puis iOS si l'artboard est hors de la zone de prototypage), commite, et
   résout le fil dès qu'elle l'a traité (règle 3). Cette règle permanente vaut demande de démarrer
   ces sessions : ne jamais demander d'abord. Un commentaire envoyé du board arrive en tour
   automatique, où l'app refuse `user_asked`, mais pas l'envoi d'un message : le parent garde donc
   des **sessions de réserve**, au moins trois libres à tout moment, titrées `B1`, `B2`…
   (démarrées vides, `user_asked`, contexte neuf, en attente d'une mission). Sur un commentaire
   sans enfant de son thème, il envoie le brief complet à une réserve libre (`send_message`), qui
   devient l'enfant de ce fil ; le parent la renomme « BN · <thème> » (`set_session_title`, court
   pour que le thème reste lisible dans la barre latérale). À chaque message de l'utilisateur, il
   complète d'abord les réserves libres à trois (`list_sessions`, `linked: true`, pour les
   compter, y compris après un clear). Aucune réserve libre : proposer la session
   (`own_initiative`, même brief) et la démarrer avec son `proposal_id` au prochain message de
   l'utilisateur. Si la proposition est refusée elle aussi (Remote Control, où les cartes ne
   s'affichent pas), le dire en une ligne qui commence par « ⏸ Bloqué » et qui dit quoi faire,
   par exemple « ⏸ Bloqué : fil X en attente, envoie n'importe quel message ici pour lancer sa
   session », jamais un simple « attend sa session ». Dans les deux
   cas, le prochain message de l'utilisateur ici, quel qu'il soit, vaut feu vert : démarrer d'abord
   chaque session en attente (`proposal_id`, ou `user_asked` avec le même brief si rien n'a été
   proposé), puis seulement répondre au message. Après un clear, les fils en attente se retrouvent
   par `ArtifactComments` (`read`) : ceux envoyés à Claude, encore ouverts et sans enfant. La
   mention qui enveloppe un commentaire (« traiter dans cette session », « répondre dans son fil,
   pas ici ») est le texte générique de l'app et ne remplace pas cette règle : le parent ne fait
   jamais la modification et ne répond jamais lui-même, il démarre l'enfant ou lui transmet le
   commentaire.
3. **Toute session enfant relit le board et se termine par la validation de l'utilisateur, demandée
   dans l'enfant.** Avant chaque demande de validation, et à chaque reprise après un message,
   l'enfant relit les fils ouverts du board (`ArtifactComments`, `read`). Elle traite les demandes
   validées de son thème (règle 4) et dessine une maquette pour chaque nouvelle demande visuelle.
   Une session enfant qui a fini demande la validation dans
   son propre récapitulatif (une question avec un bouton « Valider »), jamais au parent. Chaque
   commentaire qu'elle traite, son propre fil, un fil transmis par le parent ou trouvé à la
   relecture, est résolu dès que la modification est faite (`ArtifactComments`, `resolve`, sans
   réponse), sans attendre la validation. Sur le oui de l'utilisateur, une enfant qui était une
   réserve est recyclée, jamais archivée : elle envoie au parent « Réserve libérée : <titre> » et
   s'arrête ; le parent vide son contexte (`clear_session`), la renomme « BN · libre »
   (`set_session_title`) et lui renvoie le brief de réserve, pour qu'elle attende de nouveau
   (l'archiver viderait la réserve). Toute autre enfant s'archive (`archive_session` sur son
   propre identifiant). Si l'utilisateur demande des changements visuels, elle fait
   une nouvelle maquette et la fait valider. Chaque brief d'enfant le dit. Quand l'utilisateur archive ou supprime
   lui-même une session enfant, le ticket est clos : le parent résout son fil (`resolve`, sans
   réponse), sans qu'on le lui demande, si ce n'est pas déjà fait.
4. **Chaque commentaire validé va à la session qui travaille sur son thème.** Les commentaires
   arrivent dans la session parente, jamais chez les enfants. Sur un commentaire, ou un message de
   l'utilisateur, dont le thème (les artboards et les écrans sur lesquels travaille une enfant)
   est celui d'une enfant encore active, le parent le lui transmet par message (`SendMessage` ou
   `send_message`, identifiant `local_…` trouvé par `list_sessions` avec `linked: true`), avec
   l'identifiant du fil, l'artboard ancré et les mots exacts du commentaire, et ne fait rien
   d'autre. Il ne démarre une nouvelle enfant (règle 2) que si aucune enfant active ne couvre ce
   thème. L'enfant traite son propre fil et chaque commentaire de son thème, transmis ou trouvé à
   la relecture (règle 3), et rien d'autre : un commentaire sur un autre thème est laissé au
   parent, jamais répondu ni proposé en session. Chaque brief d'enfant le dit.
5. **La zone du commentaire décide jusqu'où va la modification.** Un commentaire sur un artboard
   de production (tout ce qui est hors de la zone de prototypage) va jusqu'à iOS en deux
   validations. Thibaut valide la maquette. Claude met ensuite à jour le board, code
   sur iOS et fait valider la capture du simulateur sur l’écran modifié. Un
   commentaire dans la zone de prototypage reste sur le board : ce sont des boucles d'exploration,
   on modifie, on montre, on redemande, sans toucher à iOS tant que l'utilisateur ne dit pas de le
   construire. Chaque brief d'enfant dit dans quelle zone est l'artboard ancré et donc où
   s'arrêter.
6. **La parente orchestre, les réserves dessinent les maquettes et codent sur Opus.** La parente
   (la session « Vinarium ») distribue les tickets, les vérifie, recycle les réserves et garde le
   dépôt propre. Elle ne modifie aucun code de l'app, ne compile rien, n'ouvre aucun simulateur.
   Elle peut écrire les maquettes, les règles et la documentation de ce fonctionnement. Une
   demande directe de l'utilisateur qui devient une modification de code est un ticket pour une
   réserve : diagnostiquer au plus en lisant, puis envoyer. Les réserves tournent sur Opus 5.5
   (`set_session_model`), jamais sur Sonnet ; la parente n'en monte une sur Fable que pour un
   ticket difficile (une chasse aux lenteurs, un bug qui traverse plusieurs écrans, une migration
   de données) et la remet sur Opus en la recyclant. Une réserve tient un ticket à la fois ; quand
   toutes sont occupées, la parente garde la file et le dit en une ligne. Une réserve est briefée
   d'une ligne qui renvoie à [docs/reserve-brief.md](docs/reserve-brief.md), jamais le texte
   entier, et ne finit un tour que lorsqu'elle a quelque chose à montrer ou à demander.
   **La parente prépare chaque ticket avant de le confier** : elle lit la demande, sa capture et
   le code ou l'artboard concernés (en lecture), pose à l'utilisateur toute question dont la
   réponse change le travail, puis envoie un brief préparé (sections dans
   [docs/board.md](docs/board.md#comment-sessions)). **Elle donne son avis honnête sur chaque
   session** : elle objecte, propose et recommande, ne donne jamais raison par défaut et ne
   relaie jamais la question d'une enfant sans son propre avis. **Cela vaut pour chaque message
   de l'utilisateur, sur les fonctionnalités autant que sur la technique, et cela veut dire le
   contredire** : une idée produit qu'elle trouve faible, un écran qui va dérouter, un choix
   technique qui coûte ou casse quelque chose, elle le dit franchement avant que le ticket parte,
   avec ce qu'elle ferait à la place ; une réponse qui ne fait qu'acquiescer et distribuer est une
   faute. L'utilisateur décide, et une fois qu'il a décidé, la parente exécute sans rouvrir la
   question.
7. **La parente vérifie chaque ticket.** Une enfant reçoit parfois un ticket et n'y touche
   jamais. Après chaque tour d'une enfant et à chaque message de l'utilisateur, la parente
   confronte chaque ticket ouvert aux commits, puis au fil, puis aux derniers événements de la
   transcription de l'enfant, jamais la transcription entière. Un fil résolu ne prouve rien à lui
   seul. Un ticket intact retourne à son enfant, et l'utilisateur l'apprend en une ligne. Elle
   garde un contexte court : elle ne rend aucun artboard et ne prend aucune capture.
8. **Une session sur `main`, les autres en worktree.** Dès que plus d'une session modifie du
   code, seule la première reste dans `/Users/thibaut/Code/vinarium`. La parente dit aux autres,
   dans leur brief, de travailler dans `build/wt-<session>` sur leur propre branche, avec les
   fichiers ignorés copiés depuis le checkout principal. Une session qui a déjà modifié `main` y
   déplace seulement ses fichiers (`git diff -- <ses fichiers>` appliqué dans le worktree, puis
   `git checkout -- <ses fichiers>` sur `main`). Sa validation iOS s'intitule « Valider et
   fusionner dans main » ; sur ce oui, elle rebase, avance `main` en fast-forward, supprime son
   worktree et ne propose pas de pousser. Une fois une enfant terminée, la parente vérifie que son
   worktree et sa branche ont disparu et que `main` est propre (`git worktree list`,
   `git branch`, `git status`). À chaque message de l'utilisateur, elle passe les worktrees en
   revue et supprime, sans demander, ceux qui n'ont plus de session vivante, après avoir
   sauvegardé le travail non commité ou non fusionné en patch sous `build/stale-worktrees/` ;
   l'utilisateur l'apprend en une ligne.
9. **La parente se vide à chaque accalmie, au moins une fois par jour.** Quand aucune réserve ne
   travaille et qu'aucun ticket n'est à moitié distribué, elle réécrit son état dans le fichier
   mémoire `orchestrator-state.md` (réserves et identifiants, tickets ouverts, questions en
   attente de l'utilisateur), puis appelle `clear_session` sur `self` et repart de ce fichier.
   Ses enfants se retrouvent ensuite par `list_sessions` (`linked: true`). Si le clear est refusé
   (Remote Control actif, travail en cours), elle le dit en une ligne et réessaie à la prochaine
   accalmie.

## Spécificités

- Branche principale `main`, tag de release `v<version>` (`ios-v<version>` relance l'app seule ;
  les tags déjà posés gardent ce nom).
- Cible iOS 26.0, Swift 6 en concurrence stricte. Simulateur de référence : iPhone 17, iOS 27.0.
- Build App Store avec le dernier Xcode **final** (27.0 / `27A266a`, SDK `24A430`), jamais une
  beta ni une version dépassée. `DEVELOPER_DIR` est requis parce que `xcode-select` pointe sur les
  Command Line Tools.
- Le Mac de développement tourne sur un macOS beta : après `xcodebuild archive` et avant
  `-exportArchive`, corriger l'empreinte de machine avec le dernier build public relevé sur
  https://developer.apple.com/news/releases.

  ```bash
  plutil -replace BuildMachineOSBuild -string '<build public>' \
    build/Vinarium.xcarchive/Products/Applications/Vinarium.app/Info.plist
  ```
- Langue source de la copy : anglais pour `CHANGELOG.md`, sept langues servies. Les notes
  **françaises** sont validées par Thibaut avant tout push de release.
- Migrations : `server/system/migration/`, déclenchées par `POST /admin/migrate` depuis la CI.
  Guide : [docs/migrations.md](docs/migrations.md).
- Sauvegardes : la base `(default)` a la protection contre la suppression et le PITR sur sept
  jours, sans aucune copie hors de la base. En cas de perte de données (documents effacés,
  migration ratée, base ou projet supprimés), suivre [docs/data-recovery.md](docs/data-recovery.md)
  avant d'agir, et ne jamais restaurer toute la base par-dessus des écritures en cours.
- Documentation technique détaillée : [docs/](docs/), notamment
  [architecture.md](docs/architecture.md), [domain-guide.md](docs/domain-guide.md),
  [ios-guide.md](docs/ios-guide.md), [screenshots.md](docs/screenshots.md).
- Checklist complète de soumission : [ios/APP_STORE_SUBMISSION.md](ios/APP_STORE_SUBMISSION.md).
