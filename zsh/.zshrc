# ~/.zshrc: interactive zsh only.
# Environment variables and PATH live in ~/.profile (loaded from ~/.zshenv).

# GVIO: p10k instant prompt disabled to get the transient prompt.
# if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
#   source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
# fi

typeset -U path fpath # never keep duplicate entries

ZSH_CACHE_DIR_GVIO="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
mkdir -p "$ZSH_CACHE_DIR_GVIO/completions"

# ---------------------------------------------------------------------------
# mise: activate first so every tool used below is on PATH
# ---------------------------------------------------------------------------
eval "$(mise activate zsh)"

# ---------------------------------------------------------------------------
# Completions
# Generated completion scripts are cached and only regenerated when the tool
# binary changes (path or mtime), instead of spawning every tool on each startup.
# ---------------------------------------------------------------------------
zmodload -F zsh/stat b:zstat

# _cache_completion <output-file> <binary> <command...>
_cache_completion() {
  local out=$1 bin=${commands[$2]}
  shift 2
  [[ -n $bin ]] || return 0
  bin=${bin:A} # resolve symlinks (mise/cargo paths) to the real binary
  local stamp="$bin $(zstat +mtime -- $bin)"
  [[ -s $out && -r $out.stamp && "$(<$out.stamp)" == "$stamp" ]] && return 0
  "$@" >| $out 2>/dev/null && print -r -- $stamp >| $out.stamp
}

_zcomp=$ZSH_CACHE_DIR_GVIO/completions
_cache_completion $_zcomp/_rg      rg      rg --generate complete-zsh
_cache_completion $_zcomp/_uv      uv      uv generate-shell-completion zsh
_cache_completion $_zcomp/_uvx     uvx     uvx --generate-shell-completion zsh
_cache_completion $_zcomp/_kubectl kubectl kubectl completion zsh
# jj's dynamic completion must be sourced (not autoloaded), so it lives outside fpath
_cache_completion $ZSH_CACHE_DIR_GVIO/jj-completion.zsh jj env COMPLETE=zsh jj

fpath=($_zcomp ~/.zsh/completions ~/.local/share/zsh/site-functions $fpath)

# LS_COLORS in tokyonight night (used by eza, fd, completion menus). Set before
# oh-my-zsh, which only falls back to dircolors when LS_COLORS is empty.
(( $+commands[vivid] )) && export LS_COLORS="$(vivid generate tokyonight-night)"

# ---------------------------------------------------------------------------
# oh-my-zsh (runs compinit; dump kept in ~/.cache/zsh)
# ---------------------------------------------------------------------------
export ZSH="$HOME/.oh-my-zsh"
export ZSH_COMPDUMP="$ZSH_CACHE_DIR_GVIO/zcompdump-${HOST}-${ZSH_VERSION}"
ZSH_THEME="powerlevel10k/powerlevel10k"
plugins=(git zsh-autosuggestions zsh-syntax-highlighting web-search)
source $ZSH/oh-my-zsh.sh

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ -f ~/.p10k.zsh ]] && source ~/.p10k.zsh

# Completion tweaks (after oh-my-zsh so they win)
setopt prompt_subst
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
autoload -U bashcompinit && bashcompinit
[[ -r $ZSH_CACHE_DIR_GVIO/jj-completion.zsh ]] && source $ZSH_CACHE_DIR_GVIO/jj-completion.zsh

# ---------------------------------------------------------------------------
# fzf (key bindings + ** completion)
# ---------------------------------------------------------------------------
source <(fzf --zsh)

# -- Use fd instead of find --
export FZF_DEFAULT_COMMAND="fd --hidden --strip-cwd-prefix --exclude .git"
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_ALT_C_COMMAND="fd --type=d --hidden --strip-cwd-prefix --exclude .git"

# --- fzf theme: tokyonight night (colours from folke/tokyonight.nvim extras/fzf) ---
export FZF_DEFAULT_OPTS="--highlight-line \
  --color=bg+:#283457,bg:#16161e,border:#27a1b9,fg:#c0caf5,gutter:#16161e \
  --color=header:#ff9e64,hl+:#2ac3de,hl:#2ac3de,info:#545c7e,marker:#ff007c \
  --color=pointer:#ff007c,prompt:#2ac3de,query:#c0caf5:regular,scrollbar:#27a1b9 \
  --color=separator:#ff9e64,spinner:#ff007c"

# Use fd for listing path candidates.
# - The first argument to the function ($1) is the base path to start traversal
_fzf_compgen_path() {
  fd --hidden --exclude .git . "$1"
}

# Use fd to generate the list for directory completion
_fzf_compgen_dir() {
  fd --type=d --hidden --exclude .git . "$1"
}

# fzf previews with eza (dirs) and bat (files)
show_file_or_dir_preview="if [ -d {} ]; then eza --tree --color=always {} | head -200; else bat -n --color=always --line-range :500 {}; fi"

export FZF_CTRL_T_OPTS="--preview '$show_file_or_dir_preview'"
export FZF_ALT_C_OPTS="--preview 'eza --tree --color=always {} | head -200'"

