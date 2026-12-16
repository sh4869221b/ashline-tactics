# Rights and source inventory

Original ASHLINE code, artwork, game content and audio are under the [MIT license](LICENSE). The items below retain their own licenses. Keep this document and the LICENSES directory with the binary distribution.

The original music *Long Passage*, harbour ambience, rain, interface and movement sounds are synthesized by the game in `game/view/composer.gd` and `game/view/sound.gd`. No samples are required.

## Runtime

* [Godot Engine 4.7.2 stable](https://github.com/godotengine/godot/releases/tag/4.7.2-stable), official non-Mono Linux x86_64 template. MIT and bundled components. See [Godot license](LICENSES/GODOT-LICENSE.txt) and [complete upstream copyright and third party notices](LICENSES/GODOT-COPYRIGHT.txt) from tag `4.7.2-stable`. The exact release URLs and SHA-256 checksums for the archives and extracted binaries are in [tools/engine.py](tools/engine.py). No engine modifications.
* [Barlow Condensed Bold](https://github.com/google/fonts/blob/99c71a05dd6b9e1224bd42d3ecef52ad91f72f65/ofl/barlowcondensed/BarlowCondensed-Bold.ttf) by The Barlow Project Authors. Unmodified. SHA-256 `e476562ec9c1e16cf16475895b511f08c804f438cc9a9f80a44ea50a0eeb5b65`. [SIL OFL 1.1](LICENSES/BarlowCondensed-OFL.txt).
* [Noto Sans JP](https://github.com/google/fonts/blob/99c71a05dd6b9e1224bd42d3ecef52ad91f72f65/ofl/notosansjp/NotoSansJP%5Bwght%5D.ttf) by Adobe. Source SHA-256 `c2f3b4d463500a2ddcd3849cded1fceeb9fd6d1c32e6cbecd568453ba50fc68f`. A static subset at weight 550, renamed Harbor UI, is distributed under [SIL OFL 1.1](LICENSES/NotoSansJP-OFL.txt). The reserved name is not used for the derived typeface.

## Build and development tools

The fonts and attribution files are committed. No font download or Python dependency installation is part of the game build. Maintainers adding new characters may optionally regenerate the subset with FontTools and `python3 tools/font_subset.py /path/to/NotoSansJP.ttf`. GitHub Actions uses the pinned revisions in the workflow. These build tools are not packaged with the game.
