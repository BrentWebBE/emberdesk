# SPDX-License-Identifier: GPL-3.0-or-later
# Emberdesk's shell scripts: translations (gettext) and the user's language.
# Sourced, not run, from ../share/emberdesk/i18n.sh relative to the script.
#
#   _t 'Recording saved'              translated text
#   _t 'Good morning, %s' "$name"     translated printf format + arguments
#   lang2                             two-letter UI language ("nl", "de", "en")
#
# Catalogs: ~/.local/share/locale/<lang>/LC_MESSAGES/emberdesk.mo, built from
# po/ by install.sh. Without one (or without gettext) the English text shows.

export TEXTDOMAIN=emberdesk
export TEXTDOMAINDIR="$HOME/.local/share/locale"

_t() {
    local fmt=$1
    shift
    if command -v gettext >/dev/null; then
        fmt=$(gettext -- "$fmt")
    fi
    # shellcheck disable=SC2059  # the format is the (translated) message
    printf -- "$fmt" "$@"
}

lang2() {
    local l=${LANGUAGE:-${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}}
    l=${l%%:*}
    l=${l%%[_.@]*}
    [[ $l == C || $l == POSIX || -z $l ]] && l=en
    printf '%s' "$l"
}
