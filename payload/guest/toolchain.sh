#!/bin/bash
# brazo toolchain, run as the desktop user (not root).
set -u

WARN=0
warn() { printf 'brazo toolchain: WARN %s\n' "$*" >&2; WARN=$((WARN + 1)); }

if [[ ${BRAZO_PROFILE:-toolchain} == lean ]]; then
  echo "brazo toolchain: lean profile; skipping the toolchain profile"
  exit 0
fi

export PATH="$HOME/.local/bin:$PATH"
export UV_LINK_MODE=copy

# The toolchain profile provisions mise and the global runtimes. If dotfiles
# is applied later as the optional post-install step, its mise module detects
# this binary and records it.
if ! command -v mise >/dev/null 2>&1; then
  echo "brazo toolchain: installing mise"
  if ! curl -fsSL https://mise.run | sh; then
    warn "mise install failed"
  fi
fi

if command -v mise >/dev/null 2>&1; then
  export MISE_YES=1
  mise use -g node@lts || warn "mise node@lts failed"
  mise use -g pnpm@latest || warn "mise pnpm failed"
  mise use -g python@3.13 || warn "mise python@3.13 failed"
  eval "$(mise activate bash)" 2>/dev/null || true
  command -v node >/dev/null 2>&1 && node --version || warn "node is not on PATH"
  command -v pnpm >/dev/null 2>&1 && pnpm --version || warn "pnpm is not on PATH"
  command -v python >/dev/null 2>&1 && python --version || warn "python is not on PATH"
else
  warn "mise is unavailable; Node/Python were not installed"
fi

if command -v npm >/dev/null 2>&1; then
  mkdir -p "$HOME/src/playground"
  cd "$HOME/src/playground"
  if [[ ! -f package.json ]]; then
    npm init -y >/dev/null 2>&1 || warn "npm init failed"
  fi
  npm i -D @playwright/test >/dev/null 2>&1 || warn "Playwright npm install failed"
  if command -v npx >/dev/null 2>&1; then
    npx playwright install chromium >/dev/null 2>&1 || warn "Playwright Chromium download failed"
  fi
else
  warn "npm is unavailable; Playwright was not installed"
fi

if ! command -v opencode >/dev/null 2>&1; then
  echo "brazo toolchain: installing opencode"
  curl -fsSL https://opencode.ai/v2/install | bash >/dev/null 2>&1 || warn "opencode install failed"
fi
if [[ -x $HOME/.opencode/bin/opencode ]]; then
  ln -sf "$HOME/.opencode/bin/opencode" "$HOME/.local/bin/opencode"
fi

echo "brazo toolchain: done ($WARN warning(s))"
exit 0
