# Passagem de contexto (handoff) — Meu Dindin

Resumo do que foi feito no ambiente local (branch `superbase`) para quem continuar o trabalho no GitHub (Duet/Gemini, outra pessoa ou outra sessão). Leia também o `CLAUDE.md` (arquitetura completa) e o `README.md`.

## Estado em 2026-12-19

- O app roda 100% no **Supabase** (Auth + Postgres + Realtime). Todo o legado do Firebase foi removido (o projeto antigo foi excluído).
- **Fase 1 (login)**: e-mail/senha, criar conta, visitante que vira conta mantendo os dados, recuperar senha por código. Confirmado funcionando.
- **Fase 2 (famílias/grupos)**: os dados pertencem a um grupo (`grupo_id`), não a uma pessoa. Convite por código (8 caracteres, vale 7 dias), papéis administrador/membro, troca de família ativa pela barra no topo, renomear (admin), sair e apagar. Confirmado na interface com duas contas; RLS validado no banco com 33 cenários de ataque.
- `supabase/migracao_grupos.sql` **já foi aplicada** no banco do projeto. `schema.sql` (versão 3) serve só para instalações novas.
- `flutter analyze`: sem erros (só infos/avisos de estilo antigos). `flutter test`: 12 testes de model passando.

## Commits ainda não enviados ao GitHub (branch `superbase`)

1. `68e348b` Fase 2: grupos/famílias com convite por código
2. `53a6874` Remove legado Firebase e adiciona permissão INTERNET no Android
3. `430bf4d` Renomear família mais visível, licença MIT, limpeza final
4. `6479346` README em português e descrição do pubspec

## Regras que não podem ser quebradas

- Nunca usar a chave `service_role` no app. A URL e a chave `sb_publishable_...` ficam no `supabase.json` (fora do git; modelo em `supabase.exemplo.json`), para quem clonar o projeto não usar o banco do dono. A segurança vem do RLS, não de esconder a chave.
- Toda mudança de banco vira arquivo SQL em `supabase/` (idempotente), e `schema.sql` deve refletir o mesmo modelo.
- Serviços sempre filtram pelo grupo ativo (`GrupoService().idAtivo`); em `categorias` o id se repete entre grupos, então todo update/delete/select por id também filtra `grupo_id`.
- A lista de categorias padrão existe em dois lugares (`semear_categorias` no SQL e `categoriasReceitaPadrao`/`categoriasDespesaPadrao` no Dart): mudar um exige mudar o outro.
- Código, comentários e textos da interface em português.

## O que ainda falta

- Teste manual: trocar de família pela barra, mudar papéis, remover membro, sair/apagar família, botões novos de "Renomear".
- Teste em celular (Android) — ver seção abaixo.
- Login com Google (exige OAuth e links de retorno).
- Painel: linha "A pagar neste mês ≈ R$ X" (previsão das fixas ainda não lançadas).
- Recuperar senha só funciona com SMTP próprio no Supabase e `{{ .Token }}` no modelo "Reset Password".
- Ativar "leaked password protection" no painel do Supabase.
- Riscos conhecidos: contas de visitante criadas em série contornam o limite de tentativas de código; qualquer membro pode alterar o `user_id` (autoria) de uma linha; se o último membro tem a conta apagada, o grupo fica órfão.
- Antes de tornar o repositório público: conferir o nome do repositório no GitHub, apagar a branch `origin/limpeza-firebase` e decidir o nome do titular da licença MIT.

## Como rodar

```bash
flutter pub get
flutter run -d <dispositivo> --dart-define-from-file=supabase.json   # flutter devices lista os disponíveis
flutter analyze
flutter test
```

## Atualização: "família" virou "grupo"

Na interface, "família" agora se chama **grupo** (serve para quem controla o dinheiro sozinho, em casal, com amigos etc.). Só os textos mudaram; no banco e no código as tabelas e funções já eram `grupos`. O grupo pessoal continua "Meu controle" e pode ser renomeado por quem administra.

Ao cadastrar uma despesa/receita fixa nova, há a opção **"Lançar também neste mês"** (ligada por padrão): cria o lançamento do mês no dia escolhido, já ligado ao cadastro fixo (`fixo_id`).
