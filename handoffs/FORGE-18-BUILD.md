# Rebuilding Port Royal with Night Watch

A local owner build uses Godot 4.7.2 stable, Git, Python, the existing art and music prerequisites, and the confirmed cumulative developer kit.

```
python tools/build.py --forge-kit "/path/to/Atmosphere-Forge-1.8.0-Night-Watch-Developer-Kit.zip"
```

The game release workflow reads the repository variables `PRA_FORGE_180_URL` and `PRA_FORGE_180_SHA256`. The first should be a runner-accessible HTTPS URL authorized by the weather developer for the addon archive, with `addons/atmosphere_forge/` and `voyage/data/` at the archive root. The second must be the SHA-256 of those exact archive bytes. The downloadable standalone example contains an EXE and PCK and has a different layout.

A maintainer can run the same build using a downloaded addon archive and `--forge-runtime <archive>` with the checksum in the environment. The builder verifies the complete ZIP first, then each of the required inputs in `release/forge18/files.json` and each output of the three game-specific adaptations. Earlier release inputs still provide the unchanged common assets. A missing Night Watch input stops the build.

The exact owner-development-kit SHA-256 is `f4fd19b6e4df3e2e2ab6b5e692875f6065ada4734017f2574d8a4bd469550bda`. This hash applies only to the developer kit.
