#!/usr/bin/env bash
# test_collector.sh -- Test suite for lustre_stats_collector.sh
#
# Usage: ./tests/test_collector.sh
# Expects to be run from the repo root directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
COLLECTOR="$REPO_ROOT/lustre_stats_collector.sh"
FIXTURES="$SCRIPT_DIR/fixtures"

PASS=0
FAIL=0
ERRORS=""

setup() {
    TEST_OUTPUT_DIR=$(mktemp -d)
    trap 'rm -rf "$TEST_OUTPUT_DIR"' EXIT
}

assert_contains() {
    local file="$1"
    local pattern="$2"
    local msg="${3:-Pattern not found: $pattern}"
    if grep -qF "$pattern" "$file"; then
        return 0
    else
        echo "  ASSERTION FAILED: $msg"
        echo "    Expected pattern: $pattern"
        echo "    In file: $file"
        if [ -f "$file" ]; then
            echo "    File contents:"
            sed 's/^/      /' "$file"
        else
            echo "    File does not exist"
        fi
        return 1
    fi
}

assert_not_contains() {
    local file="$1"
    local pattern="$2"
    local msg="${3:-Pattern should not be present: $pattern}"
    if grep -qF "$pattern" "$file"; then
        echo "  ASSERTION FAILED: $msg"
        return 1
    else
        return 0
    fi
}

assert_line_count() {
    local file="$1"
    local pattern="$2"
    local expected="$3"
    local actual
    actual=$(grep -cF "$pattern" "$file" || true)
    if [ "$actual" -eq "$expected" ]; then
        return 0
    else
        echo "  ASSERTION FAILED: Expected $expected occurrences of '$pattern', got $actual"
        return 1
    fi
}

assert_file_exists() {
    local file="$1"
    if [ -f "$file" ]; then
        return 0
    else
        echo "  ASSERTION FAILED: File does not exist: $file"
        return 1
    fi
}

assert_file_not_exists() {
    local file="$1"
    if [ ! -f "$file" ]; then
        return 0
    else
        echo "  ASSERTION FAILED: File should not exist: $file"
        return 1
    fi
}

run_test() {
    local test_name="$1"
    echo -n "  $test_name ... "
    if "$test_name"; then
        echo "PASS"
        PASS=$((PASS + 1))
    else
        echo "FAIL"
        FAIL=$((FAIL + 1))
        ERRORS="${ERRORS}\n  - ${test_name}"
    fi
}

# ---------------------------------------------------------------------------
# Tests: llite stats parsing
# ---------------------------------------------------------------------------

test_llite_read_bytes() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_read_bytes_total{mount="lustrefs-ffff8881234abcde"} 98274590720'
}

test_llite_read_requests() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_read_requests_total{mount="lustrefs-ffff8881234abcde"} 48291'
}

test_llite_write_bytes() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_write_bytes_total{mount="lustrefs-ffff8881234abcde"} 24531066880'
}

test_llite_write_requests() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_write_requests_total{mount="lustrefs-ffff8881234abcde"} 12045'
}

test_llite_open() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_open_total{mount="lustrefs-ffff8881234abcde"} 8923'
}

test_llite_close() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_close_total{mount="lustrefs-ffff8881234abcde"} 8921'
}

test_llite_getattr() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_getattr_total{mount="lustrefs-ffff8881234abcde"} 45612'
}

test_llite_setattr() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_setattr_total{mount="lustrefs-ffff8881234abcde"} 89'
}

test_llite_statfs() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_statfs_total{mount="lustrefs-ffff8881234abcde"} 1823'
}

test_llite_inode_permission() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_inode_permission_total{mount="lustrefs-ffff8881234abcde"} 198234'
}

test_llite_fsync() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_fsync_total{mount="lustrefs-ffff8881234abcde"} 156'
}

test_llite_seek() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_seek_total{mount="lustrefs-ffff8881234abcde"} 29341'
}

test_llite_mmap() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_mmap_total{mount="lustrefs-ffff8881234abcde"} 412'
}

# ---------------------------------------------------------------------------
# Tests: osc stats parsing (per-OST)
# ---------------------------------------------------------------------------

