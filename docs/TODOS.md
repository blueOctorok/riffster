# Riffster end to end

Check these off in order. The product decisions live in `PROJECT_ROADMAP.md`. Do not pull in Proven or `resume-wallet`.

## The owner's test of the 14 December download

Set up first: the Supabase sign-in email shows the code (`{{ .Token }}`), and the three settings are on Vercel (they are named in `riffster-site/README.md`). Then do this list once on bass and once on guitar, in order.

- [ ] Sign in with the emailed code. Close the app, open it, and the address is still on the rail.
- [ ] Build a song with a band, name it, save it. Open it from the Library with the pencil, change it, save again.
- [ ] Paste a tab from Open on Songs and play it.
- [ ] Open a file: a Guitar Pro file, and a MusicXML file if one is to hand. A part for the other instrument is refused and says which to switch to.
- [ ] Every Practice page, a few chips on each.
- [ ] One generation of each kind in Create: a lick, a riff, an exercise, a song. Then the row under "With the open song".
- [ ] A song by name, as a version. It is the one that most needs ears.
- [ ] Close the app, delete the `library` folder beside the settings, open the app, sign in, and see the songs come back.

## Bass first: the nine stages

Since 2026-11-11 this section is the order of work. The numbered sections further down are the earlier guitar-first list. They are kept for their history, and their open items are picked up by the stage named here.

### Stage 1: The play area

- [x] Bass or Guitar chooser on first launch, saved, with a switch at the top (on the rail since Stage 3). A bass warm-up on four strings.
- [x] One theme file for colors, type, and timings. Instrument Serif and Instrument Sans ship in the app.
- [x] The stage is its own widget. Only the notes layer repaints each frame.
- [x] The song rests one bar before its first note, and Play counts one bar in. Pause, the slider, and a loop each have a rule for the count.
- [x] Fretboard look: wood grain, nut, metal strings by thickness, glass notes with tails, fret-wire bar lines, gold playhead with the on-time band.
- [x] Motion: a note swells as it arrives, a hit bursts and shakes the string, early or late shows the word, a miss dims, the streak warms the playhead.
- [x] Feedback strip: note heard, how it was judged, notes in a row, share on time.
- [x] Dock: Restart, Play, Loop over a range of bars, speed 50 to 100 percent, slider, clock. Keys: Space, R, L, minus, plus.
- [x] End-of-run card with counts, early or late tendency, and the bars that held misses.
- [x] Every earlier control and the chord book still work. Tests cover them.
- [x] The user approved the look on 2026-11-11. It can spread to the other screens.
- [x] Hits are seen with a real instrument plugged in. The user played the bass warm-up on 2026-11-12: sound works and notes are detected well.
- [x] On time widened from 80 to 120 ms after that session, so a note touching the gold line at full speed is on time.
- [x] The Heard box no longer says "Miss" for a sound that matched no note. It changes only when a note counts.
- [x] A wrong sound no longer puts the rose X on the note it is near. The X appears when that note's window closes with nothing having saved it, which is after the circle has left the line.
- [x] A ring on every string at the playhead, the size of a note when it is due. The line before Play says "play each note as it fills its ring". Approved as an idea on 2026-11-12.
- [x] The user played the 120 ms window. It felt fair and still strict: 82% on time, no misses, about 88 ms early.
- [x] Easy, Medium, and Hard were tried and removed the same day. One window remains: the circle, 120 ms of song time.
- [x] The on-time window is song time, decided 2026-11-12. Slowing the song no longer shrinks the target. Medium is the circle: a strike as the line touches it is on time, and so is a strike anywhere on the circle. The end-of-run line only calls a run early or late once the average is outside that circle.
- [ ] Find where the extra sounds come from (likely a ringing string read again an octave up), using recorded clips. Until then, decide whether the end-of-run line about wrong or extra notes should stay.
- [ ] Smoothness is checked with Flutter's performance overlay while a fast line plays.

