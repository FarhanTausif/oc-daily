.PHONY: install uninstall lint test check

install:
	./install.sh

uninstall:
	./uninstall.sh

lint:
	shellcheck -x bin/oc-daily lib/queries.sh install.sh uninstall.sh tests/run.sh tests/fixtures/make-db.sh

test:
	./tests/run.sh

check: lint test