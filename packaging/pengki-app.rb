# Homebrew cask template for the app. For a personal tap: copy it to
# Casks/pengki-app.rb in the tap and set version and sha256 to the release's
# app zip (see docs/releasing.md). Named pengki-app so it doesn't clash
# with the pengki formula for the command line tool.
cask "pengki-app" do
  version "0.9.0"
  sha256 "REPLACE_WITH_THE_APP_ZIP_SHA256"

  url "https://github.com/JaviLorbada/devsweep/releases/download/v#{version}/Pengki-#{version}.zip"
  name "Pengki"
  desc "Shows how much space developer caches take up, and cleans them"
  homepage "https://github.com/JaviLorbada/devsweep"

  # The app updates itself with Sparkle, so `brew upgrade` leaves it to that.
  auto_updates true
  depends_on macos: ">= :tahoe"

  app "Pengki.app"

  zap trash: [
    "~/Library/Application Support/Pengki",
    "~/Library/Caches/com.javilorbada.devsweep",
    "~/Library/HTTPStorages/com.javilorbada.devsweep",
    "~/Library/Preferences/com.javilorbada.devsweep.plist",
  ]
end
