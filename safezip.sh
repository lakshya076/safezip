#!/bin/bash
source /home/lakshya/secure-archive/func.sh

PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
DB_FILE="$SCRIPT_DIR/checksum.db"
LOG_FILE="$SCRIPT_DIR/execution.log"

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color


log_message() {
    local message="$1"
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $message" >> "$LOG_FILE"
}


# GUI
func_show_menu() {
    local choice
    choice=$(zenity --list \
        --title="SafeZip - Safe Archive Utility" \
        --text="Select an operation:" \
        --column="Command" --column="Description" \
        "add"    "Add a file/dir to the integrity DB" \
        "check"  "Check a single file's integrity" \
        "update" "Update a tracked file's hash" \
        "audit"  "Run a full audit of all files" \
        --height=200 --width=300)

    if [ -z "$choice" ]; then
        return
    fi

    local file_path output exit_status

    case "$choice" in
        add)
            file_path=$(zenity --file-selection --title="Select File or Directory to Add")
            if [ -n "$file_path" ]; then
                output=$(func_add "$file_path")
                exit_status=$?
                if [ $exit_status -eq 0 ]; then
                    zenity --info --title="Success" --text="$output" --no-wrap
                else
                    zenity --warning --title="Warning" --text="$output" --no-wrap
                fi
            fi
            ;;
                    
        check)
            file_path=$(zenity --file-selection --title="Select File to Check")
            if [ -n "$file_path" ]; then
                output=$(func_check "$file_path")
                exit_status=$?
                
                if [ $exit_status -ne 0 ]; then
                    zenity --error --title="Error" --text="$output" --no-wrap
                elif [[ "$output" == "FAILED"* ]]; then
                    zenity --warning --title="Check Failed" --text="$output" --no-wrap
                else
                    zenity --info --title="Check Result" --text="$output" --no-wrap
                fi
            fi
            ;;
            
        update)
            file_path=$(zenity --file-selection --title="Select File to Update")
            if [ -n "$file_path" ]; then
                output=$(func_update "$file_path")
                exit_status=$?
                if [ $exit_status -eq 0 ]; then
                    zenity --info --title="Success" --text="$output" --no-wrap
                else
                    zenity --error --title="Error" --text="$output" --no-wrap
                fi
            fi
            ;;
            
        audit)
            func_audit | zenity --text-info \
                --title="Live Audit Results" \
                --height=400 --width=600 \
                --font="Monospace"
            ;;
    esac
}


if [ $# -lt 1 ]; then
    func_show_menu
    exit 0
fi

COMMAND="$1"
shift

case "$COMMAND" in
    create | -c)
        func_create "$@"
        ;;
    add | -a)
        func_add "$@"
        ;;
    check | -ck)
        func_check "$@"
        ;;
    update | -u)
        func_update "$@"
        ;;
    audit | -at)
        func_audit
        ;;
    help | -h)
        show_usage
        ;;
    *)
        if [ -t 1 ]; then echo -e "${RED}Error: Unknown command '$COMMAND'${NC}"; else echo "Error: Unknown command '$COMMAND'"; fi
        show_usage
        exit 1
        ;;
esac

exit 0