# Firmups Documentation

This repository contains the documentation needed for the firmups project in regard to academical work. This project has been done as part of the Master in Cyber Security by Carlo Kirchmeier. 

## Technology
For this documentation [typst](https://typst.app) is used as technology to create reproducible document output.

## Building
The Typst compiler and every Typst package the document imports are pinned through the Nix flake. The packages come from nixpkgs and are locked by hash in `flake.lock`, so no copies of them are kept in this repository.

- `nix build` compiles the document in the Nix sandbox without network access and writes it to `result/main.pdf`. A package that is not provided by the flake makes the build fail instead of being downloaded.
- `nix develop` opens a shell with the pinned `typst` and `tinymist`. Inside it `typst compile main.typ` and `typst watch main.typ` use the pinned packages, and so do editors started from that shell.

Without Nix any Typst 0.15 installation works as well. It downloads the exact package versions named in the `@preview` imports from Typst Universe on the first build.

New files have to be known to git (at least `git add -N <file>`) before `nix build` sees them.

To add a package, import it as `@preview/<name>:<version>` and add the matching `<name>_<major>_<minor>_<patch>` entry to `typst.withPackages` in `flake.nix`.
