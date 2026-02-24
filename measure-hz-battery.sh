#!/usr/bin/env bash
#
# measure-hz-battery.sh — Measure battery power draw at different display refresh rates
#
# Usage:
#   ./measure-hz-battery.sh 60        # Test at 60Hz for 30 minutes
#   ./measure-hz-battery.sh 120       # Test at 120Hz for 30 minutes
#   ./measure-hz-battery.sh compare   # Compare most recent 60Hz vs 120Hz logs
#
# Requirements: Hyprland, BAT1 sysfs, awk
#

set -euo pipefail

# --- Configuration ---
MONITOR="eDP-2"
RESOLUTION="2880x1800"
SCALE="2"
BAT_PATH="/sys/class/power_supply/BAT1"
LOG_DIR="$(dirname "$(realpath "$0")")"
SAMPLE_INTERVAL=5                      # seconds between readings
TEST_DURATION="${TEST_DURATION:-1800}" # 30 minutes default, override via env
if ! [[ "$TEST_DURATION" =~ ^[0-9]+$ ]] || ((TEST_DURATION < SAMPLE_INTERVAL)); then
	echo "ERROR: TEST_DURATION must be a positive integer >= $SAMPLE_INTERVAL (got: $TEST_DURATION)" >&2
	exit 1
fi
INTERRUPTED=false

# --- Colors ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# --- Helpers ---
log_info() { echo -e "${CYAN}[INFO]${NC}  $*"; }
log_ok() { echo -e "${GREEN}[OK]${NC}    $*"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC}  $*"; }
log_err() { echo -e "${RED}[ERROR]${NC} $*"; }

# --- Preflight Checks ---
preflight_checks() {
	local errors=0

	# Check Hyprland is running
	if ! command -v hyprctl &>/dev/null; then
		log_err "hyprctl not found. Is Hyprland installed?"
		((errors++)) || true
	elif ! hyprctl monitors &>/dev/null; then
		log_err "Cannot communicate with Hyprland. Is it running?"
		((errors++)) || true
	else
		log_ok "Hyprland is running"
	fi

	# Check battery sysfs
	if [[ ! -d "$BAT_PATH" ]]; then
		log_err "Battery path $BAT_PATH not found"
		((errors++)) || true
	else
		local sysfs_ok=true
		for f in current_now voltage_now status; do
			if [[ ! -r "$BAT_PATH/$f" ]]; then
				log_err "Cannot read $BAT_PATH/$f"
				((errors++)) || true
				sysfs_ok=false
			fi
		done
		if [[ "$sysfs_ok" == true ]]; then
			log_ok "Battery sysfs files accessible"
		fi
	fi

	# Check not charging
	local status
	read -r status <"$BAT_PATH/status" 2>/dev/null || status="Unknown"
	if [[ "$status" == "Charging" ]]; then
		log_err "Battery is currently CHARGING. Unplug the charger first!"
		log_err "Power readings while charging are meaningless for this test."
		((errors++)) || true
	else
		log_ok "Battery status: $status"
	fi

	# Show current battery level
	if [[ -r "$BAT_PATH/capacity" ]]; then
		local capacity
		read -r capacity <"$BAT_PATH/capacity"
		log_info "Current battery level: ${capacity}%"
		if ((capacity < 30)); then
			log_warn "Battery below 30%. Consider charging before testing to avoid"
			log_warn "hitting low-power throttling during the test."
		fi
	fi

	if ((errors > 0)); then
		log_err "Preflight failed with $errors error(s). Aborting."
		exit 1
	fi

	echo ""
}

# --- Switch Refresh Rate ---
switch_rate() {
	local rate="$1"

	log_info "Switching ${MONITOR} to ${RESOLUTION}@${rate}Hz..."
	hyprctl keyword monitor "${MONITOR},${RESOLUTION}@${rate},0x0,${SCALE}" &>/dev/null

	# Let display settle
	sleep 2

	# Verify the switch — parse "2880x1800@60.00100 at 0x0" format
	local actual_rate
	actual_rate=$(hyprctl monitors | awk '/^Monitor '"$MONITOR"'/{found=1} found && /@/{match($0, /@([0-9.]+)/, a); print a[1]; exit}') || true

	if [[ -n "$actual_rate" ]]; then
		# Compare integer parts
		local actual_int=${actual_rate%%.*}
		if ((actual_int == rate)); then
			log_ok "Display confirmed at ${actual_rate}Hz"
		else
			log_warn "Display reports ${actual_rate}Hz (expected ${rate}Hz)"
			log_warn "Proceeding anyway — check hyprctl monitors manually if concerned"
		fi
	else
		log_warn "Could not verify refresh rate. Proceeding."
	fi

	echo ""
}

