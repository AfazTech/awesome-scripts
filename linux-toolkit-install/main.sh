#!/usr/bin/env bash
# Universal Linux admin/network toolkit installer.
# Supports Debian/Ubuntu, Arch family, RHEL/Fedora family and openSUSE.
set -Eeuo pipefail

export LC_ALL=C
export DEBIAN_FRONTEND=noninteractive

usage() {
  cat <<'HELP'
Usage: sudo bash linux-toolkit-install.sh [--skip-upgrade] [--help]

  --skip-upgrade  Refresh repositories but do not upgrade installed packages.
                  On Arch, do not refresh sync databases (avoids partial upgrades).
  --help          Print this help.

Installs packages only from repositories already configured on the system,
except that it attempts to enable epel-release on supported EL systems.
Missing packages are reported instead of aborting the installation.
HELP
}

SKIP_UPGRADE=0
for arg in "$@"; do
  case "$arg" in
    --skip-upgrade) SKIP_UPGRADE=1 ;;
    --help|-h) usage; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$arg" >&2; usage >&2; exit 2 ;;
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

refresh_and_upgrade() {
  case "$PM" in
    apt)
      apt-get update
      if (( ! SKIP_UPGRADE )); then apt-get upgrade -y; fi
      ;;
    pacman)
      if (( ! SKIP_UPGRADE )); then
        pacman -Syu --noconfirm
      else
        warn 'Arch: using existing pacman sync databases (no pacman -Sy to avoid partial upgrades).'
      fi
      ;;
    dnf|yum)
      if (( SKIP_UPGRADE )); then "$PM" makecache -y
      else "$PM" upgrade -y
      fi
      ;;
    zypper)
      zypper --non-interactive refresh
      if (( ! SKIP_UPGRADE )); then zypper --non-interactive update; fi
      ;;
  esac
}

info 'Refreshing package metadata / updating installed packages...'
refresh_and_upgrade

# EPEL is for Enterprise Linux, not Fedora/Arch/Debian/openSUSE.
case "$ID" in
  rhel|rocky|almalinux|centos|ol|eurolinux|cloudlinux)
    if [[ "$PM" == dnf || "$PM" == yum ]]; then
      if rpm -q epel-release >/dev/null 2>&1; then
        info 'EPEL already installed.'
      elif "$PM" install -y epel-release; then
        info 'EPEL enabled.'
        "$PM" makecache -y || warn 'Could not refresh EPEL metadata.'
      else
        warn 'Could not install epel-release from configured repositories; continuing.'
      fi
    fi
    ;;
esac

# Logical names based on the original RHEL package list.
PACKAGES=(
  git git-lfs tmux htop btop fastfetch vim nano wget curl
  zip unzip tar tree jq rsync bash-completion bind-utils whois
  mtr traceroute tcpdump nload iftop iotop iperf3 socat lldpd
  sysstat lsof nmap-ncat telnet ethtool iproute iputils psmisc
  strace ltrace ncdu duf smartmontools nvme-cli lm_sensors
  pciutils usbutils dmidecode parted lvm2 openssl ca-certificates
  chrony logrotate policycoreutils-python-utils audit tuned sos
  dnf-automatic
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
    dnf-automatic)
      case "$PM" in
        apt) echo 'unattended-upgrades' ;;
        pacman|zypper) echo '' ;;
        *) echo 'dnf-automatic' ;;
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
    apt) apt-cache show "$pkg" 2>/dev/null | grep '^Package: ' >/dev/null ;;
    pacman) pacman -Si "$pkg" >/dev/null 2>&1 ;;
    dnf|yum) "$PM" -q info "$pkg" >/dev/null 2>&1 ;;
    zypper) zypper --non-interactive info "$pkg" >/dev/null 2>&1 ;;
  esac
}

install_packages() {
  case "$PM" in
    apt) apt-get install -y --no-install-recommends "$@" ;;
    pacman) pacman -S --needed --noconfirm "$@" ;;
    dnf|yum) "$PM" install -y "$@" ;;
    zypper) zypper --non-interactive install --no-recommends "$@" ;;
  esac
}

TO_INSTALL=()
TO_INSTALL_LOGICAL=()
ALREADY=()
MISSING=()
FAILED=()

info 'Checking package names and availability...'
for logical in "${PACKAGES[@]}"; do
  names="$(candidates_for "$logical")"
  if [[ -z "$names" ]]; then
    warn "$logical: no equivalent configured for $PM (skipped)"
    MISSING+=("$logical (no equivalent)")
    continue
  fi

  selected=''
  # Word splitting is intentional: candidate package names never contain spaces.
  for candidate in $names; do
    if is_installed "$candidate"; then
      ALREADY+=("$logical -> $candidate")
      selected='installed'
      break
    fi
    if in_repository "$candidate"; then
      TO_INSTALL+=("$candidate")
      TO_INSTALL_LOGICAL+=("$logical")
      selected='available'
      break
    fi
  done
  if [[ -z "$selected" ]]; then
    warn "$logical: not found in configured repositories (tried: $names)"
    MISSING+=("$logical (not available)")
  fi
done

if (( ${#TO_INSTALL[@]} > 0 )); then
  info "Installing ${#TO_INSTALL[@]} packages in one transaction..."
  if install_packages "${TO_INSTALL[@]}"; then
    info 'Installation transaction completed.'
  else
    warn 'Batch install failed. Retrying individually to identify failing packages...'
    for i in "${!TO_INSTALL[@]}"; do
      pkg="${TO_INSTALL[$i]}"
      logical="${TO_INSTALL_LOGICAL[$i]}"
      if ! is_installed "$pkg" && ! install_packages "$pkg"; then
        FAILED+=("$logical -> $pkg")
        warn "Failed: $logical -> $pkg"
      fi
    done
  fi
fi

printf '\n========== INSTALL SUMMARY ==========\n'
printf 'Distribution:           %s\n' "$DISTRO"
printf 'Package manager:        %s\n' "$PM"
printf 'Already installed:      %s\n' "${#ALREADY[@]}"
printf 'Selected for install:   %s\n' "${#TO_INSTALL[@]}"
printf 'Not available/skipped:  %s\n' "${#MISSING[@]}"
printf 'Install failures:       %s\n' "${#FAILED[@]}"
if (( ${#MISSING[@]} > 0 )); then
  printf '\nMissing / skipped packages:\n'
  printf '  - %s\n' "${MISSING[@]}"
fi
if (( ${#FAILED[@]} > 0 )); then
  printf '\nFailed packages:\n'
  printf '  - %s\n' "${FAILED[@]}"
fi
printf '=====================================\n'

if (( ${#FAILED[@]} > 0 )); then exit 1; fi