# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

`meu_dindin` is a free, open-source personal/family-finance Flutter app (Dart SDK `^3.13.3`) backed by **Supabase** (Auth + Postgres + Realtime). It was originally built on Firebase/Firestore (project `meu-dindin-c53bd`) and migrated to Supabase; see "Migration status" below. Domain code, identifiers, comments, and UI strings are in **Portuguese** (lançamento = transaction, categoria, caixinha = savings pot); keep that when adding code. Goal: help Brazilians organize their money; data is per-user isolated, family sharing may come later. The default branch is `main`; `origin` is a private GitHub repo (`MEU_DINDIN`). Pushing from a terminal needs an interactive GitHub login (Git Credential Manager), so the user usually pushes through GitHub Desktop.

## Migration status (Firestore → Supabase)

Estado em 2026-12-15. O app roda no Supabase (Windows) com `flutter analyze` sem erros e 8 testes de model passando.

**Resolvido**
- Gravação de lançamentos: confirmada (insert retorna OK; a linha aparece no Dashboard). O sintoma "nada é gravado" não se reproduziu; o que deixava o Dashboard vazio era o **Realtime abrindo com o JWT salvo já expirado** (`InvalidJWTToken`). Corrigido por `_renovarSessaoSeExpirada` em `main.dart` (offline mantém a sessão; refresh recusado desloga).
- Dashboard: um único `StreamBuilder<List<Lancamento>>` no topo alimenta resumo e lista; `debugPrint` temporários removidos.
- Contas variáveis (energia/água): `valor_variavel` + `lancamentos.fixo_id`, estimativa = média dos últimos 3 lançamentos, status lançado/pendente. Exige rodar `supabase/migracao_contas_variaveis.sql` uma vez.
- Fase 1 de login (código pronto): e-mail/senha, criar conta, visitante → conta mantendo os dados, aviso de visitante, saída com confirmação, recuperar senha por código.

**Pendente**
- Testar a Fase 1 na prática (ainda sem confirmação). Recuperar senha só funciona com **SMTP próprio** configurado no Supabase (no plano gratuito o modelo "Reset Password" não é editável sem ele) e `{{ .Token }}` no modelo.
- Login com Google (não implementado: exige OAuth + links de retorno).
- Fase 2: grupos/famílias (tabelas `grupos`/`grupo_membros`, `grupo_id` nos dados, convite por código, novo RLS). Não iniciada; o desenho deve ser aprovado antes de implementar.
- Painel: linha "A pagar neste mês ≈ R$ X" (previsão das fixas ainda não lançadas).
- Limpar o legado Firebase ainda presente: `firebase.json`, `firestore.rules`, `firestore.indexes.json`, `android/app/google-services.json` e as linhas do plugin `com.google.gms.google-services` em `android/settings.gradle.kts` e `android/app/build.gradle.kts`. (`lib/firebase_options.dart` e `lib/auth/models/usuario.dart` já foram removidos; os pacotes Firebase já saíram do `pubspec.yaml`.)
- Android release: faltam `<uses-permission android:name="android.permission.INTERNET"/>` em `AndroidManifest.xml`.
- **Nada disso está commitado**: a branch é `superbase` e o último commit é `19e4e42 atualizacao_caixinha` (2026-09-26); toda a migração e o trabalho posterior estão só no working tree.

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

`test/widget_test.dart` now holds small offline tests of the models (no Supabase, no network). Any widget test that pumps the real app needs Supabase mocked or initialized, since every service uses the global `supabase` client.

## Supabase setup

1. Create a project at supabase.com. In **Project Settings → API** copy the project URL and the **publishable** key (`sb_publishable_...`; the legacy `anon` JWT also works). **Never** put the `service_role` / secret key in the app.
2. Paste both into [lib/config/supabase_config.dart](lib/config/supabase_config.dart). While they are still the `COLE_AQUI_...` placeholders, `main.dart` shows a "configure o Supabase" screen instead of crashing. The publishable key is safe to commit; security comes from RLS, not from hiding it.
3. SQL Editor → run [supabase/schema.sql](supabase/schema.sql) once, whole file (tables, RLS policies, default-category seeding trigger, caixinha RPCs, Realtime publication). If an earlier version of the schema (tables `metas`/`lancamentos`/`categorias` only) was run, drop those first — the commented `drop` lines are at the top of the file.
4. **Authentication → Sign In / Providers**: enable **Anonymous sign-ins** (the only login the UI uses). For testing e-mail/password, turn off "Confirm email".
5. Android release builds need `<uses-permission android:name="android.permission.INTERNET"/>` in `android/app/src/main/AndroidManifest.xml` (debug builds have it automatically).