### Stage 2: The bass is heard

Built on 2026-11-11. The boxes still open need a bass plugged in.

- [x] New pluck detector: range from the instrument (bass about 35 to 420 Hz), pluck time split from pitch, a pitch change with no silence is a new note.
- [x] Tests with made-up waves: low E reads E1 under a louder overtone, two back-to-back notes give two plucks, pluck time within 10 ms.
- [x] A debug-only Record clip button saves what the cable heard, with the notes on the stage as its written answer. A test scores the detector against every clip and fails if one is heard worse than before.
- [x] Record the clips on the user's bass, 2026-11-13, one clip each: open strings `E1 A1 D2 G2` (`bass-1794546404`), 12th fret `E2 A2 D3 G3` (`bass-1794546420`), the warm-up slowly (`bass-1794546454`), the warm-up fast (`bass-1794546493`). The first two answers were rewritten, because the recorder had copied the warm-up off the stage. The D string was about 60 cents flat on all four takes, measured outside the app, so its notes are written in the answers as what sounded: `C#2`, `C#3`, and `D#2`. Scores kept in `test/clips/best.json`: 1, 3, 2, and 18 mistakes. What is left is the listener's: a ringing note on the fast line is counted again, and the 12th-fret E is counted twice.
- [x] Dropped 2026-12-03. Fresh bass takes will not happen. The bass was sold. The clips already on disk stay the bass record.
- [x] An open input that sends no sound is reopened every four seconds until it does, and the status line says no sound is arriving. Found on 2026-11-12 when a whole take was recorded with nothing heard.
- [ ] Find what refused exclusive mode when that window opened, and why the shared fallback then gave no sound. Neither is known.
- [x] The download zip was rebuilt on 2026-11-13 with the silent-input fix and Stage 3. Replaced later the same day by the Stage 4 build.
- [ ] Tune the two detector thresholds (`_floor`, `_jump` in `pluck_detector.dart`) against those clips.
- [ ] The detector runs off the screen thread. Left on the main thread on purpose: it measured 1 to 20 ms of work per second of sound. Move it only if the performance overlay shows dropped frames. Waiting on the user's OK for this change of plan.
- [x] Dropped 2026-12-03. The open-string and 12th-fret check on a bass will not happen. The bass was sold. E, A, and G are already in the clips.
- [x] Timing check: eight notes along with a click, and the measured delay is stored per input. Scoring uses it in place of the guessed 20, 35, and 50 ms. The countdown gets the same click.
- [ ] The click is heard on the exclusive path and on the shared path. So far it has only compiled.
- [ ] The timing check is run on the guitar, and a note played on the click then reads "On the beat". The bass check was dropped 2026-12-03. The bass was sold.
- [x] A small gauge in the feedback strip shows how many milliseconds early or late the last pluck was. Approved 2026-11-11.
- [ ] Decide whether the count-in click needs an off switch.

### Stage 3: The shell

Built on 2026-11-13. Not yet approved by the user.

- [x] Side rail: Home, Songs, Practice, Build, Create, Library, with the instrument switch and an input chip. Areas that are not built are dim and marked SOON.
- [x] Home: the song on the stage, and four doors that lift under the pointer.
- [x] Input panel: Cable, iRig, Mic, Look again, the timing check, the volume and speaker switch, and a tuner needle. It slides out from the chip and a click away closes it.
- [x] The tuner measures against the open strings, so a string far out still reads as that string.
- [x] Every area uses the Stage 1 look. The chord book keeps its layout and behaviour. Moving between areas is a short fade and rise.
- [x] The user looked at the shell on 2026-11-13, said it was working well, and moved on to Stage 4 with no changes asked for.
- [x] The tuner was used on the real bass, 2026-11-13: E, A, and G tuned fine. On D the needle did not move, because the dial stopped at 50 cents and the string was 57 flat. The dial now reaches a semitone each way and has no needle when nothing is heard.
- [x] The user tuned with the wider dial on 2026-11-13: "it is working so well".
- [ ] Decide whether the areas that are not built should show on the rail as SOON, or stay hidden until they are. Showing them follows the plan. Hiding them is one line.
- [x] Days in a row and minutes played go on Home in Stage 5. The line sits under the greeting. Built 2026-11-15.

