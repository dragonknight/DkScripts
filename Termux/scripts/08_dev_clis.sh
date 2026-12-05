#!/data/data/com.termux/files/usr/bin/bash
# ==============================================================================
# 08_dev_clis.sh - Instalación de CLIs de desarrollo e integraciones MCP
# (Node.js LTS, Railway CLI, 1Password CLI, Firebase Tools, Vercel CLI y MCP)
# ==============================================================================
set -euo pipefail

echo "==> [08/08] Instalando / Configurando CLIs de desarrollo e integraciones MCP..."

PREFIX_BIN="${PREFIX:-/data/data/com.termux/files/usr}/bin"

# 1. Asegurar Node.js y npm en Termux nativo
if ! command -v node >/dev/null 2>&1 || ! command -v npm >/dev/null 2>&1; then
    echo "--> Instalando Node.js LTS en Termux..."
    pkg install -y nodejs-lts
else
    echo "--> Node.js ya instalado: $(node --version)"
fi

# 2. Instalar Railway CLI en Debian PRoot y configurar wrapper en Termux
if ! command -v railway >/dev/null 2>&1; then
    echo "--> Instalando Railway CLI vía PRoot Debian..."
    proot-distro login debian -- bash -c 'curl -fsSL https://railway.com/install.sh | sh -s -- -y'
    proot-distro login debian -- ln -sf /root/.railway/bin/railway /usr/local/bin/railway
    cat << 'EOF' > "$PREFIX_BIN/railway"
#!/data/data/com.termux/files/usr/bin/bash
# Wrapper transparente para Railway CLI sobre PRoot Debian
exec proot-distro login --work-dir "$PWD" debian -- env HOME="$HOME" TERM="${TERM:-xterm-256color}" /usr/local/bin/railway "$@"
EOF
    chmod +x "$PREFIX_BIN/railway"
    echo "--> Railway CLI configurado."
else
    echo "--> Railway CLI ya instalado: $(railway --version 2>/dev/null || echo 'OK')"
fi

# 2b. Instalar 1Password CLI (op) en Debian PRoot y configurar wrapper en Termux
if ! command -v op >/dev/null 2>&1; then
    echo "--> Instalando 1Password CLI (op) vía PRoot Debian..."
    if ! command -v unzip >/dev/null 2>&1 || ! command -v jq >/dev/null 2>&1; then
        pkg install -y unzip jq
    fi
    MACHINE_ARCH="$(uname -m)"
    case "$MACHINE_ARCH" in
        aarch64|arm64) OP_ARCH="arm64" ;;
        x86_64|amd64)  OP_ARCH="amd64" ;;
        armv7l|armhf)  OP_ARCH="arm"   ;;
        *)
            echo "Error: arquitectura no soportada por 1Password CLI ($MACHINE_ARCH)" >&2
            exit 1
            ;;
    esac
    OP_VER="$(curl -fsSL "https://app-updates.agilebits.com/check/1/0/CLI2/en/2.0.0/N" | jq -r '.version // empty' 2>/dev/null || true)"
    OP_VER="${OP_VER:-2.43.0}"
    OP_TMP_DIR="$(mktemp -d "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/op-install-XXXXXX")"
    curl -fsSL "https://cache.agilebits.com/dist/1P/op2/pkg/v${OP_VER}/op_linux_${OP_ARCH}_v${OP_VER}.zip" -o "$OP_TMP_DIR/op.zip"
    unzip -q -o "$OP_TMP_DIR/op.zip" -d "$OP_TMP_DIR"
    proot-distro login debian -- install -m 0755 "$OP_TMP_DIR/op" /usr/local/bin/op
    rm -rf "$OP_TMP_DIR"

    mkdir -p "$HOME/.config/op"
    chmod 700 "$HOME/.config/op"

    cat << 'EOF' > "$PREFIX_BIN/op"
#!/data/data/com.termux/files/usr/bin/bash
# Wrapper transparente para 1Password CLI (op) sobre PRoot Debian.
# Propaga variables OP_* (p. ej. OP_SESSION_*, OP_SERVICE_ACCOUNT_TOKEN) y mantiene PATH de Termux.
mkdir -p "$HOME/.config/op"
chmod 700 "$HOME/.config/op" 2>/dev/null || true

ENV_ARGS=(
    -e "HOME=$HOME"
    -e "XDG_CONFIG_HOME=$HOME/.config"
    -e "TERM=${TERM:-xterm-256color}"
    -e "PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/data/data/com.termux/files/usr/bin:$HOME/.local/bin"
)
while IFS='=' read -r -d '' k v; do
    if [[ "$k" == OP_* ]]; then
        ENV_ARGS+=(-e "$k=$v")
    fi
done < <(env -0)

exec proot-distro login --work-dir "$PWD" "${ENV_ARGS[@]}" debian -- /usr/local/bin/op "$@"
EOF
    chmod +x "$PREFIX_BIN/op"
    echo "--> 1Password CLI (op v${OP_VER}) configurado."
else
    echo "--> 1Password CLI ya instalado: $(op --version 2>/dev/null || echo 'OK')"
fi

