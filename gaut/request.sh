#!/bin/sh
set -eu

if [ "$#" -ne 3 ]; then
    echo "usage: $0 <linux|gaut-os|gaut-child|test|cell-owner|cell-request|cell-owner-v2|cell-request-v2|cell-approver|cell-propose|cell-apply|shell|fixed-point|store|run|workspace-test|workspace-fixed-point> <source|name|command|-> <request.bin>" >&2
    exit 2
fi

PROFILE_NAME=$1
SOURCE=$2
REQUEST=$3
GAUT_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "$GAUT_ROOT/framing.sh"

COMMAND=1
INPUT_KIND=source
ADAPTER_FILE=
ADAPTER_NAME=platform
CELL_FILE=
COMMON_FILE=
case "$PROFILE_NAME" in
    linux) PROFILE=1; ADAPTER_FILE="$GAUT_ROOT/adapters/linux/platform.gaut"; CELL_FILE="$GAUT_ROOT/adapters/common/cell.gaut"; COMMON_FILE="$GAUT_ROOT/adapters/common/verification.gaut" ;;
    gaut-os) PROFILE=2; ADAPTER_FILE="$GAUT_ROOT/adapters/gaut-os/platform.gaut"; CELL_FILE="$GAUT_ROOT/adapters/common/cell.gaut"; COMMON_FILE="$GAUT_ROOT/adapters/common/verification.gaut" ;;
    gaut-child) PROFILE=3 ;;
    test) PROFILE=3; COMMAND=4 ;;
    cell-owner) PROFILE=3; COMMAND=7 ;;
    cell-request) PROFILE=3; COMMAND=8 ;;
    cell-owner-v2|cell-request-v2|cell-approver|cell-propose|cell-apply)
        PROFILE=3
        ADAPTER_NAME=exchange
        ADAPTER_FILE="$GAUT_ROOT/adapters/gaut-os/exchange.gaut"
        case "$PROFILE_NAME" in
            cell-owner-v2) COMMAND=9 ;;
            cell-request-v2) COMMAND=10 ;;
            cell-approver) COMMAND=11 ;;
            cell-propose) COMMAND=12 ;;
            cell-apply) COMMAND=13 ;;
        esac ;;
    shell) PROFILE=3; COMMAND=14; INPUT_KIND=line ;;
    fixed-point) PROFILE=2; COMMAND=5; ADAPTER_FILE="$GAUT_ROOT/adapters/gaut-os/platform.gaut"; CELL_FILE="$GAUT_ROOT/adapters/common/cell.gaut"; COMMON_FILE="$GAUT_ROOT/adapters/common/verification.gaut" ;;
    store) PROFILE=3; COMMAND=2 ;;
    run) PROFILE=3; COMMAND=3; INPUT_KIND=name ;;
    workspace-test) PROFILE=3; COMMAND=6; INPUT_KIND=none ;;
    workspace-fixed-point) PROFILE=2; COMMAND=6; INPUT_KIND=none ;;
    *)
        echo "unknown Gaut build profile: $PROFILE_NAME" >&2
        exit 2
        ;;
esac

if [ "$INPUT_KIND" = source ] && [ ! -f "$SOURCE" ] && [ ! -d "$SOURCE" ]; then
    echo "Gaut source not found: $SOURCE" >&2
    exit 2
fi
if [ "$PROFILE_NAME" = store ] && [ ! -f "$SOURCE" ]; then
    echo "A stored Gaut source must be one file: $SOURCE" >&2
    exit 2
fi

REQUEST_TEMP=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/gaut-request.XXXXXX")
cleanup() {
    /bin/rm -rf "$REQUEST_TEMP"
}
trap cleanup EXIT INT TERM

BODY="$REQUEST_TEMP/body"
write_u64 "$COMMAND" > "$BODY"

if [ "$INPUT_KIND" = line ]; then
    printf '%s' "$SOURCE" >> "$BODY"
elif [ "$INPUT_KIND" = none ]; then
    :
elif [ "$INPUT_KIND" = name ]; then
    NAME=$SOURCE
    NAME_SIZE=$(/usr/bin/printf '%s' "$NAME" | /usr/bin/wc -c | /usr/bin/tr -d ' ')
    if [ "$NAME_SIZE" -eq 0 ] || [ "$NAME_SIZE" -gt 64 ]; then
        echo "A stored Gaut source name needs between 1 and 64 bytes." >&2
        exit 2
    fi
    write_u64 "$NAME_SIZE" >> "$BODY"
    /usr/bin/printf '%s' "$NAME" >> "$BODY"
