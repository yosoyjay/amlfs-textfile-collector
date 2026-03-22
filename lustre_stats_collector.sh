#!/usr/bin/env bash
# lustre_stats_collector.sh -- Collect Lustre client metrics for node_exporter textfile collector
#
# Reads Lustre client stats and writes Prometheus-format metrics to a .prom
# file that node_exporter's textfile collector picks up.
#
# Stats location varies by Lustre version:
#   Lustre < 2.14:  /proc/fs/lustre/{llite,osc}/*/stats, /proc/fs/lustre/lnet/stats
#   Lustre >= 2.14: /sys/kernel/debug/lustre/{llite,osc}/*/stats, /sys/kernel/debug/lnet/stats
#
# The script probes procfs first and falls back to debugfs for each subsystem
# independently (some kernels split stats across both trees).
#
# Which metrics to collect is controlled by a config file (lustre_metrics.conf).
# If no config file is found, a built-in default set is used.
#
# Environment variables:
#   LUSTRE_PROC_PATH      Procfs base for Lustre (default: /proc/fs/lustre)
#   LNET_PROC_PATH        Procfs base for LNet (default: same as LUSTRE_PROC_PATH)
#   LUSTRE_DEBUGFS_PATH   Debugfs base for Lustre (default: /sys/kernel/debug/lustre)
#   LNET_DEBUGFS_PATH     Debugfs base for LNet (default: /sys/kernel/debug/lnet)
#   OUTPUT_DIR            Directory for .prom output (default: /var/lib/node_exporter/textfile_collector)
#   LUSTRE_METRICS_CONF   Path to config file (default: <script_dir>/lustre_metrics.conf)

set -uo pipefail

LUSTRE_PROC_PATH="${LUSTRE_PROC_PATH:-/proc/fs/lustre}"
LNET_PROC_PATH="${LNET_PROC_PATH:-$LUSTRE_PROC_PATH}"
LUSTRE_DEBUGFS_PATH="${LUSTRE_DEBUGFS_PATH:-/sys/kernel/debug/lustre}"
LNET_DEBUGFS_PATH="${LNET_DEBUGFS_PATH:-/sys/kernel/debug/lnet}"
OUTPUT_DIR="${OUTPUT_DIR:-/var/lib/node_exporter/textfile_collector}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LUSTRE_METRICS_CONF="${LUSTRE_METRICS_CONF:-$SCRIPT_DIR/lustre_metrics.conf}"

# ---------------------------------------------------------------------------
# Path resolution: probe procfs first, fall back to debugfs per subsystem
# ---------------------------------------------------------------------------

LLITE_DIR=""
OSC_DIR=""
LNET_STATS_FILE=""

resolve_paths() {
    # llite: procfs first, then debugfs
    if [ -d "$LUSTRE_PROC_PATH/llite" ]; then
        LLITE_DIR="$LUSTRE_PROC_PATH/llite"
    elif [ -d "$LUSTRE_DEBUGFS_PATH/llite" ]; then
        LLITE_DIR="$LUSTRE_DEBUGFS_PATH/llite"
    fi

    # osc: procfs first, then debugfs
    if [ -d "$LUSTRE_PROC_PATH/osc" ]; then
        OSC_DIR="$LUSTRE_PROC_PATH/osc"
    elif [ -d "$LUSTRE_DEBUGFS_PATH/osc" ]; then
        OSC_DIR="$LUSTRE_DEBUGFS_PATH/osc"
    fi

    # lnet: procfs first (under lustre/lnet/), then debugfs (separate /sys/kernel/debug/lnet/)
    if [ -f "$LNET_PROC_PATH/lnet/stats" ]; then
        LNET_STATS_FILE="$LNET_PROC_PATH/lnet/stats"
    elif [ -f "$LNET_DEBUGFS_PATH/stats" ]; then
        LNET_STATS_FILE="$LNET_DEBUGFS_PATH/stats"
    fi
}

resolve_paths

# If no Lustre stats directories exist anywhere, exit silently (not mounted)
if [ -z "$LLITE_DIR" ] && [ -z "$OSC_DIR" ] && [ -z "$LNET_STATS_FILE" ]; then
    exit 0
fi

mkdir -p "$OUTPUT_DIR"

TMPFILE="$OUTPUT_DIR/lustre.prom.$$"
trap 'rm -f "$TMPFILE"' EXIT

# ---------------------------------------------------------------------------
# Config loading
# ---------------------------------------------------------------------------

declare -A LLITE_STATS
declare -A OSC_STATS
declare -A LNET_STATS

