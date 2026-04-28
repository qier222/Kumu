# 调试构建入口；必要时可切换为 tuist build。

rm -rf /Users/max/Library/Application\ Support/Code/User/workspaceStorage/a0c9403d3184083378a323716848a8e9/sweetpad.sweetpad/bundle/Kumu
rm -rf /Users/max/Library/Application\ Support/Code/User/workspaceStorage/a0c9403d3184083378a323716848a8e9/sweetpad.sweetpad/bundle/Kumu.xcresult

xcodebuild -scheme Kumu -configuration Debug -destination platform\=macOS\,arch\=arm64 -resultBundlePath '/Users/max/Library/Application Support/Code/User/workspaceStorage/a0c9403d3184083378a323716848a8e9/sweetpad.sweetpad/bundle/Kumu' -allowProvisioningUpdates -workspace /Users/max/Developer/Projects/Project-Kumu/Kumu/Kumu.xcworkspace build
