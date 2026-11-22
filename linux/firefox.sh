#!/usr/bin/env bash
# WSL Desktop — optional: Firefox inside the desktop (Mozilla's own .deb packages).
# Ubuntu's "firefox" package is a snap, which works badly in WSL: this uses Mozilla's
# apt repository instead and pins it above Ubuntu's snap wrapper.
# Run: wsld-firefox        (or install.ps1 -Firefox). Remove: wsld-firefox --remove
set -euo pipefail
if [ "${1:-}" = "--remove" ]; then
  sudo apt-get remove -y firefox
  sudo rm -f /etc/apt/sources.list.d/mozilla.list /etc/apt/preferences.d/mozilla /etc/apt/keyrings/packages.mozilla.org.asc
  echo "Firefox removed."; exit 0
fi
if dpkg-query -W -f='${Version}' firefox 2>/dev/null | grep -vq snap && command -v firefox >/dev/null && ! [ -L "$(command -v firefox)" ]; then
  echo "Firefox (Mozilla .deb) is already installed."; exit 0
fi
echo "Installing Firefox from Mozilla's repository..."
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://packages.mozilla.org/apt/repo-signing-key.gpg | sudo tee /etc/apt/keyrings/packages.mozilla.org.asc >/dev/null
echo "deb [signed-by=/etc/apt/keyrings/packages.mozilla.org.asc] https://packages.mozilla.org/apt mozilla main" \
  | sudo tee /etc/apt/sources.list.d/mozilla.list >/dev/null
printf 'Package: *\nPin: origin packages.mozilla.org\nPin-Priority: 1000\n' | sudo tee /etc/apt/preferences.d/mozilla >/dev/null
sudo apt-get update -qq
sudo snap remove firefox >/dev/null 2>&1 || true
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --allow-downgrades firefox
echo "Firefox installed: Menu > Internet > Firefox (links still open in your Windows browser)."
