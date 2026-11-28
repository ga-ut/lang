#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
git rev-parse --is-inside-work-tree >/dev/null
git ls-files --cached --others --exclude-standard --deduplicate -z -- '*.gaut' '*.sh' |
    while IFS= read -r -d '' path; do
        if [[ -f "$path" && ! -L "$path" ]]; then
            bytes=$(wc -c < "$path")
            printf '%s %s\n' "${path##*.}" "$bytes"
        fi
    done |
    LC_ALL=C awk '
        { files[$1]++; bytes[$1]+=$2; total+=$2 }
        function row(name, ext) {
            printf "| %s | %d | %d | %.1f%% |\n", name, files[ext], bytes[ext], total ? 100*bytes[ext]/total : 0
        }
        END {
            print "| Language | Files | Bytes | Share |"
            print "| --- | ---: | ---: | ---: |"
            row("Gaut", "gaut")
            row("Shell", "sh")
        }'
