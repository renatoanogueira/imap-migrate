<div align="right">
  <a href="#english">🇺🇸 English</a> &nbsp;|&nbsp;
  <a href="#português">🇧🇷 Português</a>
</div>

---

## English

### imap-migrate

Bash scripts for migrating emails between IMAP servers using [imapsync](https://imapsync.lamiral.info/).

Two patterns are available, each in its own folder:

| Folder | Pattern | When to use |
|---|---|---|
| `many-to-one/` | N accounts → 1 destination account | Consolidate multiple mailboxes into one |
| `one-to-one/` | 1 account → 1 account | Migrate a full domain to a new server |

---

#### Prerequisites

[imapsync](https://imapsync.lamiral.info/) installed and available on `PATH`.

```bash
# macOS
brew install imapsync

# Ubuntu / Debian
sudo apt install imapsync

# Verify
imapsync --version
```

---

#### many-to-one — N accounts → 1 destination

All source accounts are copied as **subfolders** inside a single destination account.

```
Source                         Destination (single account)
──────────────────             ──────────────────────────────
john@company.com       ──→     INBOX/company/john/
sales@company.com      ──→     INBOX/company/sales/
support@company.com    ──→     INBOX/company/support/
```

**Setup**

```bash
cd many-to-one/
cp accounts.conf.example accounts.conf
```

Edit `accounts.conf`:

```bash
SRC_HOST="source-hostname-or-ip"
SRC_PORT="143"                        # 143 = STARTTLS | 993 = SSL

DST_HOST="imap.your-provider.com"
DST_PORT="993"
DST_USER="destination@yourdomain.com"
DST_PASS="destination-account-password"

ACCOUNTS=(
  "john@company.com|PASSWORD1|company.john"
  "sales@company.com|PASSWORD2|company.sales"
)
```

> The `destination_folder` field uses a **dot** to create hierarchy:
> `"company.john"` → `INBOX/company/john/`

**Run**

```bash
./migrate_emails.sh --dry-run   # simulate without changing anything
./migrate_emails.sh             # run the migration
```

---

#### one-to-one — 1 account → 1 account

Each source account is migrated directly to its destination account, **replicating the folder structure** exactly as it exists on the source.

```
Source                           Destination
────────────────────             ──────────────────────────────
john@old-company.com  ──→        john@new-company.com
  INBOX/Sent                       INBOX/Sent        (identical)
  INBOX/Projects                   INBOX/Projects    (identical)
  INBOX/Spam                       INBOX/Spam        (identical)
```

**Setup**

```bash
cd one-to-one/
cp accounts.conf.example accounts.conf
```

Edit `accounts.conf`:

```bash
SRC_HOST="source-hostname-or-ip"
SRC_PORT="143"                        # 143 = STARTTLS | 993 = SSL

DST_HOST="imap.your-provider.com"
DST_PORT="993"

ACCOUNTS=(
  "john@old.com|SRC_PASSWORD1|john@new.com|DST_PASSWORD1"
  "sales@old.com|SRC_PASSWORD2|sales@new.com|DST_PASSWORD2"
)
```

**Run**

```bash
./migrate_emails.sh --dry-run   # simulate without changing anything
./migrate_emails.sh             # run the migration
```

---

#### Terminal output

Both scripts produce structured visual output:

```
══════════════════════════════════════════════════════════
  IMAP MIGRATION  2024-01-15 10:30:00
══════════════════════════════════════════════════════════

  Source : mail.old.com:143  (STARTTLS)
  Dest   : imap.new.com:993  (SSL)
  Accounts: 3 to migrate

──────────────────────────────────────────────────────────
  [ 1/3 ]  john@old.com
  Dest     john@new.com
  Start    10:30:01
  Log      ./log/imapsync/john_old.com.log
──────────────────────────────────────────────────────────

  ... imapsync output ...

──────────────────────────────────────────────────────────
  ✔  Done  john@old.com  in 2m 34s
──────────────────────────────────────────────────────────

══════════════════════════════════════════════════════════
  MIGRATION SUMMARY  total time: 7m 12s
══════════════════════════════════════════════════════════

  ✔  Success (2)
     •  john@old.com  →  john@new.com  (2m 34s)
     •  sales@old.com  →  sales@new.com  (3m 01s)

  ✘  Failed (1)
     •  support@old.com  →  support@new.com  (log: ...)

  Total  :  3 account(s)  |  2 OK  |  1 failure(s)
  Logs   :  ./log/imapsync/
```

Colors are automatically disabled when output is redirected to a file.

---

#### Security

- `accounts.conf` is listed in `.gitignore` and **must never be committed**
- Only `accounts.conf.example` files (with no real credentials) are versioned
- Passwords are passed directly to `imapsync` and are not exposed in log files

---

#### Logs

Each run generates one log file per account under `log/imapsync/`:

```
many-to-one/log/imapsync/company.john.log
many-to-one/log/imapsync/company.sales.log
one-to-one/log/imapsync/john_old.com.log
```

---

#### imapsync flags

Both scripts use the following flags by default:

| Flag | Effect |
|---|---|
| `--nofoldersizes` | Faster — skips folder size calculation |
| `--delete2duplicates` | Removes duplicates in the destination account |
| `--skipcrossduplicates` | Avoids duplicates across different folders |
| `--useheader Message-Id` | Uses `Message-Id` header to detect duplicates |

To adjust, edit the `COMMON_FLAGS` / `BASE_FLAGS` array in `migrate_emails.sh`.

---

## Português

### imap-migrate

Scripts Bash para migração de e-mails entre servidores IMAP usando [imapsync](https://imapsync.lamiral.info/).

Dois padrões disponíveis, cada um em sua própria pasta:

| Pasta | Padrão | Quando usar |
|---|---|---|
| `many-to-one/` | N contas → 1 conta destino | Consolidar várias caixas em uma só |
| `one-to-one/` | 1 conta → 1 conta | Migrar domínio inteiro para novo servidor |

---

#### Pré-requisito

[imapsync](https://imapsync.lamiral.info/) instalado e disponível no `PATH`.

```bash
# macOS
brew install imapsync

# Ubuntu / Debian
sudo apt install imapsync

# Verificar
imapsync --version
```

---

#### many-to-one — N contas → 1 destino

Todas as contas de origem são copiadas como **subpastas** dentro de uma única conta destino.

```
Origem                         Destino (conta única)
──────────────────             ──────────────────────────────
joao@empresa.com       ──→     INBOX/empresa/joao/
vendas@empresa.com     ──→     INBOX/empresa/vendas/
suporte@empresa.com    ──→     INBOX/empresa/suporte/
```

**Configuração**

```bash
cd many-to-one/
cp accounts.conf.example accounts.conf
```

Edite `accounts.conf`:

```bash
SRC_HOST="ip-ou-hostname-de-origem"
SRC_PORT="143"                        # 143 = STARTTLS | 993 = SSL

DST_HOST="imap.seu-provedor.com"
DST_PORT="993"
DST_USER="conta-destino@dominio.com"
DST_PASS="senha-da-conta-destino"

ACCOUNTS=(
  "joao@empresa.com|SENHA1|empresa.joao"
  "vendas@empresa.com|SENHA2|empresa.vendas"
)
```

> O campo `pasta_destino` usa **ponto** para criar hierarquia:
> `"empresa.joao"` → `INBOX/empresa/joao/`

**Execução**

```bash
./migrate_emails.sh --dry-run   # simula sem alterar nada
./migrate_emails.sh             # executa a migração
```

---

#### one-to-one — 1 conta → 1 conta

Cada conta de origem é migrada diretamente para sua conta destino, **replicando a estrutura de pastas** exatamente como está na origem.

```
Origem                           Destino
────────────────────             ──────────────────────────────
joao@empresa-antiga.com ──→      joao@empresa-nova.com
  INBOX/Enviados                   INBOX/Enviados      (idêntico)
  INBOX/Projetos                   INBOX/Projetos      (idêntico)
  INBOX/Spam                       INBOX/Spam          (idêntico)
```

**Configuração**

```bash
cd one-to-one/
cp accounts.conf.example accounts.conf
```

Edite `accounts.conf`:

```bash
SRC_HOST="ip-ou-hostname-de-origem"
SRC_PORT="143"                        # 143 = STARTTLS | 993 = SSL

DST_HOST="imap.seu-provedor.com"
DST_PORT="993"

ACCOUNTS=(
  "joao@antiga.com|SENHA_SRC1|joao@nova.com|SENHA_DST1"
  "vendas@antiga.com|SENHA_SRC2|vendas@nova.com|SENHA_DST2"
)
```

**Execução**

```bash
./migrate_emails.sh --dry-run   # simula sem alterar nada
./migrate_emails.sh             # executa a migração
```

---

#### Output no terminal

Ambos os scripts produzem saída visual estruturada:

```
══════════════════════════════════════════════════════════
  MIGRAÇÃO IMAP  2024-01-15 10:30:00
══════════════════════════════════════════════════════════

  Origem : mail.antiga.com:143  (STARTTLS)
  Destino: imap.nova.com:993  (SSL)
  Contas : 3 para migrar

──────────────────────────────────────────────────────────
  [ 1/3 ]  joao@antiga.com
  Destino  joao@nova.com
  Início   10:30:01
  Log      ./log/imapsync/joao_antiga.com.log
──────────────────────────────────────────────────────────

  ... saída do imapsync ...

──────────────────────────────────────────────────────────
  ✔  Concluído  joao@antiga.com  em 2m 34s
──────────────────────────────────────────────────────────

══════════════════════════════════════════════════════════
  RESUMO DA MIGRAÇÃO  duração total: 7m 12s
══════════════════════════════════════════════════════════

  ✔  Sucesso (2)
     •  joao@antiga.com  →  joao@nova.com  (2m 34s)
     •  vendas@antiga.com  →  vendas@nova.com  (3m 01s)

  ✘  Falhas (1)
     •  suporte@antiga.com  →  suporte@nova.com  (log: ...)

  Total  :  3 par(es)  |  2 OK  |  1 falha(s)
  Logs   :  ./log/imapsync/
```

As cores são desativadas automaticamente quando a saída é redirecionada para arquivo.

---

#### Segurança

- `accounts.conf` está no `.gitignore` e **nunca deve ser commitado**
- Apenas os arquivos `accounts.conf.example` (sem credenciais reais) são versionados
- As senhas são passadas diretamente ao `imapsync` e não ficam expostas nos logs

---

#### Logs

Cada execução gera um arquivo de log por conta em `log/imapsync/`:

```
many-to-one/log/imapsync/empresa.joao.log
many-to-one/log/imapsync/empresa.vendas.log
one-to-one/log/imapsync/joao_antiga.com.log
```

---

#### Flags do imapsync

Ambos os scripts usam por padrão:

| Flag | Efeito |
|---|---|
| `--nofoldersizes` | Mais rápido — não calcula tamanho das pastas |
| `--delete2duplicates` | Remove duplicatas na conta destino |
| `--skipcrossduplicates` | Evita duplicatas entre pastas diferentes |
| `--useheader Message-Id` | Usa o `Message-Id` para detectar duplicatas |

Para ajustar, edite o array `COMMON_FLAGS` / `BASE_FLAGS` em `migrate_emails.sh`.
