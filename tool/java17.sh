#!/bin/sh
# Runs the given command with a JDK that Gradle 8.14 can run on: Java 17 (as CI
# uses) when it is installed, else the current Java if it is 17 to 24.
# Java 25 cannot run it.
set -eu

# The overrides are for the script's own test.
java_home_tool=${JAVA_HOME_TOOL:-/usr/libexec/java_home}
jvm_dir=${JVM_DIR:-/usr/lib/jvm}

major() {
  "$1" -version 2>&1 | sed -n 's/.*version "\([0-9]*\).*/\1/p' | head -n 1
}

# java_home -v 17 answers a newer JDK when there is no 17, so every candidate
# is asked for its version.
mac=$([ -x "$java_home_tool" ] && "$java_home_tool" -v 17 2>/dev/null || true)
for home in "${JAVA_HOME:-}" "$mac" "$jvm_dir"/*17*; do
  if [ -x "$home/bin/java" ] && [ "$(major "$home/bin/java")" = 17 ]; then
    JAVA_HOME=$home exec "$@"
  fi
done

current=$(major "${JAVA_HOME:+$JAVA_HOME/bin/}java" || true)
if [ -n "$current" ] && [ "$current" -ge 17 ] && [ "$current" -le 24 ]; then
  exec "$@"
fi

echo "The Android unit tests need Java 17 to 24, found: ${current:-none}." >&2
echo "Install JDK 17 (macOS: brew install --cask temurin@17;" >&2
echo "Ubuntu: sudo apt install openjdk-17-jdk), or set JAVA_HOME to one." >&2
exit 1
