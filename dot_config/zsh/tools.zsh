if command -v mise >/dev/null 2>&1; then
  eval "$(mise activate zsh)"
fi

if command -v mcfly >/dev/null 2>&1; then
  eval "$(mcfly init zsh)"
fi