else
    FILES="$REQUEST_TEMP/files"
    if [ -d "$SOURCE" ]; then
        /usr/bin/find "$SOURCE" -type f -name '*.gaut' ! -name '._*' -print \
            | LC_ALL=C /usr/bin/sort > "$FILES"
    else
        /usr/bin/printf '%s\n' "$SOURCE" > "$FILES"
    fi

    UNIT_COUNT=$(/usr/bin/wc -l < "$FILES" | /usr/bin/tr -d ' ')
    if [ -n "$ADAPTER_FILE" ]; then
        UNIT_COUNT=$((UNIT_COUNT + 1))
    fi
    if [ -n "$CELL_FILE" ]; then
        UNIT_COUNT=$((UNIT_COUNT + 1))
    fi
    if [ -n "$COMMON_FILE" ]; then
        UNIT_COUNT=$((UNIT_COUNT + 1))
    fi
    if [ "$UNIT_COUNT" -eq 0 ] || [ "$UNIT_COUNT" -gt 64 ]; then
        echo "A Gaut request needs between 1 and 64 source units." >&2
        exit 2
    fi
    if [ "$COMMAND" -eq 2 ] && [ "$UNIT_COUNT" -ne 1 ]; then
        echo "A Gaut store request accepts exactly one source unit." >&2
        exit 2
    fi

    write_u64 "$UNIT_COUNT" >> "$BODY"
    while IFS= read -r FILE; do
        if [ -d "$SOURCE" ]; then
            RELATIVE=${FILE#"$SOURCE"/}
        else
            RELATIVE=${FILE##*/}
        fi
        NAME=${RELATIVE%.gaut}
        NAME=$(/usr/bin/printf '%s' "$NAME" | /usr/bin/tr '/' '.')
        NAME_SIZE=$(/usr/bin/printf '%s' "$NAME" | /usr/bin/wc -c | /usr/bin/tr -d ' ')
        SOURCE_SIZE=$(/usr/bin/wc -c < "$FILE" | /usr/bin/tr -d ' ')

        write_u64 "$NAME_SIZE" >> "$BODY"
        write_u64 "$SOURCE_SIZE" >> "$BODY"
        /usr/bin/printf '%s' "$NAME" >> "$BODY"
        /bin/cat "$FILE" >> "$BODY"
    done < "$FILES"

    if [ -n "$ADAPTER_FILE" ]; then
        NAME=$ADAPTER_NAME
        NAME_SIZE=${#NAME}
        SOURCE_SIZE=$(/usr/bin/wc -c < "$ADAPTER_FILE" | /usr/bin/tr -d ' ')
        write_u64 "$NAME_SIZE" >> "$BODY"
        write_u64 "$SOURCE_SIZE" >> "$BODY"
        /usr/bin/printf '%s' "$NAME" >> "$BODY"
        /bin/cat "$ADAPTER_FILE" >> "$BODY"
    fi

    if [ -n "$CELL_FILE" ]; then
        NAME=cell
        NAME_SIZE=4
        SOURCE_SIZE=$(/usr/bin/wc -c < "$CELL_FILE" | /usr/bin/tr -d ' ')
        write_u64 "$NAME_SIZE" >> "$BODY"
        write_u64 "$SOURCE_SIZE" >> "$BODY"
        /usr/bin/printf '%s' "$NAME" >> "$BODY"
        /bin/cat "$CELL_FILE" >> "$BODY"
    fi

    if [ -n "$COMMON_FILE" ]; then
        NAME=verification
        NAME_SIZE=12
        SOURCE_SIZE=$(/usr/bin/wc -c < "$COMMON_FILE" | /usr/bin/tr -d ' ')
        write_u64 "$NAME_SIZE" >> "$BODY"
        write_u64 "$SOURCE_SIZE" >> "$BODY"
        /usr/bin/printf '%s' "$NAME" >> "$BODY"
        /bin/cat "$COMMON_FILE" >> "$BODY"
    fi
fi

write_frame "$PROFILE" "$BODY" > "$REQUEST"

REQUEST_SIZE=$(/usr/bin/wc -c < "$REQUEST" | /usr/bin/tr -d ' ')
if [ "$REQUEST_SIZE" -gt 131072 ]; then
    echo "Gaut request exceeds the 131072-byte limit." >&2
    exit 2
fi
