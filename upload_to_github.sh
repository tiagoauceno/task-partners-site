#!/usr/bin/env bash
set -euo pipefail

REPO_NAME="${1:-task-partners-site}"
VISIBILITY="private"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

echo "Projeto: $PROJECT_DIR"
echo "Repo GitHub: $REPO_NAME ($VISIBILITY)"
echo

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "Inicializando git..."
  git init -b main
fi

if ! git rev-parse --verify HEAD >/dev/null 2>&1; then
  echo "Criando commit inicial..."
  git add -A
  git -c user.name='Tiago' -c user.email='tiago@users.noreply.github.com' commit -m 'Initial commit'
fi

printf "Cole seu GitHub token (fica oculto aqui): "
read -rs GITHUB_TOKEN
echo

if [ -z "$GITHUB_TOKEN" ]; then
  echo "Token vazio. Abortando."
  exit 1
fi

echo "Validando token no GitHub..."
USER_GITHUB=$(curl -fsS -H "Authorization: token $GITHUB_TOKEN" https://api.github.com/user | python -c "import sys,json; print(json.load(sys.stdin)['login'])")
echo "Usuário GitHub: $USER_GITHUB"

CREATE_BODY=$(python - <<PY
import json
print(json.dumps({"name":"$REPO_NAME","private": True}))
PY
)

CREATE_RESPONSE=$(curl -sS -w '\n%{http_code}' -X POST \
  -H "Authorization: token $GITHUB_TOKEN" \
  -H "Accept: application/vnd.github+json" \
  https://api.github.com/user/repos \
  -d "$CREATE_BODY")

HTTP_CODE=$(printf '%s' "$CREATE_RESPONSE" | tail -n 1)
BODY=$(printf '%s' "$CREATE_RESPONSE" | sed '$d')

if [ "$HTTP_CODE" = "201" ]; then
  echo "Repo criado com sucesso."
elif [ "$HTTP_CODE" = "422" ]; then
  echo "Repo talvez já exista. Vou tentar usar o repo existente..."
  curl -fsS -H "Authorization: token $GITHUB_TOKEN" "https://api.github.com/repos/$USER_GITHUB/$REPO_NAME" >/dev/null
else
  echo "Erro criando repo. HTTP $HTTP_CODE"
  echo "$BODY"
  echo
  echo "Se o erro for HTTP 403 / Resource not accessible by personal access token:"
  echo "1) Crie o repositório manualmente em https://github.com/new"
  echo "2) Nome: $REPO_NAME"
  echo "3) Privado, SEM README, SEM .gitignore, SEM license"
  echo "4) Depois rode este script de novo."
  exit 1
fi

REMOTE_URL="https://github.com/$USER_GITHUB/$REPO_NAME.git"
if git remote get-url origin >/dev/null 2>&1; then
  git remote set-url origin "$REMOTE_URL"
else
  git remote add origin "$REMOTE_URL"
fi

AUTH_B64=$(printf 'x-access-token:%s' "$GITHUB_TOKEN" | base64 | tr -d '\n\r')

echo "Enviando para GitHub..."
git -c "http.https://github.com/.extraheader=AUTHORIZATION: Basic $AUTH_B64" push -u origin main

echo
echo "Verificando remoto..."
git ls-remote --heads origin main

echo
echo "OK! Projeto enviado: https://github.com/$USER_GITHUB/$REPO_NAME"
echo "Remote salvo sem token: $(git remote get-url origin)"
echo "Dica: como esse token já foi colado no chat, revogue ele depois em https://github.com/settings/tokens"
