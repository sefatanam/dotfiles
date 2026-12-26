#!/bin/bash
# Everything this repo puts in $HOME. Loaded by setup.sh, which defines
# symlink, info, success and warn; running this file by itself does nothing.
#
# To add a tool: add a line to all_links, then run ./setup.sh and
# ./setup-validate.sh.

# symlink <path in this repo> <where it goes>
all_links() {
    # Whole folders: ~/.config/<app> is this repo's folder of the same name.
    symlink aerospace   ~/.config/aerospace
    symlink alacritty   ~/.config/alacritty
    symlink bat         ~/.config/bat
    symlink ghostty     ~/.config/ghostty
    symlink lazygit     ~/.config/lazygit
    symlink nvim        ~/.config/nvim
    symlink rex         ~/.config/rex
    symlink sketchybar  ~/.config/sketchybar
    symlink tuicr       ~/.config/tuicr
    symlink workmux     ~/.config/workmux

    # On macOS lazygit reads this path, not ~/.config/lazygit.
    symlink lazygit/config.yml ~/Library/"Application Support"/lazygit/config.yml

    symlink git/gitconfig        ~/.gitconfig
    symlink git/gitignore        ~/.gitignore_global
    symlink tmux/.tmux.conf      ~/.tmux.conf
    symlink tuicr/.tuicrignore   ~/.tuicrignore
    symlink wezterm/.wezterm.lua ~/.wezterm.lua

    # ~/.local is shared with other tools, so link only what this repo owns.
    symlink zsh/.zshrc                  ~/.zshrc
    symlink zsh/.zprofile               ~/.zprofile
    symlink zsh/private                 ~/private
    symlink zsh/.local/bin/transparency ~/.local/bin/transparency
    symlink zsh/.local/share/zsh        ~/.local/share/zsh

    # ~/.claude is mostly Claude Code's own state, so link only this file.
    symlink claude/statusline.cjs ~/.claude/statusline.cjs

    # omp reads its model list from this fixed path, not from ~/.config.
    symlink providers/models.yml ~/.omp/agent/models.yml
}

# Runs after all the links are made.
post_install() {
    if [ "$DRY_RUN" -eq 1 ]; then
        info "[dry-run] Would rebuild bat's theme cache, merge Claude settings and seed omp's config."
        return
    fi

    # delta reads its syntax themes from bat's compiled cache, so the themes in
    # bat/themes only take effect once the cache is rebuilt.
    if command -v bat >/dev/null 2>&1; then
        bat cache --build >/dev/null
        success "bat: theme cache rebuilt"
    else
        warn "bat not installed (skipping syntax theme cache)"
    fi

    # Claude Code and its plugins write to ~/.claude/settings.json, so it can't
    # be a symlink: merge in just the keys from claude/settings.json.
    if command -v node >/dev/null 2>&1; then
        node "$DOTFILES_ROOT/claude/apply-settings.cjs" || warn "claude: settings.json not updated"
    else
        warn "claude: node not found, status line not enabled (re-run setup.sh once it is)"
    fi

    # Gives a fresh machine omp's settings, never overwriting existing ones.
    # After changing settings, copy them back by hand:
    #   cp ~/.omp/agent/config.yml omp/config.yml
    if [ -e ~/.omp/agent/config.yml ]; then
        info "omp: ~/.omp/agent/config.yml already exists (not overwritten)"
    else
        mkdir -p ~/.omp/agent
        cp "$DOTFILES_ROOT/omp/config.yml" ~/.omp/agent/config.yml
        success "omp: config.yml copied"
    fi
}
