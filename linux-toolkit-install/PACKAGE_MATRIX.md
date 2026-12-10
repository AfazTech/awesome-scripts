# Linux Toolkit — package-name compatibility matrix

This table is the **complete list of 56 logical tools** considered by `main.sh`. Each
cell shows the candidate package name(s), in priority order, for a package manager.
It is a **name/functional mapping**, not proof that every listed package ships with
every release or is present in any given machine's enabled repositories. The script
checks the local package index before installation. `—` means **intentionally skipped**,
not installed via AUR, Snap, third-party download, or a new repository.

The main script is self-contained and does not read this document during execution.

| Logical tool | Debian / Ubuntu (`apt`) | Arch (`pacman`) | RHEL / Fedora (`dnf` / `yum`) | openSUSE (`zypper`) |
|---|---|---|---|---|
| `git` | `git` | `git` | `git` | `git` |
| `git-lfs` | `git-lfs` | `git-lfs` | `git-lfs` | `git-lfs` |
| `tmux` | `tmux` | `tmux` | `tmux` | `tmux` |
| `htop` | `htop` | `htop` | `htop` | `htop` |
| `btop` | `btop` | `btop` | `btop` | `btop` |
| `fastfetch` | `fastfetch` | `fastfetch` | `fastfetch` | `fastfetch` |
| `vim` | `vim` | `vim` | `vim` | `vim` |
| `nano` | `nano` | `nano` | `nano` | `nano` |
| `wget` | `wget` | `wget` | `wget` | `wget` |
| `curl` | `curl` | `curl` | `curl` | `curl` |
| `zip` | `zip` | `zip` | `zip` | `zip` |
| `unzip` | `unzip` | `unzip` | `unzip` | `unzip` |
| `tar` | `tar` | `tar` | `tar` | `tar` |
| `tree` | `tree` | `tree` | `tree` | `tree` |
| `jq` | `jq` | `jq` | `jq` | `jq` |
| `rsync` | `rsync` | `rsync` | `rsync` | `rsync` |
| `bash-completion` | `bash-completion` | `bash-completion` | `bash-completion` | `bash-completion` |
| `bind-utils` | `bind9-dnsutils`, `dnsutils` | `bind` | `bind-utils` | `bind-utils` |
| `whois` | `whois` | `whois` | `whois` | `whois` |
| `mtr` | `mtr-tiny`, `mtr` | `mtr` | `mtr` | `mtr` |
| `traceroute` | `traceroute` | `traceroute` | `traceroute` | `traceroute` |
| `tcpdump` | `tcpdump` | `tcpdump` | `tcpdump` | `tcpdump` |
| `nload` | `nload` | `nload` | `nload` | `nload` |
| `iftop` | `iftop` | `iftop` | `iftop` | `iftop` |
| `iotop` | `iotop`, `iotop-c` | `iotop` | `iotop`, `iotop-c` | `iotop`, `iotop-c` |
| `iperf3` | `iperf3` | `iperf3` | `iperf3` | `iperf3` |
| `socat` | `socat` | `socat` | `socat` | `socat` |
| `lldpd` | `lldpd` | `lldpd` | `lldpd` | `lldpd` |
| `sysstat` | `sysstat` | `sysstat` | `sysstat` | `sysstat` |
| `lsof` | `lsof` | `lsof` | `lsof` | `lsof` |
| `netcat` | `netcat-openbsd`, `netcat-traditional` | `openbsd-netcat` | `nmap-ncat`, `netcat` | `netcat-openbsd`, `netcat` |
| `telnet` | `inetutils-telnet`, `telnet` | `inetutils` | `telnet` | `telnet` |
| `ethtool` | `ethtool` | `ethtool` | `ethtool` | `ethtool` |
| `iproute` | `iproute2` | `iproute2` | `iproute` | `iproute2` |
| `iputils` | `iputils-ping` | `iputils` | `iputils` | `iputils` |
| `psmisc` | `psmisc` | `psmisc` | `psmisc` | `psmisc` |
| `strace` | `strace` | `strace` | `strace` | `strace` |
| `ltrace` | `ltrace` | `ltrace` | `ltrace` | `ltrace` |
| `ncdu` | `ncdu` | `ncdu` | `ncdu` | `ncdu` |
| `duf` | `duf` | `duf` | `duf` | `duf` |
| `smartmontools` | `smartmontools` | `smartmontools` | `smartmontools` | `smartmontools` |
| `nvme-cli` | `nvme-cli` | `nvme-cli` | `nvme-cli` | `nvme-cli` |
| `lm_sensors` | `lm-sensors` | `lm_sensors` | `lm_sensors` | `sensors` |
| `pciutils` | `pciutils` | `pciutils` | `pciutils` | `pciutils` |
| `usbutils` | `usbutils` | `usbutils` | `usbutils` | `usbutils` |
| `dmidecode` | `dmidecode` | `dmidecode` | `dmidecode` | `dmidecode` |
| `parted` | `parted` | `parted` | `parted` | `parted` |
| `lvm2` | `lvm2` | `lvm2` | `lvm2` | `lvm2` |
| `openssl` | `openssl` | `openssl` | `openssl` | `openssl` |
| `ca-certificates` | `ca-certificates` | `ca-certificates` | `ca-certificates` | `ca-certificates` |
| `chrony` | `chrony` | `chrony` | `chrony` | `chrony` |
| `logrotate` | `logrotate` | `logrotate` | `logrotate` | `logrotate` |
| `policycoreutils-python-utils` | `policycoreutils-python-utils` | — | `policycoreutils-python-utils` | `policycoreutils-python-utils` |
| `audit` | `auditd` | `audit` | `audit` | `audit` |
| `tuned` | `tuned` | `tuned` | `tuned` | `tuned` |
| `sos` | `sos`, `sosreport` | — | `sos` | `sos`, `sosreport` |


