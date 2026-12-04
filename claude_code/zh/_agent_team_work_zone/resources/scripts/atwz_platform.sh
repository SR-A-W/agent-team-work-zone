# atwz_platform.sh — the few differences between Windows (Git Bash) and Linux/macOS for the runtime
# scripts (atwz_checkpoint_write.sh, atwz_checkpoint_git.sh, atwz_detect_tier.sh, atwz_remote_collab.sh).
# Load it with "." only, and only if it exists; each script defines its own fallback atwz_path BEFORE
# loading it, so a copy without this file keeps working. The hooks do not use this file.
# This file is byte-identical in the zh and en templates.

case "$(uname -s 2>/dev/null)" in
    MINGW*|MSYS*|CYGWIN*) ATWZ_OS=windows ;;
    Darwin) ATWZ_OS=mac ;;
    *) ATWZ_OS=linux ;;
esac

# atwz_path <path>: on Windows turn C:\a\b and C:/a/b into /c/a/b (the form the scripts' "/*" tests and
# dirname/basename expect); elsewhere print it unchanged.
atwz_path() {
    if [ "$ATWZ_OS" = windows ] && [ -n "$1" ] && command -v cygpath >/dev/null 2>&1; then
        cygpath -u -- "$1"
    else
        printf '%s\n' "$1"
    fi
}

# Put <project>/.claude/bin (where the Windows installer puts jq.exe) on PATH, only if that directory
# exists. /usr/bin goes first only on Windows, so that Git's own tools win over System32's.
_atwz_p=$(atwz_path "${CLAUDE_PROJECT_DIR:-$PWD}")
if [ -d "$_atwz_p/.claude/bin" ]; then
    if [ "$ATWZ_OS" = windows ]; then PATH="/usr/bin:$_atwz_p/.claude/bin:$PATH"; else PATH="$_atwz_p/.claude/bin:$PATH"; fi
fi
unset _atwz_p
