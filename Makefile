APP := .build/SpotLite.app

.PHONY: build install
build:
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	plutil -lint Info.plist
	swiftc main.swift Search.swift -o $(APP)/Contents/MacOS/SpotLite
	cp Info.plist $(APP)/Contents/
	cp main.swift Search.swift $(APP)/Contents/Resources/
	codesign --force --sign - $(APP)
	codesign --verify --strict $(APP)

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
