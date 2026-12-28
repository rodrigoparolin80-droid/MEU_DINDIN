# Meu Dindin

App **gratuito e de código aberto** para organizar as finanças pessoais e da família. Feito em Flutter, com Supabase (login, banco Postgres e tempo real) por trás. O objetivo é ajudar brasileiros a organizarem o dinheiro, com os dados de cada pessoa ou família separados dos de todo mundo.

> Todo o código, os comentários e a interface estão em **português**.

## O que o app faz

- **Painel do mês:** saldo, receitas e despesas, com navegação entre meses.
- **Lançamentos:** receitas e despesas com categoria, data, descrição e etiquetas.
- **Categorias:** já vêm com as mais comuns e podem ser criadas, editadas e apagadas.
- **Contas fixas:** aluguel, salário, internet... com valor e dia do mês. Para contas que mudam todo mês (energia, água), a estimativa é a **média dos últimos 3 lançamentos**, e o app mostra o que já foi lançado e o que está pendente.
- **Caixinhas:** reservas (viagem, emergência, casa própria...) com meta e prazo. Aportar e resgatar movimenta o saldo e gera o lançamento correspondente, tudo na mesma transação.
- **Famílias (grupos):** os dados pertencem a um grupo. Você tem o seu controle pessoal e pode criar ou entrar em famílias com **código de convite**. Todos os membros veem e editam os dados da família; só quem administra convida, remove pessoas, muda papéis, renomeia ou apaga a família. Um grupo fica ativo por vez, e dá para trocar pela faixa no topo.
- **Contas:** entrar com e-mail e senha, **visitante** (sem cadastro; pode virar conta depois sem perder nada) e recuperação de senha por código.

## Tecnologias

- [Flutter](https://flutter.dev) (Dart `^3.13.3`), funcionando em Windows, Android, iOS, web, macOS e Linux.
- [Supabase](https://supabase.com): Auth, Postgres com Row Level Security e Realtime.
- Sem pacote de rotas nem de gerenciamento de estado: telas leem *streams* do Supabase direto.

## Como rodar

### 1. Pré-requisitos

- [Flutter](https://docs.flutter.dev/get-started/install) instalado (`flutter doctor` sem erros para a plataforma que você quer usar).
- Uma conta gratuita no [Supabase](https://supabase.com).

### 2. Criar o projeto no Supabase

1. Crie um projeto novo.
2. Em **Project Settings → API**, copie a **URL do projeto** e a chave **publishable** (`sb_publishable_...`).
3. No **SQL Editor**, rode o arquivo [`supabase/schema.sql`](supabase/schema.sql) **inteiro** (tabelas, segurança, funções e tempo real).
4. Em **Authentication → Sign In / Providers**, ative **Allow anonymous sign-ins** (é o modo visitante). Para testar o cadastro por e-mail sem confirmar, desligue **Confirm email**.

### 3. Configurar o app

Copie o arquivo [`supabase.exemplo.json`](supabase.exemplo.json) com o nome `supabase.json`, na mesma pasta, e coloque nele a URL e a chave **publishable** do **seu** projeto.

> O `supabase.json` está no `.gitignore`: fica só no seu computador e não vai para o GitHub.
> **Nunca** coloque a chave `service_role` (secreta) no app. A chave publishable é feita para ficar no app: quem protege os dados é o RLS do banco.

### 4. Rodar

```bash
flutter pub get
flutter run -d windows --dart-define-from-file=supabase.json     # ou: flutter devices para ver as opções
```

Outros comandos úteis:

```bash
flutter analyze            # análise estática
flutter test               # testes (rodam sem internet e sem Supabase)
flutter build apk --dart-define-from-file=supabase.json     # ou appbundle | web | windows
```

No VS Code, a tecla F5 já usa o `supabase.json` (veja [`.vscode/launch.json`](.vscode/launch.json)). Sem o `--dart-define-from-file=supabase.json`, o app abre só na tela "Falta configurar o Supabase".

## Recuperar senha

A recuperação funciona por **código de 6 dígitos** enviado por e-mail (sem links). Para isso, o modelo de e-mail **Reset Password** do Supabase precisa conter `{{ .Token }}`. No plano gratuito esse modelo só pode ser editado depois de configurar um **SMTP próprio** (Authentication → Emails → SMTP).

## Banco de dados já existente

Se você já tem um banco criado por uma versão anterior, **não rode o `schema.sql` de novo**. Rode as migrações que faltam, na ordem. Todas podem ser repetidas sem problema:

1. [`supabase/migracao_contas_variaveis.sql`](supabase/migracao_contas_variaveis.sql): contas de valor variável.
2. [`supabase/migracao_grupos.sql`](supabase/migracao_grupos.sql): famílias. Cada pessoa ganha um grupo pessoal com os dados que já tinha.

## Estrutura do código

```
lib/
├── app/          navegação do app (menu lateral no desktop, barra inferior no celular)
├── auth/         login, cadastro, visitante, recuperação de senha
├── grupos/       famílias: grupo ativo, convites, membros e papéis
├── financeiro/   lançamentos e categorias
├── dashboard/    painel do mês
├── recorrentes/  contas fixas e de valor variável
├── caixinhas/    reservas com meta
├── config/       leitura da URL e da chave do Supabase
└── shared/       erros e conversões de banco
supabase/         schema.sql e migrações
test/             testes dos modelos
```

Cada funcionalidade segue `models/`, `services/` e `screens/`. Os serviços falam direto com o Supabase, e o RLS garante que cada pessoa só enxerga os grupos de que participa. O arquivo [`CLAUDE.md`](CLAUDE.md) tem um guia técnico mais detalhado (decisões de projeto, armadilhas e estado da migração).

## Segurança

- Todas as tabelas usam **Row Level Security**: só membros do grupo acessam os dados dele.
- O código de convite nunca é lido direto da tabela; só administradores o obtêm, por uma função do banco. Ele vale 7 dias e erros repetidos bloqueiam a conta por 15 minutos.
- Achou uma falha de segurança? Abra uma *issue* sem colocar dados sensíveis, ou fale diretamente com quem mantém o projeto.

## Contribuindo

Contribuições são bem-vindas: abra uma *issue* para conversar sobre a ideia ou envie um *pull request*. Mantenha o código, os comentários e os textos da interface em português e rode `flutter analyze` e `flutter test` antes de enviar.

## Licença

[MIT](LICENSE).
