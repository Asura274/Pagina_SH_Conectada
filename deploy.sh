#!/usr/bin/env bash
# Despliegue del sitio a IONOS por SFTP.
#
# Uso:
#   1. Copia .deploy-credentials.example a .deploy-credentials y rellenalo.
#      (.deploy-credentials esta en .gitignore: nunca se sube al repositorio)
#   2. bash deploy.sh
#
# Solo se suben los archivos que la web necesita en produccion. El codigo
# fuente de Tailwind (src/, tailwind.config.js, package.json) se queda fuera.

set -euo pipefail

cd "$(dirname "$0")"

CREDS=".deploy-credentials"
if [[ ! -f "$CREDS" ]]; then
    echo "ERROR: falta el archivo $CREDS" >&2
    echo "Copia .deploy-credentials.example a $CREDS y rellena tus datos." >&2
    exit 1
fi
# shellcheck disable=SC1090
source "$CREDS"

: "${SFTP_HOST:?falta SFTP_HOST en $CREDS}"
: "${SFTP_USER:?falta SFTP_USER en $CREDS}"
: "${SFTP_PASS:?falta SFTP_PASS en $CREDS}"
REMOTE_DIR="${REMOTE_DIR:-/}"
# Normaliza: exactamente una barra al final
REMOTE_DIR="${REMOTE_DIR%/}/"

# Regenera el CSS para que lo desplegado coincida con el HTML actual
if command -v npx >/dev/null 2>&1; then
    echo ">> Compilando Tailwind..."
    npx --yes tailwindcss@3 -c tailwind.config.js -i src/input.css -o assets/css/styles.css --minify
else
    echo ">> npx no disponible: se sube el assets/css/styles.css existente."
fi

# Lista de archivos a publicar
mapfile -t FILES < <(
    printf '%s\n' index.html sh-logo.ico
    find assets -type f
)

echo ">> Subiendo ${#FILES[@]} archivos a ${SFTP_USER}@${SFTP_HOST}:${REMOTE_DIR}"

failed=0
for f in "${FILES[@]}"; do
    if curl --silent --show-error --fail \
            --ftp-create-dirs \
            --user "${SFTP_USER}:${SFTP_PASS}" \
            --upload-file "$f" \
            "sftp://${SFTP_HOST}${REMOTE_DIR}${f}"; then
        echo "   OK   $f"
    else
        echo "   FALLO $f" >&2
        failed=$((failed + 1))
    fi
done

if (( failed > 0 )); then
    echo ">> Terminado con $failed error(es)." >&2
    exit 1
fi

echo ">> Despliegue completado: ${#FILES[@]} archivos subidos."
