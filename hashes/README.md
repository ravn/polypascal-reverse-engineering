# Hash manifest

Record SHA-256 hashes for original disk images, extracted compiler/runtime files, test sources, and generated COM files. Keep originals read-only.

- `org.json` — inventory of the as-received `org/` artefacts (PPAS.COM, PPAS.ERM, PRIMES.PAS) with size, SHA-256, and provenance status. Regenerate it whenever `org/` changes; do not edit `org/` itself.
- `../MANIFEST.json` — regenerated SHA-256 snapshot of docs, tools, `hashes/`, and `org/`.
