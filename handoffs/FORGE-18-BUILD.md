# Rebuilding Port Royal with Night Watch

A local owner build uses Godot 4.7.2 stable, Git, Python, the existing art and music prerequisites, and the confirmed cumulative developer kit.

```
python tools/build.py --forge-kit "/path/to/Atmosphere-Forge-1.8.0-Night-Watch-Developer-Kit.zip"
```

The release workflow obtains `Atmosphere-Forge-1.8.0-Port-Royal-Runtime.zip` from the `forge-1.8.0-runtime` release in the private build-input repository. The full archive SHA-256 is `f1ed2d594e530edd83a2ccfb1ff0004806c2d92c3714ae2a759832e9d3d6bc42`. The private repository is `leo42066/port-royal-build-inputs`. The private orchestration workflow calls the game’s release workflow with a pinned game commit. GitHub gives that job temporary access to its own private repository. This path needs no personal token. To run the build directly in the game repository, set its Actions secret `PRA_FORGE_INPUTS_READ` to a fine-grained credential with read-only Contents on that one repository. Only the download step receives it. An authorized mirror can be selected with the repository variable `PRA_FORGE_180_URL`. The checksum is pinned in the workflow and is verified before extraction.

A maintainer can run the same build using a downloaded addon archive and `--forge-runtime <archive>` with the checksum in the environment. The builder verifies the complete ZIP first, then each of the required inputs in `release/forge18/files.json` and each output of the three game-specific adaptations. Earlier release inputs still provide the unchanged common assets. A missing Night Watch input stops the build.

The exact owner-development-kit SHA-256 is `f4fd19b6e4df3e2e2ab6b5e692875f6065ada4734017f2574d8a4bd469550bda`. This hash applies only to the developer kit.