# load_config
#
# Parses the config file into associative arrays. Falls back to built-in
# defaults if the config file is missing.
load_config() {
    if [ -f "$LUSTRE_METRICS_CONF" ]; then
        local section=""
        while IFS= read -r line; do
            # Strip leading/trailing whitespace
            line="${line#"${line%%[![:space:]]*}"}"
            line="${line%"${line##*[![:space:]]}"}"

            # Skip comments and blank lines
            [[ -z "$line" ]] && continue
            [[ "$line" == \#* ]] && continue

            # Section headers
            if [[ "$line" == \[*\] ]]; then
                section="${line#[}"
                section="${section%]}"
                continue
            fi

            # Add stat name to the appropriate array
            case "$section" in
                llite) LLITE_STATS["$line"]=1 ;;
                osc)   OSC_STATS["$line"]=1 ;;
                lnet)  LNET_STATS["$line"]=1 ;;
            esac
        done < "$LUSTRE_METRICS_CONF"
    else
        # Built-in defaults (matches the shipped lustre_metrics.conf)
        local stat
        for stat in read_bytes write_bytes open close getattr setattr \
                    statfs inode_permission fsync seek mmap; do
            LLITE_STATS["$stat"]=1
        done
        for stat in ost_read ost_write; do
            OSC_STATS["$stat"]=1
        done
        for stat in errors send_count recv_count send_length recv_length drop_count; do
            LNET_STATS["$stat"]=1
        done
    fi
}

# ---------------------------------------------------------------------------
# Parse a Lustre stats file line.
#
# Lustre stats format:
#   name  samples samples [units] min max sum    (byte-valued counters)
#   name  samples samples [units]                (request counters)
#
# Field indices (0-based):
#   $1=name  $2=samples  $3="samples"  $4=[units]  $5=min  $6=max  $7=sum
# ---------------------------------------------------------------------------

# Byte stats are those whose procfs name ends in _bytes (llite) or starts
# with ost_ (osc). They have a sum field at position 7.
is_byte_stat() {
    [[ "$1" == *_bytes ]] || [[ "$1" == ost_read ]] || [[ "$1" == ost_write ]]
}

# parse_llite_stats <stats_file> <mount_label>
#
# Extracts counters from an llite stats file and appends metric lines to TMPFILE.
parse_llite_stats() {
    local stats_file="$1"
    local mount="$2"

    [ -f "$stats_file" ] || return 0

    while IFS= read -r line; do
        # Skip empty lines and snapshot_time
        [[ -z "$line" ]] && continue
        [[ "$line" == snapshot_time* ]] && continue

        # Split into fields
        # shellcheck disable=SC2086
        set -- $line
        local name="$1"
        local samples="${2:-}"

        # Validate samples is a number
        [[ "$samples" =~ ^[0-9]+$ ]] || continue

        # Check if this stat is in the config
        [[ -v LLITE_STATS["$name"] ]] || continue

        if is_byte_stat "$name"; then
            local sum="${7:-0}"
            [[ "$sum" =~ ^[0-9]+$ ]] || continue
            echo "lustre_${name}_total{mount=\"$mount\"} $sum" >> "$TMPFILE"
            # Derive requests metric name: read_bytes -> read_requests, write_bytes -> write_requests
            local req_name="${name%_bytes}_requests"
            echo "lustre_${req_name}_total{mount=\"$mount\"} $samples" >> "$TMPFILE"
        else
            echo "lustre_${name}_total{mount=\"$mount\"} $samples" >> "$TMPFILE"
        fi
    done < "$stats_file"
}

# parse_osc_stats <stats_file> <ost_label>
#
# Extracts per-OST RPC counters from an osc stats file.
parse_osc_stats() {
    local stats_file="$1"
    local ost="$2"

    [ -f "$stats_file" ] || return 0

    while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        [[ "$line" == snapshot_time* ]] && continue

        # shellcheck disable=SC2086
        set -- $line
        local name="$1"
        local samples="${2:-}"

        [[ "$samples" =~ ^[0-9]+$ ]] || continue

        # Check if this stat is in the config
        [[ -v OSC_STATS["$name"] ]] || continue

        local sum="${7:-0}"
        [[ "$sum" =~ ^[0-9]+$ ]] || continue
        # Strip ost_ prefix for cleaner metric names (ost_read -> read, ost_write -> write)
        local metric_name="${name#ost_}"
        echo "lustre_osc_${metric_name}_bytes_total{ost=\"$ost\"} $sum" >> "$TMPFILE"
        echo "lustre_osc_${metric_name}_requests_total{ost=\"$ost\"} $samples" >> "$TMPFILE"
    done < "$stats_file"
}

