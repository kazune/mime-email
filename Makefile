.PHONY: test doc

test:
	bats test

doc:
	shdox check bin/mime-email
	shdox fmt -d bin/mime-email
	shdox generate bin/mime-email >docs/mime-email.md
