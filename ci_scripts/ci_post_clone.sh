#!/bin/sh

# ci_post_clone.sh
# This script runs after Xcode Cloud clones the repository

set -e

echo "Creating Config.swift with environment variables..."

# Check if environment variable is set
if [ -z "$OPENWEATHER_API_KEY" ]; then
    echo "Error: OPENWEATHER_API_KEY environment variable is not set"
    exit 1
fi

# Xcode Cloud runs this script from ci_scripts/, so switch to the repository
# root first; otherwise Config.swift ends up in ci_scripts/Next Wave/ and the
# app target can't see it ("cannot find 'Config' in scope").
cd "${CI_PRIMARY_REPOSITORY_PATH:-$(dirname "$0")/..}"

# Create the directory if it doesn't exist
mkdir -p "Next Wave"

# Create Config.swift from environment variables
cat > "Next Wave/Config.swift" << 'EOF'
//
//  Config.swift
//  Next Wave
//
//  Created by Xcode Cloud
//

import Foundation

struct Config {
    static let openWeatherApiKey = "PLACEHOLDER_API_KEY"
    static let foilMatesApiKey = "PLACEHOLDER_FOILMATES_KEY"
}
EOF

# Replace placeholder with actual API key
sed -i '' "s/PLACEHOLDER_API_KEY/$OPENWEATHER_API_KEY/g" "Next Wave/Config.swift"

# Foil Mates partner key (nearby docks). Optional: without it the app shows
# the plain Foil Mates banner instead of the docks near a station.
if [ -z "$FOILMATES_API_KEY" ]; then
    echo "Warning: FOILMATES_API_KEY is not set, nearby Foil Mates docks will be unavailable"
fi
sed -i '' "s|PLACEHOLDER_FOILMATES_KEY|${FOILMATES_API_KEY:-}|g" "Next Wave/Config.swift"

echo "Config.swift created successfully"
echo "API Key: ${OPENWEATHER_API_KEY:0:10}..." # Show only first 10 chars for verification