### Stage 4: Songs, melody on bass, Library

- [x] The file reader sends bar times and each part's string count. Done early, in Stage 1.
- [x] The reader also sends tuning, and every note of every part. The part picker sorts by instrument. A 5-string part is listed as not supported yet. Built 2026-11-13.
- [x] Shared code that places a list of pitches on the neck with the least hand movement, with tests: `lib/music/place_on_neck.dart`. Built 2026-11-13.
- [x] Melody on bass from the user's own file: any part, moved by whole octaves, a chord becomes its top note, Low or High. Built 2026-11-13.
- [x] Dropped 2026-12-03. A bass play of a real file will not happen. The bass was sold. Judge fingering on guitar instead.
- [ ] Decide whether the placer should look at the time between notes, after a real guitar line has been played. Today a slow line and a fast one get the same fingering.
- [ ] Decide whether Low and High should also be a switch on the stage. Today it is chosen in the picker, so changing it means opening the file again.
- [x] The download zip was rebuilt on 2026-11-13 with Stage 4. Replaced later the same day by the Stage 5 build. The page says 13 November 2026, 14 MB.
- [x] Library: one JSON file per song of yours under `<appSupport>/library/`, scores for all songs in one `scores.json`, best on-time percent kept per speed. A part opened from a file is saved by itself, with Remove on the card. A score counts only when the run judged every note and never went back; it is filed under the slowest speed used. Settled with the user 2026-11-13. Built the same day.
- [x] Riffster originals: 12 bass riffs and 3 bass melodies in `lib/data/originals.dart`, written as riff text and placed by the placer. Built 2026-11-13.
- [x] Old tunes: Ode to Joy, Amazing Grace (3/4), Greensleeves (3/4), same file. Built 2026-11-13.
- [x] Dropped 2026-12-03. The originals and old tunes will not be judged on a bass. The bass was sold.
- [ ] Optional later: a "new best at this speed" line on the end-of-run card.

### Stage 5: Practice

Everything here is built. The band took the drum groove's place and was built on Claude Fable 5.2. Switch to Fable again for all of Stage 8.

- [x] Scales by rule, one octave up and back down, placed on the neck and played as a scored run. Major, minor, both pentatonics, and blues. Practice opens from the rail. Built 2026-11-13.
- [x] Scales cover the neck. One of each shape, major ones in G and minor ones in A, up the neck in positions to the 12th fret and back. The root chips came off the scale page. Built 2026-12-03. In the 4 December 2026 download.
- [x] Arpeggios the same way, on the same screen: major, minor, 7, maj7, m7. Built 2026-11-13.
- [x] The download zip was rebuilt the same day with Practice. Replaced on 2026-11-14 by the drills build. The page says 14 November 2026, 14 MB.
- [x] Drills with knobs: key, length, note value, difficulty. Six exercises on a Drills page next to the scales. Built 2026-11-14 and packed into the download the same day.
- [x] Find the note. The app names a pitch, Anywhere accepts any octave, This octave wants that exact pitch. Built 2026-11-15. In the 3 December 2026 download.
- [x] Trouble spots: one tap loops the bars with misses at 70 percent and steps the speed up after three clean passes. Built 2026-11-15. In the 3 December 2026 download.
- [x] Days in a row and minutes played on Home. No trophies. Built 2026-11-15. In the 3 December 2026 download.
- [x] The band, in place of the drum groove: drums, bass, and a second guitar behind every song that ships and every practice line. A Band button and a Rhythm / Lead switch on the stage. Mixed on the native audio thread, and the playhead follows that clock. Silent on the room mic. Built 2026-12-03 and packed into the download the same day. The page says 3 December 2026, 18 MB.
- [x] Bass hidden: guitar is the only instrument offered. No first-launch question and no switch on the rail. The bass code and tests stay. Done 2026-12-03.
- [x] Techniques page: thirteen lessons, one or mixed, Easy / Medium / Hard, about a minute up the neck. Built 2026-12-03. In the 4 December 2026 download.
- [x] Every Practice page and option checked on bass and on guitar by a test (2026-12-14). One fault found and fixed: an empty last bar on the Hard palm-mute, mute, and accent lines.
- [x] The chord course is a Chords page in Practice, on guitar only (2026-12-14).
- [ ] Doubles and Power on the Techniques page are the same two notes. A double stop should be a third on the next string. Decide and fix.
- [ ] The owner listens to the band on the cable and says what is wrong: each member's level, the feel of each groove, any chord that sounds wrong, and whether the notes on screen stay with the sound.
- [ ] Decide after listening: a band volume knob, the band on the shared Windows path and with nothing plugged in, and guitar notes recorded on the owner's own guitar.
- [x] The website described a bass app. Rewritten for bass and guitar on 2026-12-14, when the full page went back on the homepage.

