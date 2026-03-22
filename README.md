# Lustre Textfile Collector

Collects Lustre client-side performance metrics from procfs/debugfs and writes
them in Prometheus exposition format for node_exporter's textfile collector.

Designed for Azure Managed Lustre (AMLFS) mounts on CycleCloud HPC clusters
where node_exporter and Prometheus are already deployed.

## What it collects

The collector reads three Lustre subsystems and emits counter metrics:

**llite** (per-mount client aggregate):
`lustre_read_bytes_total`, `lustre_read_requests_total`,
`lustre_write_bytes_total`, `lustre_write_requests_total`,
`lustre_open_total`, `lustre_close_total`, `lustre_getattr_total`,
`lustre_setattr_total`, `lustre_statfs_total`, `lustre_inode_permission_total`,
`lustre_fsync_total`, `lustre_seek_total`, `lustre_mmap_total`

**osc** (per-OST RPC stats):
`lustre_osc_read_bytes_total`, `lustre_osc_read_requests_total`,
`lustre_osc_write_bytes_total`, `lustre_osc_write_requests_total`

**lnet** (network transport):
`lustre_lnet_send_count_total`, `lustre_lnet_recv_count_total`,
`lustre_lnet_send_bytes_total`, `lustre_lnet_recv_bytes_total`,
`lustre_lnet_errors_total`, `lustre_lnet_drop_count_total`

Which metrics to collect is controlled by `lustre_metrics.conf`. Edit the file
to add or remove stats without modifying the script.

## Lustre stats path

Stats location varies by Lustre version. The script auto-detects per subsystem:

| Lustre version | llite/osc | lnet |
|----------------|-----------|------|
| < 2.14 | `/proc/fs/lustre/{llite,osc}/*/stats` | `/proc/fs/lustre/lnet/stats` |
| >= 2.14 | `/sys/kernel/debug/lustre/{llite,osc}/*/stats` | `/sys/kernel/debug/lnet/stats` |

Procfs is checked first. If the directory is missing, debugfs is tried. Each
subsystem is resolved independently since some kernels split stats across both
trees. On Lustre 2.14+ (including AMLFS), debugfs requires root.

## Quick test

Run the collector manually to verify output:

```bash
sudo ./lustre_stats_collector.sh
cat /var/lib/node_exporter/textfile_collector/lustre.prom
```

Override paths for testing:

```bash
sudo LUSTRE_METRICS_CONF=./lustre_metrics.conf OUTPUT_DIR=/tmp ./lustre_stats_collector.sh
cat /tmp/lustre.prom
```

If Lustre is not mounted, the script exits silently with no output.

## Deploy on a CycleCloud cluster

The deployment has three parts: install the collector, enable the textfile
collector in node_exporter, and add the metric names to the Prometheus allowlist.

### 1. Install the collector

Copy the script and config to each node and enable the systemd timer:

```bash
INSTALL_DIR=/opt/lustre-collector

sudo mkdir -p "$INSTALL_DIR"
sudo cp lustre_stats_collector.sh "$INSTALL_DIR/"
sudo cp lustre_metrics.conf "$INSTALL_DIR/"
sudo chmod +x "$INSTALL_DIR/lustre_stats_collector.sh"

sudo cp lustre_stats_collector.service /etc/systemd/system/
sudo cp lustre_stats_collector.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now lustre_stats_collector.timer
```

The timer runs the collector every 15 seconds. Verify it is working:

```bash
systemctl list-timers lustre_stats_collector.timer
cat /var/lib/node_exporter/textfile_collector/lustre.prom
```

### 2. Enable textfile collector in node_exporter

Add the textfile collector flags to node_exporter. On CycleCloud nodes these
are typically in `/etc/sysconfig/node_exporter`:

```bash
# Append to the OPTIONS string in /etc/sysconfig/node_exporter:
--collector.textfile \
--collector.textfile.directory=/var/lib/node_exporter/textfile_collector \
```

Then restart node_exporter:

```bash
sudo systemctl restart node_exporter
```

Verify the metrics are served:

```bash
curl -s localhost:9100/metrics | grep "^lustre_"
```

### 3. Add metrics to the Prometheus allowlist

CycleCloud monitoring projects typically configure Prometheus with a
`metric_relabel_configs` allowlist (action: keep) that drops any metric not
in the regex. The Lustre metric names must be added to this list.

