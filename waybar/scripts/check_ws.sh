#!/bin/bash

# Function to find the first available qdbus executable
find_qdbus() {
    # Check global path first
    if command -v qdbus6 &> /dev/null; then echo "qdbus6"; return; fi
    if command -v qdbus-qt6 &> /dev/null; then echo "qdbus-qt6"; return; fi
    if command -v qdbus &> /dev/null; then echo "qdbus"; return; fi
    if command -v qdbus-qt5 &> /dev/null; then echo "qdbus-qt5"; return; fi
    
    # Check common hidden binary paths for Debian/Kali
    if [ -x "/usr/lib/qt6/bin/qdbus" ]; then echo "/usr/lib/qt6/bin/qdbus"; return; fi
    if [ -x "/usr/lib/qt5/bin/qdbus" ]; then echo "/usr/lib/qt5/bin/qdbus"; return; fi
    
    return 1
}

# 1. Detect the binary
QDBUS=$(find_qdbus)

# 2. If no qdbus found, exit silently (prevents log spam)
if [ -z "$QDBUS" ]; then
    exit 0
fi

# 3. Get current desktop ID (Suppress errors)
CURRENT=$($QDBUS org.kde.KWin /KWin org.kde.KWin.currentDesktop 2>/dev/null)

# 4. If KWin isn't ready or returns empty, exit
if [ -z "$CURRENT" ]; then
    echo '{"text": "'$1'", "class": "inactive"}'
    exit 0
fi

# 5. Output JSON for Waybar
if [ "$CURRENT" -eq "$1" ]; then
    echo '{"text": "'$1'", "class": "active"}'
else
    echo '{"text": "'$1'", "class": "inactive"}'
fi