# 2c. Instalar Supabase CLI en Debian PRoot y configurar wrapper en Termux
if ! command -v supabase >/dev/null 2>&1; then
    echo "--> Instalando Supabase CLI vía PRoot Debian..."
    MACHINE_ARCH="$(uname -m)"
    case "$MACHINE_ARCH" in
        aarch64|arm64) SB_ARCH="arm64" ;;
        x86_64|amd64)  SB_ARCH="amd64" ;;
        *)
            echo "Error: arquitectura no soportada por Supabase CLI ($MACHINE_ARCH)" >&2
            exit 1
            ;;
    esac
    SB_TMP_DIR="$(mktemp -d "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/sb-install-XXXXXX")"
    curl -fsSL "https://github.com/supabase/cli/releases/latest/download/supabase_linux_${SB_ARCH}.tar.gz" -o "$SB_TMP_DIR/supabase.tar.gz"
    tar -xzf "$SB_TMP_DIR/supabase.tar.gz" -C "$SB_TMP_DIR"
    proot-distro login debian -- install -m 0755 "$SB_TMP_DIR/supabase" /usr/local/bin/supabase
    rm -rf "$SB_TMP_DIR"

    mkdir -p "$HOME/.config/supabase"
    cat << 'EOF' > "$PREFIX_BIN/supabase"
#!/data/data/com.termux/files/usr/bin/bash
# Wrapper transparente para Supabase CLI sobre PRoot Debian (propaga SUPABASE_* y XDG_CONFIG_HOME)
mkdir -p "$HOME/.config/supabase"
ENV_ARGS=(
    -e "HOME=$HOME"
    -e "XDG_CONFIG_HOME=$HOME/.config"
    -e "TERM=${TERM:-xterm-256color}"
    -e "PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/data/data/com.termux/files/usr/bin:$HOME/.local/bin"
)
while IFS='=' read -r -d '' k v; do
    if [[ "$k" == SUPABASE_* ]]; then
        ENV_ARGS+=(-e "$k=$v")
    fi
done < <(env -0)
exec proot-distro login --work-dir "$PWD" "${ENV_ARGS[@]}" debian -- /usr/local/bin/supabase "$@"
EOF
    chmod +x "$PREFIX_BIN/supabase"
    echo "--> Supabase CLI configurado."
else
    echo "--> Supabase CLI ya instalado: $(supabase --version 2>/dev/null | tail -n 1 || echo 'OK')"
fi

# 3. Instalar Firebase CLI y Vercel CLI vía npm
if ! command -v firebase >/dev/null 2>&1; then
    echo "--> Instalando firebase-tools vía npm..."
    npm install -g --omit=dev firebase-tools
else
    echo "--> Firebase CLI ya instalado: $(firebase --version 2>/dev/null || echo 'OK')"
fi

if ! command -v vercel >/dev/null 2>&1; then
    echo "--> Instalando vercel CLI vía npm..."
    npm install -g --omit=dev vercel
else
    echo "--> Vercel CLI ya instalado: $(vercel --version 2>/dev/null || echo 'OK')"
fi

# 4. Configurar plantilla de MCP en ~/.cursor/mcp.json si no existe
CURSOR_CONFIG_DIR="$HOME/.cursor"
mkdir -p "$CURSOR_CONFIG_DIR"

if [ ! -f "$CURSOR_CONFIG_DIR/mcp.json" ]; then
    echo "--> Configurando plantilla de servidores MCP en ~/.cursor/mcp.json..."
    cat << 'EOF' > "$CURSOR_CONFIG_DIR/mcp.json"
{
  "mcpServers": {
    "clickup": {
      "command": "npx",
      "args": ["-y", "@hauptsache.net/clickup-mcp@latest"],
      "env": {
        "CLICKUP_API_KEY": "${CLICKUP_API_KEY}",
        "CLICKUP_TEAM_ID": "${CLICKUP_TEAM_ID}",
        "CLICKUP_MCP_MODE": "read-minimal"
      }
    },
    "google-drive": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-gdrive"],
      "env": {
        "CLIENT_ID": "${GOOGLE_CLIENT_ID}",
        "CLIENT_SECRET": "${GOOGLE_CLIENT_SECRET}"
      }
    },
    "railway": {
      "command": "npx",
      "args": ["-y", "railway-mcp"],
      "env": {
        "RAILWAY_API_TOKEN": "${RAILWAY_API_TOKEN}"
      }
    },
    "firebase": {
      "command": "npx",
      "args": ["-y", "@gannonh/firebase-mcp"],
      "env": {
        "SERVICE_ACCOUNT_KEY_PATH": "${FIREBASE_SERVICE_ACCOUNT_PATH}",
        "FIREBASE_STORAGE_BUCKET": "${FIREBASE_STORAGE_BUCKET}"
      }
    },
    "vercel": {
      "command": "npx",
      "args": ["-y", "vercel-mcp"],
      "env": {
        "VERCEL_API_KEY": "${VERCEL_API_KEY}"
      }
    }
  }
}
EOF
    echo "--> Plantilla MCP creada en ~/.cursor/mcp.json"
fi

# 5. Resumen de versiones
echo "--> Verificación de herramientas instaladas:"
echo "    - Node:     $(node --version 2>/dev/null || echo 'No disponible')"
echo "    - npm:      v$(npm --version 2>/dev/null || echo 'No disponible')"
echo "    - Railway:   $(railway --version 2>/dev/null || echo 'No disponible')"
echo "    - 1Password: v$(op --version 2>/dev/null || echo 'No disponible')"
echo "    - Supabase:  v$(supabase --version 2>/dev/null | tail -n 1 || echo 'No disponible')"
echo "    - Firebase:  $(firebase --version 2>/dev/null || echo 'No disponible')"
echo "    - Vercel:   $(vercel --version 2>/dev/null || echo 'No disponible')"

echo "==> [08/08] CLIs de desarrollo e integraciones MCP configurados exitosamente."
