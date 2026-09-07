#!/usr/bin/env bash

set -u

SYNC="$HOME/.local/bin/alacritty-theme-sync.sh"

# Synchronize once when the service starts.
#"$SYNC"
sleep 2
# Retry the initial synchronization while the desktop portal starts.
for _ in {1..5}; do
    if "$SYNC"; then
        break
    fi

    sleep 1
done

# Watch only the XDG desktop portal's appearance settings.
gdbus monitor \
    --session \
    --dest org.freedesktop.portal.Desktop \
    --object-path /org/freedesktop/portal/desktop |
while IFS= read -r line; do
    # Example signal:
    # SettingChanged (
    #     'org.freedesktop.appearance',
    #     'color-scheme',
    #     <uint32 1>
    # )

    if [[ "$line" == *"SettingChanged"* &&
          "$line" == *"org.freedesktop.appearance"* &&
          "$line" == *"color-scheme"* ]]; then
        "$SYNC"
    fi
done