### Stage 6: Build for bass

Built 2026-12-14. The guitar chord book stays the guitar book.

- [x] The lane accepts a grip, a single note, a pattern, or a rest. Guitar chord behaviour and tests do not change.
- [x] Clickable bass neck, frets 0 to 12, four strings.
- [x] Pattern cards drawn from the chosen root: root notes, root and fifth, root and octave, arpeggio, walk up, pentatonic box, major or minor.
- [x] Lane tempo, a snap to a sixteenth, and bar lines in three or four beats.
- [x] Name and Save to the Library, Edit from a Library card, and a band with a feel and a chord chart.
- [ ] The owner builds a bass line and a guitar change, saves each, and edits each. Needs a bass, a guitar, and ears.

### Stage 7: Create, on a private test key

- [x] Request form: lick, riff, or exercise, key, tempo, level, length, feel, techniques, and a line about the sound. Debug build only, 2026-12-03. The download still says Soon.
- [x] The reply is riff text plus a chord chart. The app places it, checks the bars, the neck, and the techniques, asks once more, then refuses in plain words.
- [x] The key was `RIFFSTER_ANTHROPIC_KEY` on this machine, read in a debug build only. Gone on 2026-12-14: the app has no key, and the site holds it.
- [x] Create is open in the download, behind a login, with the generations left shown. Built 2026-12-14.
- [x] A Song kind, 16 or 32 bars. Built 2026-12-14.
- [x] Everything the AI writes gets its own name, numbered when taken, and is kept in the Library and with the account. Built 2026-12-14.
- [x] Continue: for the open song in Create, and for the lane in Build. Built 2026-12-14.
- [x] Easier: the open song in Create, the lane in Build. One note at a time, 32 bars of four beats or shorter. Built 2026-12-14.
- [x] The other assists: variation, harder, a riff from the misses, a bass line under the chords (bass only). One row in Create. Built 2026-12-14.
- [x] A song by name: a version (the instrument carries the tune) or a part (the line on the record), on bass and on guitar. The reply sets the tempo. Built 2026-12-14.
- [ ] The owner asks for one song he knows well as a bass version and plays it. If it is not close, change `WHOLE_SONG.model` in `riffster-site/src/lib/generate/settings.ts` to `claude-opus-5-5`, push, and ask again. If neither is close, By name comes off the form. Needs a bass and ears.
- [ ] The whole-song reply limit, 32,000 tokens, is a first guess. A song that comes back "too long to write in one go" every time means it is too low.
- [ ] The owner makes one of each kind on bass and on guitar and plays it. Needs ears.
- [ ] A legal check on what the AI is asked to write, before checkout is built. The app no longer tells the AI what it may not write (decided 2026-12-14), and a player can ask for a song by its name, so this is the gate on taking money.

