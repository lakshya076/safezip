#!/bin/bash

show_usage() {
    # -t 1 checks if its terminal or not
    if [ -t 1 ]; then
        echo -e "Usage: $0 {command} [arguments...]"
        echo ""
        echo -e "Commands:"
        echo -e "  ${YELLOW}create${NC}  | ${YELLOW}-c${NC}  <archive.tar.gz> <file1> [file2]..."
        echo -e "  ${YELLOW}add${NC}     | ${YELLOW}-a${NC}  <file_or_dir>"
        echo -e "  ${YELLOW}check${NC}   | ${YELLOW}-ck${NC} <file_or_dir>"
        echo -e "  ${YELLOW}update${NC}  | ${YELLOW}-u${NC}  <file_or_dir>"
        echo -e "  ${YELLOW}audit${NC}   | ${YELLOW}-at${NC}"
        echo -e "  ${YELLOW}help${NC}    | ${YELLOW}-h${NC}"
    else
        echo "Usage: $0 {command} [arguments...]"
        echo ""
        echo "Commands:"
        echo "(COMMAND LINE ONLY)"
        echo "  create  | -c  <archive.tar.gz> <file1> [file2]... "
        echo "(WORKS BOTH)"
        echo "  add     | -a  <file_or_dir>"
        echo "  check   | -ck <file_or_dir>"
        echo "  update  | -u  <file_or_dir>"
        echo "  audit   | -at"
        echo "  help    | -h"
    fi
    echo
}

func_add() {
    local target_path="$1"
    if [ -z "$target_path" ]; then
        if [ -t 1 ]; then echo -e "${RED}Error: 'add' command requires a file or directory path.${NC}"; else echo "Error: 'add' command requires a file or directory path."; fi
        return 1
    fi

    local abs_path
    abs_path=$(readlink -f "$target_path")
    if [ ! -e "$abs_path" ]; then
        if [ -t 1 ]; then echo -e "${RED}Error: File or directory not found: $abs_path${NC}"; else echo "Error: File or directory not found: $abs_path"; fi
        return 1
    fi

    if grep -qF "$abs_path" "$DB_FILE"; then
        if [ -t 1 ]; then echo -e "${YELLOW}Warning: File is already tracked: $abs_path${NC}"; else echo "Warning: File is already tracked: $abs_path"; fi
        echo "  (Use 'update' if you intended to change the hash)"
        return 1
    fi

    local hash
    hash=$(sha256sum "$abs_path" | awk '{print $1}')
    echo "$hash  $abs_path" >> "$DB_FILE"
    if [ -t 1 ]; then echo -e "${GREEN}SUCCESS: Added to integrity database: $abs_path${NC}"; else echo "SUCCESS: Added to integrity database: $abs_path"; fi
    log_message "ADD: Added file $abs_path"
    echo
}