Append the following names to the existing regex in `prometheus.yml` (or in
the scrape config YAML fragment that gets merged during cluster-init):

```
lustre_read_bytes_total
lustre_read_requests_total
lustre_write_bytes_total
lustre_write_requests_total
lustre_open_total
lustre_close_total
lustre_getattr_total
lustre_setattr_total
lustre_statfs_total
lustre_inode_permission_total
lustre_fsync_total
lustre_seek_total
lustre_mmap_total
lustre_osc_read_bytes_total
lustre_osc_read_requests_total
lustre_osc_write_bytes_total
lustre_osc_write_requests_total
lustre_lnet_send_count_total
lustre_lnet_recv_count_total
lustre_lnet_send_bytes_total
lustre_lnet_recv_bytes_total
lustre_lnet_errors_total
lustre_lnet_drop_count_total
```

After editing, reload Prometheus:

```bash
sudo kill -HUP $(pgrep prometheus)
```

Verify metrics are being scraped:

```bash
curl -s "localhost:9090/api/v1/query?query=lustre_lnet_send_count_total"
```

### CycleCloud cluster-init integration

To deploy across all nodes automatically, add a cluster-init script that
performs steps 1-3. This follows the same pattern as the existing
`10_node_exporter.sh` and `40_dcgm_exporter.sh` scripts in the monitoring
project:

```bash
#!/bin/bash
# 50_lustre_collector.sh -- Install Lustre textfile collector

set -euo pipefail

INSTALL_DIR=/opt/lustre-collector
TEXTFILE_DIR=/var/lib/node_exporter/textfile_collector
SPEC_DIR=$(jetpack config cyclecloud.spec.dir 2>/dev/null || echo "/mnt/cluster-init")

# Copy files from cluster-init specs
mkdir -p "$INSTALL_DIR" "$TEXTFILE_DIR"
cp "$SPEC_DIR/monitoring/default/files/lustre_stats_collector.sh" "$INSTALL_DIR/"
cp "$SPEC_DIR/monitoring/default/files/lustre_metrics.conf" "$INSTALL_DIR/"
chmod +x "$INSTALL_DIR/lustre_stats_collector.sh"

# Install systemd units
cp "$SPEC_DIR/monitoring/default/files/lustre_stats_collector.service" /etc/systemd/system/
cp "$SPEC_DIR/monitoring/default/files/lustre_stats_collector.timer" /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now lustre_stats_collector.timer

# Enable textfile collector in node_exporter
if ! grep -q "collector.textfile" /etc/sysconfig/node_exporter 2>/dev/null; then
    sed -i 's/--web.disable-exporter-metrics/--collector.textfile \\\n--collector.textfile.directory=\/var\/lib\/node_exporter\/textfile_collector \\\n--web.disable-exporter-metrics/' \
        /etc/sysconfig/node_exporter
    systemctl restart node_exporter
fi

# Merge lustre metric names into prometheus allowlist
# (uses yq to add to the metric_relabel_configs regex, same pattern as dcgm_exporter.sh)
```

The Prometheus allowlist update is best handled by adding the metric names to
the `node_exporter.yml` scrape config fragment before it gets merged into
`prometheus.yml` during cluster-init.

## Environment variables

| Variable | Default | Description |
|----------|---------|-------------|
| `LUSTRE_PROC_PATH` | `/proc/fs/lustre` | Procfs base path |
| `LNET_PROC_PATH` | same as `LUSTRE_PROC_PATH` | Procfs base for LNet |
| `LUSTRE_DEBUGFS_PATH` | `/sys/kernel/debug/lustre` | Debugfs base path |
| `LNET_DEBUGFS_PATH` | `/sys/kernel/debug/lnet` | Debugfs base for LNet |
| `OUTPUT_DIR` | `/var/lib/node_exporter/textfile_collector` | Output directory for .prom file |
| `LUSTRE_METRICS_CONF` | `<script_dir>/lustre_metrics.conf` | Path to config file |

## Tests

```bash
bash tests/test_collector.sh
```

Runs 44 tests covering metric parsing, config file handling, edge cases, and
procfs/debugfs path auto-detection. No dependencies beyond bash 4+ (for
associative arrays).