Database schema (all four tables have `user_id uuid default auth.uid()` and an RLS policy `(select auth.uid()) = user_id` for `authenticated`):

- `categorias` — PK `(user_id, id)`, `id` is **text** (fixed slugs like `'salario'` for defaults; `c_<random>` from `CategoriaService.gerarId()` for user-created). Columns `nome, tipo, cor, icone, ordem, criado_em`.
- `lancamentos` — uuid `id`, `data` (timestamptz), `categoria_id` (text, no FK on purpose), `valor numeric(14,2) >= 0` (always positive; sign comes from `tipo`), `tipo` (`receita`|`despesa`), `descricao`, `tags text[]`, `caixinha_id` (uuid, no FK on purpose), `criado_em`.
- `lancamentos_fixos` — `nome, categoria_id, valor` (reference amount), `tipo`, `dia_do_mes` (1–31), `criado_em`.
- `caixinhas` — `nome, tipo` (`viagem`|`emergencia`|`economia`|`custom`), `valor_alvo` (nullable), `saldo_atual >= 0`, `data_prazo` (date, nullable), `icone`, `criado_em`.
- No foreign keys from `lancamentos` to categories/caixinhas: the app has always allowed deleting a category or caixinha while keeping history; the Dashboard falls back to the frozen `descricao` text when the lookup misses.
- Trigger `ao_criar_usuario` on `auth.users` calls `semear_categorias(uuid)` so every new user (anonymous or e-mail) gets the default categories. **The same list lives in `categoriasReceitaPadrao`/`categoriasDespesaPadrao` in `financeiro/models/categoria.dart` — if you change one, change the other.**
- RPCs (plpgsql, invoker rights so RLS still applies, one transaction each): `aportar_caixinha(p_caixinha_id, p_valor, p_descricao)`, `resgatar_caixinha(...)` (row lock, raises `Saldo insuficiente na caixinha`), `encerrar_caixinha(p_caixinha_id)`.

## Architecture

Feature-first layout under `lib/<feature>/{models,screens,services}`:

- `app/` — `AppShell`, the post-login navigation shell (see below). No models/services.
- `auth/` — `AuthService` (wraps Supabase Auth); screens `LoginScreen` (e-mail/senha + "Entrar como visitante"), `CriarContaScreen` (cadastro normal, or `vincular: true` to turn the current visitor into an e-mail account **keeping the same user id, so all data stays**), `RecuperarSenhaScreen` (two steps, by 6-digit code, no deep link); `validadores.dart` (e-mail/senha validators); widgets `AvisoVisitante` (slim top strip shown by `AppShell` while the user is anonymous) and `sairDaConta(context)` (logout with confirmation — a visitor is warned that data is lost and offered "Criar conta").
- `config/` — `supabase_config.dart`: URL/key constants and the global `supabase` getter (`Supabase.instance.client`).
- `financeiro/` — `Lancamento` and `Categoria` models; `LancamentoService` and `CategoriaService`; screens for a single lançamento (`LancamentoFormScreen`) and for managing categories (`CategoriasScreen`, `CategoriaFormScreen`).
- `dashboard/` — `DashboardScreen`: month navigator (tap the month label for a year+month picker dialog), balance, and the transaction list for the selected month.
- `recorrentes/` — `LancamentoFixo` (recurring income **or** expense template, e.g. salário, aluguel, internet), `LancamentoFixoService`, and screens `LancamentosFixosScreen`/`LancamentoFixoFormScreen`, both parameterized by `TipoLancamento` rather than duplicated per direction.
- `caixinhas/` — `Caixinha` (a savings pot: viagem, emergência, casa própria...), `CaixinhaService`, and screens `CaixinhasScreen` (list), `CaixinhaFormScreen` (create/edit metadata), `CaixinhaDetalheScreen` (balance + aportar/resgatar actions).
- `shared/` — `ErroApp` (exception carrying a message ready to show the user) + `erroDe(contexto, erro)` helper in `erro_app.dart`; `utils/banco.dart` (Postgres ⇄ Dart conversions: `dataParaBanco`, `instanteParaBanco`, `lerData`, `lerNumero`...); `utils/upper_case_text_formatter.dart`.

