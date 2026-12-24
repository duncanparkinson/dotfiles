# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

if [ -x /opt/homebrew/bin/brew ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /usr/local/bin/brew ]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi
export PATH="/usr/local/heroku/bin:/Users/duncan/.bin:$PATH:/Users/duncan/bin/FDK/Tools/osx:/Users/duncan/.yadr/bin:/Users/duncan/.yadr/bin/yadr"

if [ -n "$TMUX" ]; then
  tmux_env=$(tmux show-environment COLORFGBG 2>/dev/null)
  if echo "$tmux_env" | grep -q "^COLORFGBG="; then
    export "${tmux_env}"
  fi
fi

if [[ -z "$THEME" && -f ~/.cache/current-theme ]]; then
  export THEME=$(<~/.cache/current-theme)
fi

# _ANTIGEN_CACHE_ENABLED=true
# P9K_MODE='awesome-patched'
# P9K_COLOR_SCHEME='dark'
# P9K_LEFT_PROMPT_ELEMENTS=(context dir)
# P9K_RIGHT_PROMPT_ELEMENTS=(status time)
# P9K_DIR_HOME_ICON=''
# P9K_DIR_HOME_SUBFOLDER_ICON=''
# P9K_DIR_DEFAULT_ICON=''
# P9K_TIME_ICON=''
# P9K_RBENV_BACKGROUND="black"
# P9K_RBENV_FOREGROUND="249"
# P9K_RBENV_VISUAL_IDENTIFIER_COLOR="red"
# P9K_VCS_SHOW_CHANGESET=true
# P9K_VCS_CHANGESET_HASH_LENGTH=6
# P9K_VCS_GIT_HOOKS=(vcs-detect-changes git-untracked git-aheadbehind git-stash git-remotebranch git-tagname)

source ~/.dotfiles/antigen.zsh
# Load the oh-my-zsh's library.
antigen use oh-my-zsh

# Bundles from the default repo (robbyrussell's oh-my-zsh).
# antigen bundle git
# antigen bundle heroku
# antigen bundle pip
# antigen bundle lein
# antigen bundle command-not-found
# antigen bundle tmuxinator
# antigen bundle rbenv
antigen bundle git-extras

# Load the theme.
# # antigen theme https://github.com/caiogondim/bullet-train-oh-my-zsh-theme bullet-train
# antigen bundle bhilburn/powerlevel9k --branch=next --loc=powerlevel9k.zsh-theme
antigen theme romkatv/powerlevel10k

# Syntax highlighting bundle.
antigen bundle zsh-users/zsh-syntax-highlighting

# Tell antigen that you're done.
antigen apply

ZSH_HIGHLIGHT_STYLES[comment]='fg=8'

export PATH="/Users/duncan/.rbenv/shims:$PATH"

export RBENV_ROOT="/Users/duncan/.rbenv"
command -v rbenv >/dev/null && eval "$(rbenv init -)"
command -v mise >/dev/null && eval "$(mise activate zsh)"

autoload -Uz run-help
alias help='run-help'

######################### custom
# Never know when you're gonna need to popd!
setopt AUTO_PUSHD

# Show contents of directory after cd-ing into it
autoload -Uz add-zsh-hook
_ls_after_cd() {
  [[ -o interactive ]] || return
  ls -rthG
}
add-zsh-hook chpwd _ls_after_cd

# Disable flow control commands (keeps C-s from freezing everything)
# stty start undef
# stty stop undef
# By default, ^S freezes terminal output and ^Q resumes it. Disable that so
# that those keys can be used for other things.
unsetopt flowcontrol

# Set the default Less options.
# Mouse-wheel scrolling has been disabled by -X (disable screen clearing).
# Remove -X and -F (exit if the content fits on one screen) to enable it.
export LESS='-F -g -i -M -R -S -w -X -z-4'


function unix_ts { echo "$(date '+%Y%m%d%H%M%S')" }
# zle -N unix_ts
# bindkey "^T" unix_ts

export JAVA_HOME=/Library/Java/JavaVirtualMachines/openjdk-11.jdk/Contents/Home