## Important differences and scope

- **No upgrade actions, even behind a flag.** No `apt update/upgrade`, `pacman -Sy/-Syu`,
  `dnf upgrade`, `zypper refresh/update`, package cache regeneration, or EPEL enablement.
  Simulations use existing package metadata. Installing *new* packages and their
  previously absent dependencies is permitted; changing installed packages is not.
- `netcat` means the **`nc` command**: `netcat-openbsd` / `openbsd-netcat` on the
  Debian/Arch/openSUSE families versus RHEL/Fedora `nmap-ncat` (with `netcat` as
  fallback). Ncat and OpenBSD Netcat have different flags and TLS features; these
  are **functional alternatives**, not command-line-identical software. The full
  `nmap` port scanner is **not** selected.
- `bind-utils` maps to Debian/Ubuntu `bind9-dnsutils` (or old `dnsutils`), Arch
  `bind`, and `bind-utils` on RPM families. `bind` on Arch includes more than the
  client utilities; no DNS daemon is enabled by the script.
- Debian/Ubuntu `mtr-tiny` is preferred for CLI-only server usage, with `mtr`
  fallback. Fedora, Arch, openSUSE use `mtr`.
- `lm_sensors` maps to Debian/Ubuntu `lm-sensors`, Arch/Fedora `lm_sensors`, and
  SUSE `sensors`.
- `iotop-c` is a *functional* fallback where the `iotop` package is missing. Its
  CLI may be different; it is not installed if a usable `iotop` is already there.
- `sos` uses `sos` on Debian 13+/Ubuntu 26.04+ and `sosreport` as a fallback for
  older Debian/Ubuntu. The Fedora/RHEL package is `sos`. On openSUSE, the
  `sos`/`sosreport` package is only attempted **if present in the existing repo**.
  SUSE `supportutils` (`supportconfig`) is **not** treated as an identical
  replacement because its commands and output format differ. Arch has no mapped
  official-repository package, so it is skipped.
- `policycoreutils-python-utils` exists on supported Debian/Ubuntu, Fedora/RHEL,
  and current openSUSE releases; Arch has **no official-repository equivalent**
  chosen here. No AUR installation is attempted.
- `fastfetch` is in current Debian 13+, Ubuntu 25.04+, Arch, Fedora and openSUSE;
  Ubuntu 24.04 may not provide it in default repositories, so the script skips it.
- Fedora and RHEL share RPM package names, **not repository availability**. For
  example, on some RHEL versions `btop`, `fastfetch`, `duf`, and other optional
  packages require an already configured EPEL repository. The installer will not
  add one automatically.
- This project does **not** install `nmap`, `nftables`, `fping`, `tshark`, `ipset`,
  or `conntrack-tools`. It also does not install `dnf-automatic` or other automatic
  system-update tools.

## Verification references

These package indexes and distributor/maintainer documents were checked for naming
and important exceptions (December 10, 2026):

- Debian package index: https://packages.debian.org/trixie/ ; Ubuntu index:
  https://packages.ubuntu.com/noble/ . Specific examples:
  https://packages.debian.org/trixie/mtr ,
  https://packages.debian.org/trixie/policycoreutils-python-utils ,
  https://packages.debian.org/trixie/tuned ,
  https://packages.ubuntu.com/noble/mtr-tiny .
- Official Arch package database: https://archlinux.org/packages/ ; examples:
  https://archlinux.org/packages/extra/x86_64/lm_sensors/ ,
  https://archlinux.org/packages/extra/x86_64/openbsd-netcat/ .
- Fedora package index: https://packages.fedoraproject.org/ ; examples:
  https://packages.fedoraproject.org/pkgs/nmap/nmap-ncat/ ,
  https://packages.fedoraproject.org/pkgs/lm_sensors/lm_sensors/ .
- SUSE hardware monitoring guidance (`sensors`):
  https://documentation.suse.com/smart/systemtuning-performance/html/cpu-check-temperature/index.html .
  SUSE support tools: https://en.opensuse.org/Supportutils .
- SoS upstream distribution naming:
  https://sos.readthedocs.io/en/main/ .
- Fastfetch upstream distro/version availability:
  https://github.com/fastfetch-cli/fastfetch#installation .

### Verification limitations

This is a researched mapping of **all 56 tools** across four package-manager
families, not a live package-index lookup on each distribution/release combination.
Runtime availability and dependency preflights are performed on the user's actual
machine. The only observed end-to-end installation log in this conversation was
on **Arch Linux**; results for Ubuntu, Debian, Fedora/RHEL, and openSUSE require
independent installation tests on those systems. The installer does not claim that
preflights are an atomic transaction guarantee (external changes may intervene).