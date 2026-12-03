#!/bin/bash
# Runs Tools/swift_wire.rb with CocoaPods' bundled xcodeproj gem (Homebrew install).
set -euo pipefail
COCOA=$(ls -d /opt/homebrew/Cellar/cocoapods/*/libexec | tail -1)
RUBY=/opt/homebrew/opt/ruby/bin/ruby
export GEM_HOME="$COCOA" GEM_PATH="$COCOA:$($RUBY -e 'puts Gem.default_dir')"
exec "$RUBY" "$(dirname "$0")/swift_wire.rb" "$@"
