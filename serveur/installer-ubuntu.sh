#!/usr/bin/env bash
# NEADESK — installation du serveur (hbbs + hbbr) sur Ubuntu.
#
# Utilisation, sur le serveur :
#   sudo bash installer-ubuntu.sh
#
# Ce que fait le script :
#   1. télécharge les programmes officiels et libres de rustdesk-server ;
#   2. les installe dans /opt/neadesk-serveur ;
#   3. crée deux services qui démarrent tout seuls (même après une coupure) ;
#   4. ouvre les ports dans le pare-feu Ubuntu (ufw) s'il est actif ;
#   5. affiche la clé publique à mettre dans NEADESK.
#
# Pour garder la même clé qu'un ancien serveur, copiez ses fichiers
# id_ed25519 et id_ed25519.pub dans /opt/neadesk-serveur AVANT de lancer le script.
set -euo pipefail

VERSION="1.1.16"
DIR="/opt/neadesk-serveur"

if [ "$(id -u)" -ne 0 ]; then
  echo "Lancez le script avec sudo : sudo bash $0"
  exit 1
fi

# Empreintes SHA-256 des fichiers officiels (version 1.1.16).
case "$(uname -m)" in
  x86_64) ARCH=amd64; SHA=0565c41affe6c3f409b0bddfaf5a24ccbf3f64f5f8e3fec250b69a0d5f6bdbcf ;;
  aarch64) ARCH=arm64v8; SHA=6a4ae3c5ca257a4278ded72fd17eb2ca4eeb0356a5425e63a3e7fcb0ec6c155c ;;
  armv7l) ARCH=armv7; SHA=2e832e901680bc4eb8d5d17df867e2bc9731c0bdf064b27c35084494fc279be2 ;;
  *) echo "Type de processeur non pris en charge : $(uname -m)"; exit 1 ;;
esac

echo "==> Installation des outils nécessaires"
apt-get update -qq
apt-get install -y -qq curl unzip >/dev/null

echo "==> Téléchargement de rustdesk-server $VERSION ($ARCH)"
mkdir -p "$DIR"
TMP="$(mktemp -d)"
curl -fsSL -o "$TMP/serveur.zip" \
  "https://github.com/rustdesk/rustdesk-server/releases/download/$VERSION/rustdesk-server-linux-$ARCH.zip"
echo "$SHA  $TMP/serveur.zip" | sha256sum -c --quiet - || { echo "Fichier téléchargé non conforme. Installation annulée."; rm -rf "$TMP"; exit 1; }
unzip -q -o "$TMP/serveur.zip" -d "$TMP"
install -m 755 "$TMP/$ARCH/hbbs" "$TMP/$ARCH/hbbr" "$DIR/"
rm -rf "$TMP"

echo "==> Création de l'utilisateur système « neadesk »"
id neadesk >/dev/null 2>&1 || useradd --system --shell /usr/sbin/nologin --home-dir "$DIR" neadesk
chown -R neadesk:neadesk "$DIR"
chmod 700 "$DIR"   # clé privée lisible seulement par le compte neadesk (et root)

echo "==> Création des services"
for prog in hbbs hbbr; do
  cat > "/etc/systemd/system/neadesk-$prog.service" <<EOF
[Unit]
Description=NEADESK serveur ($prog)
After=network-online.target
Wants=network-online.target

[Service]
User=neadesk
WorkingDirectory=$DIR
# -k _ : refuse les appareils qui n'ont pas la clé de ce serveur.
ExecStart=$DIR/$prog -k _
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=$DIR
PrivateTmp=true
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
done
systemctl daemon-reload
systemctl enable --now neadesk-hbbs neadesk-hbbr

if command -v ufw >/dev/null && ufw status | grep -q "Status: active"; then
  echo "==> Ouverture des ports dans le pare-feu"
  ufw allow 21115:21117/tcp >/dev/null
  ufw allow 21116/udp >/dev/null
fi

# hbbs crée la paire de clés au premier démarrage.
for _ in $(seq 1 15); do
  [ -s "$DIR/id_ed25519.pub" ] && break
  sleep 1
done

echo
echo "============================================================"
echo " Serveur NEADESK installé et démarré."
echo
echo " Adresse IP locale   : $(hostname -I | awk '{print $1}')"
echo " Adresse IP publique : $(curl -fsS --max-time 5 https://api.ipify.org || echo inconnue)"
echo " Clé publique        : $(cat "$DIR/id_ed25519.pub" 2>/dev/null || echo 'pas encore créée')"
echo
echo " Ports à ouvrir sur la box : TCP 21115 à 21117 et UDP 21116 (pas d'autres)"
echo " Vérifier l'état : systemctl status neadesk-hbbs neadesk-hbbr"
echo "============================================================"
