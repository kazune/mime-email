.PHONY: test check lint fmt-check doc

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
