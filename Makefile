APP := .build/Spotlite.app

.PHONY: build install
build: assets/brand/app-icon-macos.icns
	# Recreate the bundle so case-insensitive volumes also pick up the new spelling.
	rm -rf .build/Spotlite.app
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	plutil -lint Info.plist
	swiftc main.swift Search.swift -o $(APP)/Contents/MacOS/Spotlite
	cp Info.plist $(APP)/Contents/
	cp main.swift Search.swift assets/brand/app-icon-macos.icns $(APP)/Contents/Resources/
	codesign --force --sign - $(APP)
	codesign --verify --strict $(APP)

assets/brand/app-icon-macos.icns: assets/brand/logo.png Scripts/build-icon.sh
	bash Scripts/build-icon.sh

install: build
	bash Scripts/install.sh

.PHONY: check test test-install commit
check:
	node Scripts/calmmit.mjs check

test:
	mkdir -p .build
	swiftc Search.swift Tests/check.swift -o .build/check
	.build/check
	bash -n Scripts/install.sh

test-install: build
	bash Tests/install.sh

commit:
	node Scripts/calmmit.mjs commit -m "$(MESSAGE)"
