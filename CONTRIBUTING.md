# Contributing to subtoken

Thank you for helping. This guide says what you can send, how to build and test the extension, and what a change to the bundled model has to bring with it.

## What you can send

**Send these directly.** They need no discussion first:

- a bug report, with the smallest query that shows the problem and what `SELECT subtoken_version();` prints
- a bug fix, with a test that fails without it
- a documentation fix
- a test

**Open an issue first for a new feature or a change to the bundled model.** A new SQL function is a feature. Say what you are trying to do and why, and wait for a maintainer to agree before you write the code. A large feature that arrives without an issue may be closed without a review.

There is no similarity or nearest-neighbour function, on purpose. The [README](README.md#what-it-is-not-for) gives the reason.

**Ask for a dataset in open-analytics.** subtoken holds no datasets. Meridian publishes them from another repository, and its [issue forms](https://github.com/meridian-online/open-analytics/issues/new/choose) take requests and data errors.

**Report a security problem privately.** The [security policy](https://github.com/meridian-online/.github/blob/main/SECURITY.md) says how.

## Using AI tools

You may use AI tools. We do too. The change is still yours:

- Understand each line you send, and be ready to explain it.
- Run the tests yourself.
- Write the issue or pull request in your own words.
- If a reviewer asks how you used AI, say so.

We close fully automated submissions, and changes their author cannot explain.

## Set up

You need:

- **Rust**, the current stable release, with `rustfmt` and `clippy`.
- **The DuckDB command line tool, version 2.0.1 exactly**, on your `PATH`. The extension loads on that release only. Download it from [DuckDB's v2.0.1 release](https://github.com/duckdb/duckdb/releases/tag/v2.0.1), or point `make` at a copy elsewhere with `make check DUCKDB=/path/to/duckdb`.
- **Python 3 with PyYAML**, for the packaging and test scripts.

Then fetch the submodule, which holds DuckDB's build recipe for community extensions:

```sh
git submodule update --init --recursive
```

The model is already in the repository, so there is nothing else to download.

## Build and test

```sh
make extension         # builds build/subtoken.duckdb_extension
make check             # the main gate
make community-check   # the DuckDB community registry's own build, and checks on the result
```

A build you make is unsigned, so start DuckDB with `duckdb -unsigned` to load it.

`make check` runs formatting, clippy and the Rust tests. It then builds the extension, loads it into DuckDB and runs the SQL tests in `test/sql/`. It also checks that:

- nothing in the built extension can open a network socket
- the functions described in `README.md`, `description.yml` and the Rust module documentation are the ones DuckDB reports
- the SQL examples in `description.yml` run
- the quality figures in `README.md` and `description.yml` agree with each other and with the measurement they came from

Some changes need one more step:

| If you change | Also do this |
|---|---|
| a test, or code a test covers | Commit, then run `make mutation-check`. It breaks the code on purpose and fails unless the named test notices. It is slow, needs a clean working tree, and CI does not run it. |
| a function's name, arguments, result or description | Update `README.md`, `description.yml`, and the module documentation and `DOCS` table in `crates/subtoken-duckdb/src/lib.rs` together. |
| the DuckDB headers | Run `scripts/regenerate_v2_bindings.sh`, and do not edit `bindings.rs` by hand. A new DuckDB release has [its own checklist](README.md#moving-to-a-new-duckdb-release). |

CI runs the same checks on your pull request, on Linux, and also builds the extension for the registry's platforms other than macOS. macOS is built only for a release, so if you tested on a Mac, say so in the pull request.

## Changing the bundled model

The model is `potion-base-8M` at one fixed revision, compiled into the extension. Changing it, even to a newer revision of the same model, costs the people who use it: vectors from two models cannot be compared, so anyone who stored a column of them has to embed it again. It also makes the published quality figures out of date. So a change starts as an issue, and it needs a gain that is worth that cost.

Bring these to the issue:

- **A measured gain.** Run the comparison the current figures came from, `eval/static-embedding-map-fidelity/` in [meridian-online/finetype](https://github.com/meridian-online/finetype), against the present model, `all-MiniLM-L6-v2` and DuckDB's own BM25 search. Report the figures that got worse as well as those that got better.
- **The size.** Give the size of the weights and of the compressed extension. The weights are most of the download, and size is what ruled out the larger models in the same family.
- **The licence.** Link where the publisher states it, at the revision you propose. It has to allow us to redistribute the weights.
- **The source.** Give the publisher's repository and the full commit hash. A branch name such as `main` is not a fixed revision.

If a maintainer agrees, the pull request changes all of these together:

1. The files in `models/`, byte for byte as published, with the model card.
2. `SOURCE.md` beside them: the source, revision, licence, SHA-256 checksums, how you checked those against the publisher's own hashes, and why this model was chosen.
3. The model's name, revision, licence, checksums and file paths in `crates/subtoken-core/src/model.rs`.
4. The quality figures in `README.md` and `description.yml`, and their register in `scripts/check_quality_claims.py`, from the new measurement.
5. The tests that name the model, its revision or its vector width, and any others the new model turns red. Work out why each one changed before you update it.

Two checks fail if this is half done: a Rust test compares the files with their recorded checksums, and `make quality-claims` fails when the revision moves away from the one the figures were published for. Do not update a checksum or the recorded revision only to make a check pass.

## Before you open a pull request

- Run `make check` and `make community-check`.
- Keep it to one change, and say what it does and why.
- Read [REVIEW.md](REVIEW.md). It is the checklist we review against.
- Check the licence of each dependency you add. Permissive licences such as MIT, BSD and Apache-2.0 are fine. We do not accept GPL or AGPL dependencies. Name any other licence in the pull request so we can decide.

## Licence

There is nothing to sign. You keep the copyright in your work, and you offer it under this repository's [MIT licence](LICENSE).