test_osc_read_bytes_ost0() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_osc_read_bytes_total{ost="lustrefs-OST0000"} 31457280000'
}

test_osc_read_requests_ost0() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_osc_read_requests_total{ost="lustrefs-OST0000"} 15234'
}

test_osc_write_bytes_ost1() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_osc_write_bytes_total{ost="lustrefs-OST0001"} 10476134400'
}

test_osc_write_requests_ost2() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_osc_write_requests_total{ost="lustrefs-OST0002"} 2910'
}

test_osc_three_osts_present() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_line_count "$out" 'lustre_osc_read_bytes_total{ost=' 3
}

# ---------------------------------------------------------------------------
# Tests: lnet stats parsing
# ---------------------------------------------------------------------------

test_lnet_send_count() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_lnet_send_count_total 45678'
}

test_lnet_recv_count() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_lnet_recv_count_total 38901'
}

test_lnet_send_bytes() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_lnet_send_bytes_total 98765432100'
}

test_lnet_recv_bytes() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_lnet_recv_bytes_total 76543210900'
}

test_lnet_drop_count() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_lnet_drop_count_total 127'
}

test_lnet_errors() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_lnet_errors_total 3'
}

# ---------------------------------------------------------------------------
# Tests: HELP and TYPE headers
# ---------------------------------------------------------------------------

test_help_headers_present() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" '# HELP lustre_read_bytes_total' &&
    assert_contains "$out" '# HELP lustre_write_bytes_total' &&
    assert_contains "$out" '# HELP lustre_osc_read_bytes_total' &&
    assert_contains "$out" '# HELP lustre_lnet_send_count_total'
}

test_type_headers_present() {
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" '# TYPE lustre_read_bytes_total counter' &&
    assert_contains "$out" '# TYPE lustre_write_bytes_total counter' &&
    assert_contains "$out" '# TYPE lustre_osc_read_bytes_total counter' &&
    assert_contains "$out" '# TYPE lustre_lnet_send_count_total counter'
}

# ---------------------------------------------------------------------------
# Tests: edge cases
# ---------------------------------------------------------------------------

test_missing_procfs_exits_cleanly() {
    local isolated_dir
    isolated_dir=$(mktemp -d)
    LUSTRE_PROC_PATH="/nonexistent/path" \
    LNET_PROC_PATH="/nonexistent/path" \
    LUSTRE_DEBUGFS_PATH="/nonexistent/path" \
    LNET_DEBUGFS_PATH="/nonexistent/path" \
    OUTPUT_DIR="$isolated_dir" "$COLLECTOR"
    # Should exit 0 and produce no output file
    local rc=0
    assert_file_not_exists "$isolated_dir/lustre.prom" || rc=1
    rm -rf "$isolated_dir"
    return $rc
}

test_empty_llite_stats() {
    local empty_fixtures
    empty_fixtures=$(mktemp -d)
    mkdir -p "$empty_fixtures/llite/lustrefs-empty/"
    cp "$FIXTURES/empty_stats.txt" "$empty_fixtures/llite/lustrefs-empty/stats"
    mkdir -p "$empty_fixtures/lnet"
    cp "$FIXTURES/lnet/stats" "$empty_fixtures/lnet/stats"

    LUSTRE_PROC_PATH="$empty_fixtures" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    # Should produce a file (lnet stats exist) but no llite read/write metrics
    # for the empty mount
    assert_not_contains "$out" 'lustre_read_bytes_total{mount="lustrefs-empty"}'
    rm -rf "$empty_fixtures"
}