# --- Read Instantaneous Power ---
read_power() {
	local current_ua voltage_uv power_w
	read -r current_ua <"$BAT_PATH/current_now" 2>/dev/null || current_ua=0
	read -r voltage_uv <"$BAT_PATH/voltage_now" 2>/dev/null || voltage_uv=0

	# Power in watts: (uA * uV) / 1e12
	power_w=$(awk -v c="$current_ua" -v v="$voltage_uv" 'BEGIN { printf "%.4f", (c * v) / 1e12 }')

	echo "$current_ua $voltage_uv $power_w"
}

# --- Collect Data ---
collect() {
	local rate="$1"
	local duration="$2"
	local timestamp
	timestamp=$(date +%Y%m%d-%H%M%S)
	local csv_file="${LOG_DIR}/hz-test-${rate}hz-${timestamp}.csv"
	local total_samples=$((duration / SAMPLE_INTERVAL))
	local sample=0
	local start_time
	start_time=$(date +%s)

	log_info "Starting ${rate}Hz test"
	log_info "Duration: $((duration / 60)) minutes ($total_samples samples @ ${SAMPLE_INTERVAL}s intervals)"
	log_info "Log file: $csv_file"
	echo ""

	# Write CSV header
	echo "timestamp,elapsed_sec,current_ua,voltage_uv,power_w" >"$csv_file"

	# Progress display
	echo -e "${BOLD}  Elapsed     Power (W)    Sample${NC}"
	echo "  ─────────   ─────────    ──────"

	while ((sample < total_samples)) && [[ "$INTERRUPTED" == false ]]; do
		local now
		now=$(date +%s)
		local elapsed=$((now - start_time))

		# Read power
		local current_ua voltage_uv power_w
		read -r current_ua voltage_uv power_w <<<"$(read_power)"

		# Write to CSV
		echo "${now},${elapsed},${current_ua},${voltage_uv},${power_w}" >>"$csv_file"

		((sample++)) || true

		# Progress: print every 12 samples (60 seconds) or on first/last sample
		if ((sample == 1 || sample % 12 == 0 || sample == total_samples)); then
			local elapsed_min elapsed_sec_rem
			elapsed_min=$((elapsed / 60))
			elapsed_sec_rem=$((elapsed % 60))
			local total_min=$((duration / 60))
			printf "  %2d:%02d / %2d:00   %8s W    %d/%d\n" \
				"$elapsed_min" "$elapsed_sec_rem" "$total_min" "$power_w" "$sample" "$total_samples"
		fi

		# Don't sleep after the last sample
		if ((sample < total_samples)) && [[ "$INTERRUPTED" == false ]]; then
			sleep "$SAMPLE_INTERVAL" &
			wait $! 2>/dev/null || true
		fi
	done

	echo ""
	if [[ "$INTERRUPTED" == true ]]; then
		log_warn "Data collection interrupted after $sample samples"
	else
		log_ok "Data collection complete!"
	fi
	echo ""

	# Print summary (works for both partial and full data)
	summarize "$csv_file"

	log_info "Log file: $csv_file"
}

# --- Summarize a CSV ---
summarize() {
	local csv_file="$1"
	local rate
	rate=$(basename "$csv_file" | grep -oP '\d+(?=hz)')

	if [[ ! -f "$csv_file" ]]; then
		log_err "CSV file not found: $csv_file"
		return 1
	fi

	local line_count
	line_count=$(tail -n +2 "$csv_file" | wc -l)

	if ((line_count == 0)); then
		log_warn "No data in $csv_file"
		return 1
	fi

	echo -e "${BOLD}=== ${rate}Hz Test Summary ===${NC}"

	# Calculate stats with awk
	awk -F',' '
    NR == 1 { next }  # skip header
    {
        power = $5
        sum += power
        count++
        if (count == 1 || power < min) min = power
        if (count == 1 || power > max) max = power

        # For energy: power * interval / 3600 (Wh)
        if (count > 1) {
            interval = $2 - prev_elapsed
            energy += power * interval / 3600
        }
        prev_elapsed = $2
    }
    END {
        if (count == 0) { print "  No data"; exit }
        avg = sum / count
        duration_min = prev_elapsed / 60

        printf "  Duration:    %.1f min (%d samples)\n", duration_min, count
        printf "  Avg Power:   %.2f W\n", avg
        printf "  Min Power:   %.2f W\n", min
        printf "  Max Power:   %.2f W\n", max
        printf "  Energy Used: %.3f Wh\n", energy
    }
    ' "$csv_file"

	echo ""
}

