# tuist build --build-output-path ./build --configuration Debug

rm -rf /Users/max/Library/Application\ Support/Code/User/workspaceStorage/0f95dcda8d13e86e44fcfa3a1cb1e877/sweetpad.sweetpad/bundle/Kumu

xcodebuild -scheme Kumu -configuration Debug -destination platform\=macOS\,arch\=arm64 -resultBundlePath '/Users/max/Library/Application Support/Code/User/workspaceStorage/0f95dcda8d13e86e44fcfa3a1cb1e877/sweetpad.sweetpad/bundle/Kumu' -allowProvisioningUpdates -workspace /Users/max/Developer/xcode/Kumu/Kumu.xcworkspace build
