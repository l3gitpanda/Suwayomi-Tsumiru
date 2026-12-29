#!/bin/bash
# Signs the built app with Apple's cloud signing. Sends it to TestFlight only when UPLOAD is true.
set -euo pipefail
umask 077
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
team=$("$PYTHON" scripts/testflight/check.py)
echo "::add-mask::$team"
"$PYTHON" scripts/testflight/check.py "$work/key.p8"
read -r id <<< "$ASC_KEY_ID"
read -r issuer <<< "$ASC_ISSUER_ID"

tar -xzf in/app.tgz -C "$work"
archive=$work/Runner.xcarchive
app=$archive/Products/Applications/Runner.app
[ "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" = "$BUNDLE" ]
for part in "$app"/Frameworks/*; do codesign --force --sign - "$part"; done
codesign --force --sign - "$app"

send() { # export|upload
  cat > "$work/$1.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>$1</string>
  <key>teamID</key><string>$team</string>
  <key>signingStyle</key><string>automatic</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
  <key>testFlightInternalTestingOnly</key><true/>
</dict></plist>
PLIST
  xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist "$work/$1.plist" -exportPath "$work/$1" -allowProvisioningUpdates \
    -authenticationKeyPath "$work/key.p8" -authenticationKeyID "$id" -authenticationKeyIssuerID "$issuer" > "$work/$1.txt" 2>&1 \
    || { grep -i error "$work/$1.txt" | sort -u | head -40; exit 1; }
}

send export
mkdir "$work/signed"
unzip -q "$work"/export/*.ipa -d "$work/signed"
codesign --verify --deep --strict "$work"/signed/Payload/*.app
echo "Signed." | tee -a "$GITHUB_STEP_SUMMARY"
[ "$UPLOAD" = true ] || exit 0
send upload
echo "Sent to TestFlight." | tee -a "$GITHUB_STEP_SUMMARY"
