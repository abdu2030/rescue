# Map Packages v1

How the map of an area gets onto a phone, and how the app draws it, so that it is there without internet (MAP-001, MAP-005, MAP-007).

The rules for the file are implemented twice: in `backend/src/protocol/map-file.ts`, and in `lib/features/offline_maps/domain/map_file.dart`. Both read `docs/protocol/fixtures/map-file.v1.json` in their tests.

## The Idea

- **A map package is one file** with everything for one area. There is nothing to unpack, and nothing that could be there by half.
- **The signed record about it is its manifest.** The plan has an address of its own for that, `GET /api/mobile/maps/manifest`. It is not needed: `download.published.v1` in `public-records-v1.md` already tells every phone which maps there are, and a phone can check it by itself.
- **The file needs no signature.** The record has its size and its hash. So it does not matter who hands the file over.
- **A phone shows a map only after it compared every byte.** Until then the map before stays.

## The File

[PMTiles](https://github.com/protomaps/PMTiles/blob/main/spec/v3/spec.md), version 3, with vector tiles. MapLibre reads it from the storage of the phone. Its own offline regions do not work with such a file, so the app loads it itself.

Server and phone take only a file that a phone can draw:

| Part of the first 127 bytes | Rule |
| --- | --- |
| Name and version | `PMTiles` and 3 |
| The four places: first list, words, more lists, tiles | Inside the file and after the first 127 bytes. The first list and the tiles are not empty |
| First list | Ends within the first 16,384 bytes |
| Both kinds of packing | 1 (none) or 2 (gzip) |
| Kind of tiles | 1 (vector) |
| Zoom | The lowest is not above the highest, and that is 22 at most |
| Borders | West before east, south before north, and on the earth |

This is a quick look. That the content is right is known from the hash, and that it is a good map only from whoever made it.

## The Record

See "Maps and Languages" in `public-records-v1.md`. For a phone this counts:

| Field | Meaning |
| --- | --- |
| `downloadId` | The area. Its name can change, and this cannot |
| `version` | A higher number is a newer map. The phone compares nothing else |
| `madeOn` | The day of the data in it. The app shows its age, and asks for an update when it is 30 days old (MAP-005) |
| `endsOn` | The last day on which the map is still loaded. A saved one works after it, with a warning |
| `bytes`, `sha256` | Of the whole file |
| `path` | Where the file is on this server |

## Loading: `GET /api/mobile/downloads/<path>`

Open to everybody, like the record.

- **The phone always asks for a part**, from the first time on: `Range: bytes=<what it has>-`.
- It believes only `206` with exactly the `Content-Range` that it asked for, with the size from the record. Everything else counts as no answer: the sign-in page of a Wi-Fi network, the beginning once more, or a file of another size.
- It never stores more than the announced bytes, and never follows to another address.
- When nothing arrives for a minute, the line counts as broken.
- The server gives only files that a current record names. So a map that was taken back is gone at once, and nobody can look around in the folder. Everything else is `404`, and `416` after the end of the file.
- Everybody gets the same file, so stores on the way may keep it for a day.

## Publishing a Map

1. Put the file into the folder for downloads (`RESCUEMESH_DOWNLOADS_DIR`). **Each version needs a name of its own**, because phones may still be loading the one before.
2. Publish the record with `npm run record`, without `bytes` and `sha256`. The command reads the file, and adds both.

The command refuses a file that is not there, one that no phone can draw, and another file for the same area without a higher `version`.

**To go back to an older map on all phones**, publish the older file with a higher `version`. Removing the record does something else: it says that the map is wrong, see below.

Take the old file out of the folder when nobody needs it any more. Nothing deletes it.

## On the Phone

`MapDownloads` decides, and `StoredMaps` stores. The files are in `<application support>/rescuemesh/maps`, and the table `saved_maps` says what each one is for, see `docs/persistence/local-schema.md`.

A map of an area is in one of these states, and at most one is in each:

| State | Meaning |
| --- | --- |
| `loading` | A part of it is here |
| `active` | The map that the app shows |
| `earlier` | The one before, to go back to |
| `damaged`, `returned` | Only a note: this version is not loaded again by itself |
| `withdrawn` | Only a note: the server took back the active one |

### What Loads, and When

- **Nothing before a person wants the map of an area.** From then on the phone also updates it by itself.
- **Over Wi-Fi.** Over mobile data only after a question that names the size. The permission is for this one file. It ends when a newer version takes its place, and when the file was damaged and has to come again. A network counts as mobile data as long as Android does not say that it is free.
- One map after the other: first what a person asked for, then updates.

| | A person asked for it | An update by itself |
| --- | --- | --- |
| The app is behind other apps | Goes on as long as Android lets it | Ends the file that is loading, and begins nothing |
| Battery, without a charger | Down to 10 % | Down to 20 % |
| Room that stays free | 200 MB | 500 MB |

- The phone looks at battery, room, and network before it begins, and after every 4 MB. When there is too little room, the earlier maps go first.
- **After a break it goes on with the next byte.** What is safe on the disk is noted after every 4 MB and at each break. When the phone goes off, it loses at most that.
- The pauses after a problem are the same as in `synchronisation-v1.md`. They end when there is internet again, and when the person presses "Go on".
- A newer version replaces one that is still loading, because the server may not have the other file any more.
- A phone that does not know the date loads every map, because it cannot know which ones ended.

### Checking and Changing

1. The length, and the first 127 bytes as above.
2. SHA-256 of the whole file, beside the work of the screen.
3. Only then one transaction: the active map becomes `earlier`, and the new one `active`. No file gets another name. So whenever the phone goes off, there is the map before or the one after, and never half of one.

**A file that is not what the record says is never shown.** It is deleted and loaded once more from its beginning, but not over mobile data. When it is damaged again, the phone gives up, says so, and keeps the map that it has. It does not try this version again by itself.

### Going Back

- For seven days, or until its room is needed, a person can use the earlier map again. It is compared with its hash once more. The newer one is deleted, and not loaded again by itself. The next version is.
- At every start the phone looks at the length and the first bytes of the active map. When it is broken, the phone goes back by itself. Without an earlier map it loads the same one again.

### When the Server Takes a Map Back

The record is gone, and the phone knows the complete list:

- What is loading ends, and is deleted.
- **The active map stays for seven days, with a warning that it may be wrong.** Otherwise one mistake on the server could take the maps away from everybody, in the middle of an emergency and without internet. When the record comes back in this time, the warning goes.
- After that it is deleted.

An empty list that is not complete takes nothing back.

## Drawing the Map

`packages/rescue_map` draws the file with MapLibre Native for Android. It gets a style, signs, and places from the app, and knows nothing about emergencies.

- **Nothing comes from the internet.** The style names two addresses: the file on this phone, and the letters inside the app. `map_style_test.dart` fails when there is a third one.
- **The parts of the map are those of the [Protomaps basemap](https://docs.protomaps.com/basemaps/layers), version 4.** A file with other names for its layers is accepted, because the quick look does not see that, and shows only the signs. So look at a new map on a phone before you publish it.
- The letters are Noto Sans for Latin and Amharic. A name in other letters is shown in English, or not at all. With the app in Amharic, Amharic names come first.
- Signs of places that are too near to each other become a group with a number. **Dangers are never in a group,** because a number does not say "flood". They also stay visible at every size.
- The map is there only while somebody sees its page. So it needs no memory and no battery behind other pages.
- When a phone cannot draw a map, the page says so and shows all places as a list. Without any saved map it is the same.
- "© OpenStreetMap" is always visible on the map, as its licence wants.

## Who Can See What

- The files are public and not encrypted. Which maps are saved is in the encrypted storage. Somebody with full access to the files of the phone can see it from the maps.
- The server sees the internet address of the phone and which map it loads. It writes nothing down about it. The app says so under "What this phone keeps".

## Fixture

`map-file.v1.json` holds the smallest map that both sides take, with one tile, and a list of changes of which each one makes it a file that nobody can draw.

## Known Limits

- The map has been drawn on no real phone yet. The steps are in `docs/testing/android-device-matrix.md`. The tests of the app look at the style, the signs, and the places, but have their own simple ground.
- There is no way along roads. The app shows a straight line, and says that roads may be blocked.
- The letters need 1.4 MB in the app, for both weights.
- Loading ends when Android ends the app. It goes on at the next start.
- A map that gets damaged on the disk later, without changing its length or its first bytes, is noticed only when somebody goes back to it. Comparing the whole file at every start would take seconds and battery.
- An update loads the whole file again, also when little changed.
- A hot phone, and the battery saver of Android, do not stop loading yet. Only the level of the battery does.
- There is no list of areas by distance, because the phone does not know where it is.
- Limits for each internet address belong in front of the server. A map is large, and nobody has to sign in for it.