test_malformed_lines_skipped() {
    local bad_fixtures
    bad_fixtures=$(mktemp -d)
    mkdir -p "$bad_fixtures/llite/lustrefs-bad/"
    cat > "$bad_fixtures/llite/lustrefs-bad/stats" <<'EOF'
snapshot_time             1711123456.123456789 secs.nsecs
read_bytes                100 samples [bytes] 1 4096 409600
this is garbage
write_bytes               NOTANUMBER samples [bytes] 1 4096 409600
open                      50 samples [reqs]
another bad line without enough fields
close                     25 samples [reqs]
EOF
    mkdir -p "$bad_fixtures/lnet"
    cp "$FIXTURES/lnet/stats" "$bad_fixtures/lnet/stats"

    LUSTRE_PROC_PATH="$bad_fixtures" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    # Good lines should still be parsed
    assert_contains "$out" 'lustre_read_bytes_total{mount="lustrefs-bad"} 409600' &&
    assert_contains "$out" 'lustre_open_total{mount="lustrefs-bad"} 50' &&
    assert_contains "$out" 'lustre_close_total{mount="lustrefs-bad"} 25'
    rm -rf "$bad_fixtures"
}

test_atomic_write() {
    # Verify that no partial .prom.$$ file is left behind
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"
    local leftover
    leftover=$(find "$TEST_OUTPUT_DIR" -name 'lustre.prom.*' 2>/dev/null | wc -l)
    if [ "$leftover" -eq 0 ]; then
        return 0
    else
        echo "  ASSERTION FAILED: Temporary file left behind"
        return 1
    fi
}

test_output_dir_created_if_missing() {
    local new_dir="$TEST_OUTPUT_DIR/subdir/deep"
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$new_dir" "$COLLECTOR"
    assert_file_exists "$new_dir/lustre.prom"
}

# ---------------------------------------------------------------------------
# Tests: config file
# ---------------------------------------------------------------------------

test_config_subset_llite() {
    # Config with only read_bytes -- other llite stats should be absent
    local conf
    conf=$(mktemp)
    cat > "$conf" <<'EOF'
[llite]
read_bytes

[osc]
ost_read

[lnet]
send_count
EOF
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" \
        LUSTRE_METRICS_CONF="$conf" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_read_bytes_total{mount="lustrefs-ffff8881234abcde"}' &&
    assert_not_contains "$out" 'lustre_write_bytes_total' &&
    assert_not_contains "$out" 'lustre_open_total' &&
    assert_not_contains "$out" 'lustre_getattr_total' &&
    assert_contains "$out" 'lustre_osc_read_bytes_total{ost="lustrefs-OST0000"}' &&
    assert_not_contains "$out" 'lustre_osc_write_bytes_total' &&
    assert_contains "$out" 'lustre_lnet_send_count_total' &&
    assert_not_contains "$out" 'lustre_lnet_recv_count_total' &&
    assert_not_contains "$out" 'lustre_lnet_errors_total'
    rm -f "$conf"
}

test_config_subset_headers_match() {
    # Headers should only be emitted for metrics in the config
    local conf
    conf=$(mktemp)
    cat > "$conf" <<'EOF'
[llite]
open

[osc]

[lnet]
EOF
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" \
        LUSTRE_METRICS_CONF="$conf" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" '# HELP lustre_open_total' &&
    assert_contains "$out" '# TYPE lustre_open_total counter' &&
    assert_not_contains "$out" '# HELP lustre_read_bytes_total' &&
    assert_not_contains "$out" '# HELP lustre_osc_read_bytes_total' &&
    assert_not_contains "$out" '# HELP lustre_lnet_send_count_total'
    rm -f "$conf"
}

test_config_missing_falls_back() {
    # When config file doesn't exist, should still collect all defaults
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" \
        LUSTRE_METRICS_CONF="/nonexistent/config.conf" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_read_bytes_total{mount="lustrefs-ffff8881234abcde"}' &&
    assert_contains "$out" 'lustre_open_total{mount="lustrefs-ffff8881234abcde"}' &&
    assert_contains "$out" 'lustre_osc_read_bytes_total{ost="lustrefs-OST0000"}' &&
    assert_contains "$out" 'lustre_lnet_send_count_total'
}