# Advanced customization of fzf options via _fzf_comprun function
# - The first argument to the function is the name of the command.
# - You should make sure to pass the rest of the arguments to fzf.
_fzf_comprun() {
  local command=$1
  shift

  case "$command" in
    cd)           fzf --preview 'eza --tree --color=always {} | head -200' "$@" ;;
    export|unset) fzf --preview "eval 'echo ${}'"         "$@" ;;
    ssh)          fzf --preview 'dig {}'                   "$@" ;;
    *)            fzf --preview "$show_file_or_dir_preview" "$@" ;;
  esac
}

# fzf-git (Ctrl-G Ctrl-<key> bindings)
bindkey -r '^G'
[[ -f ~/code/ext/fzf-git.sh/fzf-git.sh ]] && source ~/code/ext/fzf-git.sh/fzf-git.sh

# ---------------------------------------------------------------------------
# Tools
# ---------------------------------------------------------------------------
# --- eza (better ls) ---
alias ls="eza --color=always --git --icons=always --no-time --no-user --no-permissions"

# --- zoxide (replaces cd) ---
eval "$(zoxide init --cmd cd zsh)"

# ---------------------------------------------------------------------------
# Shell behaviour
# ---------------------------------------------------------------------------
# Command buffer editor
autoload -Uz edit-command-line
zle -N edit-command-line
bindkey '^X^e' edit-command-line

# change pwd hook
chpwd() {
  if [[ -d .venv ]]; then
    source .venv/bin/activate
  elif [[ -d venv ]]; then
    source .venv/bin/activate
  elif [[ -n "$VIRTUAL_ENV" ]]; then
    deactivate
  fi
}

# Activating zmv
autoload zmv

# Zsh vim keybinding
# bindkey -v

# Custom widgets
## Clear screen but keep current command
clear-keep-buffer() {
  zle clear-screen
}
zle -N clear-keep-buffer
bindkey '^Xl' clear-keep-buffer

## Copy command
copy-command() {
  echo -n $BUFFER | wl-copy
  zle -M "Copied to clipboard"
}
zle -N copy-command
bindkey '^Xc' copy-command

## command line hotkeys
bindkey -s '^Xgc' 'git commit -m ""\C-b'
bindkey -s '^Xgca' 'git commit -am ""\C-b'

# ---------------------------------------------------------------------------
# Aliases
# ---------------------------------------------------------------------------
## Suffix aliases
alias -s yaml="bat -l yaml"
alias -s md="bat"
alias -s mov="open"
alias -s png="open"
alias -s mp4="open"
alias -s go="$EDITOR"
alias -s py="$EDITOR"
alias -s rs="$EDITOR"

## Global aliases
alias -g NE='2>/dev/null'       # Forward stderr to /dev/null
alias -g DN='> /dev/null'       # Forward stdout to /dev/null
alias -g NUL='> /dev/null 2>&1' # Forward both stdout and stderr to /dev/null
alias -g JQ='| jq'              # Piping output to jq
alias -g L='| less'

## Git
# Auto-scaffold brand-new repositories initialized under ~/code/mine/* using countersign.
git() {
  command git "$@"
  local rc=$?
  if (( rc == 0 )) && [[ "${1:-}" == "init" ]]; then
    local arg target="" skip_next=0
    for arg in "${@:2}"; do
      if (( skip_next )); then skip_next=0; continue; fi
      case "$arg" in
        --bare|-h|--help) return $rc ;;
        -b|--initial-branch|--template|--separate-git-dir|--object-format|--ref-format|-c)
          skip_next=1 ;;
        -*) ;;
        *) [[ -z "$target" ]] && target="$arg" ;;
      esac
    done
    target="${${target:-.}:A}"
    if [[ "$target/" == "$HOME/code/mine/"?* && "$target" != "$HOME/code/mine/countersign" && -d "$target/.git" && -d "$HOME/code/mine/countersign/.git" ]]; then
      command git -C "$HOME/code/mine/countersign" archive HEAD | tar -x -C "$target" --skip-old-files
      [[ -x "$target/scripts/install-hooks.sh" ]] && (cd "$target" && ./scripts/install-hooks.sh)
    fi
  fi
  return $rc
}

alias gp="git pull"
alias gP="git push"
alias gst="git status"
alias gdiff="git diff"
alias gs="git switch"
alias gwa="git worktree add"
alias gwr="git worktree remove"
alias gadd="git add"

## Dotfiles tasks from anywhere: dot link | update | doctor | adopt <pkg> <path> | ...
alias dot="just --justfile ~/.dotfiles/justfile --working-directory ~/.dotfiles"

## Obsidian vault: commit + pull --rebase + push (main-only), see ~/obsidian_vault/How This Vault Works.md
alias vsync="$HOME/code/mine/agent-skills/skills/second-brain-notes/scripts/sync.sh"

## Dirs
alias ..="cd .."
alias ...="cd ../.."
alias ....="cd ../../.."
alias .....="cd ../../../.."
alias ......="cd ../../../../.."

## K8S
alias k="kubectl"
alias ka="kubectl apply -f"
alias kg="kubectl get"
alias kd="kubectl describe"
alias kdel="kubectl delete"
alias kl="kubectl logs -f"  # follow logs
alias klo="kubectl logs"    # logs once (no follow)
alias kgpo="kubectl get pod"
alias kgd="kubectl get deployments"
alias ke="kubectl exec -it"
alias kcns='kubectl config set-context --current --namespace'