# parse_lnet_stats <stats_file>
#
# LNet stats format (single line, space-separated):
#   msgs_alloc msgs_max errors send_count recv_count route_count drop_count
#   send_length recv_length route_length drop_length
#
# Positional indices (1-based for readability):
#   1=msgs_alloc 2=msgs_max 3=errors 4=send_count 5=recv_count
#   6=route_count 7=drop_count 8=send_length 9=recv_length
#   10=route_length 11=drop_length
parse_lnet_stats() {
    local stats_file="$1"

    [ -f "$stats_file" ] || return 0

    local line
    line=$(head -1 "$stats_file")
    [[ -z "$line" ]] && return 0

    # shellcheck disable=SC2086
    set -- $line

    # Map positional fields to names
    declare -A lnet_fields=(
        [errors]="$3"
        [send_count]="$4"
        [recv_count]="$5"
        [route_count]="$6"
        [drop_count]="$7"
        [send_length]="$8"
        [recv_length]="$9"
        [route_length]="${10:-0}"
        [drop_length]="${11:-0}"
    )

    local field_name
    for field_name in "${!LNET_STATS[@]}"; do
        local value="${lnet_fields[$field_name]:-}"
        [[ -z "$value" ]] && continue
        [[ "$value" =~ ^[0-9]+$ ]] || continue

        # Map field names to Prometheus metric names:
        # send_length -> send_bytes, recv_length -> recv_bytes, etc.
        local metric_name="$field_name"
        metric_name="${metric_name//_length/_bytes}"
        echo "lustre_lnet_${metric_name}_total $value" >> "$TMPFILE"
    done
}

# ---------------------------------------------------------------------------
# Write HELP and TYPE headers based on loaded config
# ---------------------------------------------------------------------------

write_headers() {
    local name

    # llite headers
    for name in "${!LLITE_STATS[@]}"; do
        if is_byte_stat "$name"; then
            {
                echo "# HELP lustre_${name}_total Total bytes from Lustre llite ${name}."
                echo "# TYPE lustre_${name}_total counter"
                local req_name="${name%_bytes}_requests"
                echo "# HELP lustre_${req_name}_total Total requests from Lustre llite ${name}."
                echo "# TYPE lustre_${req_name}_total counter"
            } >> "$TMPFILE"
        else
            {
                echo "# HELP lustre_${name}_total Total ${name} operations on Lustre filesystem."
                echo "# TYPE lustre_${name}_total counter"
            } >> "$TMPFILE"
        fi
    done

    # osc headers
    for name in "${!OSC_STATS[@]}"; do
        local metric_name="${name#ost_}"
        {
            echo "# HELP lustre_osc_${metric_name}_bytes_total Total bytes per OST from ${name}."
            echo "# TYPE lustre_osc_${metric_name}_bytes_total counter"
            echo "# HELP lustre_osc_${metric_name}_requests_total Total requests per OST from ${name}."
            echo "# TYPE lustre_osc_${metric_name}_requests_total counter"
        } >> "$TMPFILE"
    done

    # lnet headers
    for name in "${!LNET_STATS[@]}"; do
        local metric_name="$name"
        metric_name="${metric_name//_length/_bytes}"
        {
            echo "# HELP lustre_lnet_${metric_name}_total Total LNet ${name}."
            echo "# TYPE lustre_lnet_${metric_name}_total counter"
        } >> "$TMPFILE"
    done
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

main() {
    load_config
    write_headers

    # Collect llite stats (client-side aggregate per mount)
    if [ -n "$LLITE_DIR" ]; then
        for mount_dir in "$LLITE_DIR"/*/; do
            [ -d "$mount_dir" ] || continue
            local mount_name
            mount_name=$(basename "$mount_dir")
            parse_llite_stats "$mount_dir/stats" "$mount_name"
        done
    fi

    # Collect osc stats (per-OST RPC stats)
    if [ -n "$OSC_DIR" ]; then
        for osc_dir in "$OSC_DIR"/*/; do
            [ -d "$osc_dir" ] || continue
            local osc_name
            osc_name=$(basename "$osc_dir")
            # Extract the OST identifier (e.g., lustrefs-OST0000 from lustrefs-OST0000-osc-ffff...)
            local ost_label
            ost_label="${osc_name%%-osc-*}"
            parse_osc_stats "$osc_dir/stats" "$ost_label"
        done
    fi

    # Collect lnet stats
    if [ -n "$LNET_STATS_FILE" ]; then
        parse_lnet_stats "$LNET_STATS_FILE"
    fi

    # Atomic rename
    mv "$TMPFILE" "$OUTPUT_DIR/lustre.prom"
}

main
