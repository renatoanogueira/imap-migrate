#!/usr/bin/env bash
# =============================================================================
# migrate_emails.sh — Template de migração IMAP 1-para-1 com imapsync
#
# USO RÁPIDO:
#   1. Copie accounts.conf.example → accounts.conf
#   2. Preencha as variáveis em accounts.conf (servidores + contas)
#   3. Execute: ./migrate_emails.sh [--dry-run]
#
# FLAGS:
#   --dry-run   Simula a migração sem copiar ou alterar nenhum e-mail
#   --help      Exibe esta ajuda
#
# COMO FUNCIONA:
#   Cada conta de origem é migrada diretamente para sua conta destino,
#   replicando a estrutura de pastas exatamente como está na origem.
#   Exemplo: INBOX/Enviados → INBOX/Enviados  (na conta destino)
#
#   O arquivo accounts.conf NÃO deve ser commitado (está no .gitignore).
# =============================================================================

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${SCRIPT_DIR}/accounts.conf"
LOG_DIR="${SCRIPT_DIR}/log/imapsync"

# ── Cores (desativa automaticamente fora de terminal) ─────────────────────────
if [[ -t 1 ]]; then
  C_RESET='\033[0m'
  C_BOLD='\033[1m'
  C_DIM='\033[2m'
  C_GREEN='\033[0;32m'
  C_RED='\033[0;31m'
  C_YELLOW='\033[1;33m'
  C_CYAN='\033[0;36m'
  C_BLUE='\033[0;34m'
else
  C_RESET='' C_BOLD='' C_DIM='' C_GREEN='' C_RED='' C_YELLOW='' C_CYAN='' C_BLUE=''
fi

# ── Helpers de saída ──────────────────────────────────────────────────────────
sep_double() { printf "${C_DIM}%s${C_RESET}\n" "══════════════════════════════════════════════════════════"; }
sep_single() { printf "${C_DIM}%s${C_RESET}\n" "──────────────────────────────────────────────────────────"; }

log_error() { printf "  ${C_RED}${C_BOLD}✘${C_RESET}  %s\n" "$*"; }

duration() {
  local secs=$1
  local m=$((secs / 60))
  local s=$((secs % 60))
  [[ $m -gt 0 ]] && printf "%dm %02ds" $m $s || printf "%ds" $s
}

# ── Ajuda ─────────────────────────────────────────────────────────────────────
usage() {
  grep '^#' "$0" | grep -v '^#!/' | sed 's/^# \{0,1\}//'
  exit 0
}

# ── Argumentos ────────────────────────────────────────────────────────────────
DRY_RUN=false
DRY_FLAGS=()

for arg in "${@:-}"; do
  case "$arg" in
    --dry-run) DRY_RUN=true; DRY_FLAGS=(--dry) ;;
    --help|-h) usage ;;
    "")        ;;
    *)         log_error "Flag desconhecida: $arg"; echo "   Use --help para ver as opções."; exit 1 ;;
  esac
done

# ── Verificação de dependências ───────────────────────────────────────────────
command -v imapsync &>/dev/null || {
  log_error "imapsync não encontrado. Instale antes de continuar."
  echo "         Documentação: https://imapsync.lamiral.info/"
  exit 1
}

# ── Carrega configuração ──────────────────────────────────────────────────────
if [[ ! -f "$CONFIG_FILE" ]]; then
  log_error "Arquivo accounts.conf não encontrado."
  echo "         Copie accounts.conf.example → accounts.conf e preencha as variáveis."
  exit 1
fi

# shellcheck source=accounts.conf.example
source "$CONFIG_FILE"

# ── Valida variáveis obrigatórias ─────────────────────────────────────────────
for var in SRC_HOST SRC_PORT DST_HOST DST_PORT; do
  if [[ -z "${!var:-}" ]]; then
    log_error "Variável obrigatória '$var' não definida em accounts.conf"
    exit 1
  fi
done

