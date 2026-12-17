# Tell gpg-agent where the prompt must appear. Over SSH it is this terminal,
# on the desktop it is the GUI dialog. pinentry-auto reads PINENTRY_USER_DATA.
if [[ -o interactive ]] && (( $+commands[gpg-connect-agent] )); then
  export GPG_TTY="${TTY:-$(tty)}"
  if [[ -n "$SSH_CONNECTION" ]]; then
    export PINENTRY_USER_DATA=tty
  else
    export PINENTRY_USER_DATA=gui
  fi
  # The last shell to run this decides where SSH-key prompts appear, so
  # refresh before every prompt.
  _gpg_update_tty() { gpg-connect-agent updatestartuptty /bye >/dev/null 2>&1 }
  autoload -Uz add-zsh-hook
  add-zsh-hook precmd _gpg_update_tty
fi

# Use gpg-agent as the SSH agent, so the authentication subkeys in the GPG key
# are the only SSH keys. WezTerm and the desktop session set SSH_AUTH_SOCK to
# their own agent, which does not have these keys. Does nothing until
# ~/.gnupg/gpg-agent.conf has enable-ssh-support, so a new computer works
# before step 3 of the README.
if (( $+commands[gpgconf] )) && grep -qs '^enable-ssh-support' "$HOME/.gnupg/gpg-agent.conf"; then
  export SSH_AUTH_SOCK="$(gpgconf --list-dirs agent-ssh-socket)"
fi
