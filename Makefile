SHELL := /bin/bash

.PHONY: build test acceptance benchmark lint format analyze app release

build:
	swift build

# Swift Testing, in parallel: every test makes its own temp folder and fakes.
test:
	swift test --parallel

# The bash script's bats suite against the binary, then both side by side on a
# fake home. Needs DOTFILES pointing at a checkout of the dotfiles repository.
acceptance:
	./Scripts/bats.sh
	RUN=1 ./Scripts/compare.sh

# The tool's report timed on a large fake home in a temp folder: the median
# of five runs.
benchmark:
	./Scripts/benchmark.sh

lint:
	./Scripts/lint.sh lint

format:
	./Scripts/lint.sh format

# SwiftLint's analyzer rules, which need a clean build's log: unused imports
# and declarations.
analyze:
	./Scripts/lint.sh analyze

app:
	./Scripts/package_app.sh release

release:
	./Scripts/build_release.sh