### Stage 8: Paid

**Switch to Claude Fable 5.2 for this whole stage, then switch back.**

- [x] Sign in with an email and a six-digit code, kept in a file so the next launch is still signed in. Built 2026-12-14.
- [ ] Owner: sign in with a real email, close the app, open it, and see the address still on the rail. The Supabase sign-in email has to show the code (`{{ .Token }}`) for this to work.
- [x] `riffster.xyz` generate route holding the key, and the app calling it. Built 2026-12-14. Ten generations a month for each account, counted in the database.
- [ ] Owner: put `ANTHROPIC_API_KEY`, `SUPABASE_URL`, and `SUPABASE_PUBLISHABLE_KEY` on the Vercel project. Until then Create answers "Create is not set up on the site yet" and names the missing one. Checked on 2026-12-14: the live route answered that `ANTHROPIC_API_KEY` was missing. The homepage now describes Create, so this is the first thing to do.
- [ ] Payment. Not built, by the owner's decision on 2026-12-14. Until it is, the ten free generations a month are on the owner's Anthropic balance.
- [ ] Ten a month is a first guess. It is one number, in `generation_limit()` in the database.
- [x] Their songs live with that login: a named Build, a generation they kept, and a song they imported. The machine keeps a copy so the stage does not wait on the network. Built for Windows 2026-12-14. iOS uses the same table later.
- [ ] Owner: build a song signed in, delete the `library` folder beside the settings, open the app, and see the song come back. Do it once on bass and once on guitar.
- [ ] A song changed on two machines keeps whichever copy each machine already has. The sync only fetches a song a machine lacks. Fine for one PC. Decide what should win before iOS.
- [ ] One purchase covers iOS and Windows. Buying on iOS includes Windows, and buying on Windows includes iOS. The entitlement lives on the account, so signing in on the other platform already owns it. Decided 2026-12-07. Not built.

### Stage 9: Guitar gets the same areas

Next, as of 2026-12-03. This is the instrument the owner can play.

- [x] Practice follows the instrument's tuning, and the Library ships the same songs one octave higher for guitar. Built 2026-12-03.
- [x] Each shipped song is Hard, with Medium and Easy derived from it. A bend that comes off becomes the note it was bending to. The Library keeps a best score per level, and an older score file is the hard one. Built 2026-12-03. In the 4 December 2026 download.
- [x] The neck in Build, frets 0 to 12, with single notes, rests, a tempo, and technique chips. The chord book is unchanged. Built 2026-12-03. In the 4 December 2026 download.
- [x] Create. That is Stage 7. Open in every build as of 2026-12-14.

## Done

- [x] Flutter Windows app scaffold.
- [x] Note list: time, string, fret, duration, MIDI pitch, fretting finger.
- [x] Sideways staff with a fixed height, playhead, and the warm-up phrase.
- [x] Finger colors: index blue, middle green, ring gold, pinky rose. Open strings stay hollow.
- [x] Chrome preview so the screen can be seen before Visual Studio is installed.

## 1. Run it as a Windows app

- [x] Add `C:\Users\blaha\flutter\bin` to PATH.
- [x] Install Visual Studio with the Desktop development with C++ workload. Build Tools 2022 is enough. The full Visual Studio editor is not required.
- [x] `flutter run -d windows` opens the warm-up on the desktop.

## 2. Import a Guitar Pro file

