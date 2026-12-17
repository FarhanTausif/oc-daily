.PHONY: install uninstall lint

install:
	./install.sh

uninstall:
	./uninstall.sh

lint:
	shellcheck bin/oc-daily lib/queries.sh install.sh uninstall.sh
