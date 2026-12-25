eval "$(/opt/homebrew/bin/brew shellenv)"

# zsh already sources ~/.zshrc on its own right after .zprofile for every
# login+interactive shell — sourcing it here too made it run twice on every
# new terminal/tmux pane (double PATH prepends, plugins sourced twice, etc).

case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac

# Added by Kiri: its docker and kiri commands (kiri setup --uninstall removes this)
case ":$PATH:" in *":$HOME/.kiri/bin:"*) ;; *) export PATH="$PATH:$HOME/.kiri/bin" ;; esac
