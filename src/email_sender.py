"""
Module de gestion de l'envoi d'emails
"""
import logging
import os
import smtplib
import ssl
import threading
import datetime
from email.mime.text import MIMEText
from email.utils import formatdate

logger = logging.getLogger("log_analyzer")

# Verrou partagé protégeant le fichier de rapport quotidien : les threads
# d'analyse y écrivent en append pendant que l'envoi du rapport le lit puis
# le réinitialise
REPORT_LOCK = threading.Lock()

# En-tête d'un rapport quotidien vide
REPORT_HEADER = "📊 Rapport quotidien des logs\n"


class EmailSenderError(Exception):
    """Exception levée en cas d'erreur d'envoi d'email"""
    pass


def send_email(subject, body, config):
    """
    Envoie un email texte. Le certificat du serveur SMTP est vérifié :
    SSL implicite sur le port 465, STARTTLS sur les autres ports.

    Args:
        subject (str): Sujet de l'email
        body (str): Corps de l'email
        config (dict): Configuration contenant les paramètres SMTP

    Returns:
        bool: True si l'envoi a réussi

    Raises:
        EmailSenderError: En cas d'erreur d'envoi
    """
    try:
        msg = MIMEText(body, 'plain', 'utf-8')

        msg['From'] = config['email_sender']
        msg['To'] = config['email_receiver']
        msg['Subject'] = subject
        msg['Date'] = formatdate(localtime=True)

        # Connexion et envoi (sans contexte explicite, starttls() ne vérifie
        # pas le certificat et expose le mot de passe SMTP)
        context = ssl.create_default_context()
        if config['smtp_port'] == 465:
            connection = smtplib.SMTP_SSL(config['smtp_server'], 465, timeout=30, context=context)
        else:
            connection = smtplib.SMTP(config['smtp_server'], config['smtp_port'], timeout=30)
        with connection as server:
            if config['smtp_port'] != 465:
                server.starttls(context=context)
            server.login(config['email_sender'], config['smtp_password'])
            server.sendmail(
                config['email_sender'],
                config['email_receiver'],
                msg.as_string()
            )

        logger.info(f"✅ Email envoyé avec succès : {subject}")
        return True

    except smtplib.SMTPAuthenticationError:
        error_msg = "Erreur d'authentification SMTP - Vérifiez vos identifiants"
        logger.error(f"❌ {error_msg}")
        raise EmailSenderError(error_msg)

    except smtplib.SMTPException as e:
        error_msg = f"Erreur SMTP : {e}"
        logger.error(f"❌ {error_msg}")
        raise EmailSenderError(error_msg)

    except Exception as e:
        error_msg = f"Erreur lors de l'envoi de l'email : {e}"
        logger.error(f"❌ {error_msg}")
        raise EmailSenderError(error_msg)


def send_alert_email(log_file, analysis, severity_score, config):
    """
    Envoie un email d'alerte pour une anomalie détectée

    Args:
        log_file (str): Nom du fichier de log concerné
        analysis (str): Analyse de l'anomalie
        severity_score (int): Score de gravité (1-10)
        config (dict): Configuration

    Returns:
        bool: True si l'envoi a réussi
    """
    severity_emoji = {
        range(1, 4): "⚠️",
        range(4, 7): "🔶",
        range(7, 11): "🚨"
    }

    emoji = "🚨"
    for score_range, emoj in severity_emoji.items():
        if severity_score in score_range:
            emoji = emoj
            break

    subject = f"{emoji} Alerte Log - Anomalie critique dans {os.path.basename(log_file)} (Score: {severity_score})"

    body = f"""
Alerte de sécurité - Log Analyzer
{"=" * 60}

Fichier concerné : {log_file}
Score de gravité : {severity_score}/10
Date et heure : {datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")}

{"=" * 60}
ANALYSE DE L'ANOMALIE
{"=" * 60}

{analysis}

{"=" * 60}

Cet email a été généré automatiquement par Log Analyzer.
Pour plus d'informations, consultez le rapport quotidien.
"""

    try:
        return send_email(subject, body, config)
    except EmailSenderError as e:
        logger.warning(f"⚠️  Impossible d'envoyer l'alerte : {e}")
        return False


