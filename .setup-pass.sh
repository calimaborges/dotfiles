#!/bin/sh
set -e

[ -d "$HOME/.password-store" ] && exit 0

mkdir -p "$HOME/.gnupg"
chmod 700 "$HOME/.gnupg"
grep -qxF "enable-ssh-support" "$HOME/.gnupg/gpg-agent.conf" 2> /dev/null || \
    echo "enable-ssh-support" >> "$HOME/.gnupg/gpg-agent.conf"

gpgconf --kill gpg-agent
gpgconf --launch gpg-agent
export SSH_AUTH_SOCK="$(gpgconf --list-dirs agent-ssh-socket)"

DOTFILES_URL="$(git -C "$CHEZMOI_SOURCE_DIR" remote get-url origin)"
# Extract user/host and swap repo name to password-store.git
# Example: converts https://github.com/user/dotfiles.git -> git@github.com:user/password-store.git
PASS_REPO="$(echo "$DOTFILES_URL" | sed -E 's#^(https://|git@)([^/:]+)[:/]([^/]+)/.*#git@\2:\3/password-store.git#')"
git clone "$PASS_REPO" "$HOME/.password-store" 