- [x] Turn on Windows Developer Mode (Settings, System, For developers). Flutter needs it before a plugin can be linked into the Windows app. The file reader is the first plugin.
- [x] A hidden web view runs alphaTab only long enough to read the file.
- [x] The file becomes a `TabSong`: time, string, fret, duration, MIDI pitch.
- [x] If the file names a finger, use it. A stack that matches a chord-book grip uses that grip's name and fingers. Open strings the tab left out still count when the grip has three or more fretted notes, which is how the written 3-2-3 shape is named G. Anything else fills a missing finger from the shape. A melody packs the frets that are played, and a fast hop across strings on one fret gets a new finger per string. A wider shape stays hollow. A chord name from pitches is used only when they match a shape exactly.
- [x] The player picks which track is theirs when the file has more than one guitar part. A name from the file is kept. "Track 1" is replaced from the notes: single notes, chords, two notes, or a harmony. An unnamed exact copy is left out.
- [x] Tempo comes from the file.
- [x] The practice screen scrolls that song instead of the warm-up.
- [x] One real `.gp` file plays through from the first note to the last. Sample: `test/fixtures/import_check.gp5`.
- [x] A tab typed as text opens too (2026-12-14). Open on Songs is a menu: Tab file, or Paste a tab. Six lines is a guitar and four is a bass, and the wrong one for the instrument in hand is refused. The notes are exact. The rhythm is a guess the player can change in the dialog.
- [x] A MusicXML file opens (2026-12-14): `.musicxml`, `.xml`, and `.mxl`. A part with a tab staff plays as written. A part with no tab is placed on the neck only when every note is already on it.
- [ ] Open a MusicXML file exported from a real notation program in the app. Only hand-written files have been read, and only under Node.
- [ ] Play a pasted tab with the instrument in hand and see how often the first guess at the rhythm is the right one.

## Chord book

One list of grips: the name, the fret on each string, and the finger on each fret. Import reads it, and chord practice will read the same list. A finger learned in practice is the finger a song shows.

