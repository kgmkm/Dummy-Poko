APP = build/Dummy-Poko.app
FLAGS = -mmacosx-version-min=13.0 -fobjc-arc -Wall -framework AppKit -framework IOKit -framework ServiceManagement
CORE = src/DisplayGuard.m src/DisplayChecks.m src/VirtualDisplay.m
.PHONY: build install uninstall status test
build:
	mkdir -p $(APP)/Contents/MacOS
	cp Info.plist $(APP)/Contents/
	mkdir -p $(APP)/Contents/Resources
	cp assets/menu.svg $(APP)/Contents/Resources/
	clang $(FLAGS) $(CORE) src/Menu.m src/Probe.m -o $(APP)/Contents/MacOS/Dummy-Poko
	codesign --force --sign - $(APP)
	codesign --verify --strict $(APP)
install: build
	bash service.sh install
uninstall:
	bash service.sh uninstall
status:
	bash service.sh status
test: build
	clang $(FLAGS) -Isrc $(CORE) tests/check.m -o build/check
	build/check

.PHONY: report share
report:
	@bash service.sh report
share:
	@bash service.sh share

.PHONY: research
research:
	mkdir -p build
	clang $(FLAGS) -Isrc $(CORE) src/Probe.m research/Check.m -o build/probe-A
	clang $(FLAGS) -Isrc src/DisplayChecks.m src/DisplayGuard.m src/Probe.m research/B.m research/Check.m -o build/probe-B
