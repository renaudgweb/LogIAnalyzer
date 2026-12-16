#!/bin/bash
# Script d'installation (et de mise à jour) du Log Analyzer avec utilisateur dédié
# À exécuter avec sudo depuis le repository.
# Relancer le script met à jour le code et les dépendances SANS toucher à la
# configuration existante (config.ini et .env sont conservés).

set -e  # Arrêter en cas d'erreur

echo "🚀 Installation du Log Analyzer avec utilisateur dédié"
echo "=================================================="

# Couleurs pour l'affichage
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Vérifier si exécuté en tant que root
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}❌ Ce script doit être exécuté avec sudo${NC}"
    exit 1
fi

# Configuration
SERVICE_NAME="log-analyzer"
USER_NAME="log_analyzer"
GROUP_NAME="log_analyzer"
INSTALL_DIR="/opt/log_analyzer"
LOG_DIR="/var/log/log_analyzer"
CONFIG_DIR="/etc/log_analyzer"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo -e "\n${YELLOW}📋 Configuration :${NC}"
echo "   Sources : $REPO_DIR"
echo "   Utilisateur système : $USER_NAME"
echo "   Répertoire installation : $INSTALL_DIR"
echo "   Répertoire logs : $LOG_DIR"
echo "   Répertoire config : $CONFIG_DIR"

# 0. Prérequis : Python 3.10+ avec le module venv (paquet python3-venv sur Debian/Ubuntu)
if ! python3 -c 'import sys, venv, ensurepip; sys.exit(sys.version_info < (3, 10))' 2>/dev/null; then
    echo -e "${RED}❌ Python 3.10+ avec le module venv est requis${NC}"
    echo "   Debian/Ubuntu : sudo apt install python3-venv"
    exit 1
fi

# 1. Créer l'utilisateur système
echo -e "\n${YELLOW}👤 Création de l'utilisateur système...${NC}"
if id "$USER_NAME" &>/dev/null; then
    echo -e "${GREEN}✓${NC} L'utilisateur $USER_NAME existe déjà"
else
    useradd -r -s /usr/sbin/nologin -d /nonexistent -c "Log Analyzer Service" "$USER_NAME"
    echo -e "${GREEN}✓${NC} Utilisateur $USER_NAME créé"
fi

# 2. Ajouter l'utilisateur au groupe adm pour lire les logs
echo -e "\n${YELLOW}🔐 Ajout au groupe adm...${NC}"
usermod -aG adm "$USER_NAME"
echo -e "${GREEN}✓${NC} $USER_NAME ajouté au groupe adm"

# 3. Créer les répertoires nécessaires
echo -e "\n${YELLOW}📁 Création des répertoires...${NC}"
mkdir -p "$INSTALL_DIR/src" "$LOG_DIR" "$CONFIG_DIR"
echo -e "${GREEN}✓${NC} Répertoires créés"

# 4. Copier le code et installer les dépendances dans un environnement virtuel
#    (pip système refusé par PEP 668 sur les distributions récentes)
echo -e "\n${YELLOW}🐍 Installation du code et des dépendances...${NC}"
cp "$REPO_DIR"/src/*.py "$INSTALL_DIR/src/"
cp "$REPO_DIR/requirements.txt" "$INSTALL_DIR/"
if [ ! -x "$INSTALL_DIR/venv/bin/python" ]; then
    python3 -m venv "$INSTALL_DIR/venv"
fi
"$INSTALL_DIR/venv/bin/pip" install --quiet --upgrade pip
"$INSTALL_DIR/venv/bin/pip" install --quiet -r "$INSTALL_DIR/requirements.txt"
echo -e "${GREEN}✓${NC} Code et dépendances installés dans $INSTALL_DIR"

# 5. Configuration : créée uniquement si absente (jamais écrasée)
echo -e "\n${YELLOW}⚙️  Configuration...${NC}"
if [ -f "$CONFIG_DIR/config.ini" ]; then
    echo -e "${GREEN}✓${NC} $CONFIG_DIR/config.ini existant conservé"
else
    cp "$REPO_DIR/config/config.ini.example" "$CONFIG_DIR/config.ini"
    echo -e "${GREEN}✓${NC} config.ini créé dans $CONFIG_DIR"
fi

if [ -f "$CONFIG_DIR/.env" ]; then
    echo -e "${GREEN}✓${NC} $CONFIG_DIR/.env existant conservé"
else
    cat > "$CONFIG_DIR/.env" << 'EOF'
# Clé API Mistral AI : https://console.mistral.ai/
AI_API_KEY=
# Mot de passe SMTP (Gmail : mot de passe d'application,
# https://myaccount.google.com/apppasswords)
SMTP_PASSWORD=
EOF
    echo -e "${GREEN}✓${NC} .env créé dans $CONFIG_DIR"
    echo -e "${YELLOW}⚠️  IMPORTANT : Éditez $CONFIG_DIR/.env avec vos vraies clés !${NC}"
fi

# 6. Définir les permissions
echo -e "\n${YELLOW}🔒 Configuration des permissions...${NC}"
chown -R "$USER_NAME:$GROUP_NAME" "$INSTALL_DIR" "$LOG_DIR" "$CONFIG_DIR"
chmod 750 "$INSTALL_DIR" "$LOG_DIR" "$CONFIG_DIR"
chmod 640 "$CONFIG_DIR/config.ini"
chmod 400 "$CONFIG_DIR/.env"  # Lecture seule par le propriétaire
echo -e "${GREEN}✓${NC} Permissions configurées"

# 7. Installer le service systemd (fichier versionné dans le repository)
echo -e "\n${YELLOW}🔧 Installation du service systemd...${NC}"
cp "$REPO_DIR/systemd/$SERVICE_NAME.service" "/etc/systemd/system/$SERVICE_NAME.service"
systemctl daemon-reload
echo -e "${GREEN}✓${NC} Service systemd installé"

# 8. Instructions finales
echo -e "\n${GREEN}✅ Installation terminée !${NC}"
echo -e "\n${YELLOW}📝 Prochaines étapes :${NC}"
echo ""
echo "1. Éditez la configuration :"
echo -e "   ${YELLOW}sudo nano $CONFIG_DIR/config.ini${NC}"
echo -e "   ${YELLOW}sudo nano $CONFIG_DIR/.env${NC}"
echo ""
echo "2. Vérifiez l'installation :"
echo -e "   ${YELLOW}sudo ./scripts/test-config.sh${NC}"
echo ""
echo "3. Activez et démarrez le service (ou redémarrez-le après une mise à jour) :"
echo -e "   ${YELLOW}sudo systemctl enable --now $SERVICE_NAME${NC}"
echo -e "   ${YELLOW}sudo systemctl restart $SERVICE_NAME${NC}"
echo ""
echo "4. Consultez les logs :"
echo -e "   ${YELLOW}sudo journalctl -u $SERVICE_NAME -f${NC}"
echo ""
echo -e "${GREEN}🎉 Configuration avec utilisateur dédié terminée !${NC}"
