.PHONY: build install uninstall
build:
	mkdir -p build
	clang -fobjc-arc -framework AppKit src/VirtualDisplay.m -o build/VirtualDisplay
	clang -framework CoreFoundation -framework CoreGraphics -framework IOKit src/DisplayGuard.c -o build/DisplayGuard

install: build
	bash service.sh install

uninstall:
	bash service.sh uninstall

.PHONY: status
status:
	@bash service.sh status