func_create() {
    local archive_name="$1"

    if [ $# -lt 2 ]; then
        if [ -t 1 ]; then echo -e "${RED}Error: 'create' requires an archive name and at least one file.${NC}"; else echo "Error: 'create' requires an archive name and at least one file."; fi
        return 1
    fi
    shift

    local files_to_archive=("$@")
    if [ -t 1 ]; then echo "Creating archive $archive_name..."; else echo "Creating archive $archive_name..."; fi
    
    if tar -czf "$archive_name" "${files_to_archive[@]}"; then
        if [ -t 1 ]; then echo -e "${GREEN}SUCCESS: Archive created: $archive_name${NC}"; else echo "SUCCESS: Archive created: $archive_name"; fi
        log_message "CREATE: Created archive $archive_name"
        if [ -t 1 ]; then echo "Adding new archive to integrity database..."; else echo "Adding new archive to integrity database..."; fi
        func_add "$archive_name"
    else
        if [ -t 1 ]; then echo -e "${RED}Error: Failed to create archive $archive_name${NC}"; else echo "Error: Failed to create archive $archive_name"; fi
        log_message "ERROR: Failed to create archive $archive_name"
        return 1
    fi
    echo
}

func_check() {
    local target_path="$1"
    if [ -z "$target_path" ]; then
        if [ -t 1 ]; then echo -e "${RED}Error: 'check' command requires a file or directory path.${NC}"; else echo "Error: 'check' command requires a file or directory path."; fi
        return 1
    fi

    local abs_path
    abs_path=$(readlink -f "$target_path")
    if [ ! -e "$abs_path" ]; then
        if [ -t 1 ]; then echo -e "${RED}Error: File not found: $abs_path${NC}"; else echo "Error: File not found: $abs_path"; fi
        log_message "CHECK FAILED: File $abs_path not found."
        return 1
    fi

    local db_entry
    db_entry=$(grep -F "$abs_path" "$DB_FILE")
    if [ -z "$db_entry" ]; then
        if [ -t 1 ]; then echo -e "${YELLOW}Warning: File is not tracked by the integrity database.${NC}"; else echo "Warning: File is not tracked by the integrity database."; fi
        echo "  (Use 'add' to start tracking this file)"
        return 1
    fi

    local stored_hash
    stored_hash=$(echo "$db_entry" | awk '{print $1}')
    
    local current_hash
    current_hash=$(sha256sum "$abs_path" | awk '{print $1}')
    
    if [ "$stored_hash" == "$current_hash" ]; then
        if [ -t 1 ]; then echo -e "${GREEN}OK: File integrity verified: $abs_path${NC}"; else echo "OK: File integrity verified: $abs_path"; fi
        log_message "CHECK OK: $abs_path"
    else
        if [ -t 1 ]; then 
            echo -e "${RED}FAILED: File has been modified! $abs_path${NC}"
            echo "  Expected: $stored_hash"
            echo "  Got:      $current_hash"
        else
            echo "FAILED: File has been modified! $abs_path"
            echo "  Expected: $stored_hash"
            echo "  Got:      $current_hash"
        fi
        log_message "CHECK FAILED: $abs_path (Hash Mismatch)"
    fi
    echo
}

func_update() {
    local target_path="$1"
    
    if [ -z "$target_path" ]; then
        if [ -t 1 ]; then echo -e "${RED}Error: 'update' command requires a file or directory path.${NC}"; else echo "Error: 'update' command requires a file or directory path."; fi
        return 1
    fi
    
    local abs_path
    abs_path=$(readlink -f "$target_path")

    if [ ! -e "$abs_path" ]; then
        if [ -t 1 ]; then echo -e "${RED}Error: File not found: $abs_path${NC}"; else echo "Error: File not found: $abs_path"; fi
        return 1
    fi

    if ! grep -qF "$abs_path" "$DB_FILE"; then
        if [ -t 1 ]; then echo -e "${YELLOW}Warning: File is not tracked. Use 'add' instead.${NC}"; else echo "Warning: File is not tracked. Use 'add' instead."; fi
        return 1
    fi

    local new_hash
    new_hash=$(sha256sum "$abs_path" | awk '{print $1}')
    
    local temp_db
    temp_db=$(mktemp)
    grep -vF "$abs_path" "$DB_FILE" > "$temp_db"
    echo "$new_hash  $abs_path" >> "$temp_db"
    mv "$temp_db" "$DB_FILE"

    if [ -t 1 ]; then echo -e "${GREEN}SUCCESS: Updated hash for: $abs_path${NC}"; else echo "SUCCESS: Updated hash for: $abs_path"; fi
    
    log_message "UPDATE: Updated hash for $abs_path"
    echo
}

func_audit() {
    if [ -t 1 ]; then echo "Starting Full Integrity Audit"; else echo "--- Starting Full Integrity Audit ---"; fi
    log_message "AUDIT: Started."

    local all_ok=true
    local temp_db
    temp_db=$(mktemp)
    
    if [ ! -s "$DB_FILE" ]; then
        if [ -t 1 ]; then echo -e "${YELLOW}No files are currently tracked.${NC}"; else echo "No files are currently tracked."; fi
        if [ -t 1 ]; then echo "--- Audit Complete ---"; else echo "--- Audit Complete ---"; fi
        log_message "AUDIT: Completed (No files tracked)."
        return
    fi
    
    while read -r stored_hash filepath; do
        if [ -z "$filepath" ]; then
            continue
        fi
        
        if [ ! -e "$filepath" ]; then
            if [ -t 1 ]; then echo -e "${RED}DELETED:   $filepath (Removing from DB)${NC}"; else echo "DELETED:   $filepath (Removing from DB)"; fi
            log_message "AUDIT FAILED: File DELETED: $filepath. Removing from DB."
            all_ok=false
        else
            local current_hash
            current_hash=$(sha256sum "$filepath" | awk '{print $1}')

            if [ "$stored_hash" != "$current_hash" ]; then
                if [ -t 1 ]; then echo -e "${RED}MODIFIED:  $filepath${NC}"; else echo "MODIFIED:  $filepath"; fi
                log_message "AUDIT FAILED: File MODIFIED: $filepath"
                all_ok=false
            else
                if [ -t 1 ]; then echo -e "${GREEN}OK:        $filepath${NC}"; else echo "OK:        $filepath"; fi
            fi
            
            echo "$stored_hash  $filepath" >> "$temp_db"
        fi

    done < "$DB_FILE"
    
    mv "$temp_db" "$DB_FILE"
    
    if [ "$all_ok" = true ]; then
        if [ -t 1 ]; then echo -e "${GREEN}Audit Complete. All tracked files are secure.${NC}"; else echo "Audit Complete. All tracked files are secure."; fi
        log_message "AUDIT: Completed successfully."
    else
        if [ -t 1 ]; then echo -e "${YELLOW}Audit Complete. Integrity issues detected!${NC}"; else echo "Audit Complete. Integrity issues detected!"; fi
        log_message "AUDIT: Completed with issues."
    fi
    echo
}