def send_daily_report(config, analyses_count=None):
    """
    Envoie le rapport quotidien des analyses de logs (anomalies uniquement).
    Un jour sans anomalie, un email court est envoyé quand même : il prouve
    que la surveillance fonctionne. Purge aussi les archives trop anciennes.
    La lecture, l'archivage et la réinitialisation du rapport sont protégés
    par REPORT_LOCK pour ne pas perdre les analyses écrites en parallèle.

    Args:
        config (dict): Configuration
        analyses_count (int): Analyses effectuées depuis le dernier rapport (optionnel)

    Returns:
        bool: True si l'envoi a réussi ou si aucun rapport à envoyer
    """
    daily_report_file = config['daily_report_file']
    _purge_archives(daily_report_file, config.get('archive_retention_days', 90))

    try:
        with REPORT_LOCK:
            if not os.path.exists(daily_report_file):
                logger.info("ℹ️  Aucun fichier de rapport quotidien trouvé")
                return True

            with open(daily_report_file, "r", encoding='utf-8') as file:
                report_content = file.read()

        # Envoi hors verrou : ne pas bloquer les threads d'analyse pendant
        # la connexion SMTP
        subject = f"📊 Rapport quotidien des logs - {datetime.date.today()}"
        if report_content.strip() in ("", REPORT_HEADER.strip()):
            subject += " - aucune anomalie"
            body = REPORT_HEADER + "\n✅ Aucune anomalie détectée depuis le dernier rapport.\n"
        else:
            body = report_content
        if analyses_count is not None:
            body += (
                f"\nAnalyses effectuées depuis le dernier rapport "
                f"(ou le dernier démarrage du service) : {analyses_count}\n"
            )

        success = send_email(subject, body, config)

        if success:
            logger.info(f"📧 Rapport quotidien envoyé pour le {datetime.date.today()}")

            # Archiver le rapport envoyé
            _archive_report(daily_report_file, body)

            with REPORT_LOCK:
                # Ne réinitialiser que le contenu déjà envoyé : conserver ce
                # qui a été écrit pendant l'envoi
                _trim_sent_content(daily_report_file, report_content)

        return success

    except Exception as e:
        logger.error(f"❌ Erreur lors de l'envoi du rapport quotidien : {e}")
        return False


def _trim_sent_content(report_file, sent_content):
    """
    Retire du rapport le contenu déjà envoyé, en conservant les analyses
    ajoutées entre la lecture et la fin de l'envoi.
    """
    try:
        with open(report_file, "r", encoding='utf-8') as file:
            current_content = file.read()

        if current_content.startswith(sent_content):
            remainder = current_content[len(sent_content):]
        else:
            remainder = ""

        _reset_daily_report(report_file, remainder if remainder.strip() else "")
    except Exception as e:
        logger.warning(f"⚠️  Impossible de réinitialiser le rapport : {e}")


def _archive_dir(report_file):
    """Répertoire des archives du rapport quotidien"""
    return os.path.join(os.path.dirname(report_file), "archives")


def _archive_report(report_file, content):
    """Archive le rapport quotidien"""
    try:
        archive_dir = _archive_dir(report_file)
        os.makedirs(archive_dir, exist_ok=True)

        archive_name = os.path.join(
            archive_dir,
            f"rapport_{datetime.date.today()}.txt"
        )

        with open(archive_name, "w", encoding='utf-8') as archive:
            archive.write(content)

        logger.info(f"📦 Rapport archivé : {archive_name}")
    except Exception as e:
        logger.warning(f"⚠️  Impossible d'archiver le rapport : {e}")


def _purge_archives(report_file, retention_days):
    """
    Supprime les archives rapport_AAAA-MM-JJ.txt datées (d'après leur nom,
    plus fiable que la date de modification) de plus de retention_days
    jours. 0 = conservation illimitée. Les autres fichiers ne sont jamais
    touchés.
    """
    archive_dir = _archive_dir(report_file)
    if retention_days <= 0 or not os.path.isdir(archive_dir):
        return

    cutoff = datetime.date.today() - datetime.timedelta(days=retention_days)
    try:
        for name in os.listdir(archive_dir):
            if not (name.startswith("rapport_") and name.endswith(".txt")):
                continue
            try:
                archive_date = datetime.date.fromisoformat(name[len("rapport_"):-len(".txt")])
            except ValueError:
                continue
            if archive_date < cutoff:
                os.remove(os.path.join(archive_dir, name))
                logger.info(f"🗑️  Archive supprimée (plus de {retention_days} jours) : {name}")
    except OSError as e:
        logger.warning(f"⚠️  Impossible de purger les archives : {e}")


def _reset_daily_report(report_file, remainder=""):
    """Réinitialise le fichier de rapport quotidien (en-tête + reliquat éventuel)"""
    try:
        with open(report_file, "w", encoding='utf-8') as file:
            file.write(REPORT_HEADER + remainder)
    except Exception as e:
        logger.warning(f"⚠️  Impossible de réinitialiser le rapport : {e}")


def test_email_configuration(config):
    """
    Teste la configuration email en envoyant un email de test

    Args:
        config (dict): Configuration

    Returns:
        bool: True si le test a réussi
    """
    subject = "🧪 Test de configuration - Log Analyzer"
    body = f"""
Ceci est un email de test envoyé par Log Analyzer.

Configuration testée :
- Serveur SMTP : {config['smtp_server']}:{config['smtp_port']}
- Expéditeur : {config['email_sender']}
- Destinataire : {config['email_receiver']}
- Date et heure : {datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")}

Si vous recevez cet email, votre configuration est correcte ! ✅
"""

    try:
        return send_email(subject, body, config)
    except EmailSenderError:
        return False


if __name__ == "__main__":
    """Test du module d'envoi d'emails"""
    from config_loader import load_configuration

    logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")

    try:
        config = load_configuration()
        print("🧪 Test de la configuration email...")

        if test_email_configuration(config):
            print("✅ Test réussi ! Vérifiez votre boîte de réception.")
        else:
            print("❌ Test échoué. Vérifiez votre configuration.")

    except Exception as e:
        print(f"❌ Erreur : {e}")