- [x] The book holds the common open chords plus the grips this kind of file already uses (open G, D, F#7, Em7, and Bm, including the barre Bm). A matching stack takes that name and those fingers. A finger stored in the file still wins.
- [x] Chord practice shows one grip at a time on the staff, in teaching order, using the book fingers. The last step is an original change, G D Em C. Hearing the strum waits for the iRig.
- [x] The staff can wear a guitar neck: ebony, rosewood, or maple. Strings and open notes use whichever ink still shows on that wood. Finger colors stay put.

## 3. Score the iRig

- [x] A single note is hit, miss, early, or late from its MIDI pitch and the clock. The same pitch on another string still hits. A chord is scored from the strum only. The window is 80 ms on time, and 250 ms before it counts as a different beat.
- [x] The app listens to the guitar input. The Rocksmith Real Tone cable is chosen when Windows lists Rocksmith USB Guitar Adapter, including when it is plugged in after the app is open, and that signal plays out the PC speakers. An iRig recording device is the fallback. A PC microphone is never played back, because that loop howls. Speakers (iRig USB) alone is not the guitar input. Rocksmith's song files stay closed. A level bar shows the signal. Play draws the result on the note: green hit, gold early or late, rose slash for a miss. A note that scrolls past with no pluck is a miss. A click and the other tracks are not built.
- [x] Cable, iRig, and Mic are separate switches. One is on at a time. The mic starts off, and a guitar plug-in turns it off. The mic can be turned on for scoring and is still not played through the speakers.
- [ ] The USB-C iRig is confirmed on a real guitar. The app can also play a click or the tab's other tracks.
- [ ] Listening and playback happen at the same time. A tuner-style "recording only" session is not enough.
- [ ] Each snippet of guitar becomes one pitch.
- [ ] A single note at the playhead is hit, miss, early, or late.
- [ ] The same pitch on another string still counts. The mic cannot see the fret.
- [ ] A chord counts when the strum lands on time. Checking every string waits.

## 4. The reason to keep playing

- [ ] The guitar is quiet in the mix until the note is the right pitch and on time.
- [ ] A hit drops the real guitar into the song. A miss leaves a hole.
- [ ] This waits until single notes score fairly. A late detector makes the trick feel broken.

## 5. Remember the last good take

- [ ] A personal best for each song is saved in a file next to the app.
- [ ] No account and no database for those scores. The paid generator on `riffster.xyz` is separate.

## 6. Phones

iOS waits until the Windows download is proven (decided 2026-12-07). The login it will share is the Supabase project. Android is still later.

- [ ] Android build from this same Flutter project, tested with the iRig.
- [ ] iPhone and iPad build. That needs a Mac or a cloud Mac, plus the $99 Apple developer account. The instrument plugs in through the iRig. The mic is the input for someone with no interface. The Real Tone cable stays on Windows. The iOS app uses the same login as Windows.
- [ ] Google Play, if we publish Android, is a one-time $25 fee.

## Download page

The domain `riffster.xyz` is already registered at Namecheap. The page lives in `riffster-site/` and does not touch the Flutter app.

- [x] A short Next.js page: what Riffster is, and a download button. Built 2026-11-12. The paid generator will later use a server-only route on this same site. The Anthropic key stays in that server setting and is never sent to the browser or the `.exe`.
- [x] Rebuilt the same day as a marketing page: clips of the real app, strings you can pluck, the three woods, the practice tools, guitar, and iPhone and Android marked as in the works.
- [x] Shelved that page the same day. The homepage is a short "still in development" note with the download. The marketing page is at `/preview` and is not linked.
- [x] The marketing page is back on the homepage, 2026-12-14, rewritten for what the app does now: both instruments, the four ways a song arrives, the Practice pages, Build on guitar and on bass, Create, and songs that follow the login. The short page and `/preview` were removed.
- [x] `tool/site_clips_test.dart` films the clips from the app's own widgets. Film them again whenever the app's look changes. Last run 2026-12-14.
- [x] The clips were filmed again on 2026-12-14, with the rail and the 120 ms rule. Two stills were added, the Library and the Create page.
- [x] Cut down the same day on the owner's notes: seven sections where there were ten, about half the words, guitar and bass as equals (the plucked neck switches between them and opens on guitar), and the three wood clips filmed again on guitar.
- [ ] Owner asked for the page to mention turning PDF tabs into notes. The app does not read a PDF, so the page does not say so. Decide whether to build it. A PDF that holds typed tab text is the small version: pull the text out and hand it to the text tab reader that already exists. A scanned or engraved PDF is a picture of music, needs image recognition, and is a much larger job.
- [ ] The page says the AI has "a set number of requests a month" and names no price. Say the price there once checkout exists.
- [ ] The page does not mention a song by name, by the owner's rule that the app does not advertise what the AI may be asked for. The Create still shows the By name chip, because it is the real page.
- [ ] On the song screen the title "Warm-up" is cut to "Warm…" at the window's starting width, beside the level switch and Open. It shows in the clip at the top of the site. Decide whether the title should get more room.
- [ ] Decide whether plucking the strings on the page should make a sound.
- [ ] Decide whether the page should take an email address for "tell me when the phone app is out". It needs somewhere to keep the addresses.
- [ ] A picture for link previews (the image a link shows when it is pasted into a message). The dog mark is ready to go on it.
- [x] The dog mark is the Windows icon, the browser tab icon, and sits with the name in the app and on the site (2026-11-12). `tool/brand/make_brand.py` rebuilds every icon file from the two drawings beside it.
- [x] The Windows build is a zip of the whole release folder, `riffster-site/public/Riffster-windows.zip`, dated 14 December 2026, 18 MB. Repacked on the 12th with the 120 ms timing and the rings, then the timing settings, then the dog icon, on the 13th with the shell and then Practice, on the 14th with the drills, on 3 December with the band, on 4 December with neck-length scales and techniques, and on 14 December with the finishing pass: bass, Build that keeps a song, a pasted tab, MusicXML, the account, and Create. An app change is not in the download until this zip is rebuilt and pushed.
- [x] Deployed to https://riffster-site.vercel.app on Pace Projects, 2026-11-12. The framework has to be Next.js. A new project was guessed as a plain file site, which served the zip and lost the page.
- [x] Namecheap DNS pointed at Vercel on 2026-11-12. A `@` `216.150.1.1`, A `@` `216.150.16.1`, and CNAME `www` `f9f16c33a1c708b9.vercel-dns-016.com`. `www` redirects to the bare domain. Public DNS already returns the site. A network that still shows the parking page is holding the old answer.

## Songwriting

Practice is the screen. Songwriting is how a new note list gets onto that screen. Two modes, neither started. Both wait behind a fair iRig score. A generated song and a hand-built song practice the same way: hit, miss, early, late, and a hit streak in the local score file. The song itself is saved with their login (decided 2026-12-07).

### Generator mode

Paid. Sign-in is part of this, because a song they paid to generate has to be there after they delete the app. The price is not settled.

- [ ] The player describes the feel ("a song that sounds like this song"), names chords that must be in it, and picks beginner, intermediate, or advanced.
- [x] Claude returns a note list in that feel. The staff plays it with the same finger colors as an imported song. Built 2026-12-14. What may be asked for is between the player and the AI: the app sends the words as typed, and a decline is shown as written and costs nothing.
- [x] The Windows app calls `riffster.xyz`, and that site holds the Anthropic key. Built 2026-12-14. The key is not in the app.
- [ ] The site checks the purchase on the account, and a purchase on either platform covers the other. Waits for checkout and for iOS.

### Builder mode

No Claude. A named lane is saved with the same login as a generated song. The first slice is the Build button on the practice screen. The course stays the guided walk. A dropped grip becomes the same note list an imported song uses.

- [x] Chords shows one group at a time, as chart cards you drag. Open, barre, sevenths, sus, power, and more. Barre picks an E or A shape and a quality, then shows the twelve roots. There is no Next button. Low E is on the left. A higher shape starts at its lowest fret.
- [x] Drop a block on the lane or the staff to add it. Drop it on a chord to put it in front. Drag a name to move it. Drag the gold edge to change how long it rings. The next chord starts when this one ends.
- [x] Loop plays the lane again. A finger that stays on the same string and fret is marked.
- [x] A small neck drops one note on any string, frets 0 to 12. A rest drops silence. Built 2026-12-03.
- [x] Vibrato, bend, slide, hammer, and pull are drawn on the note. The note's Hit, Early, Late, or Miss is unchanged. A technique the signal can prove gets its own tick, so a bend is not marked wrong. Tap, palm mute, accent, and a shift slide are timing only. The pass marks are first guesses.
- [ ] Record ten clips and tune those pass marks: a picked note, a hammer-on, a pull-off, a legato slide, a half bend, a full bend, vibrato, tremolo picking, a palm-muted chug, and a fret-hand mute. Use the debug clip button. Do not loosen a test to make a number pass.
- [x] Name the lane and keep it in the Library. Built 2026-12-14. A kept song scores like any other, in the local score file.
- [x] Bars of three or four beats, at 60, 80, 100, or 120. Built 2026-12-14. Other time signatures are not planned.

## Later, only if we still want them

- [ ] Ask Lava whether an outside app can ship in the Studio Appcenter and hear the guitar jack. Not a build target until they say yes.
- [ ] A second importer for a Rocksmith package that is already on the computer. Do not connect to CustomsForge.
- [ ] A backing track made from an audio file the player already has the right to use. Not from Apple Music.

## Not in this app

- A song catalog, including Beatles or Led Zeppelin files shipped by us.
- Blockchain, a token, or an NFT.
- Trophies or a game highway. Original chord practice is included. A course built from someone else's songs is not.
- An account or a hosted database for practice scores. Those stay in a file on the machine. Their songs are different: a Build, a generation, and an import they kept live with the login on `riffster.xyz`.
