#!/usr/bin/env bash
# Turn Android system animations on or off on the connected device.
# Usage: animations.sh enable|disable

enable_animations() {
  adb shell settings put global window_animation_scale 1
  adb shell settings put global transition_animation_scale 1
  adb shell settings put global animator_duration_scale 1
}

disable_animations() {
  adb shell settings put global window_animation_scale 0
  adb shell settings put global transition_animation_scale 0
  adb shell settings put global animator_duration_scale 0
}

case "${1:-}" in
  enable) enable_animations ;;
  disable) disable_animations ;;
  *) printf 'Usage: %s enable|disable\n' "${0##*/}" >&2; exit 2 ;;
esac
