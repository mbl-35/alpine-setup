#!/bin/sh
# setup_wifi.sh — Configuration Wi-Fi Alpine Linux (wlan0, IPv4 uniquement)
set -e

# ─── 0. Vérifications ─────────────────────────────────────────────────────────
if [ "$(id -u)" -ne 0 ]; then
    echo "✗ Ce script doit être exécuté en tant que root." >&2
    exit 1
fi

if [ -z "$SSID" ]; then
    echo "✗ Variable SSID non définie." >&2
    echo "Usage: SSID='bifrost-iot' SSID_PASS='motdepasse' sh $0" >&2
    exit 1
fi

if [ -z "$SSID_PASS" ]; then
    echo "✗ Variable SSID_PASS non définie." >&2
    echo "Usage: SSID='bifrost-iot' SSID_PASS='motdepasse' sh $0" >&2
    exit 1
fi   

# ─── 1. Paquets ───────────────────────────────────────────────────────────────
apk add wpa_supplicant wireless-tools wireless-regdb iw

# ─── 2. Domaine réglementaire ─────────────────────────────────────────────────
echo "options cfg80211 ieee80211_regdom=FR" > /etc/modprobe.d/cfg80211.conf

# ─── 3. Désactiver IPv6 sur wlan0 ────────────────────────────────────────────
cat >> /etc/sysctl.d/99-ipv6.conf <<'EOF'
net.ipv6.conf.wlan0.disable_ipv6=1
net.ipv6.conf.default.disable_ipv6=1
EOF

# ─── 4. Configuration wpa_supplicant ─────────────────────────────────────────
# ⚠️ Remplacez 'VotreMotDePasse' par le mot de passe réel
wpa_passphrase "$SSID" "$SSID_PASS" > /etc/wpa_supplicant/wpa_supplicant.conf
chmod 600 /etc/wpa_supplicant/wpa_supplicant.conf

# ─── 5. Configuration réseau ─────────────────────────────────────────────────
# Conserver tout sauf les blocs wlan0
grep -v -A 100 '^auto wlan0$' /etc/network/interfaces | grep -v -A 100 '^iface wlan0 ' > /tmp/ifaces.tmp
mv /tmp/ifaces.tmp /etc/network/interfaces

# Puis ajouter le nouveau bloc
cat >> /etc/network/interfaces <<'EOF'
auto wlan0
iface wlan0 inet dhcp
    wpa-conf /etc/wpa_supplicant/wpa_supplicant.conf
    udhcpc_opts -t 10 -T 10
EOF

# ─── 6. Services au boot ─────────────────────────────────────────────────────
rc-update add wpa_supplicant boot
rc-update add networking boot

# ─── 7. Application immédiate ────────────────────────────────────────────────
sysctl -p /etc/sysctl.d/99-ipv6.conf
iw reg set FR

# Arrêter networking s'il tourne déjà (pour qu'il reparte proprement)
rc-service networking stop 2>/dev/null

rc-service wpa_supplicant restart
rc-service networking start

echo "✓ Wi-Fi configuré. Vérification :"
ip -4 addr show wlan0   
