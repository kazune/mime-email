.PHONY: test check lint fmt-check doc check-deps check-dev-deps install

PREFIX ?= /usr/local

runtime_tools := bash basename base64 cat date fold iconv tr
development_tools := bats shellcheck shfmt shdox chmod cmp mkdir sed

define check_tools
	@status=0; \
	for tool in $(1); do \
		if ! command -v "$$tool" >/dev/null 2>&1; then \
			printf 'Missing required tool: %s\n' "$$tool" >&2; \
			status=1; \
		fi; \
	done; \
	if ! command -v file >/dev/null 2>&1; then \
		printf 'Missing optional tool: file\n' >&2; \
	fi; \
	exit "$$status"
endef

test:
	bats test

check: lint fmt-check test

lint:
	shellcheck bin/mime-email test/mime-email.bats

fmt-check:
	shfmt -d bin/mime-email test/mime-email.bats

doc:
	shdox check bin/mime-email
	shdox fmt -d bin/mime-email
	shdox generate bin/mime-email >docs/mime-email.md

check-deps:
	$(call check_tools,$(runtime_tools))

check-dev-deps:
	$(call check_tools,$(runtime_tools) $(development_tools))

install:
	install -d "$(DESTDIR)$(PREFIX)/bin"
	install -m 755 bin/mime-email "$(DESTDIR)$(PREFIX)/bin/mime-email"
