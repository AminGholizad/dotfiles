## --- Paths and Environment ---
export PATH=$HOME/bin:$HOME/.local/bin:/usr/local/bin:$PATH
export EDITOR=nvim

export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"

# Android-specific logic isn't needed for these, but good to keep for Linux
if [[ "$OSTYPE" != "linux-android"* ]]; then
    export XDG_RUNTIME_DIR=/run/user/$(id -u)
    export DBUS_SESSION_BUS_ADDRESS=unix:path=$XDG_RUNTIME_DIR/bus
    export DOCKER_HOST=unix://$XDG_RUNTIME_DIR/podman/podman.sock
fi

## --- Homebrew Auto-Install (Linux Only) ---
if [[ "$OSTYPE" == "linux-gnu"* ]]; then
    # Check if brew is installed, if not, install it
    if ! command -v brew >/dev/null && [ ! -d "/home/linuxbrew/.linuxbrew" ]; then
        echo "Homebrew not found. Installing..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    fi

    # Initialize Brew environment
    if [ -d "/home/linuxbrew/.linuxbrew" ]; then
        eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv zsh)"
    elif [ -d "$HOME/.linuxbrew" ]; then
        eval "$($HOME/.linuxbrew/bin/brew shellenv zsh)"
    fi
fi

## --- Universal Installer Function ---
# logic: if Android -> use pkg | if Linux -> use brew
install_tool() {
    local tool_exe=$1
    local pkg_name=$2
    if ! command -v "$tool_exe" >/dev/null; then
        echo "$tool_exe not found. Installing $pkg_name..."
        if [[ "$OSTYPE" == "linux-android"* ]]; then
            pkg install "$pkg_name" -y
        else
            brew install "$pkg_name"
        fi
    fi
}

## --- Zinit Setup ---
ZINIT_HOME="$XDG_DATA_HOME/zinit/zinit.git"
if [ ! -d "$ZINIT_HOME" ]; then
   mkdir -p "$(dirname $ZINIT_HOME)"
   git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
fi
source "${ZINIT_HOME}/zinit.zsh"

zinit light zsh-users/zsh-syntax-highlighting
zinit light marlonrichert/zsh-autocomplete
zinit light zsh-users/zsh-completions
zinit light zsh-users/zsh-autosuggestions
zinit light Aloxaf/fzf-tab
zinit snippet OMZP::git
zinit snippet OMZP::podman
zinit snippet OMZP::command-not-found
zinit snippet OMZP::sudo
zinit snippet OMZP::brew
zinit snippet OMZP::rsync
zinit snippet OMZP::aliases
zinit snippet OMZP::systemd

autoload -Uz compinit && compinit
zinit cdreplay -q

## edit command via neovim
autoload -U edit-command-line
zle -N edit-command-line
bindkey '^X^E' edit-command-line

## --- Tool Initialization & Auto-Install ---
install_tool "oh-my-posh" "oh-my-posh"
eval "$(oh-my-posh init zsh --config "$CONFIG_DIR/ohmyposh/amin_catppuccin.toml")"
install_tool "fzf" "fzf"
eval "$(fzf --zsh)"

install_tool "zoxide" "zoxide"
eval "$(zoxide init --cmd cd zsh)"

install_tool "eza" "eza"

install_tool "yazi" "yazi"

## --- History & Styling ---
HISTSIZE=5000
HISTFILE=~/.zsh_history
SAVEHIST=$HISTSIZE
setopt appendhistory
setopt sharehistory
setopt hist_ignore_space
setopt hist_ignore_all_dups
setopt hist_save_no_dups
setopt hist_ignore_dups
setopt hist_find_no_dups

zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
zstyle ':fzf-tab:complete:(cd|__zoxide_z):*' fzf-preview 'eza --color=always --long --git --no-filesize --icons=always --no-time --no-user --no-permissions $realpath'

## --- Aliases ---
alias ls='ls --color'
alias l='ls -lah'
alias els="eza --color=always --long --git --no-filesize --icons=always --no-time --no-user --no-permissions"
alias md='mkdir -p'
alias dotfiles="cd $XDG_DATA_HOME/dotfiles"
alias q='exit'
alias t='tmux'
alias cls='clear'
alias clc='clear'

if [ -f "$CONFIG_DIR/zsh/aliases" ]; then
  source "$CONFIG_DIR/zsh/aliases"
fi

## --- Functions ---
function y() {
    local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
    command yazi "$@" --cwd-file="$tmp"
    IFS= read -r -d '' cwd < "$tmp"
    [ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd"
    rm -f -- "$tmp"
}
unzip_to_folder() {
    unzip "$1" -d "${1%.zip}"
}

extract() {
  local delete_after=false
  local auto_dir=false
  local custom_dir=""
  local files=()

  # Parse flags, supporting combined/clustered short options (e.g., -odn foo)
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -*)
        # Strip the leading dash and look at the character group
        local flags="${1#-}"
        shift

        # Loop through each character in the flag group (e.g., "odn" -> 'o', 'd', 'n')
       while [[ -n "$flags" ]]; do
          local char="${flags%"${flags#?}"}" 
          flags="${flags#?}" 
          case "$char" in
            d) delete_after=true ;;
            o) auto_dir=true ;;
            n)
              # If 'n' is the last character in the cluster (e.g., -odn foo),
              # grab the next argument. If it's embedded with an argument (e.g., -nfoo),
              # grab the remainder of the string.
              if (( i + 1 < ${#flags} )); then
                custom_dir="${flags:i+1}"
                break # Consume the rest of the string as the directory
              else
                custom_dir="$1"
                shift
              fi
              ;;
            *)
              echo "Error: Unknown option '-$char'" >&2
              return 1
              ;;
          esac
        done
        ;;
      *)
        files+=("$1")
        shift
        ;;
    esac
  done

  if [[ ${#files[@]} -eq 0 ]]; then
    echo "Error: No archive files specified." >&2
    return 1
  fi

  for file in "${files[@]}"; do
    if [[ ! -f "$file" ]]; then
      echo "Error: File '$file' not found." >&2
      continue
    fi

    local archive_name="${file%.tar*}"
    archive_name="${archive_name%.tgz}"
    archive_name="$(basename "$archive_name")"

    local target_dir="."

    if [[ -n "$custom_dir" && "$auto_dir" == true ]]; then
      target_dir="$custom_dir/$archive_name"
    elif [[ -n "$custom_dir" ]]; then
      target_dir="$custom_dir"
    elif [[ "$auto_dir" == true ]]; then
      target_dir="$archive_name"
    fi

    mkdir -p "$target_dir"

    echo "Extracting $file -> $target_dir..."
    if pv "$file" | tar -x -f - -C "$target_dir"; then
      if [[ "$delete_after" == true ]]; then
        echo "Deleting $file..."
        rm -f -- "$file"
      fi
    else
      echo "Error: Extraction failed for $file. Archive was kept." >&2
    fi
  done
}
