# devcontainer

My terminal setup in a Linux container, for any Node project: Neovim (LazyVim), lazygit, Git, delta, bat, and SSH through the Mac's agent.

| File | What it is |
|---|---|
| `Dockerfile` | the Linux tools |
| `compose.yaml` | the mounts: my config and SSH |
| `project.compose.yaml` | the small file to copy into a project |

## Once per Mac

```sh
docker volume create dev-nvim   # Neovim plugins, shared by all projects
```

## In each project

```sh
cp ~/.dotfiles/devcontainer/project.compose.yaml compose.yaml   # then set the port
docker compose up -d --build
docker compose exec dev bash
```

In a work repo, also run this once, or commits get the private email:

```sh
git config include.path "~/.dotfiles/git/gitconfig.gitlab"
```

For another Node version, add this under `dev:` in the project's file (20, 22 or 24):

```yaml
    image: dev-node:24-trixie
    build:
      args:
        NODE_TAG: 24-trixie
```

## What is synced

| What | Mac to container | Container to Mac |
|---|---|---|
| Project files | yes | yes |
| `nvim`, `lazygit`, `bat`, `git` in this repo | yes | yes |
| `~/.ssh/config`, `known_hosts`, public keys | yes, after `docker compose restart` | no, read-only |
| Neovim plugins and language servers | no, they are Linux builds in `dev-nvim` | no |

- `nvim/lazy-lock.json` is shared too. After updating plugins on one side, run `:Lazy restore` on the other.
- **Programs in the container can change these config files, and the Mac runs them** (Neovim config, Git aliases). For a project I don't trust, don't use this setup.

## Add another tool

1. Add its name to `mise use -g` in the `Dockerfile`. Names: <https://mise.jdx.dev/registry.html>
2. Add its config folder to `volumes` in `compose.yaml`:
   ```yaml
      - ${HOME}/.dotfiles/<tool>:/home/node/.config/<tool>
   ```
3. Run `docker compose up -d --build` in the project.
