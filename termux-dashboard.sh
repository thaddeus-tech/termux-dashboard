#!/usr/bin/env bash
set -uo pipefail

R=$'\e[0m'; B=$'\e[1m'
CY=$'\e[1;96m'; BL=$'\e[1;94m'; GR=$'\e[1;92m'
YE=$'\e[1;93m'; RE=$'\e[1;91m'; MG=$'\e[1;95m'; WH=$'\e[1;97m'; DM=$'\e[2;37m'

ok(){ printf '   %s[ OK ]%s %s\n' "$GR" "$R" "$*"; }
warn(){ printf '   %s[WARN]%s %s\n' "$YE" "$R" "$*"; }
bad(){ printf '   %s[FAIL]%s %s\n' "$RE" "$R" "$*"; }
hint(){ printf '   %s>> Fix:%s %s\n' "$CY" "$R" "$*"; }
info(){ printf '   %s%s%s\n' "$DM" "$*" "$R"; }
ask(){ printf '   %sApply fix? [y/N]:%s ' "$YE" "$R"; read -r a; [[ "$a" =~ ^[Yy]$ ]]; }

sec(){
  printf '\n%s━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━%s\n' "$CY" "$R"
  printf '  %s%s%s\n' "$B$WH" "$1" "$R"
  printf '%s━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━%s\n' "$CY" "$R"
}

hdr(){
  clear
  printf '%s\n' "${CY}╔══════════════════════════════════════╗${R}"
  printf '%s\n' "${WH}   ████████╗██╗  ██╗ █████╗ ██████╗${R}"
  printf '%s\n' "${WH}   ╚══██╔══╝██║  ██║██╔══██╗██╔══██╗${R}"
  printf '%s\n' "${WH}      ██║   ███████║███████║██║  ██║${R}"
  printf '%s\n' "${WH}      ██║   ██╔══██║██╔══██║██║  ██║${R}"
  printf '%s\n' "${WH}      ██║   ██║  ██║██║  ██║██████╔╝${R}"
  printf '%s\n' "${WH}      ╚═╝   ╚═╝  ╚═╝╚═╝  ╚═╝╚═════╝${R}"
  printf '%s\n' "${CY}╚══════════════════════════════════════╝${R}"
  printf '%s\n' "${MG}      >>>  T E C H  ·  TERMUX HUB  <<<${R}"
  printf '  %sArch:%s %s   %sShell:%s %s   %sDate:%s %s\n\n' "$BL" "$R" "$(uname -m)" "$BL" "$R" "$(basename "$SHELL")" "$BL" "$R" "$(date '+%F %R')"
}

f_storage(){
  sec "1) STORAGE PERMISSION"
  if [ -d "$HOME/storage/shared" ]; then
    ok "storage linked (~/storage/shared)"
  else
    bad "missing ~/storage/shared"
    hint "termux-setup-storage"
    ask && termux-setup-storage || true
  fi
}

