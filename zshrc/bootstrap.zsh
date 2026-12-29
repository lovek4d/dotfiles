# Machine bootstrap
__confirm() {
  local reply
  read "reply?$1 [y/N] "
  [[ "$reply" == [Yy]* ]]
}

__load_nvm() {
  export NVM_DIR="$HOME/.nvm"
  mkdir -p "$NVM_DIR"
  local nvm_sh
  nvm_sh=$(__first_file "${_BREW_PFX:+$_BREW_PFX/opt/nvm/nvm.sh}" "$NVM_DIR/nvm.sh") \
    && \. "$nvm_sh"
}

__ensure_node() {
  command -v npx >/dev/null 2>&1 && return 0

  __load_nvm
  if ! command -v nvm >/dev/null 2>&1; then
    echo "skipped node: nvm missing"
    return 1
  fi

  echo "=== node ==="
  nvm install --lts
  nvm use --lts
}

__agent_setup_core() {
  echo "=== claude settings ==="
  cinit || return 1
  __ensure_node || return 1
}

__agent_install_mattpocock_skills() {
  if command -v npx >/dev/null 2>&1; then
    npx skills add mattpocock/skills -g
  else
    echo "skipped: npx missing"
    echo "run later: npx skills add mattpocock/skills -g"
  fi
}

__agent_install_optional_extras() {
  echo "=== optional agent extras ==="

  if __confirm "Install Matt Pocock engineering skills for Claude/Codex?"; then
    __agent_install_mattpocock_skills
  fi
}

ainit() {
  __agent_setup_core || return 1
  __agent_install_optional_extras
}

zinit() {
  local pkgs=(git fzf tmux vim python3 pipx zsh-autosuggestions zsh-syntax-highlighting zoxide ripgrep bat jq sd entr mosh gh)

  if __is_macos; then
    # rsync: macOS ships openrsync, which silently ignores --filter merge
    # rules (tspull needs real GNU rsync for .gitignore-aware excludes)
    __ensure_xcode || return 1
    _zinit_macos "${pkgs[@]}" nvm colima docker docker-compose starship tailscale fd rsync
  elif __is_linux; then
    _zinit_linux "${pkgs[@]}" zsh curl xclip docker.io fd-find
  else
    echo "unsupported platform: $OSTYPE" && return 1
  fi

  __ensure_node

  echo "=== pipx packages ==="
  local pkg pipx_installed=$(pipx list --short 2>/dev/null | awk '{print $1}')
  for pkg in tldr; do
    if echo "$pipx_installed" | grep -qx "$pkg"; then
      echo "$pkg up to date"
    else
      echo "installing $pkg..."
      pipx install "$pkg"
    fi
  done

  echo "=== git ==="
  ginit

  echo "=== tmux ==="
  tminit

  echo "=== ssh ==="
  sinit

  echo "=== claude ==="
  if ! command -v claude >/dev/null 2>&1; then
    curl -fsSL https://claude.ai/install.sh | bash
  fi

  echo "=== done ==="
  echo "run 'ainit' for Claude settings and optional agent skills/plugins"
  echo "run 'tsinit' to start tailscale and join your tailnet"
  source ~/.zshrc
}

