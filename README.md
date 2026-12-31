<p align="center"><img src="docs/icon.png" width="128" alt="Daylight's icon: a sun rising behind a Dock"></p>

<h1 align="center">Daylight</h1>

<p align="center">Six small worlds for your Mac, each with its own desktop, its own Dock, and animals that live on it.</p>

<p align="center"><b>English</b> · <a href="README.vi.md">Tiếng Việt</a></p>

![Ridgeline: snowy peaks, a pine forest and a lake](docs/ridgeline.jpg)

Daylight draws its own Dock and desktop in place of the usual ones. Your apps stay the same, in the
same order. Around them there is a landscape, a clock that belongs in it, and a cat that naps on
whatever you use most.

## The themes

| | |
|---|---|
| ![Windowlight](docs/windowlight.jpg) **Windowlight**: a sunny corner with plants and books. A cat walks along your apps, washes, naps, and bats at the icon next door. | ![Shallows](docs/shallows.jpg) **Shallows**: palms and clear water, with the time drawn in the sand. Fish swim through the Dock, and dolphins jump over it. |
| ![Ridgeline](docs/ridgeline.jpg) **Ridgeline**: a lake below snowy peaks. Birds land on your apps, and icons rise from behind the hills when you point at them. | ![Citrus](docs/citrus.jpg) **Citrus**: an orange tree in the sun. Every app is a slice of fruit, visited by bees. |
| ![Canopy](docs/canopy.jpg) **Canopy**: deep in the woods. Apps grow along a vine where a squirrel nibbles acorns. | ![Dune](docs/dune.jpg) **Dune**: an oasis at dusk. A desert fox plays on your apps while a caravan passes behind them. |

## What it does

- **A Dock of its own.** Open, hide and quit apps, and drop files on an app, a folder or the Trash.
  It steps aside for full screen apps, and can hide until pointed at.
- **Apps in the scene.** Keep up to six apps on the desktop itself.
- **Icons your way.** Solid colors, real glass, or the originals.
- **Your own mix.** Combine any Dock with any scene, or your own picture, and save it as a theme.
- **Six cats.** Calico, Siamese, snow white, ginger, blue grey or tuxedo.
- **A way back.** *Restore Original Look* returns the Dock, wallpaper and appearance you had before.

![The Daylight window, with themes on the left and settings on the right](docs/window.jpg)

## Install

You need macOS 26 or later.

1. Download `Daylight.dmg` from the Releases page, open it, and drag Daylight to Applications.
2. Open Daylight. It isn't notarized by Apple, so macOS stops it the first time. Go to
   **System Settings > Privacy & Security**, scroll down, and click **Open Anyway**.
3. Pick a theme and click **Apply**. macOS asks to let Daylight control System Events, which is how
   it moves the macOS Dock aside and switches between light and dark.

### Everyday use

| To | Do this |
|---|---|
| Close the window and keep the Dock | <kbd>⌘Q</kbd>, <kbd>⌘W</kbd>, or the red button |
| Open the window again | Sun icon in the menu bar > **Open Daylight** |
| Start with your Mac | Sun icon > **Open with macOS** |
| Get the macOS Dock back | Sun icon > **Quit Daylight** |
| Undo everything | Sun icon > **Restore Original Look** |

The macOS Dock is never gone. While a theme is on it hides at the left edge of the main display.

### Uninstall

Choose **Restore Original Look** first, then quit Daylight and move it to the Trash. Its files are in
`~/Library/Application Support/Daylight`.

## Good to know

- The Dock doesn't show notification badges, minimized windows, or the extra commands some apps add to
  their Dock menu.
- It doesn't reserve space, so a zoomed window can reach behind it. Turn on **Hide until pointed at**
  if that gets in the way.
- Icons follow the order of your macOS Dock. To rearrange them, rearrange them there.
- macOS keeps a wallpaper for every Space and only lets an app change the one that is showing. Other
  Spaces change, or change back, the first time you visit them with Daylight open.
- Animals rest when Low Power Mode or Reduce Motion is on.

## Privacy

Daylight never connects to the internet and collects nothing. Everything it remembers stays on your Mac.

## Build it yourself

You need Xcode 26.

```sh
./install.sh    # build, test, and put the app in Applications
./package.sh    # make dist/Daylight.dmg for Apple silicon and Intel
```

Or open `Daylight.xcodeproj` and press Run.

### How it is put together

| Folder | What is in it |
|---|---|
| `Daylight/Model` | Themes, and what is saved |
| `Daylight/System` | Reading and changing macOS settings, and putting them back |
| `Daylight/Desktop` | The windows behind and above everything, the clocks, and full screen |
| `Daylight/Dock` | The Dock: where icons go, drag and drop, and what it stands on |
| `Daylight/Dock/Critters` | How each animal decides what to do, and moves |
| `Daylight/Dock/Living` | The Metal renderer, and the shapes that make up each animal |
| `Scenes` | The programs that rendered the six landscapes |

Everything you see was made in code, from the landscapes to the cats. There are no 3D models, stock
photos or outside libraries.
