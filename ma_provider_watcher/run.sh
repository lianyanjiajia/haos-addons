#!/usr/bin/env bash

MA="app_d5369777_music_assistant"
BUNDLED="/provider/ytmusic_free"
CACHE="/data/ytmusic_free"
HASHFILE="/data/ytmusic_free.sha256"
DST="/app/venv/lib/python3.13/site-packages/music_assistant/providers"
# Where auto-update pulls the provider from. Baked from the installer's
# --repo-owner/--ref so a fork self-updates from its own source.
REPO_OWNER="sproft"
REPO_NAME="ytmusic-free-provider"
REF="v1.2.4"
TARBALL_URL="https://codeload.github.com/sproft/ytmusic-free-provider/tar.gz/v1.2.4"
# 1 when the install resolved a release rather than being pinned with --ref. The
# watcher then re-resolves the newest release on every poll, so a new release is
# picked up instead of the tag being frozen at install time. A --ref install
# stays on exactly what was asked for.
TRACK_RELEASES=1
# The provider version baked into this image, reported on start so a bug report
# can name it without digging through Music Assistant's own log.
BUNDLED_VERSION="1.2.4"
# How long to wait for the configured MA container to appear before logging a
# loud ERROR. Catches the case where the installer's auto-detect fallback
# baked in a container name that does not exist on this host (issue #11).
MISSING_GRACE_SECONDS=60

# Add-on options (Configuration tab): opt-in auto-update from GitHub. Parsing +
# interval clamp live in a sourceable helper so they can be unit-tested.
. /watcher_lib.sh
read_options

echo "[$(date)] Provider Watcher starting..."
echo "[$(date)] Add-on 2.0.0.20261128102027, bundling provider $BUNDLED_VERSION from v1.2.4"
echo "[$(date)] Watching for container name: $MA"

if ! docker info > /dev/null 2>&1; then
    echo "[$(date)] ERROR: No Docker socket (is Protection Mode off?)"
    sleep 300
    exit 1
fi
echo "[$(date)] Docker OK"

log() { echo "[$(date)] $*"; }

# Re-resolve the container name at runtime rather than trusting what the
# installer baked in. Supervisor renamed add-on containers from "addon_*" to
# "app_*" (issue #54), and every watcher installed before that kept the old name
# in this file and silently stopped updating anyone: there is no install-time
# error to notice, because the name was correct when it was written.
#
# Anything auto-updating a container it addresses by a fixed name has to be able
# to recover when the platform renames it, so this now re-detects whenever the
# configured name is absent, and only falls back to complaining when nothing at
# all matches.
MA_NAME_RE='^(addon|app)_[0-9a-f]+_music_assistant(_beta|_nightly|_dev)?$'
MA_FALLBACK_RE='^(music[-_]?assistant.*|mass)$'

resolve_ma() {
    if docker inspect "$MA" >/dev/null 2>&1; then
        return 0
    fi
    _found="$(docker ps --format '{{.Names}}' 2>/dev/null \
               | grep -E "$MA_NAME_RE" | head -n1 || true)"
    if [ -z "$_found" ]; then
        _found="$(docker ps --format '{{.Names}}' 2>/dev/null \
                   | grep -E "$MA_FALLBACK_RE" | head -n1 || true)"
    fi
    if [ -n "$_found" ] && [ "$_found" != "$MA" ]; then
        log "Configured container '$MA' is not present; using '$_found' instead."
        log "HINT: this usually means the add-on container was renamed. The"
        log "      watcher has adapted, but re-running the installer will make"
        log "      the change permanent."
        MA="$_found"
        return 0
    fi
    return 1
}

resolve_dst() {
    _py_dst="$(docker exec "$MA" sh -c 'ls -d /app/venv/lib/python3.*/site-packages/music_assistant/providers 2>/dev/null' | head -n1 || true)"
    if [ -n "$_py_dst" ] && [ "$_py_dst" != "$DST" ]; then
        log "Detected MA provider path '$_py_dst' (replacing '$DST')."
        DST="$_py_dst"
    fi
}

# provider_src() and fetch_latest() come from /watcher_lib.sh (sourced above).

install_provider() {
    src="$(provider_src)"
    echo "[$(date)] Installing ytmusic_free provider from $src ..."
    sleep 3
    resolve_dst
    # Clear any stale in-place copy so docker cp is a clean replace, not a merge:
    # files deleted upstream would otherwise linger across periodic auto-updates
    # (docker restart keeps the container filesystem). Mirrors install_provider.sh.
    docker exec "$MA" rm -rf "$DST/ytmusic_free" 2>/dev/null || true
    docker cp "$src" "$MA:$DST/" && echo "[$(date)] Copied OK" || { echo "[$(date)] ERROR: cp failed"; return 1; }
    docker restart "$MA" && echo "[$(date)] MA restarted" || echo "[$(date)] ERROR: restart failed"
}

