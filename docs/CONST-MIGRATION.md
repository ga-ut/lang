# Migrate to Gaut constants

The pre-migration tree combines the local macOS native calls, Disk Map,
scanner and Playground work at the shared base. Preserve that tree before
removing any resources. The guide, apps and tests must build together.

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