test_config_comments_and_blanks() {
    # Comments and blank lines should be ignored
    local conf
    conf=$(mktemp)
    cat > "$conf" <<'EOF'
# This is a comment
[llite]

# Another comment
read_bytes

   # Indented comment
write_bytes

[osc]
# No osc stats

[lnet]
# Just errors
errors
EOF
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" \
        LUSTRE_METRICS_CONF="$conf" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_read_bytes_total' &&
    assert_contains "$out" 'lustre_write_bytes_total' &&
    assert_not_contains "$out" 'lustre_open_total' &&
    assert_not_contains "$out" 'lustre_osc_read_bytes_total' &&
    assert_contains "$out" 'lustre_lnet_errors_total' &&
    assert_not_contains "$out" 'lustre_lnet_send_count_total'
    rm -f "$conf"
}

test_config_env_override() {
    # LUSTRE_METRICS_CONF env var should override default config path
    local conf
    conf=$(mktemp)
    cat > "$conf" <<'EOF'
[llite]
statfs

[osc]

[lnet]
EOF
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" \
        LUSTRE_METRICS_CONF="$conf" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_contains "$out" 'lustre_statfs_total{mount="lustrefs-ffff8881234abcde"} 1823' &&
    assert_not_contains "$out" 'lustre_read_bytes_total' &&
    assert_not_contains "$out" 'lustre_osc_read_bytes_total'
    rm -f "$conf"
}

test_config_empty_sections() {
    # Config with empty sections should collect nothing for those sections
    local conf
    conf=$(mktemp)
    cat > "$conf" <<'EOF'
[llite]

[osc]

[lnet]
send_count
EOF
    LUSTRE_PROC_PATH="$FIXTURES" OUTPUT_DIR="$TEST_OUTPUT_DIR" \
        LUSTRE_METRICS_CONF="$conf" "$COLLECTOR"
    local out="$TEST_OUTPUT_DIR/lustre.prom"
    assert_not_contains "$out" 'lustre_read_bytes_total' &&
    assert_not_contains "$out" 'lustre_open_total' &&
    assert_not_contains "$out" 'lustre_osc_read_bytes_total' &&
    assert_contains "$out" 'lustre_lnet_send_count_total 45678'
    rm -f "$conf"
}

# ---------------------------------------------------------------------------
# Tests: path auto-detection (procfs vs debugfs)
# ---------------------------------------------------------------------------

test_debugfs_llite_path() {
    # llite stats under debugfs path, lnet under debugfs (separate tree)
    local root
    root=$(mktemp -d)
    # Simulate debugfs layout: /sys/kernel/debug/lustre/llite/
    mkdir -p "$root/sys/kernel/debug/lustre/llite/lustrefs-ffff0001fcb27800"
    cp "$FIXTURES/llite/lustrefs-ffff8881234abcde/stats" \
       "$root/sys/kernel/debug/lustre/llite/lustrefs-ffff0001fcb27800/stats"
    # Need lnet somewhere so script doesn't exit early
    mkdir -p "$root/sys/kernel/debug/lnet"
    cp "$FIXTURES/lnet/stats" "$root/sys/kernel/debug/lnet/stats"

    LUSTRE_DEBUGFS_PATH="$root/sys/kernel/debug/lustre" \
    LNET_DEBUGFS_PATH="$root/sys/kernel/debug/lnet" \
    LUSTRE_PROC_PATH="$root/nonexistent" \
    LNET_PROC_PATH="$root/nonexistent" \
    OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"

    local out="$TEST_OUTPUT_DIR/lustre.prom"
    local rc=0
    assert_contains "$out" 'lustre_read_bytes_total{mount="lustrefs-ffff0001fcb27800"} 98274590720' || rc=1
    rm -rf "$root"
    return $rc
}

test_debugfs_lnet_path() {
    # lnet stats under /sys/kernel/debug/lnet/ (separate from lustre tree)
    local root
    root=$(mktemp -d)
    mkdir -p "$root/sys/kernel/debug/lustre/llite/lustrefs-test"
    cp "$FIXTURES/llite/lustrefs-ffff8881234abcde/stats" \
       "$root/sys/kernel/debug/lustre/llite/lustrefs-test/stats"
    mkdir -p "$root/sys/kernel/debug/lnet"
    cp "$FIXTURES/lnet/stats" "$root/sys/kernel/debug/lnet/stats"

    LUSTRE_DEBUGFS_PATH="$root/sys/kernel/debug/lustre" \
    LNET_DEBUGFS_PATH="$root/sys/kernel/debug/lnet" \
    LUSTRE_PROC_PATH="$root/nonexistent" \
    LNET_PROC_PATH="$root/nonexistent" \
    OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"

    local out="$TEST_OUTPUT_DIR/lustre.prom"
    local rc=0
    assert_contains "$out" 'lustre_lnet_send_count_total 45678' || rc=1
    assert_contains "$out" 'lustre_lnet_recv_count_total 38901' || rc=1
    rm -rf "$root"
    return $rc
}