warn_if_ma_misconfigured() {
    # If the configured container name doesn't match anything, give the
    # user enough information to fix it. Always check at least one known
    # candidate so the diagnostic surfaces even when nothing matches $MA.
    found="$(docker ps --format '{{.Names}}' 2>/dev/null | grep -E 'music' || true)"
    echo "[$(date)] ERROR: no container matched name '$MA' after ${MISSING_GRACE_SECONDS}s."
    if [ -n "$found" ]; then
        echo "[$(date)] HINT: containers with 'music' in the name on this host:"
        printf '%s\n' "$found" | sed "s/^/[$(date)]   /"
        echo "[$(date)] HINT: re-run the installer with the right --ma-id, then restart this add-on:"
        echo "[$(date)]   curl -fsSL https://raw.githubusercontent.com/sproft/ytmusic-free-provider//scripts/install_watcher_addon.sh | sh -s -- --ma-id <name> --force"
    else
        echo "[$(date)] HINT: docker ps shows no container with 'music' in the name. Is the Music Assistant add-on installed and running?"
    fi
}

# Prime the cache with the latest provider before the first inject (opt-in).
if [ "$AUTO_UPDATE" = "true" ]; then
    log "auto-update enabled (checking every ${UPDATE_INTERVAL_HOURS}h); fetching latest..."
    fetch_latest || true
else
    log "auto-update disabled; using the bundled provider copy."
fi
log "provider source: $(provider_src)"

# Adapt to a renamed container before the first inject, so a watcher installed
# under the old "addon_*" naming starts working again on its next restart
# instead of silently doing nothing.
resolve_ma || true

LAST_ID=$(docker ps -q --no-trunc --filter name="$MA" 2>/dev/null)
if [ -n "$LAST_ID" ]; then
    echo "[$(date)] MA running (${LAST_ID:0:12}), installing provider..."
    install_provider
else
    echo "[$(date)] MA not running, waiting..."
fi

echo "[$(date)] Polling for MA container changes every 10s..."
MISSING_SINCE=0
MISSING_WARNED=0
LAST_UPDATE=$(date +%s)
[ -z "$LAST_ID" ] && MISSING_SINCE=$(date +%s)
while true; do
    sleep 10
    CUR_ID=$(docker ps -q --no-trunc --filter name="$MA" 2>/dev/null)
    if [ -n "$CUR_ID" ] && [ "$CUR_ID" != "$LAST_ID" ]; then
        echo "[$(date)] New MA container (${CUR_ID:0:12}), reinstalling..."
        LAST_ID="$CUR_ID"
        install_provider
        MISSING_SINCE=0
        MISSING_WARNED=0
    elif [ -z "$CUR_ID" ] && [ -n "$LAST_ID" ]; then
        echo "[$(date)] MA stopped"
        LAST_ID=""
        MISSING_SINCE=$(date +%s)
    elif [ -z "$CUR_ID" ] && [ "$MISSING_WARNED" -eq 0 ] && [ "$MISSING_SINCE" -gt 0 ]; then
        if [ $(($(date +%s) - MISSING_SINCE)) -ge "$MISSING_GRACE_SECONDS" ]; then
            # A container that has gone missing and stayed missing is exactly
            # the symptom of a rename, so try to re-resolve before concluding
            # the user has misconfigured something.
            if resolve_ma; then
                MISSING_SINCE=$(date +%s)
            else
                warn_if_ma_misconfigured
                MISSING_WARNED=1
            fi
        fi
    fi
    # Periodic auto-update: fetch latest; reinject + restart MA only on change.
    if [ "$AUTO_UPDATE" = "true" ]; then
        now=$(date +%s)
        if [ $((now - LAST_UPDATE)) -ge "$UPDATE_INTERVAL" ]; then
            LAST_UPDATE=$now
            if fetch_latest; then
                # Names the version rather than claiming one. Before releases
                # existed this line said "new provider version detected" when
                # what it had actually seen was a changed sha256 (issue #68).
                log "auto-update: provider $FETCHED_VERSION is new here -> reinstalling"
                CUR_ID=$(docker ps -q --no-trunc --filter name="$MA" 2>/dev/null)
                if [ -n "$CUR_ID" ]; then LAST_ID="$CUR_ID"; install_provider; fi
            fi
        fi
    fi
done

