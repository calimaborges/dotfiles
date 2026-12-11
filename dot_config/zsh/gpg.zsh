# Use gpg-agent as the SSH agent, so the authentication subkeys in the GPG key
# are the only SSH keys. WezTerm and the desktop session set SSH_AUTH_SOCK to
# their own agent, which does not have these keys. Does nothing until
# ~/.gnupg/gpg-agent.conf has enable-ssh-support, so a new computer works
# before step 3 of the README.
if (( $+commands[gpgconf] )) && grep -qs '^enable-ssh-support' "$HOME/.gnupg/gpg-agent.conf"; then
  export GPG_TTY="${TTY:-$(tty)}"
  export SSH_AUTH_SOCK="$(gpgconf --list-dirs agent-ssh-socket)"
fi