test_debugfs_osc_path() {
    # osc stats under debugfs
    local root
    root=$(mktemp -d)
    mkdir -p "$root/sys/kernel/debug/lustre/llite/lustrefs-test"
    cp "$FIXTURES/llite/lustrefs-ffff8881234abcde/stats" \
       "$root/sys/kernel/debug/lustre/llite/lustrefs-test/stats"
    mkdir -p "$root/sys/kernel/debug/lustre/osc/lustrefs-OST0000-osc-ffff0001fcb27800"
    cp "$FIXTURES/osc/lustrefs-OST0000-osc-ffff8881234abcde/stats" \
       "$root/sys/kernel/debug/lustre/osc/lustrefs-OST0000-osc-ffff0001fcb27800/stats"
    mkdir -p "$root/sys/kernel/debug/lnet"
    cp "$FIXTURES/lnet/stats" "$root/sys/kernel/debug/lnet/stats"

    LUSTRE_DEBUGFS_PATH="$root/sys/kernel/debug/lustre" \
    LNET_DEBUGFS_PATH="$root/sys/kernel/debug/lnet" \
    LUSTRE_PROC_PATH="$root/nonexistent" \
    LNET_PROC_PATH="$root/nonexistent" \
    OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"

    local out="$TEST_OUTPUT_DIR/lustre.prom"
    local rc=0
    assert_contains "$out" 'lustre_osc_read_bytes_total{ost="lustrefs-OST0000"} 31457280000' || rc=1
    rm -rf "$root"
    return $rc
}

test_mixed_procfs_and_debugfs() {
    # osc in procfs, llite and lnet in debugfs (matches real BFL cluster layout)
    local root
    root=$(mktemp -d)
    # procfs has osc but NOT llite or lnet
    mkdir -p "$root/proc/fs/lustre/osc/lustrefs-OST0000-osc-ffff0001fcb27800"
    cp "$FIXTURES/osc/lustrefs-OST0000-osc-ffff8881234abcde/stats" \
       "$root/proc/fs/lustre/osc/lustrefs-OST0000-osc-ffff0001fcb27800/stats"
    # debugfs has llite and lnet
    mkdir -p "$root/sys/kernel/debug/lustre/llite/lustrefs-test"
    cp "$FIXTURES/llite/lustrefs-ffff8881234abcde/stats" \
       "$root/sys/kernel/debug/lustre/llite/lustrefs-test/stats"
    mkdir -p "$root/sys/kernel/debug/lnet"
    cp "$FIXTURES/lnet/stats" "$root/sys/kernel/debug/lnet/stats"

    LUSTRE_PROC_PATH="$root/proc/fs/lustre" \
    LNET_PROC_PATH="$root/proc/fs/lustre" \
    LUSTRE_DEBUGFS_PATH="$root/sys/kernel/debug/lustre" \
    LNET_DEBUGFS_PATH="$root/sys/kernel/debug/lnet" \
    OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"

    local out="$TEST_OUTPUT_DIR/lustre.prom"
    local rc=0
    # All three subsystems should be collected from their respective locations
    assert_contains "$out" 'lustre_read_bytes_total{mount="lustrefs-test"}' || rc=1
    assert_contains "$out" 'lustre_osc_read_bytes_total{ost="lustrefs-OST0000"}' || rc=1
    assert_contains "$out" 'lustre_lnet_send_count_total 45678' || rc=1
    rm -rf "$root"
    return $rc
}

