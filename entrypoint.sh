#!/bin/sh
set -e

CFG_FILE="/etc/xboard-node/config.yml"
KERNEL_TYPE="${KERNEL_TYPE:-singbox}"
CONFIG_DIR="${CONFIG_DIR:-/etc/xboard-node}"
LOG_LEVEL="${LOG_LEVEL:-info}"

mkdir -p "$CONFIG_DIR"

cat <<EOF > "$CFG_FILE"
kernel:
  type: "${KERNEL_TYPE}"
  config_dir: "${CONFIG_DIR}"

log:
  level: "${LOG_LEVEL}"

instances:
EOF

# 提取所有 NODE<数字>_ID 的数字序号并排序，支持 N 个节点
indices=$(env | sed -n 's/^NODE\([0-9][0-9]*\)_ID=.*/\1/p' | sort -n | uniq)

count=0
for idx in $indices; do
  eval "nid=\$NODE${idx}_ID"
  eval "ndomain=\$NODE${idx}_DOMAIN"
  eval "nurl=\${NODE${idx}_PANEL_URL:-\$PANEL_URL}"
  eval "ntoken=\${NODE${idx}_PANEL_TOKEN:-\$PANEL_TOKEN}"
  eval "nmode=\${NODE${idx}_CERT_MODE:-\${CERT_MODE:-dns}}"
  eval "nemail=\${NODE${idx}_CERT_EMAIL:-\$CERT_EMAIL}"
  eval "nprovider=\${NODE${idx}_DNS_PROVIDER:-\${DNS_PROVIDER:-cloudflare}}"
  eval "ncftoken=\${NODE${idx}_CF_API_TOKEN:-\$CF_API_TOKEN}"

  # 跳过未填写有效正整数 ID 的槽位
  case "$nid" in
    ''|*[!0-9]*|0) continue ;;
  esac

  cat <<EOF >> "$CFG_FILE"
  - panel:
      url: "${nurl}"
      token: "${ntoken}"
      node_id: ${nid}
    cert:
      cert_mode: "${nmode}"
      domain: "${ndomain}"
      email: "${nemail}"
      dns_provider: "${nprovider}"
      dns_env:
        CF_API_TOKEN: "${ncftoken}"

EOF
  count=$((count + 1))
done

if [ "$count" -eq 0 ]; then
  echo "ERROR: No valid NODE<N>_ID environment variables found (must be positive integers)." >&2
  exit 1
fi

exec xboard-node -c "$CFG_FILE"