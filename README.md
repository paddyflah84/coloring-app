# SquiggleWords

A colouring and letter-tracing app for children aged 3-5. Built with Flutter for Android, and works entirely offline.

- 73 pictures in Farm, Zoo, Pond, Trains and Machines, 14 colours and 12 patterned markers (night sky, rainbow, tiger and more).
- The picture's name sits underneath in dots. Trace a letter for a burst of stars; finish the word for a big hooray.
- Colouring is saved automatically. Tap the star when a picture is finished to keep a copy in **My pictures** and start the same picture again.

## Putting it on a phone

1. Turn on **Developer options** (tap *Build number* 7 times in *About phone*), then **USB debugging**.
2. Plug the phone in and accept the prompt on its screen.
3. From this folder:

```powershell
flutter devices          # the phone should be listed
flutter run --release    # builds, installs and starts the app
```

The app stays on the phone afterwards.

## For grown-ups

Hold the gear in the gallery for **three seconds** to open settings.

| | Little ones | Big kids |
|---|---|---|
| Marker | Stays inside the part where it started | Draws anywhere |
| Fill bucket | On | Off |
| Tracing | Very forgiving | Needs more care |

The fill bucket, sounds and speech can also be switched separately. To wipe a picture, tap the bin. Undo brings it back until you leave the picture.

**My pictures:** open a kept picture and tap the arrow to save it to the phone's Photos (album "SquiggleWords"), to share or print from there. To delete a kept picture, hold its bin for three seconds.

**Keeping a child in the app:** Android's app pinning does this. Search Settings for "App pinning" and turn it on, then open recent apps, tap the app's icon and choose *Pin*.

## Adding pictures

See [docs/ART_PROMPT.md](docs/ART_PROMPT.md).

## Developing

```powershell
flutter analyze
flutter test
node tool/make_art.mjs      # regenerate the starter pictures
node tool/make_sounds.mjs   # regenerate the sounds
powershell -ExecutionPolicy Bypass -File tool/make_icon.ps1   # regenerate the app icon
```

| Folder | What is there |
|---|---|
| `lib/art` | Loading pictures and finding their areas |
| `lib/paint` | Brushes, patterns, painting, saving |
| `lib/trace` | Letter shapes and tracing |
| `lib/celebrate` | Effects, sounds and speech |
| `lib/pages` | Screens |
