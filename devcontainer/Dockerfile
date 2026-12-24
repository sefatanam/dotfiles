ARG NODE_TAG=22-trixie
FROM mcr.microsoft.com/devcontainers/javascript-node:${NODE_TAG}

# mise installs the command-line tools. Same main versions as on the Mac.
COPY --from=jdxcode/mise:2026.10.4 /usr/local/bin/mise /usr/local/bin/mise
ENV MISE_DATA_DIR=/mise MISE_CONFIG_DIR=/mise MISE_CACHE_DIR=/mise/cache
ENV PATH=/mise/shims:$PATH
RUN mise use -g neovim@0.13.0 lazygit@0.68.0 delta@0.25.0 \
      git-lfs tree-sitter ripgrep fd fzf bat go \
 && chown -R node:node /mise \
 && echo 'export PATH=/mise/shims:$PATH' > /etc/profile.d/mise.sh  # for login shells

# Create the folders as "node", so it can write to them.
USER node
RUN mkdir -p ~/.config ~/.local/share/nvim ~/.dotfiles && mkdir -m 700 ~/.ssh \
 && ln -s ~/.dotfiles/git/gitignore ~/.gitignore_global
