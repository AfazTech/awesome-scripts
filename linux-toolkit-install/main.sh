#!/usr/bin/env bash
# Universal Linux admin/network toolkit installer.
# Install only: NEVER update or upgrade the OS or any existing packages.
# Supports Debian/Ubuntu, Arch family, RHEL/Fedora family and openSUSE.
set -Eeuo pipefail

export LC_ALL=C
export DEBIAN_FRONTEND=noninteractive

usage() {
  cat <<'HELP'
Usage: sudo bash main.sh [--help]

Installs missing admin/network tools from already configured repositories,
using existing package indexes. No OS upgrade, installed-package upgrade,
repository refresh, or automatic EPEL setup is performed.
No upgrade flags are supported.

Unsafe/unavailable packages are skipped. Each new choice is checked against
the cumulative transaction before installing. The final plan is checked again.
HELP
}

for arg in "$@"; do
  case "$arg" in
    --help|-h) usage; exit 0 ;;
    *) printf 'Unsupported option: %s\n' "$arg" >&2; usage >&2; exit 2 ;;
  esac
done

if (( EUID != 0 )); then
  echo 'ERROR: Run this script as root, e.g. sudo bash linux-toolkit-install.sh' >&2
  exit 1
fi

if [[ ! -r /etc/os-release ]]; then
  echo 'ERROR: /etc/os-release is missing; cannot detect Linux distribution.' >&2
  exit 1
fi
# shellcheck disable=SC1091
source /etc/os-release
DISTRO="${PRETTY_NAME:-${ID:-unknown}}"
ID="${ID:-unknown}"
ID_LIKE="${ID_LIKE:-}"

info() { printf '[INFO] %s\n' "$*"; }
warn() { printf '[WARN] %s\n' "$*" >&2; }

# Use distribution family first (machines can have multiple package managers).
FAMILY="${ID} ${ID_LIKE}"
case " $FAMILY " in
  *debian*|*ubuntu*) PM=apt ;;
  *arch*) PM=pacman ;;
  *opensuse*|*suse*) PM=zypper ;;
  *rhel*|*fedora*|*centos*|*rocky*|*almalinux*) PM=dnf ;;
  *)
    if command -v apt-get >/dev/null 2>&1; then PM=apt
    elif command -v pacman >/dev/null 2>&1; then PM=pacman
    elif command -v zypper >/dev/null 2>&1; then PM=zypper
    elif command -v dnf >/dev/null 2>&1; then PM=dnf
    elif command -v yum >/dev/null 2>&1; then PM=yum
    else echo 'ERROR: Unsupported package manager.' >&2; exit 1
    fi
    ;;
esac
if [[ "$PM" == dnf ]] && ! command -v dnf >/dev/null 2>&1; then PM=yum; fi
if ! command -v "${PM/apt/apt-get}" >/dev/null 2>&1; then
  echo "ERROR: Package manager $PM not installed." >&2
  exit 1
fi

info "Distribution: $DISTRO"
info "Package manager: $PM"

info 'Install-only mode. No system upgrade, installed-package upgrade, or repo refresh.'
info 'Using existing configured repositories and package indexes.'

