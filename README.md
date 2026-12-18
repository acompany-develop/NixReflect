# NixReflect

![SemVer](https://img.shields.io/badge/NixReflect-0.1.0-white)
![Python Version](https://img.shields.io/badge/Python-3.12-blue)
![Nix](https://img.shields.io/badge/Nix-flakes-5277C3)
[![License](https://img.shields.io/badge/License-MIT-red)](/LICENSE)

A transpiler for mutually-referential reflective programming in **Nix** — the Nix-targeting sibling of [PyReflect](https://github.com/acompany-develop/PyReflect).
The transpiler is implemented in Python and is available as a library (`nixreflect`) and a command-line tool (`nixreflect`); its *output* is a set of mutually-referential standalone `.nix` files.

## Overview

NixReflect is a transpiler that makes *mutually-referential* programs — programs made of several nodes — possible.
Every node can reference the source code of itself and of the other nodes, without relying on any external source (e.g. file, stdin, registry).

Naïvely embedding each node's code inside the others has no solution — it is a fixed-point problem with an infinite regress.
**Kleene's second recursion theorem** dissolves it: instead of the code itself, each node embeds a *code generator* together with its input data, from which the exact code of every node (itself and its peers) can be reconstructed intrinsically.
For the full background, see [PyReflect's README](https://github.com/acompany-develop/PyReflect#readme) — NixReflect is the same construction with Nix as the target language.

Because the generated nodes are Nix expressions, and Nix builds are deterministic functions of their sources, the reflection extends beyond source code: a node can intrinsically derive any *reproducible build artifact* of its peers — hashes, container layers, or (see below) AWS Nitro Enclave images and their measurements.

## Install

```bash
uv pip install git+https://github.com/acompany-develop/NixReflect
```

This exposes the `nixreflect` command and the importable `nixreflect` package.
Alternatively, with Nix:

```bash
nix run .#nixreflect -- TEMPLATE.json OUTPUT_DIR
```

## Usage

### Library API

```py
from nixreflect import parse_template, transpile

with open(path, encoding="utf-8") as f:
    # Read
    text = f.read()
    # Parse
    template = parse_template(text)
    # Transpile
    nodes = transpile(template)
```

### Transpiler CLI

```bash
# Input from file
nixreflect TEMPLATE.json OUTPUT_DIR

# Input from stdin
cat TEMPLATE.json | nixreflect - OUTPUT_DIR
```

It writes one file per node (`node_<id>.nix`) with a `manifest.json` mapping node-id to filename.

## Transpiler details

The template format, the transformation, and the framework API are the same as [PyReflect's](https://github.com/acompany-develop/PyReflect#readme), with `__nixreflect_*__` in place of `__pyreflect_*__` — see there for the full specification.
The Nix-specific differences:

- A `code` body must be a single **Nix expression**; it becomes the emitted file's result expression.
  Node-id tokens are rewritten into the function application `(__nixreflect_render__ "<target-node-id>")`.
- Where PyReflect embeds the template as a Base64 blob decoded at runtime, NixReflect embeds the JSON text directly as a string literal (`__nixreflect_DATA__`) — pure Nix has no Base64 decoder, but `builtins.fromJSON` is built in.
  The framework's `__nixreflect_nix_str__` mirrors the transpiler's string-literal escaping exactly, which is what makes the reconstruction byte-exact.

## Example code

Every example includes a ready-to-use `template.json` for the CLI.
To edit an example, follow the file references in its `template.nix`.
For example, [mutual_quine/template.nix](examples/mutual_quine/template.nix) associates `__NODE1` with [node1.nix](examples/mutual_quine/node1.nix) and `__NODE2` with [node2.nix](examples/mutual_quine/node2.nix).
Each file contains a Nix expression with its placeholders intact.

After editing a program, run the [converter](examples/generate-templates.sh) from the repository root. It requires Bash, Nix and jq.

```bash
./examples/generate-templates.sh          # regenerate every template.json
./examples/generate-templates.sh --check  # compare without writing
```

The converter evaluates each `template.nix` to read the node files as text.
NixReflect then expands the placeholders when you transpile the resulting JSON.
For the three examples below, rerun the corresponding transpilation command after editing and include the regenerated `node___*.nix` files with your changes.
For Nitro, [regenerate both standalone projects](#standalone-nitro-projects) from the updated JSON.

### quine

Single node that evaluates to its own code.

```bash
# Transpile
nixreflect examples/quine/template.json examples/quine/

# Run Node: Display its own code
nix eval --raw -f examples/quine/node___NODE.nix

# Verify
nix eval --raw -f examples/quine/node___NODE.nix | diff - examples/quine/node___NODE.nix
```

### mutual_quine

Two nodes, each of which evaluates to the other's *SHA-256 digest*.
The peer value is obtained intrinsically — node 1 reconstructs node 2's source from its own embedded data and hashes it, and vice versa — so node 1's self hash equals the value node 2 reports as its expected peer reference, and vice versa.

```bash
# Transpile
nixreflect examples/mutual_quine/template.json examples/mutual_quine/

# Run Node 1: Display the SHA-256 digest of Node 2
nix eval --raw -f examples/mutual_quine/node___NODE1.nix; echo
# Run Node 2: Display the SHA-256 digest of Node 1
nix eval --raw -f examples/mutual_quine/node___NODE2.nix; echo

# Verify
sha256sum examples/mutual_quine/node___*.nix
```

### trinity_quine

A variant of `mutual_quine` with three nodes wired into a cycle: node 1 yields node 2's digest, node 2 yields node 3's, node 3 yields node 1's (1 → 2 → 3 → 1).
It demonstrates that the transpiler handles arbitrary n-node reference graphs, not just the symmetric two-node case.

```bash
# Transpile
nixreflect examples/trinity_quine/template.json examples/trinity_quine/

# Run Nodes
nix eval --raw -f examples/trinity_quine/node___NODE1.nix; echo
nix eval --raw -f examples/trinity_quine/node___NODE2.nix; echo
nix eval --raw -f examples/trinity_quine/node___NODE3.nix; echo

# Verify
sha256sum examples/trinity_quine/node___*.nix
```

### Standalone Nitro projects

Each NixReflect output in the Nitro examples is a complete, separately buildable `default.nix`. It defines the project's image, executable, build recipe and pinned Nitro dependency.
You can copy a single project to a different repository. On a Linux build host with flakes enabled, try the following from the repository root.

```bash
project=$(mktemp -d)
cp examples/mutual_quine_ne_pcrs/projects/enclave1/default.nix "$project/"
(cd "$project" && nix build -f ./default.nix eif)
nix eval --raw -f "$project/default.nix" peerSource | cmp - examples/mutual_quine_ne_pcrs/projects/enclave2/default.nix
```

The last command uses the second project only as a comparison target.
The first project's `peerSource` reconstructs the second project's *entire file*, including the expression that reconstructs the first project.
That cycle is where the fixed point matters. Each executable has a fixed entrypoint and takes no role parameter.

| Example | Publisher | Auditor |
| --- | --- | --- |
| [Source digests](examples/mutual_quine_ne_sha/README.md) | [enclave1.nix](examples/mutual_quine_ne_sha/enclave1.nix) prints checksums of the auditor project. | [enclave2.nix](examples/mutual_quine_ne_sha/enclave2.nix) checks the return reference and reports the publisher's digests as JSON. |
| [Reference PCRs](examples/mutual_quine_ne_pcrs/README.md) | [enclave1.nix](examples/mutual_quine_ne_pcrs/enclave1.nix) rebuilds the auditor EIF and prints its PCR document. | [enclave2.nix](examples/mutual_quine_ne_pcrs/enclave2.nix) checks the return reference before rebuilding the publisher and reporting each PCR. |

To change a project, edit its `enclave1.nix` or `enclave2.nix` input.
The template includes [platform support](examples/nitro/platform.nix) as source text before transpilation.
Run the following commands with Python 3.12 or newer to refresh the generated files.

```bash
./examples/generate-templates.sh
out=$(mktemp -d)
for example in examples/mutual_quine_ne_{sha,pcrs}; do
  PYTHONPATH=src python3 -m nixreflect "$example/template.json" "$out"
  cp "$out/node___ENCLAVE1.nix" "$example/projects/enclave1/default.nix"
  cp "$out/node___ENCLAVE2.nix" "$example/projects/enclave2/default.nix"
done
```

The projects build independently after generation. A change to either input requires regenerating **both** files so the embedded references describe the same revision.
The top-level flake exposes the committed projects' builds and runs cross-project checks through [integration.nix](examples/nitro/integration.nix).

## Tests

All examples are covered end to end by flake checks ([`examples/checks.nix`](examples/checks.nix)), run in CI on every push:

```bash
nix flake check -L
```

The `template-drift` check compares every bundled `template.json` with fresh converter output.
For `quine`, `mutual_quine` and `trinity_quine`, the checks compare the generated files with the committed copies and verify self-reproduction or peer digests.

For both Nitro examples, the checks compare fresh output with each standalone `default.nix` and check that the executables differ. They also add an unrelated node at the start of the template and verify that each program still reconstructs its intended peer.
The Linux checks also run the actual entrypoints against each image's rootfs.
They compare the reconstructed source and both digests (`_sha`) or the reconstructed source, PCRs and exact EIF bytes (`_pcrs`) against the peer's build without requiring Nitro hardware.
