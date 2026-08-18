#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

REMOTE="https://github.com/Stanislav-it/audit.git"
BRANCH="main"

echo "============================================================"
echo " Upload Morpheus PoC to GitHub"
echo "============================================================"
echo "Repository: $REMOTE"
echo

if ! command -v git >/dev/null 2>&1; then
  echo "ERROR: git not found in PATH"
  exit 1
fi

# Keep identity local to this repository; change if desired.
git config --local user.name "Stanislav-it" 2>/dev/null || true
git config --local user.email "Stanislav-it@users.noreply.github.com" 2>/dev/null || true

if [ ! -d ".git" ]; then
  echo "[1/6] Initializing repository"
  git init
else
  echo "[1/6] Existing .git directory found"
fi

echo "[2/6] Setting branch to $BRANCH"
git branch -M "$BRANCH"

echo "[3/6] Configuring origin"
if git remote get-url origin >/dev/null 2>&1; then
  git remote set-url origin "$REMOTE"
else
  git remote add origin "$REMOTE"
fi

echo "[4/6] Staging files"
git add .

echo "[5/6] Creating commit"
if git diff --cached --quiet; then
  echo "No new staged changes; using existing commit."
else
  git commit -m "Add Morpheus Capital lockClaim fork PoC"
fi

echo "[6/6] Pushing to GitHub"
git push -u origin "$BRANCH"

echo
echo "DONE"
echo "Repository:"
echo "https://github.com/Stanislav-it/audit"
