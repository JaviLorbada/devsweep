# Design

How the app uses color and motion. The window itself is in the README's
screenshot, and [architecture.md](architecture.md) has how it's built.

## Families and colors

Five families, five hues; each family's items are steps of its hue, largest
first from darker to lighter. Items added to a family later took the darker
steps, so the ones already there kept their colors, and every family still
clears 2:1 at its faintest step on the card, in both appearances. Beyond about seven colors, neighbouring
classes stop being told apart. Colors are for marks only: dots, rings, bars
and cells. Everything else uses system materials and semantic colors. Every
segment also has a labeled legend row and a table row, which is what makes
the three light hues below 3:1 on white acceptable. Muted text has its own
color, 4.6:1 or more on every surface.

With Increase Contrast on, `ChartContrast` draws the charts stronger: faded
segments (not selected, waiting, measuring, not measured, cleaned) keep
more of their color, the ring's segments sit further apart, and each block
takes an edge in a deeper shade of its hue, 3:1 or more against the card
even for the light hues. Muted text darkens to 7:1 or more.

| Family | Dark | Light | Items, darker to lighter |
|---|---|---|---|
| Xcode | `#3987E5` | `#2A78D6` | DerivedData, Old Device Support, Simulators, Xcode build folders, Device install cache |
| Swift packages | `#D95926` | `#EB6834` | SwiftPM package cache, `.build` folders |
| Homebrew | `#199E70` | `#1BAF7A` | Homebrew |
| npm | `#C98500` | `#EDA100` | `node_modules` folders, npm cache |
| Other tools | `#D55181` | `#E87BA4` | Cargo `target` folders, Pods folders, Tool caches, Gradle build folders |

The per-item steps are in `Sources/PengkiApp/Views/Style/Palette.swift`.

## The scan

Items fill in as they are measured. Unmeasured segments are drawn in a
faint tone so the ring is whole from the start; the total, the sidebar and
the disk meter count up live; the blocks slide into place over 0.4 seconds;
the rows being measured lead the list, so their counts show without
scrolling, pulse, and slide to their place by size once measured. With
Reduce Motion on, all of it stands still.
