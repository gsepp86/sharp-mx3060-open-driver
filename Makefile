VERSION  ?= 1.8.0
PREFIX   ?= /usr/local
CUPS_FILTER_DIR ?= /usr/lib/cups/filter
NAME      = sharp-mx3060-open-driver-$(VERSION)
FILES     = README.md README.it.md LICENSE Makefile docs ppd filter presets scripts windows tools

.PHONY: all help install uninstall dist lint clean

all: help

help:
	@echo "targets:"
	@echo "  make install           install the CUPS filter (needs root)"
	@echo "  make uninstall         remove the CUPS filter"
	@echo "  make dist              build $(NAME).tar.gz"
	@echo "  make lint              check the PPD and the Python syntax"
	@echo "  make print-version     print the version"
	@echo "  make clean             remove build output"

print-version:
	@echo $(VERSION)

install:
	install -m 0755 filter/sharp-mx3060-filter $(CUPS_FILTER_DIR)/sharp-mx3060-filter
	@echo "filter installed in $(CUPS_FILTER_DIR)"
	@echo "now run: scripts/install-linux.sh --host <printer address>"

uninstall:
	rm -f $(CUPS_FILTER_DIR)/sharp-mx3060-filter

dist:
	tar czf $(NAME).tar.gz $(FILES)
	@echo "$(NAME).tar.gz"

lint:
	@python3 tools/check-ppd
	@python3 -m py_compile filter/sharp-mx3060-filter tools/sharpctl tools/check-ppd tools/sharpwindow
	@echo "python syntax ok"
	@rm -rf filter/__pycache__ tools/__pycache__

clean:
	rm -f $(NAME).tar.gz
	rm -rf filter/__pycache__ tools/__pycache__