if ! declare -p ACCOUNTS &>/dev/null || [[ "${#ACCOUNTS[@]}" -eq 0 ]]; then
  log_error "Array ACCOUNTS não definido ou vazio em accounts.conf"
  echo "         Adicione pelo menos uma conta no formato:"
  echo "         \"email_origem|senha_origem|email_destino|senha_destino\""
  exit 1
fi

# ── Detecta flags TLS/SSL automaticamente pelo número de porta ────────────────
# Porta 993 → SSL/TLS direto  |  Porta 143 → STARTTLS
[[ "$SRC_PORT" == "993" ]] && SRC_TLS_FLAG="--ssl1"  || SRC_TLS_FLAG="--starttls1"
[[ "$DST_PORT" == "993" ]] && DST_TLS_FLAG="--ssl2"  || DST_TLS_FLAG="--starttls2"
[[ "$SRC_PORT" == "993" ]] && SRC_TLS_LABEL="SSL"    || SRC_TLS_LABEL="STARTTLS"
[[ "$DST_PORT" == "993" ]] && DST_TLS_LABEL="SSL"    || DST_TLS_LABEL="STARTTLS"

# ── Flags base do imapsync (sem credenciais — variam por conta) ───────────────
BASE_FLAGS=(
  --host1 "$SRC_HOST"
  --port1 "$SRC_PORT"
  "$SRC_TLS_FLAG"
  --authmech1 PLAIN         # altere para LOGIN se PLAIN não funcionar
  --host2 "$DST_HOST"
  --port2 "$DST_PORT"
  "$DST_TLS_FLAG"
  --authmech2 PLAIN         # altere para LOGIN se PLAIN não funcionar
  --nofoldersizes           # mais rápido, sem calcular tamanhos de pasta
  --delete2duplicates       # remove duplicatas no destino
  --skipcrossduplicates     # evita duplicatas entre pastas diferentes
  --useheader "Message-Id"  # usa o Message-Id para detectar duplicatas
  --logdir "$LOG_DIR"
  --no-modulesversion
)

mkdir -p "$LOG_DIR"

