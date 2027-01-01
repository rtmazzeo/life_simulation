#!/usr/bin/env bash
# Executa o Godot em modo headless e FALHA em qualquer erro real.
#   scripts/ci_godot.sh --import
#   scripts/ci_godot.sh -s tests/run_tests.gd
# Variável GODOT: caminho do executável (padrão ./godot).
# Falha se: (1) o código de saída não for 0; ou (2) a saída tiver erro de script, parse ou carregamento.
# O Godot devolve 0 mesmo quando um recurso não carrega, por isso a saída também é verificada.
# Única exceção permitida: o aviso de vazamento no encerramento ("resources still in use at exit" /
# "ObjectDB instances were leaked"), presente desde antes e sem efeito nos resultados.
set -uo pipefail
GODOT="${GODOT:-./godot}"
log="$(mktemp)"
"$GODOT" --headless "$@" 2>&1 | tee "$log"
code="${PIPESTATUS[0]}"
bad="$(grep -E 'SCRIPT ERROR|Parse Error|Compile Error|^ERROR:|Failed (to load|loading)' "$log" \
  | grep -vE 'still in use at exit|ObjectDB instances were leaked' || true)"
rm -f "$log"
if [ "$code" -ne 0 ]; then
  echo "::error::godot $* terminou com código $code"
  exit "$code"
fi
if [ -n "$bad" ]; then
  echo "::error::godot $* imprimiu erros, embora tenha saído com código 0:"
  echo "$bad"
  exit 1
fi
