# Tools

These gates enforce exact allowlists for package capabilities, product `std` namespaces and services, native `ffi.symbols` and `windows: Link` entries, and per-file external C calls. They do not stop hostile obfuscated code, macro or linker tricks, or a lie inside an allowed function, allowed C file, or non-literal test path. Independent review by a different model family covers those limits.
