# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

`meu_dindin` is a personal-finance Flutter app (Dart SDK `^3.13.3`) backed by Firebase Auth + Cloud Firestore (project `meu-dindin-c53bd`). Domain code, identifiers, comments, and UI strings are in **Portuguese** (lançamento = transaction, categoria, caixinha = savings pot); keep that when adding code. The default branch is `main`; `origin` is a private GitHub repo (`MEU_DINDIN`). Pushing from a terminal needs an interactive GitHub login (Git Credential Manager), so the user usually pushes through GitHub Desktop.

## Commands

```bash
flutter pub get                                  # install dependencies
flutter run -d <device>                          # run (list devices with `flutter devices`)
flutter analyze                                  # lint/static analysis (flutter_lints)
flutter test                                     # run all tests
flutter test test/widget_test.dart               # run one test file
flutter test --plain-name "<test name>"          # run one test by name
flutter build apk|appbundle|web|windows          # release builds
```

The dev machine is Windows. The analyzer excludes `android/`, `ios/`, `web/`, `windows/`, `macos/`, and `linux/`, so only Dart under `lib/` and `test/` is linted.

`test/widget_test.dart` is still the stale `flutter create` counter test: it references `MyApp`, which no longer exists, so it fails to compile and `flutter analyze` reports that one error. Any real widget test needs Firebase mocked, since `main()` and every service touch `FirebaseAuth.instance` / `FirebaseFirestore.instance`.

## Architecture

Feature-first layout under `lib/<feature>/{models,screens,services}`:

- `app/` — `AppShell`, the post-login navigation shell (see below). No models/services.
- `auth/` — `AuthService` (wraps `FirebaseAuth`), `LoginScreen`, and a `Usuario` model.
- `financeiro/` — `Lancamento` and `Categoria` models; `LancamentoService` and `CategoriaService`; screens for a single lançamento (`LancamentoFormScreen`) and for managing categories (`CategoriasScreen`, `CategoriaFormScreen`).
- `dashboard/` — `DashboardScreen`: month navigator (tap the month label for a year+month picker dialog), balance, and the transaction list for the selected month.
- `recorrentes/` — `LancamentoFixo` (recurring income **or** expense template, e.g. salário, aluguel, internet), `LancamentoFixoService`, and screens `LancamentosFixosScreen`/`LancamentoFixoFormScreen`, both parameterized by `TipoLancamento` rather than duplicated per direction.
- `caixinhas/` — `Caixinha` (a savings pot: viagem, emergência, casa própria...), `CaixinhaService`, and screens `CaixinhasScreen` (list), `CaixinhaFormScreen` (create/edit metadata), `CaixinhaDetalheScreen` (balance + aportar/resgatar actions).

