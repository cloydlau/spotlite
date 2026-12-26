APP := .build/SpotLite.app

.PHONY: build
build:
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	plutil -lint Info.plist
	swiftc main.swift -o $(APP)/Contents/MacOS/SpotLite
	cp Info.plist $(APP)/Contents/
	cp main.swift $(APP)/Contents/Resources/
	codesign --force --sign - $(APP)
	codesign --verify --strict $(APP)