**Startup and navigation** ([lib/main.dart](lib/main.dart)): `main()` calls `Supabase.initialize(url:, publishableKey:)` (skipped, with a "configure" screen, while the config is a placeholder), then `RootPage` listens to `AuthService().authStateChanges` and shows `AppShell` when there is a user, otherwise `LoginScreen`. `AppShell` ([lib/app/app_shell.dart](lib/app/app_shell.dart)) is an adaptive nav shell: a `NavigationRail` on wide screens (≥700dp, e.g. Windows desktop) or a bottom `NavigationBar` on narrow ones, switching between `DashboardScreen`, `LancamentosFixosScreen` (despesa), `LancamentosFixosScreen` (receita), `CategoriasScreen`, and `CaixinhasScreen` — each of which is its own full `Scaffold` with its own `AppBar`/FAB (nested inside the shell's `Scaffold`, which is fine since the shell itself has no `AppBar`). There is no router package (no named routes) and no state-management package; screens read Supabase streams directly via `StreamBuilder`, and cross-screen navigation is plain `Navigator.push(MaterialPageRoute(...))`.

**Services** are singletons (`static final instance` + `factory` constructor) that talk to Supabase directly through the global `supabase` client; there is no repository layer. RLS scopes every query to the signed-in user, so services do not filter by `user_id` (they only send it when upserting categories). Errors are wrapped in `ErroApp` via `erroDe(...)`. Models use `fromMap`/`toMap` with snake_case column names; `toMap` never includes `id`/`user_id`; enums are stored as `.name`.

- **Streams** use `supabase.from(t).stream(primaryKey: [...])`, which is Realtime under the hood and accepts **only one** server-side filter plus `.order()`/`.limit()`. So `lancamentosDoMesStream('YYYY-MM')` filters `data >= início do mês` on the server and cuts `< início do mês seguinte` in Dart; `lancamentosPorCategoriaStream` filters by category on the server and by month in Dart. Realtime must be enabled for the four tables (done at the end of `schema.sql`); without it the streams load once and never update.
- `CategoriaService.criarCategoriasReceitaPadrao/DespesaPadrao` upsert the Dart default lists with `ignoreDuplicates: true` (never overwrite a customized category). They are still called from `LoginScreen._loginAnonimo`, as a second safety net on top of the DB trigger.
- `LancamentoFixo` and `Caixinha` `toMap` follow the same rules; `Caixinha.toMap` deliberately omits `saldo_atual` and `criado_em` so an edit can never overwrite the balance.

**Fixed/recurring vs. one-off, and variable bills:** `LancamentoFixo` is only a reminder template (name, category, day of month, reference amount) — it does not itself represent a payment and nothing auto-generates a `Lancamento` from it. Each entry in `LancamentosFixosScreen` has a "Lançar este mês" action (`Icons.send_outlined`) that opens `LancamentoFormScreen` pre-filled from the template via its `origemFixo` parameter, and the same picker is also available inline as an optional dropdown field ("Despesa/receita fixa (opcional)") right in `LancamentoFormScreen` when creating a lançamento from scratch. Either way, on save that also calls `LancamentoFixoService.atualizarValorReferencia` so the template's reference `valor` tracks the last real amount entered. Bills with a genuinely variable amount (energia, água) are marked with `valor_variavel` on the `LancamentoFixo`; their estimate is the **average of the last 3 lançamentos** made from that template (`LancamentoFixoService.mediasPorFixo`/`estimativa`), falling back to the reference `valor` while there is no history. That link is `lancamentos.fixo_id` (set when a lançamento is created from a template; no FK, old lançamentos stay `null` and do not count). `LancamentosFixosScreen` uses it to show "✔ lançado neste mês" vs "pendente" per template, and the lançamento form selects the Valor field so the real bill amount is typed over the estimate. Existing databases need `supabase/migracao_contas_variaveis.sql` run once (it adds `valor_variavel` and `fixo_id`; `schema.sql` already has them). Irregular income (freelance gigs, "trabalho extra") is not meant to go into `LancamentoFixo` at all; it's just a normal `Lancamento` with `tipo: receita`.

**Caixinhas (savings pots) and their money flow:** unlike `LancamentoFixo`, a `Caixinha`'s `saldo_atual` is real, tracked money — it only changes via `CaixinhaService.aportar`/`resgatar`/`deletar`, never edited directly (the edit form only touches `nome`/`tipo`/`valorAlvo`/`dataPrazo`/`icone`). Those three methods call the Postgres RPCs above, so the balance change and the matching `Lancamento` happen in **one transaction** (this replaces the Firestore `WriteBatch` + `FieldValue.increment`): `aportar` creates a `despesa` (money leaves the month's spendable balance to sit in the pot) and `resgatar` creates a `receita` (money becomes available again, meant to offset a real expense logged separately). Both use dedicated categories with ids `'aporte_caixinha'`/`'resgate_caixinha'` (`categoriaAporteCaixinha`/`categoriaResgateCaixinha` in `financeiro/models/categoria.dart`) — part of the seeded defaults, and also created on demand inside the RPCs (`on conflict do nothing`, so a customized category is never overwritten) so older accounts get them the first time they aportar/resgatar. `resgatar` keeps a Dart pre-check against the in-memory `caixinha.saldoAtual` for a fast message, but the real guard is in the database (row lock + `Saldo insuficiente na caixinha`), so concurrent resgates from two devices are safe. `CaixinhaService.deletar` takes the whole `Caixinha` (not just an id) but the RPC `encerrar_caixinha` uses the balance stored in the database: if `saldo_atual > 0` it also inserts one final `'Encerramento: <nome>'` receita for the remaining balance, then deletes the pot, so deleting a pot never silently loses money that was already counted as spent when aported. Past aporte/resgate/encerramento `Lancamento`s are never deleted or rewritten — once a `Caixinha` is gone, the Dashboard's lookup by `caixinhaId` just misses and falls back to the frozen `descricao` text, which is what keeps that history readable.