setopt auto_cd
cdpath=($HOME/projects $HOME)

# Always use Tmux!
# _not_inside_tmux() { [[ -z "$TMUX" ]] }
# ensure_tmux_is_running() {
#   if _not_inside_tmux; then
#     tat
#   fi
# }
# ensure_tmux_is_running

[[ -f ~/.aliases ]] && source ~/.aliases

source ~/.bin/tmuxinator.zsh

# export PATH="/usr/local/opt/qt@5.5/bin:$PATH" # disabled 2026-05 — Intel-brew Cellar; capybara-webkit abandoned ~2020

# bindkey '^R' history-incremental-search-backward
# bindkey '^S' history-incremental-search-forward

# export FZF_DEFAULT_COMMAND='ag -g ""'
export FZF_DEFAULT_COMMAND='rg --files'

export RIPGREP_CONFIG_PATH=~/.ripgreprc

# # Solarized
# export FZF_DEFAULT_OPTS='
#   --color=bg+:#073642,bg:#002b36,spinner:#719e07,hl:#586e75
#   --color=fg:#839496,header:#586e75,info:#cb4b16,pointer:#719e07
#   --color=marker:#719e07,fg+:#839496,prompt:#719e07,hl+:#719e07
# '

# Dracula
# export FZF_DEFAULT_OPTS='
#   --color fg:255,bg:235,hl:84,fg+:255,bg+:236,hl+:215
#   --color info:141,prompt:84,spinner:212,pointer:212,marker:212
# '

# Dracula Pro fzf themes (dark=Pro, light=Alucard)
_fzf_opts_dark='--color=fg:#f8f8f2,bg:#282a36,hl:#bd93f9 --color=fg+:#f8f8f2,bg+:#44475a,hl+:#bd93f9 --color=info:#ffb86c,prompt:#50fa7b,pointer:#ff79c6 --color=marker:#ff79c6,spinner:#ffb86c,header:#6272a4'
_fzf_opts_light='--color=fg:#1f1f1f,bg:#f5f5f5,hl:#644ac9 --color=fg+:#1f1f1f,bg+:#cfcfde,hl+:#644ac9 --color=info:#036a96,prompt:#14710a,pointer:#a3144d --color=marker:#a3144d,spinner:#036a96,header:#036a96 --color=border:#cfcfde,gutter:#f5f5f5,query:#1f1f1f,preview-fg:#1f1f1f,preview-bg:#f5f5f5'

_fzf_update_theme() {
  if [[ -f ~/.cache/current-theme && "$(<~/.cache/current-theme)" == "light" ]]; then
    export FZF_DEFAULT_OPTS="$_fzf_opts_light"
    export BAT_THEME="GitHub"
  else
    export FZF_DEFAULT_OPTS="$_fzf_opts_dark"
    export BAT_THEME="Dracula"
  fi
}
_fzf_update_theme
add-zsh-hook precmd _fzf_update_theme

# A program that exits with in-band resize reports on leaves the terminal typing
# "8;73;328;..." at the prompt. Goes to $TTY as p10k's instant prompt captures stdout.
_disable_resize_reports() { printf '\e[?2048l' > $TTY }
add-zsh-hook precmd _disable_resize_reports

[ -f ~/.fzf.zsh ] && source ~/.fzf.zsh

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
[ -f /Users/duncan/.config/op/plugins.sh ] && source /Users/duncan/.config/op/plugins.sh
export PATH=/usr/local/texlive/2025/bin/universal-darwin:$PATH

# bun completions
[ -s "/Users/duncan/.bun/_bun" ] && source "/Users/duncan/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

export NVM_DIR="$HOME/.nvm"
# Put default node's bin on PATH without sourcing nvm.sh (fast, and inherited by child processes).
# Resolves $NVM_DIR/alias/default → highest matching versions/node/<ver> dir.
if [ -r "$NVM_DIR/alias/default" ]; then
  __nvm_default=$(<"$NVM_DIR/alias/default")
  case "$__nvm_default" in
    v*) __nvm_node_dir="$NVM_DIR/versions/node/$__nvm_default" ;;
    *)  __nvm_node_dir=$(print -r -- "$NVM_DIR"/versions/node/v${__nvm_default}*(/N) | tr ' ' '\n' | sort -V | tail -1) ;;
  esac
  [ -n "$__nvm_node_dir" ] && [ -d "$__nvm_node_dir/bin" ] && export PATH="$__nvm_node_dir/bin:$PATH"
  unset __nvm_default __nvm_node_dir