**Startup and navigation** ([lib/main.dart](lib/main.dart)): `main()` calls `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`, then `RootPage` listens to `AuthService().authStateChanges` and shows `AppShell` when signed in, otherwise `LoginScreen`. `AppShell` ([lib/app/app_shell.dart](lib/app/app_shell.dart)) is an adaptive nav shell: a `NavigationRail` on wide screens (≥700dp, e.g. Windows desktop) or a bottom `NavigationBar` on narrow ones, switching between `DashboardScreen`, `LancamentosFixosScreen` (despesa), `LancamentosFixosScreen` (receita), `CategoriasScreen`, and `CaixinhasScreen` — each of which is its own full `Scaffold` with its own `AppBar`/FAB (nested inside the shell's `Scaffold`, which is fine since the shell itself has no `AppBar`). There is no router package (no named routes) and no state-management package; screens read Firestore streams directly via `StreamBuilder`, and cross-screen navigation is plain `Navigator.push(MaterialPageRoute(...))`.

**Services** are singletons (`static final instance` + `factory` constructor) that talk to Firestore directly; there is no repository layer. Every query is scoped to the signed-in user, under `users/{uid}/`:

- `users/{uid}/lancamentos/{autoId}` — fields `data` (Timestamp), `categoriaId`, `valor` (always stored positive), `tipo` (`receita`|`despesa`, the enum's `.name`), `descricao`, `tags`, `criadoEm`.
- `users/{uid}/categorias/{id}` — seeded with defaults from `categoriasReceitaPadrao` / `categoriasDespesaPadrao` in `financeiro/models/categoria.dart` (fixed slug IDs, e.g. `'salario'`); user-created categories get a Firestore-generated ID from `CategoriaService.gerarId()` instead. Fields include `tipo`, `cor`, `icone`, and `ordem` (used for sort order, not exposed as an editable field in the UI).
- `users/{uid}/lancamentosFixos/{autoId}` — recurring income/expense templates (not transactions themselves): `nome`, `categoriaId`, `valor` (a *reference* amount, not necessarily what gets paid — see below), `tipo`, `diaDoMes` (1–31), `criadoEm`.
- `users/{uid}/caixinhas/{autoId}` — savings pots: `nome`, `tipo` (`viagem`|`emergencia`|`economia`|`custom`), `valorAlvo` (nullable — not every pot has a target), `saldoAtual`, `dataPrazo` (nullable Timestamp), `icone`, `criadoEm`.

**Fixed/recurring vs. one-off, and variable bills:** `LancamentoFixo` is only a reminder template (name, category, day of month, reference amount) — it does not itself represent a payment and nothing auto-generates a `Lancamento` from it. Each entry in `LancamentosFixosScreen` has a "Lançar este mês" action (`Icons.send_outlined`) that opens `LancamentoFormScreen` pre-filled from the template via its `origemFixo` parameter, and the same picker is also available inline as an optional dropdown field ("Despesa/receita fixa (opcional)") right in `LancamentoFormScreen` when creating a lançamento from scratch. Either way, on save that also calls `LancamentoFixoService.atualizarValorReferencia` so the template's reference `valor` tracks the last real amount entered. This is how bills with a genuinely variable amount (energia, água) are handled — there's no proportional/estimation formula, just "last actual value becomes next month's estimate." Irregular income (freelance gigs, "trabalho extra") is not meant to go into `LancamentoFixo` at all; it's just a normal `Lancamento` with `tipo: receita`.

**Caixinhas (savings pots) and their money flow:** unlike `LancamentoFixo`, a `Caixinha`'s `saldoAtual` is real, tracked money — it only changes via `CaixinhaService.aportar`/`resgatar`, never edited directly (the edit form only touches `nome`/`tipo`/`valorAlvo`/`dataPrazo`/`icone`). Both `aportar` and `resgatar` use a Firestore `WriteBatch` to atomically (a) adjust `saldoAtual` via `FieldValue.increment` (avoids a stale-read race if two contributions happen close together) and (b) create a real `Lancamento` — `aportar` creates a `despesa` (money leaves the month's spendable balance to sit in the pot) and `resgatar` creates a `receita` (money becomes available again, meant to offset a real expense logged separately). Both use dedicated categories, `categoriaAporteCaixinha`/`categoriaResgateCaixinha` (`financeiro/models/categoria.dart`, ids `'aporte_caixinha'`/`'resgate_caixinha'`) — already part of the default-seeded lists for new accounts, and additionally created on demand via `CategoriaService.garantirCategoria` (checks existence first, so it never overwrites a category the user customized) so older accounts get them the first time they aportar/resgatar. `resgatar` throws if `valor` exceeds the in-memory `caixinha.saldoAtual` passed in — a best-effort guard, not airtight against true concurrent resgates from two devices at once. `CaixinhaService.deletar` takes the whole `Caixinha` (not just an id): if `saldoAtual > 0` it also batches in one final `'Encerramento: <nome>'` receita for the remaining balance, so deleting a pot never silently loses money that was already counted as spent when aported. Past aporte/resgate/encerramento `Lancamento`s are never deleted or rewritten — once a `Caixinha` is gone, the Dashboard's lookup by `caixinhaId` just misses and falls back to the frozen `descricao` text, which is what keeps that history readable.

Things that are easy to trip over:

- Months are passed around as `'YYYY-MM'` strings and converted to a `[start, nextMonthStart)` Timestamp range inside `LancamentoService`.
- Income vs. expense is the `tipo` field, not the sign of `valor`; `Lancamento`/`LancamentoFixo` force `valor` to `.abs()` on creation and on read.
- Default categories are seeded only from `LoginScreen._loginAnonimo`. The email/password methods on `AuthService` (`loginComEmail`, `criarConta`) exist but have no UI and would not seed categories.
- The only login in the UI is **anonymous** auth. Logging out of an anonymous user drops access to that user's data, since the next anonymous sign-in gets a new uid.
- `_userId` falls back to `''` when signed out, which would produce `users//...` paths; the services assume they are only called while authenticated.
- `lancamentosPorCategoriaStream`, the `categorias*Stream` queries, and `LancamentoFixoService.despesasFixasStream`/`receitasFixasStream` all combine a `.where(...)` equality filter with `.orderBy(...)` on a different field, so each needs a Firestore composite index; create them from the link in the runtime error if a query fails.

## Firebase setup

- [lib/firebase_options.dart](lib/firebase_options.dart) is generated by the FlutterFire CLI (web/android/ios/macos/windows; Linux throws `UnsupportedError`). Don't hand-edit it or `android/app/google-services.json` — regenerate with `flutterfire configure` (see [firebase.json](firebase.json)).
- Android applies the `com.google.gms.google-services` plugin in `android/settings.gradle.kts` and `android/app/build.gradle.kts`. The Android `applicationId` is `com.example.meu_dindin`, while the iOS/macOS bundle ID is `com.example.meuDindin`; the Firebase app registrations follow those IDs.
- Firestore security rules live in [firestore.rules](firestore.rules) (each user can only read/write `users/{their uid}/**`; everything else is denied) and composite indexes live in [firestore.indexes.json](firestore.indexes.json); both are referenced from `firebase.json`. Deploy with `firebase deploy --only firestore:rules,firestore:indexes --project meu-dindin-c53bd` (there is no `.firebaserc`, so `--project` is required); this overwrites whatever rules/indexes are in the console. A new query that combines a `.where(...)` equality filter with `.orderBy(...)` on a different field needs a new entry in `firestore.indexes.json` — without one, the stream errors at runtime with "The query requires an index" (Firestore also prints a console link that can create it ad hoc, but the repo copy is the source of truth).

## Lints

`package:flutter_lints/flutter.yaml` with no custom rules ([analysis_options.yaml](analysis_options.yaml)). The current code has existing info/warning-level findings (e.g. `use_key_in_widget_constructors`, `avoid_print`, an unused `_formatarData` method in `dashboard_screen.dart`); they are not errors.