f_pkgs(){
  sec "2) PACKAGE STATUS"
  local miss=()
  for t in git curl gh node python zsh nano zip unzip nmap cmake clang rust; do
    if command -v "$t" >/dev/null 2>&1; then ok "$t installed"; else warn "$t missing"; miss+=("$t"); fi
  done
  local up; up=$(apt list --upgradable 2>/dev/null | grep -c '/' || true)
  [ "${up:-0}" -gt 0 ] && warn "$up upgradable" || ok "no pending upgrades"
  if [ ${#miss[@]} -gt 0 ] || [ "${up:-0}" -gt 0 ]; then
    hint "pkg update && pkg install -y ${miss[*]:-}"
    if ask; then pkg update -y; [ ${#miss[@]} -gt 0 ] && pkg install -y "${miss[@]}"; fi
  fi
}

f_py(){
  sec "3) PYTHON / AI"
  command -v python >/dev/null 2>&1 || { bad "python missing"; hint "pkg install python"; return; }
  ok "$(python --version 2>&1)"
  local need=()
  for m in docx fpdf; do
    if python -c "import $m" >/dev/null 2>&1; then ok "module '$m' ok"; else warn "module '$m' missing"; need+=("$m"); fi
  done
  if [ ${#need[@]} -gt 0 ]; then
    hint "uv pip install --system python-docx fpdf2"
    ask && uv pip install --system python-docx fpdf2 || true
  fi
}

f_dns(){
  sec "4) DNS / NETWORK"
  if curl -fsSI --max-time 6 https://github.com >/dev/null 2>&1; then
    ok "github.com reachable"
  else
    bad "github.com unreachable"
    hint "write 8.8.8.8 + 1.1.1.1 to resolv.conf"
    if ask; then
      cp "$PREFIX/etc/resolv.conf" "$PREFIX/etc/resolv.conf.bak.$(date +%s)" 2>/dev/null || true
      printf 'nameserver 8.8.8.8\nnameserver 1.1.1.1\n' > "$PREFIX/etc/resolv.conf"
      ok "DNS updated"
    fi
  fi
}

f_git(){
  sec "5) GIT & GITHUB"
  command -v git >/dev/null 2>&1 && ok "$(git --version)" || { bad "git missing"; hint "pkg install git"; }
  if command -v gh >/dev/null 2>&1; then
    if gh auth status >/dev/null 2>&1; then ok "gh auth: $(gh api user -q .login 2>/dev/null)"; else bad "gh not authenticated"; hint "gh auth login"; fi
  else bad "gh missing"; hint "pkg install gh"; fi
  hint "apply Git mobile-network settings"
  if ask; then
    git config --global http.postBuffer 524288000
    git config --global http.lowSpeedLimit 0
    git config --global http.lowSpeedTime 999999
    git config --global core.compression 0
    ok "Git tuned"
  fi
}

f_disk(){
  sec "6) DISK SPACE"
  df -h "$HOME" 2>/dev/null | tail -n 1
  local pct; pct=$(df -P "$HOME" 2>/dev/null | awk 'NR==2{gsub("%","",$5); print $5}')
  if [ "${pct:-0}" -ge 75 ]; then
    warn "HOME ${pct}% full"
    hint "pkg clean -y && rm -rf ~/.cache/uv ~/.npm/_cacache"
    if ask; then pkg clean -y; rm -rf ~/.cache/uv ~/.npm/_cacache; ok "Caches cleared"; fi
  else ok "HOME ${pct:-unknown}%"; fi
}

f_proc(){
  sec "7) PROCESSES"
  pgrep -fl 'node bot.js|uv sync|jarvis' 2>/dev/null || ok "no stuck processes"
  hint "stop stuck jobs and release wake-lock"
  if ask; then
    pkill -f "node bot.js" 2>/dev/null || true
    pkill -f "uv sync" 2>/dev/null || true
    command -v termux-wake-unlock >/dev/null 2>&1 && termux-wake-unlock || true
    ok "Processes cleaned"
  fi
}

f_shell(){
  sec "8) SHELL / BLE.SH"
  info "LANG=${LANG:-unset} LC_CTYPE=${LC_CTYPE:-unset}"
  grep -q "bleopt accept_line_threshold=1000" ~/.bashrc 2>/dev/null && ok "ble.sh fix present" || warn "ble.sh fix missing"
  hint "append locale + ble.sh fix to ~/.bashrc"
  if ask; then
    cp ~/.bashrc ~/.bashrc.bak.$(date +%s) 2>/dev/null || true
    printf '\nexport LANG=en_US.UTF-8\nexport LC_CTYPE=en_US.UTF-8\nbleopt accept_line_threshold=1000 2>/dev/null || true\n' >> ~/.bashrc
    ok "~/.bashrc updated"
  fi
}

f_sum(){
  sec "9) SUMMARY"
  [ -d "$HOME/storage/shared" ] && ok "storage" || bad "storage"
  for t in git gh node python; do command -v "$t" >/dev/null 2>&1 && ok "$t" || warn "$t"; done
  curl -fsSI --max-time 6 https://github.com >/dev/null 2>&1 && ok "github reachable" || bad "github unreachable"
}

f_rescue(){
  sec "FULL SAFE RESCUE"
  if ask; then
    printf 'nameserver 8.8.8.8\nnameserver 1.1.1.1\n' > "$PREFIX/etc/resolv.conf"
    git config --global http.postBuffer 524288000
    git config --global http.lowSpeedLimit 0
    git config --global http.lowSpeedTime 999999
    pkg clean -y
    rm -rf ~/.cache/uv ~/.npm/_cacache
    pkill -f "node bot.js" 2>/dev/null || true
    command -v termux-wake-unlock >/dev/null 2>&1 && termux-wake-unlock || true
    ok "Full rescue complete"
  fi
}

while true; do
  hdr
  printf '  %s[1]%s Storage    %s[2]%s Packages   %s[3]%s Python\n' "$GR" "$R" "$GR" "$R" "$GR" "$R"
  printf '  %s[4]%s DNS/Net    %s[5]%s Git/GH     %s[6]%s Disk/Cache\n' "$GR" "$R" "$GR" "$R" "$GR" "$R"
  printf '  %s[7]%s Processes  %s[8]%s Shell      %s[9]%s Summary\n' "$GR" "$R" "$GR" "$R" "$GR" "$R"
  printf '  %s[r]%s Full Rescue                  %s[q]%s Quit\n\n' "$MG" "$R" "$RE" "$R"
  printf '  %sSelect option:%s ' "$YE" "$R"
  read -r c
  clear; hdr
  case "$c" in
    1) f_storage ;;
    2) f_pkgs ;;
    3) f_py ;;
    4) f_dns ;;
    5) f_git ;;
    6) f_disk ;;
    7) f_proc ;;
    8) f_shell ;;
    9) f_sum ;;
    r|R) f_rescue ;;
    q|Q) printf '\n%sBye!%s\n' "$GR" "$R"; exit 0 ;;
    *) printf '  %sInvalid option%s\n' "$RE" "$R" ;;
  esac
  printf '\n  %sPress Enter to return...%s' "$DM" "$R"
  read -r _
done
