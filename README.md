# 🕵️‍♂️ LogIAnalyzer - Surveillance et Analyse des Logs avec IA

<p align="center">
  <img src="logianalyzer.jpg" alt="LogIAnalyzer Logo" width="600"/>
</p>

<p align="center">
  <a href="https://github.com/renaudgweb/LogIAnalyzer/blob/main/LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="License: MIT"></a>
  <a href="https://www.python.org/downloads/"><img src="https://img.shields.io/badge/python-3.10+-blue.svg" alt="Python version"></a>
  <a href="https://github.com/renaudgweb/LogIAnalyzer/actions/workflows/ci.yml"><img src="https://github.com/renaudgweb/LogIAnalyzer/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
</p>

Système automatisé de surveillance et d'analyse de logs Linux utilisant l'intelligence artificielle (Mistral AI) pour détecter les anomalies de sécurité et générer des alertes en temps réel.

## 🌟 Fonctionnalités

- **Surveillance continue** des fichiers de logs (lecture incrémentale, gestion de la rotation, reprise après redémarrage)
- **Analyse intelligente** via Mistral AI pour détecter les anomalies
- **Système de scoring** de gravité (0-10) pour prioriser les alertes
- **Alertes email** immédiates au-delà d'un seuil configurable (7 par défaut), avec anti-spam
- **Rapport quotidien** des anomalies envoyé à 04h00, archivé, avec purge des archives anciennes
- **Architecture sécurisée** avec utilisateur système dédié et service systemd durci
- **Recommandations automatiques** pour résoudre les problèmes détectés

## 📋 Prérequis

