#!/bin/zsh
export LANG=en_US.UTF-8

ZSH_CONFIG_DIR="$HOME/.local/share/zsh"

_source_if_exists() {
    [[ -f "$1" ]] && source "$1"
}

_source_if_exists "$ZSH_CONFIG_DIR/exports.zsh"
_source_if_exists "$ZSH_CONFIG_DIR/aliases.zsh"
_source_if_exists "$ZSH_CONFIG_DIR/local.zsh"
_source_if_exists "$ZSH_CONFIG_DIR/functions.zsh"
_source_if_exists "$ZSH_CONFIG_DIR/completions.zsh"

[[ -f "$HOME/.dotfiles/zsh/private" ]] && source "$HOME/.dotfiles/zsh/private"

# Added by OrbStack: command-line tools and integration
source ~/.orbstack/shell/init.zsh 2>/dev/null || :
source /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
source /opt/homebrew/opt/zinit/zinit.zsh

# deja setup start
if [[ -r "$HOME/.local/share/deja/init.zsh" ]]; then
  source "$HOME/.local/share/deja/init.zsh"
else
  eval "$(deja init zsh)"
fi

zinit ice wait"0" lucid depth=1 pick"deja.plugin.zsh"
zinit light Giammarco-Ferranti/deja
#deja setup end

eval "$(starship init zsh)"

export PATH=$PATH:/Users/anam/.spicetify

case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac

# Rex doesn't set REX_SESSION, which workmux needs; derive it from the current block.
if [[ -n "$REX_BLOCK" && -z "$REX_SESSION" ]]; then
  export REX_SESSION=$(rex block inspect "$REX_BLOCK" 2>/dev/null | awk '/^session:/{print $2}')
fi
export PATH=/opt/homebrew/opt/rustup/bin:$PATH

# Volta (Node toolchain manager): shims for node/npm/npx/yarn/pnpm
export VOLTA_HOME="$HOME/.volta"
case ":$PATH:" in *":$VOLTA_HOME/bin:"*) ;; *) export PATH="$VOLTA_HOME/bin:$PATH" ;; esac

# one-ticket local Mac patches: relink around git commands (~/.one-ticket-local/README.md)
[ -f "$HOME/.one-ticket-local/git-wrapper.zsh" ] && source "$HOME/.one-ticket-local/git-wrapper.zsh"

# Added by Kiri: its docker and kiri commands (kiri setup --uninstall removes this)
case ":$PATH:" in *":$HOME/.kiri/bin:"*) ;; *) export PATH="$PATH:$HOME/.kiri/bin" ;; esac
