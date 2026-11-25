# SDR Looking Glass (uConsole edition) as a service on :8080, cloned from GitHub (CO_LG_REPO) and checked out at
# the release this suite version pins (LOOKINGGLASS_VERSION; CO_LG_REF=origin/main etc. to override).
# A copy pushed by sync-lookingglass.ps1 (no .git) is left as it is.
LG="$HOME/sdr-looking-glass"; REF=${CO_LG_REF:-v$(cat "$CO_DIR/LOOKINGGLASS_VERSION")}
if [ ! -d "$LG/.git" ] && [ ! -f "$LG/dashboard/app.py" ]; then
  [ -e "$LG" ] && mv "$LG" "$LG.old-$(date +%s)"
  git clone -q "${CO_LG_REPO:-https://github.com/OzInFl/sdr-looking-glass-uconsole}" "$LG"
fi
if [ -d "$LG/.git" ]; then
  if git -C "$LG" fetch -q --tags --force origin && git -C "$LG" -c advice.detachedHead=false checkout -q --force "$REF"; then
    echo "  Looking Glass $(cat "$LG/VERSION" 2>/dev/null) ($REF)"
  else echo "  (Looking Glass: couldn't get $REF, keeping $(cat "$LG/VERSION" 2>/dev/null))"; fi
fi
[ -f "$HOME/op25/op25/op25/gr-op25_repeater/apps/multi_rx.py" ] || echo "  (OP25 not built yet - run step 40-op25; the dashboard starts but can't decode)"
# per-unit tuning lives here, not in the repo (SDR_PPM = this dongle's measured ppm)
[ -f /etc/default/sdr-looking-glass ] || printf 'SDR_PPM=0\n' | sudo tee /etc/default/sdr-looking-glass >/dev/null
# pin OP25 to the AIO V2's own RTL by serial, so a second USB RTL (pager/spy apps) can't take index 0
put /opt/clockwork-orange/lib/co_radio.py || true
if ! grep -q '^SDR_ARGS=' /etc/default/sdr-looking-glass; then
  sn=$(python3 /opt/clockwork-orange/lib/co_radio.py aio-serial 2>/dev/null || true)   # none on a plain Pi: use rtl=0
  [ -n "$sn" ] && echo "SDR_ARGS=rtl=$sn" | sudo tee -a /etc/default/sdr-looking-glass >/dev/null && echo "  OP25 pinned to AIO RTL SN $sn"
fi
put /etc/systemd/system/sdr-looking-glass.service && sudo systemctl daemon-reload
sudo systemctl enable sdr-looking-glass.service
sudo systemctl restart sdr-looking-glass.service
for _ in $(seq 45); do curl -fs -o /dev/null http://localhost:8080/ && break; sleep 1; done   # a Pi 3 needs ~15 s to start it
curl -fs -o /dev/null http://localhost:8080/ && echo "  dashboard up: http://$(hostname -I | cut -d' ' -f1):8080" || { journalctl -u sdr-looking-glass -n 20 --no-pager; exit 1; }