# Complete logical-package matrix: name|APT|pacman|DNF/YUM|zypper.
# Entries are tried left-to-right. '-' means intentionally unmapped.
# Logical netcat means the nc CLI, never the full nmap port scanner.
read_package_matrix() {
  cat <<'MATRIX'
git|git|git|git|git
git-lfs|git-lfs|git-lfs|git-lfs|git-lfs
tmux|tmux|tmux|tmux|tmux
htop|htop|htop|htop|htop
btop|btop|btop|btop|btop
fastfetch|fastfetch|fastfetch|fastfetch|fastfetch
vim|vim|vim|vim|vim
nano|nano|nano|nano|nano
wget|wget|wget|wget|wget
curl|curl|curl|curl|curl
zip|zip|zip|zip|zip
unzip|unzip|unzip|unzip|unzip
tar|tar|tar|tar|tar
tree|tree|tree|tree|tree
jq|jq|jq|jq|jq
rsync|rsync|rsync|rsync|rsync
bash-completion|bash-completion|bash-completion|bash-completion|bash-completion
bind-utils|bind9-dnsutils dnsutils|bind|bind-utils|bind-utils
whois|whois|whois|whois|whois
mtr|mtr-tiny mtr|mtr|mtr|mtr
traceroute|traceroute|traceroute|traceroute|traceroute
tcpdump|tcpdump|tcpdump|tcpdump|tcpdump
nload|nload|nload|nload|nload
iftop|iftop|iftop|iftop|iftop
iotop|iotop iotop-c|iotop|iotop iotop-c|iotop iotop-c
iperf3|iperf3|iperf3|iperf3|iperf3
socat|socat|socat|socat|socat
lldpd|lldpd|lldpd|lldpd|lldpd
sysstat|sysstat|sysstat|sysstat|sysstat
lsof|lsof|lsof|lsof|lsof
netcat|netcat-openbsd netcat-traditional|openbsd-netcat|nmap-ncat netcat|netcat-openbsd netcat
telnet|inetutils-telnet telnet|inetutils|telnet|telnet
ethtool|ethtool|ethtool|ethtool|ethtool
iproute|iproute2|iproute2|iproute|iproute2
iputils|iputils-ping|iputils|iputils|iputils
psmisc|psmisc|psmisc|psmisc|psmisc
strace|strace|strace|strace|strace
ltrace|ltrace|ltrace|ltrace|ltrace
ncdu|ncdu|ncdu|ncdu|ncdu
duf|duf|duf|duf|duf
smartmontools|smartmontools|smartmontools|smartmontools|smartmontools
nvme-cli|nvme-cli|nvme-cli|nvme-cli|nvme-cli
lm_sensors|lm-sensors|lm_sensors|lm_sensors|sensors
pciutils|pciutils|pciutils|pciutils|pciutils
usbutils|usbutils|usbutils|usbutils|usbutils
dmidecode|dmidecode|dmidecode|dmidecode|dmidecode
parted|parted|parted|parted|parted
lvm2|lvm2|lvm2|lvm2|lvm2
openssl|openssl|openssl|openssl|openssl
ca-certificates|ca-certificates|ca-certificates|ca-certificates|ca-certificates
chrony|chrony|chrony|chrony|chrony
logrotate|logrotate|logrotate|logrotate|logrotate
policycoreutils-python-utils|policycoreutils-python-utils|-|policycoreutils-python-utils|policycoreutils-python-utils
audit|auditd|audit|audit|audit
tuned|tuned|tuned|tuned|tuned
sos|sos sosreport|-|sos|sos sosreport
MATRIX
}

existing_command_for() {
  case "$1" in
    bind-utils) echo dig ;;
    mtr) echo mtr ;;
    netcat) echo nc ;;
    telnet) echo telnet ;;
    iproute) echo ip ;;
    iputils) echo ping ;;
    lm_sensors) echo sensors ;;
    sos) echo 'sos sosreport' ;;
    *) echo '' ;;
  esac
}

is_installed() {
  local pkg="$1"
  case "$PM" in
    apt) dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -qx 'install ok installed' ;;
    pacman) pacman -Qq "$pkg" >/dev/null 2>&1 ;;
    *) rpm -q "$pkg" >/dev/null 2>&1 ;;
  esac
}

in_repository() {
  local pkg="$1"
  case "$PM" in
    apt) apt-cache show "$pkg" 2>/dev/null | grep '^Package: ' >/dev/null ;;
    pacman) pacman -Si "$pkg" >/dev/null 2>&1 ;;
    dnf|yum) "$PM" -C -q info "$pkg" >/dev/null 2>&1 ;;
    zypper) zypper --non-interactive --no-refresh info "$pkg" >/dev/null 2>&1 ;;
  esac
}

# Preflight is fail-closed. It rejects any transaction that appears to change
# an installed package. The package manager still owns the final transaction,
# and external changes between preflight and installation can cause failure.
preflight() {
  local output name version
  case "$PM" in
    apt)
      if ! output=$(apt-get -s --no-install-recommends --no-upgrade --no-remove install "$@" 2>&1); then
        warn "APT dependency check failed: ${output##*$'\n'}"
        return 1
      fi
      if grep -Eq '^Inst [^ ]+ \[|^(Remv|Purg) ' <<<"$output"; then
        warn 'APT wants to upgrade or remove an installed package; skipping.'
        return 1
      fi
      ;;
    pacman)
      if ! output=$(pacman -Sp --needed --print-format '%n %v' "$@" 2>&1); then
        warn "pacman dependency check failed: ${output##*$'\n'}"
        return 1
      fi
      while read -r name version _; do
        [[ -n "$name" && -n "$version" ]] || continue
        if pacman -Qq "$name" >/dev/null 2>&1; then
          warn "pacman would change installed package $name ($version); skipping."
          return 1
        fi
      done <<<"$output"
      ;;
    dnf|yum)
      # --assumeno declines the planned transaction; nonzero exit is normal.
      output=$("$PM" -C --assumeno --setopt=install_weak_deps=False install "$@" 2>&1) || :
      if ! grep -qi 'Transaction Summary' <<<"$output"; then
        warn "DNF/YUM could not produce a valid plan: ${output##*$'\n'}"
        return 1
      fi
      if grep -Eiq '(^|[[:space:]])(Upgrade|Upgrading|Downgrade|Downgrading|Remove|Removing|Reinstall|Reinstalling|Obsolet[a-z]*|Replac[a-z]*)[[:space:]:]' <<<"$output"; then
        warn 'DNF/YUM wants to change an installed package; skipping.'
        return 1
      fi
      ;;
    zypper)
      if ! output=$(zypper --non-interactive --no-refresh install --dry-run --no-recommends "$@" 2>&1); then
        warn "Zypper dependency check failed: ${output##*$'\n'}"
        return 1
      fi
      if grep -Eiq '(upgraded|downgraded|removed|reinstalled|replaced|vendor change)' <<<"$output"; then
        warn 'Zypper wants to change an installed package; skipping.'
        return 1
      fi
      ;;
  esac
}