test_procfs_override_skips_debugfs() {
    # When LUSTRE_PROC_PATH has everything, debugfs should not add duplicates
    local root
    root=$(mktemp -d)
    # procfs has all three
    mkdir -p "$root/proc/fs/lustre/llite/lustrefs-procmount"
    cp "$FIXTURES/llite/lustrefs-ffff8881234abcde/stats" \
       "$root/proc/fs/lustre/llite/lustrefs-procmount/stats"
    mkdir -p "$root/proc/fs/lustre/osc/lustrefs-OST0000-osc-ffff0001"
    cp "$FIXTURES/osc/lustrefs-OST0000-osc-ffff8881234abcde/stats" \
       "$root/proc/fs/lustre/osc/lustrefs-OST0000-osc-ffff0001/stats"
    mkdir -p "$root/proc/fs/lustre/lnet"
    cp "$FIXTURES/lnet/stats" "$root/proc/fs/lustre/lnet/stats"
    # debugfs also has llite (should be ignored since procfs has it)
    mkdir -p "$root/sys/kernel/debug/lustre/llite/lustrefs-debugmount"
    cp "$FIXTURES/llite/lustrefs-ffff8881234abcde/stats" \
       "$root/sys/kernel/debug/lustre/llite/lustrefs-debugmount/stats"

    LUSTRE_PROC_PATH="$root/proc/fs/lustre" \
    LNET_PROC_PATH="$root/proc/fs/lustre" \
    LUSTRE_DEBUGFS_PATH="$root/sys/kernel/debug/lustre" \
    LNET_DEBUGFS_PATH="$root/sys/kernel/debug/lnet" \
    OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"

    local out="$TEST_OUTPUT_DIR/lustre.prom"
    local rc=0
    # procfs mount should be present
    assert_contains "$out" 'lustre_read_bytes_total{mount="lustrefs-procmount"}' || rc=1
    # debugfs mount should NOT be present (procfs already has llite)
    assert_not_contains "$out" 'lustrefs-debugmount' || rc=1
    rm -rf "$root"
    return $rc
}

test_no_paths_exits_cleanly() {
    # Nothing at any path should exit cleanly with no output
    local isolated_dir
    isolated_dir=$(mktemp -d)
    LUSTRE_PROC_PATH="/nonexistent/path" \
    LNET_PROC_PATH="/nonexistent/path" \
    LUSTRE_DEBUGFS_PATH="/nonexistent/path" \
    LNET_DEBUGFS_PATH="/nonexistent/path" \
    OUTPUT_DIR="$isolated_dir" "$COLLECTOR"
    assert_file_not_exists "$isolated_dir/lustre.prom"
    rm -rf "$isolated_dir"
}

test_debugfs_full_collection() {
    # Full collection from debugfs-only layout (simulates Lustre 2.14+ node)
    local root
    root=$(mktemp -d)
    mkdir -p "$root/sys/kernel/debug/lustre/llite/lustrefs-ffff0001fcb27800"
    cp "$FIXTURES/llite/lustrefs-ffff8881234abcde/stats" \
       "$root/sys/kernel/debug/lustre/llite/lustrefs-ffff0001fcb27800/stats"
    mkdir -p "$root/sys/kernel/debug/lustre/osc/lustrefs-OST0000-osc-ffff0001fcb27800"
    mkdir -p "$root/sys/kernel/debug/lustre/osc/lustrefs-OST0001-osc-ffff0001fcb27800"
    cp "$FIXTURES/osc/lustrefs-OST0000-osc-ffff8881234abcde/stats" \
       "$root/sys/kernel/debug/lustre/osc/lustrefs-OST0000-osc-ffff0001fcb27800/stats"
    cp "$FIXTURES/osc/lustrefs-OST0001-osc-ffff8881234abcde/stats" \
       "$root/sys/kernel/debug/lustre/osc/lustrefs-OST0001-osc-ffff0001fcb27800/stats"
    mkdir -p "$root/sys/kernel/debug/lnet"
    cp "$FIXTURES/lnet/stats" "$root/sys/kernel/debug/lnet/stats"

    LUSTRE_PROC_PATH="$root/nonexistent" \
    LNET_PROC_PATH="$root/nonexistent" \
    LUSTRE_DEBUGFS_PATH="$root/sys/kernel/debug/lustre" \
    LNET_DEBUGFS_PATH="$root/sys/kernel/debug/lnet" \
    OUTPUT_DIR="$TEST_OUTPUT_DIR" "$COLLECTOR"

    local out="$TEST_OUTPUT_DIR/lustre.prom"
    local rc=0
    assert_contains "$out" 'lustre_read_bytes_total{mount="lustrefs-ffff0001fcb27800"}' || rc=1
    assert_contains "$out" 'lustre_write_bytes_total{mount="lustrefs-ffff0001fcb27800"}' || rc=1
    assert_contains "$out" 'lustre_open_total{mount="lustrefs-ffff0001fcb27800"}' || rc=1
    assert_contains "$out" 'lustre_osc_read_bytes_total{ost="lustrefs-OST0000"}' || rc=1
    assert_contains "$out" 'lustre_osc_read_bytes_total{ost="lustrefs-OST0001"}' || rc=1
    assert_line_count "$out" 'lustre_osc_read_bytes_total{ost=' 2 || rc=1
    assert_contains "$out" 'lustre_lnet_send_count_total 45678' || rc=1
    assert_contains "$out" 'lustre_lnet_errors_total 3' || rc=1
    rm -rf "$root"
    return $rc
}