# ── Contadores de resultado ───────────────────────────────────────────────────
MIGRATED=()
FAILED=()
TOTAL=${#ACCOUNTS[@]}
GLOBAL_START=$SECONDS

# ── Cabeçalho ─────────────────────────────────────────────────────────────────
echo ""
sep_double
printf "  ${C_BOLD}MIGRAÇÃO IMAP 1-para-1${C_RESET}  %s\n" "$(date '+%Y-%m-%d %H:%M:%S')"
sep_double
echo ""
printf "  ${C_DIM}Origem ${C_RESET}: ${C_BOLD}%s${C_RESET}:${C_BOLD}%s${C_RESET}  ${C_DIM}(%s)${C_RESET}\n" "$SRC_HOST" "$SRC_PORT" "$SRC_TLS_LABEL"
printf "  ${C_DIM}Destino${C_RESET}: ${C_BOLD}%s${C_RESET}:${C_BOLD}%s${C_RESET}  ${C_DIM}(%s)${C_RESET}\n" "$DST_HOST" "$DST_PORT" "$DST_TLS_LABEL"
printf "  ${C_DIM}Contas ${C_RESET}: ${C_BOLD}%s${C_RESET} par(es) para migrar\n" "$TOTAL"

if $DRY_RUN; then
  echo ""
  printf "  ${C_YELLOW}${C_BOLD}⚠  MODO DRY-RUN${C_RESET}${C_YELLOW} — nenhum e-mail será copiado ou alterado${C_RESET}\n"
fi
echo ""

# =============================================================================
# Função de migração
# Parâmetros: <índice> <email_origem> <senha_origem> <email_destino> <senha_destino>
# =============================================================================
run_migration() {
  local index="$1"
  local src_user="$2"
  local src_pass="$3"
  local dst_user="$4"
  local dst_pass="$5"
  local log_name="${src_user//@/_}"
  local logfile="${LOG_DIR}/${log_name}.log"
  local t_start=$SECONDS

  echo ""
  sep_single
  printf "  ${C_BOLD}[ %d/%d ]${C_RESET}\n" "$index" "$TOTAL"
  printf "  ${C_DIM}Origem ${C_RESET}  ${C_CYAN}%s${C_RESET}\n" "$src_user"
  printf "  ${C_DIM}Destino${C_RESET}  ${C_CYAN}%s${C_RESET}\n" "$dst_user"
  printf "  ${C_DIM}Início ${C_RESET}  %s\n" "$(date '+%H:%M:%S')"
  printf "  ${C_DIM}Log    ${C_RESET}  %s\n" "$logfile"
  sep_single
  echo ""

  if imapsync \
      "${BASE_FLAGS[@]}" \
      "${DRY_FLAGS[@]+"${DRY_FLAGS[@]}"}" \
      --user1     "$src_user" \
      --password1 "$src_pass" \
      --user2     "$dst_user" \
      --password2 "$dst_pass" \
      2>&1 | tee "$logfile"
  then
    local elapsed=$(( SECONDS - t_start ))
    MIGRATED+=("$src_user  →  $dst_user  ($(duration $elapsed))")
    echo ""
    sep_single
    printf "  ${C_GREEN}${C_BOLD}✔  Concluído${C_RESET}  ${C_DIM}%s → %s  em $(duration $elapsed)${C_RESET}\n" "$src_user" "$dst_user"
    sep_single
  else
    local elapsed=$(( SECONDS - t_start ))
    FAILED+=("$src_user  →  $dst_user  (log: $logfile)")
    echo ""
    sep_single
    printf "  ${C_RED}${C_BOLD}✘  Falhou${C_RESET}  ${C_DIM}%s → %s  em $(duration $elapsed) — continuando...${C_RESET}\n" "$src_user" "$dst_user"
    sep_single
  fi
}

# =============================================================================
# Executa as migrações definidas em accounts.conf
# Formato de cada entrada: "email_origem|senha_origem|email_destino|senha_destino"
# =============================================================================
i=0
for entry in "${ACCOUNTS[@]}"; do
  i=$(( i + 1 ))
  IFS='|' read -r src_email src_pass dst_email dst_pass <<< "$entry"
  run_migration "$i" "$src_email" "$src_pass" "$dst_email" "$dst_pass"
done

# =============================================================================
# Resumo final
# =============================================================================
total_elapsed=$(( SECONDS - GLOBAL_START ))
success=${#MIGRATED[@]}
failures=${#FAILED[@]}

echo ""
sep_double
printf "  ${C_BOLD}RESUMO DA MIGRAÇÃO${C_RESET}  ${C_DIM}duração total: $(duration $total_elapsed)${C_RESET}\n"
sep_double

if [[ $success -gt 0 ]]; then
  echo ""
  printf "  ${C_GREEN}${C_BOLD}✔  Sucesso (%d)${C_RESET}\n" "$success"
  for entry in "${MIGRATED[@]}"; do
    printf "     ${C_DIM}•${C_RESET}  %s\n" "$entry"
  done
fi

if [[ $failures -gt 0 ]]; then
  echo ""
  printf "  ${C_RED}${C_BOLD}✘  Falhas (%d)${C_RESET}\n" "$failures"
  for entry in "${FAILED[@]}"; do
    printf "     ${C_DIM}•${C_RESET}  %s\n" "$entry"
  done
fi

echo ""
printf "  ${C_DIM}Total  :${C_RESET}  ${C_BOLD}%d${C_RESET} par(es)  |  ${C_GREEN}%d OK${C_RESET}  |  ${C_RED}%d falha(s)${C_RESET}\n" "$TOTAL" "$success" "$failures"
printf "  ${C_DIM}Logs   :${C_RESET}  %s\n" "$LOG_DIR"

if $DRY_RUN; then
  echo ""
  printf "  ${C_YELLOW}${C_BOLD}⚠  DRY-RUN${C_RESET}${C_YELLOW} — nenhum dado foi alterado${C_RESET}\n"
fi
echo ""
