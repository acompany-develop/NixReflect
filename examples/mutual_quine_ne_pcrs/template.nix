let
  # Inline the platform library so the transpiled project needs no imports.
  project = file: "(${builtins.readFile file})\n(${builtins.readFile ../nitro/platform.nix} // ${builtins.readFile ./rebuild.nix})";
in
[
  { node-id = "__ENCLAVE1"; code = project ./enclave1.nix; }
  { node-id = "__ENCLAVE2"; code = project ./enclave2.nix; }
]
