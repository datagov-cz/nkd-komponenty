#!/bin/sh
#
#  Write every "key = value" from a settings file into a Virtuoso ini file.
#  Called as: apply-settings.sh <target ini> <settings ini>
#
#  A "[name]" line starts a section, lines starting with ";" or "#" are
#  comments. Comments must be on their own line, the rest of a key line
#  is the value.
#
set -eu

target="$1"
settings="$2"
section=""

while IFS= read -r line || [ -n "$line" ]
do
    line=$(printf '%s' "$line" | tr -d '\r' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
    case "$line" in
        "" | \;* | \#*)
            continue
            ;;
        \[*\])
            section=${line#\[}
            section=${section%\]}
            continue
            ;;
        *=*)
            ;;
        *)
            echo "apply-settings.sh: invalid line in $settings: $line" >&2
            exit 1
            ;;
    esac
    key=$(printf '%s' "${line%%=*}" | sed 's/[[:space:]]*$//')
    value=$(printf '%s' "${line#*=}" | sed 's/^[[:space:]]*//')
    if [ -z "$section" ]
    then
        echo "apply-settings.sh: key outside of a section in $settings: $key" >&2
        exit 1
    fi
    inifile -f "$target" -s "$section" -k "$key" -v "$value"
done < "$settings"
