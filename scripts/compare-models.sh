#!/bin/bash
# Script de comparaison des modèles Mistral AI
# Analyse les mêmes logs de test avec chaque modèle. La configuration n'est
# jamais modifiée : le modèle est remplacé en mémoire, le temps du test.
# Usage : sudo ./scripts/compare-models.sh   (sudo si la config est dans /etc)

set -eo pipefail  # pipefail : le statut du test Python survit au "tee"

# Couleurs
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}🤖 COMPARATEUR DE MODÈLES MISTRAL AI${NC}"
echo "========================================"
echo ""

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Python : $PYTHON si fourni, sinon le venv de l'installation, sinon python3
PYTHON=${PYTHON:-/opt/log_analyzer/venv/bin/python}
[ -x "$PYTHON" ] || PYTHON=python3

# Modèles à tester (les modèles open-mistral-7b / open-mixtral-* ont été
# retirés par Mistral le 30/03/2025)
MODELS=(
    "mistral-large-latest"
    "mistral-medium-latest"
    "mistral-small-latest"
)

read -p "Tester les ${#MODELS[@]} modèles (${MODELS[*]}) ? (o/N) : " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Oo]$ ]]; then
    echo "Test annulé."
    exit 0
fi

RESULTS_FILE="/tmp/model_comparison_$(date +%Y%m%d_%H%M%S).txt"

echo ""
echo -e "${BLUE}🧪 DÉBUT DES TESTS${NC}"
echo "========================================"

if "$PYTHON" - "$REPO_DIR/src" "${MODELS[@]}" << 'PYEOF' | tee "$RESULTS_FILE"; then
import sys
import time

sys.path.insert(0, sys.argv[1])
from config_loader import load_configuration  # noqa: E402
from log_monitor import analyze_logs_with_ai  # noqa: E402

TEST_LOGS = """\
Nov 09 10:15:32 server sshd[12345]: Failed password for invalid user admin from 192.168.1.100 port 52342 ssh2
Nov 09 10:15:33 server sshd[12345]: Failed password for invalid user admin from 192.168.1.100 port 52342 ssh2
Nov 09 10:15:34 server sshd[12345]: Failed password for invalid user admin from 192.168.1.100 port 52342 ssh2
Nov 09 10:15:35 server kernel: [12345.678901] Out of memory: Kill process 1234 (apache2) score 912 or sacrifice child
Nov 09 10:16:00 server apache2[5678]: [error] [client 192.168.1.200] File does not exist: /var/www/html/wp-admin
Nov 09 10:16:01 server apache2[5678]: [error] [client 192.168.1.200] File does not exist: /var/www/html/.env
Nov 09 10:17:00 server systemd[1]: nginx.service: Main process exited, code=exited, status=1/FAILURE
""".splitlines(keepends=True)

config = load_configuration()
print(f"Comparaison des modèles Mistral AI - {time.strftime('%Y-%m-%d %H:%M:%S')}")
print(f"Modèle configuré : {config.get('ai_model')}\n")

failures = 0
for model in sys.argv[2:]:
    config['ai_model'] = model
    print(f"{'=' * 60}\nModèle : {model}")
    start = time.monotonic()
    try:
        analysis = analyze_logs_with_ai(TEST_LOGS, config)
        print(f"Temps : {time.monotonic() - start:.2f}s\nAnalyse :\n{analysis}\n", flush=True)
    except Exception as e:
        failures += 1
        print(f"ERREUR : {e}\n", flush=True)

sys.exit(1 if failures else 0)
PYEOF
    echo -e "\n${GREEN}✅ TESTS TERMINÉS${NC}"
else
    echo -e "\n${RED}✗ Au moins un modèle a échoué (voir ci-dessus)${NC}"
fi

echo "========================================"
echo -e "${BLUE}📊 Résultats sauvegardés dans : $RESULTS_FILE${NC}"
echo ""
echo -e "${YELLOW}💡 Recommandations :${NC}"
echo "   - Comparez les temps de réponse"
echo "   - Vérifiez la qualité des analyses"
echo "   - Évaluez le rapport qualité/prix"
echo ""
