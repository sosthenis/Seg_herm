#!/usr/bin/env bash
# Auditoria de segurança — SOMENTE LEITURA.
# Não altera nada. Não instala nada. Não acessa host externo.
# Uso: bash audit.sh

echo "=============================================="
echo " AUDITORIA DE SEGURANÇA — $(date '+%Y-%m-%d %H:%M')"
echo " Host: $(hostname)  Usuário: $(whoami) (UID $(id -u))"
echo "=============================================="

sec() { echo; echo "---- $1 ----"; }

sec "1. PORTAS EM ESCUTA  [CRÍTICO se 0.0.0.0]"
if command -v ss >/dev/null 2>&1; then
  ss -tulnp 2>/dev/null | awk 'NR==1 || /LISTEN/'
elif command -v netstat >/dev/null 2>&1; then
  netstat -tulnp 2>/dev/null | grep -i listen
else
  echo "ss/netstat indisponíveis"
  cat /proc/net/tcp 2>/dev/null | awk 'NR>1{print $2, $4}' | head -20
fi
echo
echo ">> 0.0.0.0 ou ::: = exposto à internet. 127.0.0.1 = seguro (só local)."

sec "2. PERMISSÕES DE ARQUIVOS SENSÍVEIS  [devem ser 600]"
for f in /opt/data/.env /opt/data/auth.json /opt/data/config.yaml \
         "$HOME/.agent-reach/config.yaml" "$HOME/.ssh/id_rsa" "$HOME/.ssh/id_ed25519"; do
  [ -e "$f" ] && stat -c '%a %U:%G  %n' "$f" 2>/dev/null
done
echo
echo "Backups de config (podem ter credenciais antigas):"
ls -la /opt/data/config.yaml.bak.* 2>/dev/null | awk '{print $1, $9}'

sec "3. ARQUIVOS LEGÍVEIS POR TODOS EM /opt/data  [risco de vazamento]"
find /opt/data -maxdepth 2 -type f -perm -o=r \
  \( -name "*.env" -o -name "*.json" -o -name "*.yaml" -o -name "*.key" -o -name "*.pem" \) \
  2>/dev/null | head -20
echo "(vazio = ok)"

sec "4. POSSÍVEIS SEGREDOS EM ARQUIVOS ABERTOS"
grep -rlE "(sk-[A-Za-z0-9]{20,}|ghp_[A-Za-z0-9]{20,}|AIza[A-Za-z0-9_-]{30,}|xox[bp]-)" \
  /opt/data --include="*.md" --include="*.txt" --include="*.log" --include="*.sh" \
  2>/dev/null | head -10
echo "(vazio = ok — arquivos acima CONTÊM chave e não deveriam)"

sec "5. TAREFAS AGENDADAS  [cron desconhecido = alerta]"
crontab -l 2>/dev/null || echo "sem crontab de usuário"
ls -la /opt/data/cron/ 2>/dev/null | head -15

sec "6. PROCESSOS ESCUTANDO REDE"
ps -eo user,pid,etime,cmd --sort=-etime 2>/dev/null | head -15

sec "7. SKILLS INSTALADAS  [confira se reconhece todas]"
find /opt/data/skills -maxdepth 2 -name "SKILL.md" 2>/dev/null | \
  sed 's|/opt/data/skills/||; s|/SKILL.md||' | sort
echo
echo "Skills adicionadas nas últimas 24h:"
find /opt/data/skills -maxdepth 2 -name "SKILL.md" -mtime -1 2>/dev/null | \
  sed 's|/opt/data/skills/||; s|/SKILL.md||'

sec "8. LEDGER DO CURADOR  [o que o agente instalou sozinho]"
tail -10 /opt/data/skills/.curator_ledger.jsonl 2>/dev/null || echo "ausente"

sec "9. ALTERAÇÕES RECENTES EM CONFIGURAÇÃO"
find /opt/data -maxdepth 1 \( -name "*.yaml" -o -name "*.json" -o -name "SOUL.md" \) \
  -mtime -2 2>/dev/null -exec stat -c '%y  %n' {} \; | sort -r | head -10

sec "10. VARIÁVEIS DE SEGURANÇA  [valores ocultos]"
for v in HERMES_EXEC_ASK HERMES_DASHBOARD_HOST HERMES_DASHBOARD_PORT \
         HERMES_WRITE_SAFE_ROOT HERMES_MAX_ITERATIONS; do
  echo "$v = ${!v:-<não definida>}"
done
for v in HERMES_SESSION_KEY HERMES_DASHBOARD_BASIC_AUTH_PASSWORD; do
  [ -n "${!v}" ] && echo "$v = [definida, valor oculto]" || echo "$v = <não definida>"
done

sec "11. ESPAÇO E LOGS"
df -h / /opt/data 2>/dev/null | head -5
du -sh /opt/data/logs 2>/dev/null

echo
echo "=============================================="
echo " FIM — nada foi alterado."
echo "=============================================="
