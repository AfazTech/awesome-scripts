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

Unsafe/unavailable packages are skipped. The combined transaction is
checked before installation; on an unsafe combined plan, nothing is installed.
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

# Logical package names; automatic updater packages are deliberately excluded.
PACKAGES=(
  git git-lfs tmux htop btop fastfetch vim nano wget curl
  zip unzip tar tree jq rsync bash-completion bind-utils whois
  mtr traceroute tcpdump nload iftop iotop iperf3 socat lldpd
  sysstat lsof nmap-ncat telnet ethtool iproute iputils psmisc
  strace ltrace ncdu duf smartmontools nvme-cli lm_sensors
  pciutils usbutils dmidecode parted lvm2 openssl ca-certificates
  chrony logrotate policycoreutils-python-utils audit tuned sos
)

# Return ordered candidate package names for a given distribution family.
# Empty mapping means no safe, close equivalent was selected.
candidates_for() {
  local logical="$1"
  case "$logical" in
    bind-utils)
      case "$PM" in
        apt) echo 'bind9-dnsutils dnsutils' ;;
        pacman) echo 'bind' ;;
        *) echo 'bind-utils' ;;
      esac ;;
    nmap-ncat)
      case "$PM" in
        apt) echo 'netcat-openbsd netcat-traditional' ;;
        pacman) echo 'openbsd-netcat' ;;
        zypper) echo 'netcat-openbsd netcat' ;;
        *) echo 'nmap-ncat' ;;
      esac ;;
    telnet)
      case "$PM" in
        apt) echo 'inetutils-telnet telnet' ;;
        pacman) echo 'inetutils' ;;
        *) echo 'telnet' ;;
      esac ;;
    iproute)
      case "$PM" in
        apt|pacman|zypper) echo 'iproute2' ;;
        *) echo 'iproute' ;;
      esac ;;
    iputils)
      case "$PM" in
        apt) echo 'iputils-ping' ;;
        *) echo 'iputils' ;;
      esac ;;
    lm_sensors)
      case "$PM" in
        apt) echo 'lm-sensors' ;;
        *) echo 'lm_sensors' ;;
      esac ;;
    audit)
      case "$PM" in
        apt) echo 'auditd' ;;
        *) echo 'audit' ;;
      esac ;;
    sos)
      case "$PM" in
        apt|pacman) echo 'sosreport sos' ;;
        *) echo 'sos' ;;
      esac ;;
    policycoreutils-python-utils)
      case "$PM" in
        pacman) echo '' ;;
        *) echo 'policycoreutils-python-utils' ;;
      esac ;;
    *) echo "$logical" ;;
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
    apt) apt-cache show "$pkg" 2>/dev/null | grep -q '^Package: ' ;;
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

info 'Checking installed packages, package availability, and dependencies...'
for logical in "${PACKAGES[@]}"; do
  names="$(candidates_for "$logical")"
  if [[ -z "$names" ]]; then
    MISSING+=("$logical (not applicable on $PM)")
    continue
  fi
  selected=''
  # Candidate names do not contain whitespace; deliberate word splitting.
  for candidate in $names; do
    if is_installed "$candidate"; then
      ALREADY+=("$logical -> $candidate")
      selected=already
      break
    fi
    if in_repository "$candidate"; then
      selected="$candidate"
      break
    fi
  done
  if [[ -z "$selected" ]]; then
    MISSING+=("$logical (not in existing package indexes)")
  elif [[ "$selected" != already ]]; then
    if preflight "$selected"; then
      TO_INSTALL+=("$selected")
    else
      UNSAFE+=("$logical -> $selected")
    fi
  fi
done

RESULT=not_needed
if (( ${#TO_INSTALL[@]} > 0 )); then
  info "Checking combined transaction for ${#TO_INSTALL[@]} missing packages..."
  if ! preflight "${TO_INSTALL[@]}"; then
    RESULT=blocked
    warn 'Combined transaction unsafe. Installing NONE of the selected packages.'
  else
    info "Installing ${#TO_INSTALL[@]} missing packages without a system upgrade..."
    if install_packages "${TO_INSTALL[@]}"; then
      RESULT=installed
    else
      RESULT=failed
      warn 'Installation failed. No automatic retry or fallback that changes packages.'
    fi
  fi
fi

printf '\n========== INSTALL SUMMARY ==========\n'
printf 'Distribution:           %s\n' "$DISTRO"
printf 'Package manager:        %s\n' "$PM"
printf 'Already installed:      %s\n' "${#ALREADY[@]}"
printf 'Selected for install:   %s\n' "${#TO_INSTALL[@]}"
printf 'Not available/skipped:  %s\n' "${#MISSING[@]}"
printf 'Unsafe/skipped:         %s\n' "${#UNSAFE[@]}"
printf 'Batch result:           %s\n' "$RESULT"
if (( ${#MISSING[@]} > 0 )); then
  printf '\nUnavailable / not applicable:\n'
  printf '  - %s\n' "${MISSING[@]}"
fi
if (( ${#UNSAFE[@]} > 0 )); then
  printf '\nFailed dependency preflight:\n'
  printf '  - %s\n' "${UNSAFE[@]}"
fi
printf '=====================================\n'
[[ "$RESULT" != blocked && "$RESULT" != failed ]]
