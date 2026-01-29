#!/bin/bash
# cleanup.sh - Final cleanup and finalization
# Can be sourced from setup or run standalone

# Guard: only set up environment when running standalone (not sourced from setup)
if [[ -z "${SCRIPT_DIR:-}" ]]; then
    set -euo pipefail
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
    source "$SCRIPT_DIR/modules/_functions.sh"
    load_system_config
    _CLEANUP_STANDALONE=true
else
    _CLEANUP_STANDALONE=false
fi

# Module-scoped settings
_CLEANUP_MODE="full"  # quick|full
_CLEANUP_NO_RESTART=false
_CLEANUP_NO_REPORT=false

# Parse CLI arguments (standalone mode only)
_cleanup_parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --quick)
                _CLEANUP_MODE="quick"
                shift
                ;;
            --full)
                _CLEANUP_MODE="full"
                shift
                ;;
            --no-restart)
                _CLEANUP_NO_RESTART=true
                shift
                ;;
            --no-report)
                _CLEANUP_NO_REPORT=true
                shift
                ;;
            --help|-h)
                _cleanup_show_usage
                return 0 2>/dev/null || exit 0
                ;;
            *)
                error "Unknown option: $1"
                _cleanup_show_usage
                return 1 2>/dev/null || exit 1
                ;;
        esac
    done
}

_cleanup_show_usage() {
    cat << 'USAGE_EOF'
Usage: cleanup.sh [OPTIONS]

Final cleanup and system finalization.

OPTIONS:
    --quick         Quick cleanup (caches only)
    --full          Full cleanup including temp files (default)
    --no-restart    Skip restart prompt
    --no-report     Skip report generation
    -h, --help      Show this help message

EXAMPLES:
    cleanup.sh                    # Full cleanup with report
    cleanup.sh --quick            # Only clean caches
    cleanup.sh --no-restart       # Cleanup without restart prompt
    cleanup.sh --quick --no-report # Fast cleanup, no report

CLEANUP OPERATIONS:
    Quick mode:
      - Package manager caches (brew, npm, pip)

    Full mode (includes quick + ):
      - Temporary setup files (sudo keepalive)
      - Old backup files (>30 days)
      - Old reports and logs (>7 days)
USAGE_EOF
}

# ════════════════════════════════════════════════════════════════
# Execution
# ════════════════════════════════════════════════════════════════

# Parse CLI args only when running standalone
if [[ "$_CLEANUP_STANDALONE" == "true" ]]; then
    _cleanup_parse_args "$@"
fi

echo ""
echo "════════════════════════════════════════════════════════════════"
echo "                   Cleanup & Finalization                       "
echo "════════════════════════════════════════════════════════════════"
echo ""

info "Cleanup mode: $_CLEANUP_MODE"
[[ "$_CLEANUP_NO_REPORT" == true ]] && info "Report generation: disabled"
[[ "$_CLEANUP_NO_RESTART" == true ]] && info "Restart prompt: disabled"
echo ""

# Always clean package caches
cleanup_package_caches
echo ""

# Full mode: clean temp files and old reports
if [[ "$_CLEANUP_MODE" == "full" ]]; then
    cleanup_temp_files
    echo ""
    cleanup_old_reports
    echo ""
fi

# Create workspace directories
title "Creating workspace directories"

# Load system config if available
# Basic validation: check ownership and permissions for local Mac setup tool
# Full content validation would be overkill for user-controlled config in same repo
if [[ -f "$SCRIPT_DIR/config/system.conf" ]]; then
    local_config_owner=""
    local_config_owner=$(stat -f "%Su" "$SCRIPT_DIR/config/system.conf" 2>/dev/null || echo "$USER")
    if [[ "$local_config_owner" == "$USER" ]]; then
        # shellcheck source=/dev/null
        source "$SCRIPT_DIR/config/system.conf"
    else
        warning "Skipping system.conf: file not owned by current user ($local_config_owner != $USER)"
    fi
fi

# Default workspace directories
_cleanup_workspace_dirs=(
    "$HOME/Dev"
    "$HOME/Dev/work"
    "$HOME/Dev/personal"
    "$HOME/Dev/learning"
)

for _cleanup_dir in "${_cleanup_workspace_dirs[@]}"; do
    if [[ ! -d "$_cleanup_dir" ]]; then
        mkdir -p "$_cleanup_dir"
        info "Created: $_cleanup_dir"
    else
        info "Exists: $_cleanup_dir"
    fi
done
echo ""

# Run verification and generate report
if [[ "$_CLEANUP_NO_REPORT" != true ]]; then
    title "Running final verification"

    _cleanup_verify_status="PASSED"
    # Run verify.sh as subprocess for independent pass/fail check
    if ! "$SCRIPT_DIR/modules/verify.sh" >/dev/null 2>&1; then
        _cleanup_verify_status="FAILED (run modules/verify.sh for details)"
        warning "Verification found issues"
    else
        success "Verification passed"
    fi

    echo ""
    title "Generating installation report"

    _cleanup_report_file="$HOME/Desktop/macos-setup-report-$(date +%Y%m%d-%H%M%S).txt"
    generate_setup_report "$_cleanup_report_file" "$_cleanup_verify_status"
    success "Report saved to: $_cleanup_report_file"
    echo ""
fi

# Final messages
echo "════════════════════════════════════════════════════════════════"
echo "                      SETUP COMPLETED!                         "
echo "════════════════════════════════════════════════════════════════"
echo ""
success "macOS setup finished successfully!"
echo ""
info "Recommended next steps:"
echo "  1. Review the setup report on your Desktop"
echo "  2. Restart your Mac to apply all changes"
echo "  3. Open a new terminal to activate ZSH configuration"
echo "  4. Sign in to applications that require authentication"
echo "  5. Configure 1Password SSH if not already done"
echo ""

# Restart prompt
if [[ "$_CLEANUP_NO_RESTART" != true ]]; then
    warning "Some changes require a restart to take effect!"
    echo ""

    # Check if running in interactive shell
    if [[ ! -t 0 ]]; then
        # Non-interactive shell (CI/CD, cron, etc.)
        info "Non-interactive shell detected. Skipping restart prompt."
        info "Run with --no-restart flag to suppress this message."
        warning "Remember to restart your Mac to apply all changes!"
    else
        # Interactive shell - ask user
        if confirm "Restart the Mac now?" "n"; then
            info "Restarting in 10 seconds... (Ctrl+C to cancel)"
            sleep 10
            sudo reboot
        else
            info "Remember to restart your Mac later to apply all changes!"
        fi
    fi
else
    warning "Remember to restart your Mac to apply all changes!"
fi

echo ""
