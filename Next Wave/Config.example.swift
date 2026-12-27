// Example configuration file for local development
// This file will be overwritten by ci_post_clone.sh in Xcode Cloud
// 
// To use this:
// 1. Copy this file to Config.swift: cp "Next Wave/Config.example.swift" "Next Wave/Config.swift"
// 2. Replace "ExampleConfig" with "Config" in the struct name below
// 3. Add your Foil Mates partner key (or leave it empty to show the plain banner)
// 4. Never commit Config.swift to git (it's in .gitignore)
//
// Weather needs no key in the app: it comes from api.nextwaveapp.ch/weather.

struct ExampleConfig {
    static let foilMatesApiKey: String = ""
}