fi
# Only `nvm` itself stays lazy — sourcing nvm.sh is only needed to switch versions.
nvm() { unset -f nvm; \. "$NVM_DIR/nvm.sh"; [ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"; nvm "$@"; }

# === Apple Silicon migration: hide Intel brew prefix from PATH ===
# Set INTEL_BREW=1 before opening a shell to restore the old /usr/local/{bin,sbin} entries.
if [ -z "$INTEL_BREW" ]; then
  PATH=$(print -r -- "$PATH" | tr ':' '\n' | awk '$0 != "/usr/local/bin" && $0 != "/usr/local/sbin"' | paste -sd ':' -)
  export PATH
fi

gh-pr-fill() {
  local title=$(git log -1 --format=%s)
  local template=$(git rev-parse --show-toplevel)/.github/pull_request_template.md
  local desc_file=$(mktemp)
  local body_file=$(mktemp)
  { echo; git log -1 --format=%b; } > "$desc_file"
  if [[ -f "$template" ]]; then
    sed -e "/^### Description/r $desc_file" \
        -e "/<!-- Describe what merging/d" \
        -e "/<!-- This PR adds new Component/d" \
        "$template" > "$body_file"
  else
    git log -1 --format=%b > "$body_file"
  fi
  gh pr create --title "$title" --body-file "$body_file"
  rm -f "$desc_file" "$body_file"
}

eval "$(zoxide init zsh)"

bwst() { BWS_ACCESS_TOKEN="$(security find-generic-password -s bws-monoco -w)" bws "$@"; }
# >>> monoco >>>
export PATH="/Users/duncan/.local/bin:${PATH}"
fpath=("/Users/duncan/projects/monoco/tools/completions" $fpath)
autoload -Uz compinit && compinit -u

# Complete shell-alias git log wrappers (`git r`, `git l`) like `git log`.
# git-completion can't resolve `!` aliases, so point them at _git_log directly.
_git_r () { _git_log }
_git_l () { _git_log }

# Register git completion for the g/gco/... aliases from ~/.aliases.
# Must run after compinit — compdef is a no-op before it. Antigen defers its own
# compinit to a precmd hook that re-sources ~/.antigen/.zcompdump, and that file
# replaces _comps wholesale, so registering here in .zshrc is undone before the
# first prompt. Register from a precmd hook queued behind antigen's instead.
_late_git_alias_completion () {
  (( $+functions[setup_git_alias_completion] )) && setup_git_alias_completion
  add-zsh-hook -d precmd _late_git_alias_completion
}
autoload -Uz add-zsh-hook
add-zsh-hook precmd _late_git_alias_completion
# <<< monoco <<<

# Auto-name Claude Code sessions: hostname:dir-basename (e.g. macbook:monoco)
claude() {
  command claude --name "$(hostname -s):$(basename "$PWD")" "$@"
}

# Open every new PR as a draft, so CODEOWNERS doesn't email the whole team on creation.
# `gh pr create --ready` opens one as ready for review.
gh() {
  if [[ $1 == pr && $2 == create && -z ${@[(r)--draft]} && -z ${@[(r)-d]} ]]; then
    if [[ -n ${@[(r)--ready]} ]]; then command gh "${@:#--ready}"; else command gh pr create --draft "${@:3}"; fi
  else
    command gh "$@"
  fi
}

# Replay a stack of branches onto main, regenerating the database types on each.
# restack [merged PR] <each remaining PR number or branch, bottom first>
restack() {
  local -a types=(app/src/lib/db/DatabaseDefinitions.ts supabase/functions/_shared/DatabaseDefinitions.ts) moved
  local old_base=origin/main new_base=origin/main parent x branch old_tip conflicted
  [[ -z $(git status --porcelain) ]] || { echo "restack: working tree not clean" >&2; return 1; }
  [[ $1 == <-> && $(gh pr view "$1" --json state -q .state) == MERGED ]] && { old_base=$(gh pr view "$1" --json headRefOid -q .headRefOid); shift; }
  git fetch origin --prune || return
  for x in "$@"; do
    [[ $x == <-> ]] && branch=$(gh pr view "$x" --json headRefName -q .headRefName) || branch=$x
    old_tip=$(git rev-parse "$branch") || return
    [[ -n $parent ]] && old_base=$(git merge-base --fork-point "$parent" "$branch" || echo "$old_base")
    git rebase --onto "$new_base" "$old_base" "$branch"
    while [[ -d .git/rebase-merge || -d .git/rebase-apply ]]; do
      conflicted=$(git diff --name-only --diff-filter=U)
      [[ -n $conflicted && -z $(grep -v 'DatabaseDefinitions\.ts$' <<< $conflicted) ]] || { echo "restack: stopped on $branch with real conflicts; nothing pushed" >&2; return 1; }
      git checkout --theirs -- ${(f)conflicted} && git add -- ${(f)conflicted} && GIT_EDITOR=true git rebase --continue || return
    done
    if [[ -z $parent ]]; then monoco db:reset || return; else monoco db:prepare || return; fi
    git diff --quiet HEAD -- $types || git commit -q --amend --no-edit -- $types
    old_base=$old_tip parent=$branch new_base=$branch moved+=("$branch")
  done
  git push --force-with-lease origin "${moved[@]}"
}

# Squash merge a stack onto main, rebasing each PR onto the last and checking main ends on the tree CI tested.
# land-stack [merged PR] <each remaining PR number, bottom first>
land-stack() {
  local prev parent n b old t
  [[ -z $(git status --porcelain) ]] || { echo "land-stack: working tree not clean" >&2; return 1; }
  [[ $1 == <-> && $(gh pr view "$1" --json state -q .state) == MERGED ]] && { parent=$(gh pr view "$1" --json headRefName,headRefOid -q '.headRefName + " " + .headRefOid'); shift; }
  git fetch -q origin || return
  for n in "$@"; do
    b=$(gh pr view "$n" --json headRefName -q .headRefName) || return
    old=$(git rev-parse "$b") && t=$(git rev-parse "$b^{tree}") || return
    [[ $old == $(git rev-parse "origin/$b") ]] || { echo "land-stack: $b local and origin differ" >&2; return 1; }
    [[ -n $parent ]] && { prev=$(git merge-base --fork-point "${parent% *}" "$b" 2>/dev/null || echo "${parent#* }"); parent=; }
    if [[ -n $prev ]]; then
      git rebase -q --onto origin/main "$prev" "$b" || { echo "land-stack: rebase of $b halted; resolve or abort" >&2; return 1; }
      [[ $(git rev-parse "$b^{tree}") == $t ]] || { echo "land-stack: $b tree changed in rebase" >&2; return 1; }
      git push -q --force-with-lease="$b:$old" origin "$b" || { echo "land-stack: push of $b refused" >&2; return 1; }
      gh pr edit "$n" --base main >/dev/null || return
      sleep 15
    fi
    [[ $(gh pr view "$n" --json baseRefName -q .baseRefName) == main ]] || { echo "land-stack: #$n does not target main; pass its merged parent PR first" >&2; return 1; }
    git merge-base --is-ancestor origin/main "$b" || { echo "land-stack: main moved under $b" >&2; return 1; }
    gh pr merge "$n" --squash --admin --match-head-commit "$(git rev-parse "$b")" || { echo "land-stack: merge of #$n failed" >&2; return 1; }
    sleep 5
    git fetch -q origin
    [[ $(git rev-parse "origin/main^{tree}") == $t ]] || { echo "land-stack: main after #$n is not the tree CI tested" >&2; return 1; }
    echo "merged #$n $b"
    prev=$old
  done
  echo "land-stack: done; QA deploys overlapped, so check the one for $(git rev-parse --short origin/main) and gh run rerun <id> --failed if it failed"
}
