# Scenes

The landscapes behind Daylight's themes. Each is modelled and lit in a Metal shader, and
rendered once into a picture that ships in `Daylight/Art/Pictures`.

- `Outdoors.metal`: the lake, the beach, the oasis and the woods
- `Closeups.metal`: the orange tree and the sunny room
- `render.swift`: turns one scene into a PNG

```sh
swiftc -O render.swift -o /tmp/render
/tmp/render ridgeline 960 600 1 /tmp/look.png          # a quick look
/tmp/render ridgeline 3840 2400 2 /tmp/ridgeline.png   # the real thing, a minute or two
sips -s format heic -s formatOptions 92 /tmp/ridgeline.png --out ../Daylight/Art/Pictures/ridgeline.heic
```

`ridgeline` and `dune` also need a mask, which puts the clock behind the land. Add `mask` as a
last argument, and save it as `ridgeline-mask.heic`. Raise `version` in `WallpaperFile.swift`
after changing a picture, so Macs that already have the old one get the new one.
