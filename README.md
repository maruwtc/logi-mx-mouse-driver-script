```
swiftc ~/script.swift -o ~/script && ~/script
```

```
mkdir -p ~/Library/LaunchAgents
cat << EOF > ~/Library/LaunchAgents/com.user.logiscript.plist
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.user.logiscript</string>
    <key>ProgramArguments</key>
    <array>
        <string>$HOME/script</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardErrorPath</key>
    <string>/tmp/logiscript.err</string>
</dict>
</plist>
EOF
```

```
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.user.logiscript.plist
```