Things that are easy to trip over:

- Months are passed around as `'YYYY-MM'` strings and converted to a `[start, nextMonthStart)` range inside `LancamentoService` (see the one-filter limit of `stream()` above).
- Income vs. expense is the `tipo` field, not the sign of `valor`; `Lancamento`/`LancamentoFixo` force `valor` to `.abs()` on creation and on read, and the DB has `check (valor >= 0)`.
- `timestamptz` values go to the DB as UTC ISO strings (`instanteParaBanco`) and come back converted to local time (`lerData`); `data_prazo` is a plain `date` (`dataParaBanco`).
- Logins in the UI: **e-mail/senha** and **visitante** (anonymous). Logging out of an anonymous user drops access to that user's data, since the next anonymous sign-in gets a new uid — hence the confirmation in `sairDaConta` and the `AvisoVisitante` strip. `AuthService.vincularEmail` does `updateUser(email, password)` on the anonymous user; if the Supabase project has "Confirm email" on, the user stays anonymous (data intact) until the e-mail link is clicked, and `confirmouConta()` ("Já confirmei") refreshes the session to check. Linking to an e-mail that already has an account fails with `email_exists` (data is not merged). Password recovery uses `resetPasswordForEmail` + `verifyOTP(type: recovery)` + `updateUser(password)`; the Supabase "Reset Password" e-mail template **must contain `{{ .Token }}`**. Google login is not implemented (needs OAuth + deep links; see the steps given in the Fase 1 hand-off).
- `_renovarSessaoSeExpirada` (main.dart) refreshes an expired saved session before any Realtime stream opens (an expired JWT makes streams fail with `InvalidJWTToken`). Offline → keeps the session; server rejects the refresh token → local sign-out.
- `AuthService.usuarioId` is `null` when signed out; the services assume they are only called while authenticated (RLS would return nothing / reject the insert otherwise).
- Never use the `service_role` key in the app; if a key was ever committed by mistake, rotate it in the Supabase dashboard.

## Lints

`package:flutter_lints/flutter.yaml` with no custom rules ([analysis_options.yaml](analysis_options.yaml)). The code may have info/warning-level findings (e.g. `use_key_in_widget_constructors`, `avoid_print`, an unused `_formatarData` method in `dashboard_screen.dart`); they are not errors.