- **OS** : Linux avec systemd (Ubuntu 22.04+, Debian 12+, ou compatible)
- **Python** : 3.10 ou supérieur, avec le module `venv` (`sudo apt install python3-venv`)
- **Permissions** : Accès root/sudo pour l'installation
- **Compte Mistral AI** : [console.mistral.ai](https://console.mistral.ai/)
- **Compte email** : Gmail, Outlook, ou autre serveur SMTP (STARTTLS ou SSL)

## 🚀 Installation rapide

### 1. Cloner le repository

```bash
git clone https://github.com/renaudgweb/LogIAnalyzer.git
cd LogIAnalyzer
```

### 2. Installer le système

```bash
sudo ./scripts/setup-log-analyzer.sh
```

Le script crée l'utilisateur `log_analyzer`, copie le code dans `/opt/log_analyzer`,
installe les dépendances dans un environnement virtuel (`/opt/log_analyzer/venv`),
crée la configuration dans `/etc/log_analyzer` et installe le service systemd.

Il peut être relancé pour **mettre à jour** le code : `config.ini` et `.env`
existants ne sont jamais écrasés.

### 3. Configurer les paramètres

```bash
# Éditer la configuration principale
sudo nano /etc/log_analyzer/config.ini

# Ajouter les secrets (clés API, mots de passe)
sudo nano /etc/log_analyzer/.env
```

### 4. Vérifier puis démarrer le service

```bash
sudo ./scripts/test-config.sh
sudo systemctl enable --now log-analyzer
```

## 📁 Structure du projet

```
LogIAnalyzer/
├── src/
│   ├── __init__.py              # Métadonnées du package
│   ├── log_monitor.py           # Script principal (boucle de surveillance)
│   ├── config_loader.py         # Chargement et validation de la configuration
│   └── email_sender.py          # Emails : alertes et rapport quotidien
├── config/
│   ├── config.ini.example       # Template de configuration
│   └── .env.example             # Template des secrets
├── systemd/
│   └── log-analyzer.service     # Service systemd (installé par le setup)
├── scripts/
│   ├── setup-log-analyzer.sh    # Installation / mise à jour
│   ├── uninstall-log-analyzer.sh # Désinstallation (avec sauvegarde)
│   ├── test-config.sh           # Diagnostic de l'installation
│   └── compare-models.sh        # Comparaison des modèles Mistral
├── tests/
│   └── test_log_analyzer.py     # Tests unitaires et d'intégration
├── docs/
│   └── ai-models.md             # Guide de choix des modèles
├── .github/workflows/ci.yml     # CI : tests, flake8, shellcheck
├── requirements.txt
├── README.md
└── .gitignore
```

## ⚙️ Configuration

### Fichier config.ini

Voir [`config/config.ini.example`](config/config.ini.example) pour le détail de chaque option.

```ini
[Settings]
log_files = /var/log/apache2/error.log, /var/log/auth.log
email_sender = votre_email@gmail.com
email_receiver = destinataire@gmail.com
smtp_server = smtp.gmail.com
smtp_port = 587                   # 587 = STARTTLS, 465 = SSL
log_check_interval = 300
ai_model = mistral-medium-latest
ai_temperature = 0.5
ai_max_tokens = 4096
ai_max_log_lines = 300            # lignes max envoyées à l'IA par analyse
alert_severity_threshold = 7      # score déclenchant un email immédiat
alert_cooldown = 3600             # délai anti-spam par fichier (secondes)
daily_report_file = /var/log/log_analyzer/daily_report.txt
archive_retention_days = 90       # conservation des archives (0 = illimitée)
```

Le répertoire du rapport quotidien contient aussi `archives/` (rapports envoyés)
et `positions.json` (positions de lecture, pour reprendre après un redémarrage).

### Fichier .env

```bash
AI_API_KEY=votre_clé_mistral
SMTP_PASSWORD=votre_mot_de_passe_app_gmail
```

## 🔧 Commandes utiles

### Gestion du service

```bash
sudo systemctl start log-analyzer      # Démarrer
sudo systemctl stop log-analyzer       # Arrêter
sudo systemctl restart log-analyzer    # Redémarrer (après modification de la config)
sudo systemctl status log-analyzer     # Statut
sudo systemctl enable log-analyzer     # Activer au démarrage
sudo systemctl disable log-analyzer    # Désactiver au démarrage
```

### Consultation des logs

```bash
sudo journalctl -u log-analyzer -f             # Logs en temps réel
sudo journalctl -u log-analyzer -n 100         # Dernières 100 lignes
sudo journalctl -u log-analyzer --since today  # Logs d'aujourd'hui
sudo journalctl -u log-analyzer -p err         # Erreurs uniquement
```

### Diagnostic

```bash
# Vérifier l'installation complète (sudo : la config est lisible par root uniquement)
sudo ./scripts/test-config.sh

# Tester le chargement de la configuration
sudo /opt/log_analyzer/venv/bin/python src/config_loader.py

# Envoyer un email de test
sudo /opt/log_analyzer/venv/bin/python src/email_sender.py
```

## 🧑‍💻 Développement

```bash
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt

# Tests (aucun appel réel à Mistral ni au SMTP : tout est simulé)
python -m unittest discover -s tests -v

# Qualité (mêmes vérifications que la CI)
pip install flake8 shellcheck-py
flake8 --max-line-length=120 src tests
shellcheck scripts/*.sh

# Lancement local : créer config/config.ini (depuis l'exemple) et config/.env,
# avec des fichiers de logs et un daily_report_file accessibles en écriture
cp config/config.ini.example config/config.ini
python src/log_monitor.py
```

Ordre de recherche de la configuration : `/etc/log_analyzer/`, puis `config/` du
repository, puis le répertoire courant.

## 📧 Configuration Gmail

Pour utiliser Gmail, vous devez créer un **mot de passe d'application** :

1. Activez la validation en 2 étapes sur votre compte Google
2. Allez sur [myaccount.google.com/apppasswords](https://myaccount.google.com/apppasswords)
3. Sélectionnez "Mail" et "Autre appareil"
4. Copiez le mot de passe de 16 caractères généré
5. Utilisez-le dans votre fichier `.env`

## 🔐 Sécurité

- **Utilisateur dédié** sans shell interactif, membre du groupe `adm` (lecture des logs)
- **Isolation systemd** : `NoNewPrivileges`, `ProtectSystem=strict`, `ProtectHome`, filtrage des appels système, limites CPU/mémoire
- **Secrets protégés** (permissions 400 sur `.env`)
- **SMTP chiffré avec vérification du certificat** (STARTTLS ou SSL)
- **Protection contre l'injection de prompt** : les logs sont isolés entre délimiteurs et traités comme données non fiables

⚠️ **Confidentialité** : les nouvelles lignes de logs (adresses IP, noms d'utilisateur, URL…)
sont envoyées à l'API Mistral AI pour analyse. Ne surveillez pas de fichiers dont le
contenu ne doit pas quitter votre infrastructure.

## 📊 Système de scoring

Chaque analyse reçoit un score de gravité de 0 (rien à signaler) à 10 (critique) :

- **score 0** : journalisé uniquement (hors rapport quotidien)
- **score > 0** : ajouté au rapport quotidien
- **score ≥ `alert_severity_threshold`** (7 par défaut) : en plus, email d'alerte immédiat
  (au plus un par fichier et par `alert_cooldown`)
- **réponse de l'IA sans score lisible** : ajoutée au rapport par sécurité, sans alerte

Un jour sans anomalie, le rapport quotidien est remplacé par un email court
« aucune anomalie » indiquant le nombre d'analyses effectuées : il prouve que
la surveillance fonctionne.

Si l'API IA est indisponible, les lignes ne sont pas perdues : elles sont
réanalysées au cycle suivant.

## ⚠️ Limites connues

- Au redémarrage, les lignes écrites pendant l'arrêt sont analysées, mais seules les
  `ai_max_log_lines` plus récentes par fichier sont envoyées à l'IA. Au tout premier
  démarrage (ou pour un fichier ajouté à la configuration), la surveillance commence
  à la fin du fichier.
- Lors d'une rotation, les lignes écrites dans l'ancien fichier après la dernière
  lecture ne sont pas analysées.
- Un seul destinataire email est pris en charge.
- Le nombre d'analyses du rapport quotidien repart de zéro à chaque redémarrage du service.

## 🐛 Dépannage

### Le service ne démarre pas

```bash
# Vérifier les logs d'erreur
sudo journalctl -u log-analyzer -n 50

# Vérifier l'installation et les permissions
sudo ./scripts/test-config.sh
ls -la /etc/log_analyzer/ /opt/log_analyzer/
```

### Pas d'accès aux fichiers de logs

```bash
# Vérifier les groupes de l'utilisateur
id log_analyzer

# Doit afficher "adm" dans les groupes
# Sinon, ajouter manuellement :
sudo usermod -aG adm log_analyzer
sudo systemctl restart log-analyzer
```

### Emails non reçus

```bash
# Tester la configuration email
sudo /opt/log_analyzer/venv/bin/python src/email_sender.py

# Vérifier les logs SMTP
sudo journalctl -u log-analyzer | grep -i smtp
```

### Erreur "Model not found"

Le modèle configuré a peut-être été retiré par Mistral : voir [docs/ai-models.md](docs/ai-models.md).

## 📚 Documentation

- [Guide des modèles Mistral AI](docs/ai-models.md)

## 🤝 Contribution

Les contributions sont les bienvenues ! N'hésitez pas à :

- Signaler des bugs
- Proposer des nouvelles fonctionnalités
- Améliorer la documentation
- Soumettre des pull requests

## 📄 Licence

Ce projet est sous licence MIT. Voir le fichier [LICENSE](LICENSE) pour plus de détails.

## 👤 Auteur

renaudG

## 🙏 Remerciements

- [Mistral AI](https://mistral.ai/) pour l'API d'analyse
- La communauté open source pour les bibliothèques utilisées