install_packages() {
  case "$PM" in
    apt) apt-get install -y --no-install-recommends --no-upgrade --no-remove "$@" ;;
    pacman) pacman -S --needed --noconfirm "$@" ;;
    dnf|yum) "$PM" -C install -y --setopt=install_weak_deps=False "$@" ;;
    zypper) zypper --non-interactive --no-refresh install --no-recommends "$@" ;;
  esac
}

TO_INSTALL=()
ALREADY=()
MISSING=()
UNSAFE=()
COUNT=0

info 'Checking package candidates and dependency plans...'
while IFS='|' read -r logical apt_pkg arch_pkg rpm_pkg suse_pkg; do
  [[ -n "$logical" ]] || continue
  ((COUNT+=1))
  case "$PM" in
    apt) names="$apt_pkg" ;;
    pacman) names="$arch_pkg" ;;
    dnf|yum) names="$rpm_pkg" ;;
    zypper) names="$suse_pkg" ;;
  esac
  if [[ -z "$names" || "$names" == '-' ]]; then
    MISSING+=("$logical (not mapped on $PM)")
    continue
  fi

  # Check every installed alternative before choosing a new package.
  found=''
  for candidate in $names; do
    if is_installed "$candidate"; then
      ALREADY+=("$logical -> $candidate")
      found=installed
      break
    fi
  done
  if [[ -n "$found" ]]; then continue; fi
  for command_name in $(existing_command_for "$logical"); do
    if command -v "$command_name" >/dev/null 2>&1; then
      ALREADY+=("$logical -> available command $command_name")
      found=installed
      break
    fi
  done
  if [[ -n "$found" ]]; then continue; fi

  attempted=0
  for candidate in $names; do
    if ! in_repository "$candidate"; then continue; fi
    ((attempted+=1))
    # The entire cumulative transaction must remain install-only.
    if preflight "${TO_INSTALL[@]}" "$candidate"; then
      TO_INSTALL+=("$candidate")
      found=selected
      break
    fi
  done
  if [[ "$found" == selected ]]; then
    :
  elif ((attempted == 0)); then
    MISSING+=("$logical (not in configured repositories: $names)")
  else
    UNSAFE+=("$logical (dependency preflight failed)")
  fi
done < <(read_package_matrix)

RESULT=not_needed
if (( ${#TO_INSTALL[@]} > 0 )); then
  info "Final dependency preflight for ${#TO_INSTALL[@]} packages..."
  if ! preflight "${TO_INSTALL[@]}"; then
    RESULT=blocked
    warn 'Unsafe combined transaction; installing nothing.'
  else
    info "Installing ${#TO_INSTALL[@]} missing packages (without system upgrade)..."
    if install_packages "${TO_INSTALL[@]}"; then
      RESULT=installed
    else
      RESULT=failed
      warn 'Install transaction failed; no automatic upgrade or partial retry.'
    fi
  fi
fi

printf '\n========== INSTALL SUMMARY ==========\n'
printf 'Distribution:           %s\n' "$DISTRO"
printf 'Package manager:        %s\n' "$PM"
printf 'Mapped package entries: %s\n' "$COUNT"
printf 'Already installed:      %s\n' "${#ALREADY[@]}"
printf 'Selected for install:   %s\n' "${#TO_INSTALL[@]}"
printf 'Not available/skipped:  %s\n' "${#MISSING[@]}"
printf 'Unsafe/skipped:         %s\n' "${#UNSAFE[@]}"
printf 'Batch result:           %s\n' "$RESULT"
if (( ${#MISSING[@]} > 0 )); then
  printf '\nUnavailable / intentionally unmapped:\n'
  printf '  - %s\n' "${MISSING[@]}"
fi
if (( ${#UNSAFE[@]} > 0 )); then
  printf '\nFailed dependency preflight:\n'
  printf '  - %s\n' "${UNSAFE[@]}"
fi
printf '=====================================\n'
[[ "$RESULT" != blocked && "$RESULT" != failed ]]
