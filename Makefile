# Convenience targets. Override the profile with e.g.  make test PROFILE=test   (no docker)
PROFILE ?= test,docker

.PHONY: install test nftest clean testdata

install:
	./install.sh --with-nf-test --with-seqkit

test:
	nextflow run . -profile $(PROFILE)

nftest:
	nf-test test --profile $(PROFILE)

testdata:
	./scripts/make_test_data.sh

clean:
	rm -rf work .nextflow* results results_test .nf-test