# --- Compare Two Runs ---
compare() {
	# Find most recent log for each rate
	local file_60 file_120

	file_60=$(ls -t "${LOG_DIR}"/hz-test-60hz-*.csv 2>/dev/null | head -1)
	file_120=$(ls -t "${LOG_DIR}"/hz-test-120hz-*.csv 2>/dev/null | head -1)

	if [[ -z "$file_60" ]]; then
		log_err "No 60Hz test log found in ${LOG_DIR}/"
		log_err "Run: $0 60"
		exit 1
	fi

	if [[ -z "$file_120" ]]; then
		log_err "No 120Hz test log found in ${LOG_DIR}/"
		log_err "Run: $0 120"
		exit 1
	fi

	log_info "Comparing logs:"
	log_info "  60Hz:  $(basename "$file_60")"
	log_info "  120Hz: $(basename "$file_120")"
	echo ""

	# Get averages and energy from both files
	summarize "$file_60"
	summarize "$file_120"

	# Compute comparison
	local avg_60 avg_120
	avg_60=$(awk -F',' 'NR>1 { sum+=$5; c++ } END { printf "%.4f", sum/c }' "$file_60")
	avg_120=$(awk -F',' 'NR>1 { sum+=$5; c++ } END { printf "%.4f", sum/c }' "$file_120")

	# Read battery capacity from sysfs
	local bat_wh
	if [[ -r "$BAT_PATH/charge_full" && -r "$BAT_PATH/voltage_min_design" ]]; then
		local cf vmin
		read -r cf <"$BAT_PATH/charge_full"
		read -r vmin <"$BAT_PATH/voltage_min_design"
		bat_wh=$(awk -v c="$cf" -v v="$vmin" 'BEGIN { printf "%.1f", (c * v) / 1e12 }')
	else
		bat_wh="68.9"
	fi

	echo -e "${BOLD}=== Comparison ===${NC}"

	awk -v avg60="$avg_60" -v avg120="$avg_120" -v bat="$bat_wh" 'BEGIN {
        delta = avg120 - avg60
        pct = (delta / avg60) * 100

        printf "  60Hz avg:    %.2f W\n", avg60
        printf "  120Hz avg:   %.2f W\n", avg120
        printf "  Delta:       %+.2f W (%.1f%%)\n", delta, pct
        printf "\n"

        life60 = bat / avg60
        life120 = bat / avg120
        saved = life60 - life120

        printf "  Projected battery life (%.1f Wh battery):\n", bat
        printf "    @ 60Hz:    ~%.1f hours\n", life60
        printf "    @ 120Hz:   ~%.1f hours\n", life120
        printf "    Savings:   ~%.1f hours (%.0f min) at 60Hz\n", saved, saved*60
    }'

	echo ""
}

# --- Signal Handler ---
cleanup() {
	echo ""
	log_warn "Interrupted! Saving partial data..."
	INTERRUPTED=true
}

# --- Main ---
main() {
	if [[ $# -lt 1 ]]; then
		echo -e "${BOLD}Usage:${NC}"
		echo "  $0 60        Test at 60Hz for 30 minutes"
		echo "  $0 120       Test at 120Hz for 30 minutes"
		echo "  $0 compare   Compare most recent 60Hz vs 120Hz results"
		echo ""
		echo -e "${BOLD}Options:${NC}"
		echo "  Set TEST_DURATION env var to override duration (in seconds)"
		echo "  Example: TEST_DURATION=300 $0 60   # 5-minute test"
		exit 0
	fi

	local arg="$1"

	case "$arg" in
	60 | 120)
		echo ""
		echo -e "${BOLD}╔══════════════════════════════════════════╗${NC}"
		echo -e "${BOLD}║   Hz Battery Benchmark — ${arg}Hz Test      ║${NC}"
		echo -e "${BOLD}╚══════════════════════════════════════════╝${NC}"
		echo ""

		trap cleanup SIGINT SIGTERM

		preflight_checks
		switch_rate "$arg"
		collect "$arg" "$TEST_DURATION"
		;;
	compare)
		echo ""
		echo -e "${BOLD}╔══════════════════════════════════════════╗${NC}"
		echo -e "${BOLD}║   Hz Battery Benchmark — Comparison      ║${NC}"
		echo -e "${BOLD}╚══════════════════════════════════════════╝${NC}"
		echo ""

		compare
		;;
	*)
		log_err "Unknown argument: $arg"
		log_err "Usage: $0 {60|120|compare}"
		exit 1
		;;
	esac
}

main "$@"
