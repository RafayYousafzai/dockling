# Dockling

A small, soft desktop pet for the Mac. It lives on top of your Dock, climbs on your windows, types along with you and falls asleep when you leave. Free and open source, part of BarKit.

## What it does

- **Walks along the Dock and jumps on windows.** Move a window and the pet rides along. Close it and the pet drops back down.
- **Loves being touched.** Stroke it with the pointer, poke it, pick it up and throw it. It squashes, stretches and wobbles like a soft toy.
- **Copies you.** Every key you press is a tap on its tiny keyboard, every click a click on its tiny mouse. Type fast and the keys light up, sparks fly and the sunglasses come out.
- **Eats treats.** Every animal has its own favourite.
- **Sleeps when you're away,** with a nightcap on.
- **Has friends.** Keep up to three pets. They visit each other, say hello and nap side by side.
- **Four animals in six colours, a little orange Claude, three sizes,** and a bow, flower or scarf. Give it any name.

Click the cat in the menu bar, or right-click the pet, for treats and settings. The cat can be hidden from the menu bar in the settings. It never makes a sound.

The little orange Claude is an unofficial fan drawing. Claude belongs to Anthropic; Dockling is not affiliated with or endorsed by Anthropic.

## Privacy

Dockling needs no permissions and never goes online. It reads how many keys and mouse buttons were pressed, never which keys or what was clicked, and where windows are, never what is in them.

## Build

Needs macOS 15 or newer and Xcode.

```sh
swift test
./Scripts/build_app.sh   # makes build/Dockling.app
```

`DOCKLING_SHEETS=<folder> swift test` also saves picture strips of the pet's poses and movements.
