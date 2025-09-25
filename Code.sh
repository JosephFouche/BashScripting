#!/bin/bash

# --- Script Configuration and Prerequisites ---

# Ensure the script is run as root, as user/group management requires elevated privileges.
if [ "$(id -u)" -ne 0 ]; then
    echo "🚨 Error: This script must be run as root (or with sudo)." >&2
    exit 1
fi

# Function to check for non-empty input
function get_input() {
    local prompt="$1"
    local variable_name="$2"
    local input=""

    while true; do
        read -r -p "$prompt" input
        if [ -n "$input" ]; then
            eval "$variable_name=\"$input\"" # Set the variable with the collected input
            break
        else
            echo "⚠️ Input cannot be empty. Please try again."
        fi
    done
}

# --- 1. Group Creation ---

echo "--- Group Creation ---"
GROUP_NAME=""
while true; do
    get_input "Enter the name for the new group: " GROUP_NAME
    
    # Check for duplicate group name
    if getent group "$GROUP_NAME" > /dev/null; then
        echo "❌ Group '$GROUP_NAME' already exists. Please choose a unique name." >&2
        GROUP_NAME="" # Clear to re-prompt
    else
        echo "Group name '$GROUP_NAME' is unique."
        # Create the group
        if groupadd "$GROUP_NAME"; then
            echo "✅ Group '$GROUP_NAME' created successfully."
            break
        else
            echo "❌ Failed to create group '$GROUP_NAME'." >&2
            exit 1
        fi
    fi
done

echo "" # Newline for separation

# --- 2. User Creation ---

echo "--- User Creation ---"
USERNAME=""
while true; do
    get_input "Enter the name for the new user: " USERNAME
    
    # Check for duplicate username
    if id "$USERNAME" &> /dev/null; then
        echo "❌ User '$USERNAME' already exists. Please choose a unique name." >&2
        USERNAME="" # Clear to re-prompt
    else
        echo "Username '$USERNAME' is unique."
        
        # Create the user with a Bash shell and assign to the newly created group
        # -m: Create the user's home directory
        # -s /bin/bash: Set the default login shell to Bash
        # -G "$GROUP_NAME": Add the user to the specified group (as a supplementary group)
        if useradd -m -s /bin/bash -G "$GROUP_NAME" "$USERNAME"; then
            echo "✅ User '$USERNAME' created successfully with Bash shell and added to group '$GROUP_NAME'."
            break
        else
            echo "❌ Failed to create user '$USERNAME'." >&2
            # Clean up the group if user creation failed
            groupdel "$GROUP_NAME" &> /dev/null
            exit 1
        fi
    fi
done

echo "" # Newline for separation

# --- 3. Password Setup ---

echo "--- Password Setup ---"
echo "Setting password for user '$USERNAME'."
# passwd "$USERNAME" will prompt securely for the password twice
if passwd "$USERNAME"; then
    echo "✅ Password set successfully for user '$USERNAME'."
else
    echo "❌ Failed to set password for user '$USERNAME'. You may need to set it manually." >&2
fi

echo "" # Newline for separation

# --- 4. Directory Management and Permissions ---

# Directory Path: /<USERNAME>
USER_DIR="/$USERNAME"
echo "--- Directory Management and Permissions ---"

# Create the directory at the root /
if mkdir -p "$USER_DIR"; then
    echo "✅ Directory '$USER_DIR' created successfully."
else
    echo "❌ Failed to create directory '$USER_DIR'." >&2
    exit 1
fi

# Set the ownership of the directory to the user and group created
if chown "$USERNAME":"$GROUP_NAME" "$USER_DIR"; then
    echo "✅ Ownership of '$USER_DIR' set to $USERNAME:$GROUP_NAME."
else
    echo "❌ Failed to set ownership for '$USER_DIR'." >&2
fi

# Set permissions:
# Owner (u): Full control (rwx)
# Group (g): Full control (rwx)
# Other (o): No permissions (---)
# Sticky bit (t): Restrict file deletion.
# The sticky bit (1) ensures that only the owner of a file (or the directory owner/root) can delete or rename files within the directory.
PERMISSIONS="1770" # 1 for sticky bit, 7 for u=rwx, 7 for g=rwx, 0 for o=---

if chmod "$PERMISSIONS" "$USER_DIR"; then
    echo "✅ Permissions for '$USER_DIR' set to $PERMISSIONS (u=rwx,g=rwx,o=---) with the **Sticky Bit** enabled."
    echo "   (This ensures only the owner of a file can delete it from the directory.)"
else
    echo "❌ Failed to set permissions for '$USER_DIR'." >&2
fi

echo "" # Newline for separation
echo "--- Script Complete ---"
echo "🎉 Management tasks for user '$USERNAME' and group '$GROUP_NAME' are finished."
echo "Directory path is: $USER_DIR"

# Final check to verify user is a member of the group
if groups "$USERNAME" | grep -q "\b$GROUP_NAME\b"; then
    echo "Verification: User '$USERNAME' is a member of group '$GROUP_NAME'."
else
    echo "Verification: ⚠️ User '$USERNAME' is NOT correctly listed as a member of group '$GROUP_NAME'."
fi