## xcode tools present and, for a full Xcode.app, its license accepted — brew
## refuses to install or manage services until it is
__ensure_xcode() {
  if ! xcode-select -p >/dev/null 2>&1; then
    echo "=== xcode command line tools ==="
    xcode-select --install
    echo "re-run zinit after xcode tools finish installing"
    return 1
  fi
  if [[ "$(xcode-select -p)" == *.app/* ]] && ! xcodebuild -license check &>/dev/null; then
    echo "=== accepting xcode license ==="
    sudo xcodebuild -license accept
  fi
}

## point docker at Homebrew's CLI plugins, so `docker compose` resolves
__docker_use_brew_plugins() {
  local config="$HOME/.docker/config.json" dir="$_BREW_PFX/lib/docker/cli-plugins" updated
  mkdir -p "${config:h}"
  [[ -s "$config" ]] || echo '{}' > "$config"
  updated=$(jq --arg dir "$dir" \
    '.cliPluginsExtraDirs = ((.cliPluginsExtraDirs // []) - [$dir] + [$dir])' "$config") || return 1
  print -r -- "$updated" > "$config"
}

## the installed formula behind a name, following aliases (python3 is
## python@3.x) through brew's opt links; fails if not installed
__brew_installed_formula() {
  local link="$_BREW_PFX/opt/$1"
  [[ -e "$link" ]] || return 1
  print -r -- "${link:A:h:t}"
}

_zinit_macos() {
  # brew asks before installing anything that pulls in dependencies
  local -x HOMEBREW_NO_ASK=1

  # homebrew
  if ! command -v brew >/dev/null 2>&1; then
    echo "=== installing homebrew ==="
    # NONINTERACTIVE skips the installer's RETURN prompt but also its sudo
    # password prompt, so cache sudo credentials first
    sudo -v || return 1
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    eval "$(/opt/homebrew/bin/brew shellenv)"
  fi
  _BREW_PFX=$(brew --prefix)

  echo "=== brew packages ==="
  local pkg formula missing=() outdated=() outdated_list
  outdated_list=$(brew outdated --formula -1 2>/dev/null)
  for pkg in "$@"; do
    if formula=$(__brew_installed_formula "$pkg"); then
      if echo "$outdated_list" | grep -qxF "$formula"; then
        outdated+=("$pkg")
      else
        echo "$pkg up to date"
      fi
    else
      missing+=("$pkg")
    fi
  done
  local i=1 total=$(( ${#missing[@]} + ${#outdated[@]} ))
  for pkg in "${missing[@]}"; do
    echo "installing $pkg ($i/$total)..."
    brew install "$pkg"
    ((i++))
  done
  for pkg in "${outdated[@]}"; do
    echo "upgrading $pkg ($i/$total)..."
    brew upgrade "$pkg"
    ((i++))
  done
  # mosh-server takes UDP 60000-61000; the app firewall blocks it unless allowed.
  # Keyed on the resolved Cellar path, so re-run after a mosh upgrade.
  local fw=/usr/libexec/ApplicationFirewall/socketfilterfw mosh_server
  if [[ "$($fw --getglobalstate 2>/dev/null)" == *enabled* ]] \
    && mosh_server=$(__first_file "$_BREW_PFX/bin/mosh-server"); then
    echo "=== firewall: allowing mosh-server ==="
    sudo "$fw" --add "${mosh_server:A}" >/dev/null
    sudo "$fw" --unblockapp "${mosh_server:A}" >/dev/null
  fi
  # A mosh client runs a bare `mosh-server` over non-interactive ssh, which only
  # reads .zshenv and gets sshd's /usr/bin:/bin PATH — put Homebrew on it there.
  local zshenv_line="path=($_BREW_PFX/bin \$path)"
  if ! grep -qxF "$zshenv_line" ~/.zshenv 2>/dev/null; then
    echo "=== ~/.zshenv: adding Homebrew to PATH for ssh/mosh ==="
    echo "$zshenv_line" >> ~/.zshenv
  fi

  __docker_use_brew_plugins && echo "docker uses Homebrew's CLI plugins"

  brew services start colima &>/dev/null && echo "colima registered as startup service" || echo "colima service registration failed"

  echo "=== brew casks ==="
  local cask
  for cask in google-chrome visual-studio-code iterm2 raycast scroll-reverser mac-mouse-fix macparakeet; do
    if brew list --cask "$cask" &>/dev/null; then
      echo "$cask up to date"
    else
      echo "installing $cask..."
      brew install --cask "$cask"
    fi
  done
}

_zinit_linux() {
  echo "=== apt packages ==="
  sudo apt update
  local pkg
  for pkg in "$@"; do
    sudo apt install -y "$pkg" 2>/dev/null || echo "skipped: $pkg (not available in apt)"
  done

  # add user to docker group (takes effect on next login)
  if getent group docker >/dev/null 2>&1 && ! groups | grep -qw docker; then
    echo "=== adding $USER to docker group ==="
    sudo usermod -aG docker "$USER"
    echo "docker group added (re-login to take effect)"
  fi

  # mosh-server takes UDP 60000-61000; only reachable over the tailnet
  if command -v ufw >/dev/null 2>&1 && sudo ufw status | grep -q '^Status: active'; then
    echo "=== ufw: allowing mosh on tailscale0 ==="
    sudo ufw allow in on tailscale0 to any port 60000:61000 proto udp
  fi

  # nvm via install script
  export NVM_DIR="$HOME/.nvm"
  mkdir -p "$NVM_DIR"
  if [[ ! -s "$NVM_DIR/nvm.sh" ]]; then
    echo "=== installing nvm ==="
    curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
  fi

  # starship prompt
  if ! command -v starship >/dev/null 2>&1; then
    echo "=== installing starship ==="
    curl -sS https://starship.rs/install.sh | sh -s -- -y
  fi

  # tailscale
  if ! command -v tailscale >/dev/null 2>&1; then
    echo "=== installing tailscale ==="
    curl -fsSL https://tailscale.com/install.sh | sh
  fi

  # set zsh as default shell
  if [[ "$SHELL" != */zsh ]]; then
    echo "=== setting zsh as default shell ==="
    chsh -s "$(which zsh)"
  fi
}
