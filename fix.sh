#!/usr/bin/env bash
set -euo pipefail
cat <<'MSG'
fix.sh больше не изменяет Android-разметку: старый исправляющий скрипт был несовместим с текущими RemoteViews.
Актуальный проект генерируется только через setup.sh.
Запусти: bash setup.sh
MSG
