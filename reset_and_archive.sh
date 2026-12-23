#!/usr/bin/env bash
# Compatibility shortcut. Keep setup, authentication and checks in one place.
exec "$BASH" "$(dirname -- "$0")/boot.command" --recovery
