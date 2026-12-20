#!/usr/bin/env bash
# shellcheck shell=bash
#
# Operating-system and package-manager helpers.
#
# The installer is written for Arch, Debian, Fedora and Omarchy. Only the
# current machine is exercised during development; the other branches are
# deliberately small and guarded.

OS_ID=unknown
OS_LIKE=""
OS_FAMILY=unknown
IS_OMARCHY=0
IS_TERMUX=0
IS_PROOT=0
IS_BRAZO_NATIVE=0

# Brazo Native is the native Android app runtime: no proot, but the guest is a
# phone app with no systemd, no user namespaces and no root. `/etc/brazo` is
# owned by the platform image and BRAZO_ROOT is set by the app.
if [[ -n ${BRAZO_ROOT:-} && -r /etc/brazo/brazo-env.sh ]]; then
  IS_BRAZO_NATIVE=1
fi

if [[ -n ${TERMUX_VERSION:-} ]] || { [[ -n ${PREFIX:-} ]] && [[ -x ${PREFIX:-}/bin/pkg ]]; }; then
  IS_TERMUX=1
fi

if [[ -n ${PD_CONTAINER:-} || -n ${PROOT_TMP_DIR:-} ]]; then
  IS_PROOT=1
fi
case "$(uname -r 2>/dev/null)" in
  *PRoot*|*proot*) IS_PROOT=1 ;;
esac

if [[ -r /etc/os-release ]]; then
  # shellcheck disable=SC1091
  . /etc/os-release
  OS_ID=${ID:-unknown}
  OS_LIKE=${ID_LIKE:-}
fi

case " ${OS_ID} ${OS_LIKE} " in
  *" arch "*|*" cachyos "*) OS_FAMILY=arch ;;
  *" debian "*|*" ubuntu "*) OS_FAMILY=debian ;;
  *" fedora "*|*" rhel "*) OS_FAMILY=fedora ;;
esac

# A bare Termux shell has no distro. Do not misclassify a proot guest that
# inherited TERMUX_VERSION as Termux; the guest usually sets PD_CONTAINER.
if (( IS_TERMUX && ! IS_PROOT )) && [[ $OS_FAMILY == unknown ]]; then
  OS_FAMILY=termux
fi

if [[ -d /usr/share/omarchy || -n ${OMARCHY_PATH:-} ]]; then
  IS_OMARCHY=1
fi

os_summary() {
  printf 'os=%s family=%s omarchy=%s termux=%s proot=%s brazo_native=%s\n' \
    "$OS_ID" "$OS_FAMILY" "$IS_OMARCHY" "$IS_TERMUX" "$IS_PROOT" "$IS_BRAZO_NATIVE"
}

pkg_present() {
  local pkg
  for pkg in "$@"; do
    case $OS_FAMILY in
      arch) pacman -Qi -- "$pkg" >/dev/null 2>&1 || return 1 ;;
      debian) dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q 'install ok installed' || return 1 ;;
      fedora) rpm -q -- "$pkg" >/dev/null 2>&1 || return 1 ;;
      *) return 1 ;;
    esac
  done
}

pkg_install() {
  local -a pkgs=("$@")
  (( ${#pkgs[@]} )) || return 0

  case $OS_FAMILY in
    arch)
      if (( IS_OMARCHY )) && have omarchy; then
        run omarchy pkg add "${pkgs[@]}"
      else
        run_root pacman -S --needed --noconfirm -- "${pkgs[@]}"
      fi
      ;;
    debian)
      run_root apt-get update
      run_root apt-get install -y -- "${pkgs[@]}"
      ;;
    fedora)
      run_root dnf install -y -- "${pkgs[@]}"
      ;;
    termux)
      run pkg install -y -- "${pkgs[@]}"
      ;;
    *)
      error "Unsupported package manager for: ${pkgs[*]}"
      return 1
      ;;
  esac
}

pkg_install_aur() {
  local -a pkgs=("$@")
  (( ${#pkgs[@]} )) || return 0

  if (( IS_OMARCHY )) && have omarchy; then
    run omarchy pkg aur add "${pkgs[@]}"
    return
  fi

  if have yay; then
    run yay -S --needed --noconfirm -- "${pkgs[@]}"
  elif have paru; then
    run paru -S --needed --noconfirm -- "${pkgs[@]}"
  else
    error "No AUR helper found for: ${pkgs[*]}"
    return 1
  fi
}

pkg_update() {
  case $OS_FAMILY in
    arch)
      if (( IS_OMARCHY )) && have omarchy; then
        run omarchy update
      else
        run_root pacman -Syu
      fi
      ;;
    debian)
      run_root apt-get update
      run_root apt-get upgrade
      ;;
    fedora)
      run_root dnf upgrade --refresh
      ;;
    termux)
      run pkg upgrade -y
      ;;
    *)
      error "Unsupported update for OS family: $OS_FAMILY"
      return 1
      ;;
  esac
}

pkg_name_for_command() {
  # Best-effort mapping used only for display. Modules normally declare their
  # own package names explicitly.
  case $1 in
    fd) printf 'fd-find\n' ;;
    bat) printf 'bat\n' ;;
    *) printf '%s\n' "$1" ;;
  esac
}

module_package_names() {
  case $OS_FAMILY in
    arch) printf '%s\n' "${MODULE_PACKAGES_ARCH[@]:-}" ;;
    debian) printf '%s\n' "${MODULE_PACKAGES_DEBIAN[@]:-}" ;;
    fedora) printf '%s\n' "${MODULE_PACKAGES_FEDORA[@]:-}" ;;
  esac
}