# ---------------------------------------------------------------------------
# Run all tests
# ---------------------------------------------------------------------------

main() {
    echo "Running lustre_stats_collector tests..."
    echo ""

    if [ ! -x "$COLLECTOR" ]; then
        echo "ERROR: Collector script not found or not executable: $COLLECTOR"
        echo "Run: chmod +x $COLLECTOR"
        exit 1
    fi

    setup

    echo "llite stats:"
    run_test test_llite_read_bytes
    run_test test_llite_read_requests
    run_test test_llite_write_bytes
    run_test test_llite_write_requests
    run_test test_llite_open
    run_test test_llite_close
    run_test test_llite_getattr
    run_test test_llite_setattr
    run_test test_llite_statfs
    run_test test_llite_inode_permission
    run_test test_llite_fsync
    run_test test_llite_seek
    run_test test_llite_mmap

    echo ""
    echo "osc stats:"
    run_test test_osc_read_bytes_ost0
    run_test test_osc_read_requests_ost0
    run_test test_osc_write_bytes_ost1
    run_test test_osc_write_requests_ost2
    run_test test_osc_three_osts_present

    echo ""
    echo "lnet stats:"
    run_test test_lnet_send_count
    run_test test_lnet_recv_count
    run_test test_lnet_send_bytes
    run_test test_lnet_recv_bytes
    run_test test_lnet_drop_count
    run_test test_lnet_errors

    echo ""
    echo "HELP/TYPE headers:"
    run_test test_help_headers_present
    run_test test_type_headers_present

    echo ""
    echo "Edge cases:"
    run_test test_missing_procfs_exits_cleanly
    run_test test_empty_llite_stats
    run_test test_malformed_lines_skipped
    run_test test_atomic_write
    run_test test_output_dir_created_if_missing

    echo ""
    echo "Config file:"
    run_test test_config_subset_llite
    run_test test_config_subset_headers_match
    run_test test_config_missing_falls_back
    run_test test_config_comments_and_blanks
    run_test test_config_env_override
    run_test test_config_empty_sections

    echo ""
    echo "Path auto-detection:"
    run_test test_debugfs_llite_path
    run_test test_debugfs_lnet_path
    run_test test_debugfs_osc_path
    run_test test_mixed_procfs_and_debugfs
    run_test test_procfs_override_skips_debugfs
    run_test test_no_paths_exits_cleanly
    run_test test_debugfs_full_collection

    echo ""
    echo "=========================================="
    echo "Results: $PASS passed, $FAIL failed"
    if [ "$FAIL" -gt 0 ]; then
        echo -e "Failed tests:$ERRORS"
        echo "=========================================="
        exit 1
    fi
    echo "=========================================="
    exit 0
}

main "$@"
