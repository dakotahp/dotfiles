#!/bin/bash

# Script to create local configuration files if they don't exist
# These files are for machine-specific configurations that shouldn't be tracked in dotfiles

HOME_DIR="$HOME"
ZSH_DIR="$HOME/.config/zsh"
ZSH_BACKUP_DIR="$HOME/.local/state/zsh/home-backup"
COMMENT="# Add local machine-specific things here"

# Function to create a local file if it doesn't exist
create_local_file() {
    local file_path="$1"
    local file_name="$2"

    if [ ! -f "$file_path" ]; then
        echo "Creating $file_name..."
        echo "$COMMENT" > "$file_path"
        echo "Created $file_name at $file_path"
    else
        echo "$file_name already exists at $file_path"
    fi
}

move_file() {
    local from="$1"
    local to="$2"

    [ -f "$from" ] || return 0
    if [ -e "$to" ]; then
        echo "Left $from in place because $to already exists"
        return 0
    fi
    mkdir -p "$(dirname "$to")"
    mv "$from" "$to"
    echo "Moved $from to $to"
}

move_file "$HOME_DIR/.zshrc.local" "$ZSH_DIR/.zshrc.local"
move_file "$HOME_DIR/.zprofile.local" "$ZSH_DIR/.zprofile.local"

# Installers may have added lines to these, so keep a copy.
move_file "$HOME_DIR/.zshrc" "$ZSH_BACKUP_DIR/zshrc"
move_file "$HOME_DIR/.zprofile" "$ZSH_BACKUP_DIR/zprofile"

mkdir -p "$ZSH_DIR"

echo "Checking for local configuration files..."

# Create .zshrc.local if it doesn't exist
create_local_file "$ZSH_DIR/.zshrc.local" ".zshrc.local"

# Create .gitconfig.local if it doesn't exist
create_local_file "$HOME_DIR/.gitconfig.local" ".gitconfig.local"

# Create .aliases.local if it doesn't exist
create_local_file "$HOME_DIR/.aliases.local" ".aliases.local"

# Create .zprofile.local if it doesn't exist
create_local_file "$ZSH_DIR/.zprofile.local" ".zprofile.local"

# One private word per line, for script/privacy-check
mkdir -p "$HOME_DIR/.config/dotfiles"
create_local_file "$HOME_DIR/.config/dotfiles/private-words" "private-words"

echo "Local configuration files check complete!"
