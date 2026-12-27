# Migrate to Gaut constants

The preserved tree at `e450df5` combines the local macOS native calls, Disk Map,
scanner and Playground work at the shared base. The guide, apps and tests must build together.

1. Teach the shared frontend to resolve module constants and byte lengths.
   Keep word semantics, explicit memory, the primitive set and effects.
2. Build a transition compiler with the existing compiler. Keep its inputs
   in the old grammar until the transition succeeds.
3. Move every checked-in TSV to named Gaut declarations or executable Gaut
   source. Move the canonical inventories and update their consumers and
   references in the same change. Retire the separate text bank.
4. Reproduce the retained artifacts, check the networkless resident fixed
   point, four profiles, regression inventory, native apps and browser.
   Generated intermediate compilers and pages remain outside the repository.


## Updating an application

Replace the old project text entry with an ordinary module such as
`text = strings.gaut`. Replace each text row with `const key = "value";`.
Use `text.key` for the address and `text.key.size` for the number of bytes
before the final zero. Remove the old address and length calls. Pass the
length directly to `host.write`. Copy the bytes into an explicit memory
block when a platform operation needs writable storage.

Numeric constants accept unsigned decimal and lowercase hexadecimal
literals. The [language guide](GAUT-SPEC.md#62-module-constants) describes
the common rules. The [macOS import adapter](HOST-TOOLS.md#macos-function-imports)
reads a module of string declarations through the same decoder and still
checks symbol signatures. The cache regenerates automatically on the first
build with this compiler.

## Bootstrapping

The transition compiler can be built with the preserved compiler while
the compiler's own diagnostics still use their previous representation.
The retained compiler can then compile its diagnostic strings from ordinary
Gaut declarations. The distribution includes the final compiler only.
