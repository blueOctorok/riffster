# Changes

## 2026-12-14 — The website, shorter, with guitar and bass side by side

The owner's notes on the full page: too long, too wordy, and it read as bass first. Both instruments are equals. The page went from ten sections to seven, in the order asked for, and kept its look and its motion. At the same window width it is 6,900 pixels tall where it was 10,694, and about 600 words where it was about 1,320.

- **The order now.** Hero (guitar and bass, Windows now, iPhone and Android next). Instruments. Note detection. Songs (import, build, AI, and the file types). Practice. The three woods. Download.
- **Instruments, where "Bass first" was.** The neck you can pluck has a Guitar and Bass switch and opens on guitar. The strings are now a list per instrument in `pluck-strings.tsx`, and the idle plucking works its order out from how many strings there are, so a third instrument would be one more entry.
- **Songs is one section where there were three.** Songs, Build, and Create are three cards: bring the songs you love, build one by hand, have the AI write one. Each has a picture of the real app. Under them a row names what Open reads: Guitar Pro (.gp .gp3 .gp4 .gp5 .gpx), MusicXML (.musicxml .mxl), and a text tab pasted in or as .txt.
- **Practice leads with its pages**, then three tools (slow it down, loop the hard bar, a band behind you) and the keys. The count-in, cable delay, and end-of-run cards came off the page. The app still does all three.
- **The clips are split evenly.** The three wood clips were filmed again on the guitar warm-up. The app clip at the top and the close view are a bass. The woods and the chord changes are a guitar.
- **Not on the page: PDF tabs.** The owner asked for it to be mentioned. The app does not read a PDF, so the page does not say it does. It is in `TODOS.md` as a feature to decide on.
- **Removed.** `bass-section.tsx`, `build-section.tsx`, `create-section.tsx`, `platforms-section.tsx`, `feature-points.tsx`, `app-still.tsx`, and the chord-book still with the part of the film tool that made it. The platforms section's content is now one line in the hero and one by the download button.
- **Checked.** `npx tsc --noEmit`, `npm run lint`, `npm run build`, and `node tool/check_generate.mjs` in `riffster-site`. `dart analyze tool` clean. The built page was opened in a browser at desktop and phone width, and the Guitar and Bass switch was pressed.

## 2026-12-14 — The website is the full page again

The homepage had been a short "still in development" note since 12 November, with the full page kept at `/preview`. The full page is the homepage now, rewritten for what the app does.

- **What it says now.** Bass or guitar, where it said bass. A Songs section with the four ways a song arrives: the eighteen that ship, a Guitar Pro or MusicXML file, a pasted tab, and one you make. Practice gained the band and a panel naming its pages: scales, chords, drills, techniques, find the note. The guitar section became Build, with the chord book, the bass pattern cards, and a song that is named and kept. A Create section: a new line, a rework of the open song, an exercise from the misses. Songs that follow the login. The bass section's third point is now the melody on bass.
- **What it leaves out, on purpose.** No price, because there is no checkout: it says Create needs a sign-in and has a set number of generations a month. No song by name, by the owner's rule that the app does not advertise what the AI may be asked for.
- **The clips were filmed again.** They were from 12 November and showed a top bar the rail replaced. `tool/site_clips_test.dart` now also saves two stills, the Library and the Create page, through one `_saveStill` that the chord-book picture uses too.
- **In the code.** Two small parts are shared instead of copied: `FeaturePoints` (a few titled points, side by side or stacked) and `AppStill` (a framed picture of one page of the app). `AppStill` gives the picture a `sizes` hint, which tells the browser how wide it will be shown so a phone does not fetch the full 1596 pixels.
- **Removed.** `early-page.tsx` and the `/preview` route. Nothing links to either.
- **One snag worth knowing.** After a route is deleted, `.next` still holds generated type files that name it, and `tsc` fails on a file that is not in the source. Deleting `.next/types` and `.next/dev` clears it. Vercel builds from nothing, so it never sees this.
- **Checked.** `npx tsc --noEmit`, `npm run lint`, `npm run build`, and `node tool/check_generate.mjs` in `riffster-site`. `dart analyze tool` clean. The built page was opened in a browser and each new section looked at.
- **Found while checking.** The live generate route answers "Create is not set up on the site yet. Missing: ANTHROPIC_API_KEY." The page now describes Create, so someone who downloads today and presses Make gets that sentence until the three Vercel settings are in.
- **Noticed, not changed.** In the clip at the top of the page the song title reads "Warm…". That is the app: at the window's starting width the title is cut short beside the level switch and Open. It is in `TODOS.md`.

## 2026-12-14 — The finishing pass

One pass to finish the Windows download: Build keeps a song, a pasted tab, an account, and paid generation. Checkout and iOS are not in it. Each part below was landed with `dart analyze` clean and the full test run passing.

### Foundations

- A saved song keeps its band. `songToJson` writes an optional `band` entry (feel, chords, whether the bass plays the line). A file from before has none and still opens. A band this version cannot read is dropped and the song is kept.
- `writeRiffText` in `lib/music/riff_text.dart` is the reader run backwards. A chord is written as its top note. It is tested by reading back what it wrote.
- `laneFromSong` in `lib/music/chord_lane.dart` turns a song back into lane pieces, or null when a stack of notes is not a card in the chord book. It is tested against every card.
- `bandChartProblem` in `lib/music/band.dart` says what is wrong with a chord chart, using the reader the band itself uses.

### Build keeps a song, on both instruments

- **Name and Save.** A name field and a Save button sit at the top of Build. Save writes the lane to the Library under that name. Saving again under the same name replaces it. A Library card of yours has a pencil when the lane can hold that song, and it opens the song in Build with its name, tempo, beats, and band.
- **Bass.** Build opens on bass. There is no chord book there. Its place is taken by pattern cards (`lib/music/bass_patterns.dart`): pick a root, major or minor, and tap root notes, root and fifth, root and octave, arpeggio, walk up, or pentatonic box. A tap drops one bar of single notes, placed by `placeOnNeck`. The neck is four strings. Switching instrument clears the lane, because a lane is strings and frets.
- **Bars.** The lane has bar lines, from the tempo and a new choice of three or four beats in a bar. The stage draws them, the loop is whole bars, and a song in three is counted in with three. A new chord card lasts one bar. Dragging an edge snaps to a sixteenth. A tempo change keeps every piece the same number of beats.
- **A band.** A Band row picks a feel, or no band. Chord cards write the chart themselves, a beat at a time. A lane of single notes takes a typed chart such as `Am | G | F | E`, and a chord the band does not know is named under the field. Under a sus or an add9 the band plays root and fifth. It sits out a bar with a diminished or augmented chord. The chart is saved with the song.
- **Where it lives.** `LaneDraft` (`lib/music/lane_draft.dart`) is the song being built and every change that can be made to it. `BuildPanel` (`lib/widgets/build/build_panel.dart`) draws it. The shell only puts the draft's song on the stage. About 150 lines came out of `app_shell.dart`.
- **Why the lane counts in steps.** A piece's length is kept in milliseconds, and a sixteenth at 80 bpm is 187.5 of them. Lengths added end to end drift off the bar lines. `songFromLane` turns each length into steps of a 24th of a beat and adds the steps, so the rounding happens once per piece and never piles up.
- **Typing.** Space, R, and L drive the stage from anywhere, which would have kept them out of the name field. `TypingGuard` (`lib/widgets/typing_guard.dart`) stops a typed key from reaching the stage while a text field has it.

One test described a rule this changes and was rewritten: `a bass still gets its own warm-up and its own stage` checked that a bass could not open Build. It now checks that it can.

### A pasted tab

- **Open is a menu.** Open on Songs now offers Tab file and Paste a tab. The button is the size it was. Tab file also takes a `.txt` or `.tab` file, which opens in the paste dialog with the text filled in.
- **The dialog** takes the tab, a name, a tempo, and what one dash is worth. A line under them says how many bars and notes it reads as, or why it does not read. Open is dim until it reads and has a name.
- **The reader** is `readTextTab` in `lib/import/text_tab.dart`. Six lines is a guitar and four is a bass. Lyrics and chord names between the lines are skipped. `h p / \ t` before a fret and `b ~` after it become techniques, and `x` is a muted string. A mark it does not know is dropped and the note is kept. A line named something other than its usual string is tuned to that note, so `D` on the lowest guitar line is drop D.
- **The rhythm is a guess.** A text tab writes pitches and no lengths. The first guess gives each bar four beats and reads a fret's place across the bar's width as its place in those beats, to the nearest sixteenth. That suits a tab whose bars are typed as wide as their notes need. A tab typed on a strict grid reads better as a sixteenth or an eighth a dash, which is the other two choices. A tab with no bar lines is always one dash, one step.
- **The padding dash.** Most tabs put one dash after each bar line for room. Counted as music, it would make every note on beat one a sixteenth late. When every bar on every line opens with a dash, that column is left out.
- **Wrong instrument.** A bass tab pasted while guitar is in hand is refused with "A bass tab · switch to Bass to play it", and the reverse. Nothing comes back half read.
- `lib/import/open_guitar_pro.dart` is now `open_tab_file.dart`, because it opens more than one kind of file.

### MusicXML

- **Proved first.** Three files were written by hand and read through `assets/gp_reader/reader.js` under Node before anything was offered: a bass part with a tab staff, the same file zipped as `.mxl`, and two parts with notes on a stave and no tab. All three read. They are in `test/fixtures/`, and `node tool/check_reader.cjs` now checks them every time it runs.
- **The picker** takes `.musicxml`, `.xml`, and `.mxl` beside Guitar Pro and text.
- **A part with a tab staff** plays as written, the same as a Guitar Pro part.
- **A part with no tab** arrives as pitches and times. `withNotationOnTheNeck` in `lib/import/imported_score.dart` gives it strings and frets when every note is already on a neck at the pitch the file wrote. A part that goes below the guitar's low E is a bass part, and any other is a guitar part, so one part is never offered on both. Nothing is moved an octave to make it fit. A chord becomes its top note. The picker's line says "placed on the neck", because those frets are this app's choice and not the file's. On guitar a low part reads "A bass part · switch to Bass to play it".
- **Only for MusicXML.** A Guitar Pro part with no strings is a voice or a keyboard, and stays "Not a guitar part".
- **Found by the proof.** alphaTab's MusicXML reader swaps every space in a title for a non-breaking space. The song would have been saved under a name nobody can type. `reader.js` puts plain spaces back.

- **The octave.** A notation program writes a guitar part an octave above where it sounds, and says so with a transpose. The reader check adds that line to the hand-written file and sees the pitches come out an octave lower, which is the pitch the app listens for.

Not checked: a MusicXML file opened in the app itself, and a file exported from a real notation program. The reader was run under Node, which is the same alphaTab file the app's hidden page loads.

### Bass is bass, guitar is guitar

- **The rule.** A song belongs to one instrument. It is listed, opened, edited, and scored only while that instrument is in hand.
- **One place holds it.** Every door already sorted by instrument: the part picker, the text tab reader, the Library, Build. `notForThisInstrument` in `lib/music/instrument_rule.dart` is the same rule as one function, and the shell asks it in `_openSong` and before Edit. A song for the other instrument is not put on the stage, and a line says which instrument to switch to. A door added later goes through `_openSong` and cannot forget.
- **Create said "guitar" on bass.** The prompt now names the instrument in hand, its string count, and its lowest and highest note (`neckLine` in `lib/music/create_riff.dart`). The range is the one the neck placer uses, so a reply that follows the line is a reply the checker keeps.
- **Kept on purpose.** On bass, a guitar or vocal part from a file can still be chosen as a melody moved onto the bass. It is saved as a bass song and never shows on guitar.
- **Tests.** `test/instrument_rule_test.dart` runs each door both ways: a file, Create, the Library, Build, and a melody on bass. The text tab door is in `test/text_tab_test.dart`, and a MusicXML part with no tab is in `test/musicxml_test.dart`.

### Practice, on both instruments

- **Every option was walked.** `test/practice_both_test.dart` builds every line Practice can make, on bass and on guitar: 10 scales and arpeggios, 1,944 drills (6 drills, 12 keys, 3 lengths, 3 note values, 3 levels), 13 techniques at 3 levels alone and all mixed, and 200 Find questions each way. Each line has to have notes, every note has to be a real string and fret at the pitch it claims, the bars have to be whole and join up, and a hammer, pull, slide, or bend has to be one the hand can do where it is written. A second test presses every page and every chip in the app itself.
- **One thing failed and was fixed.** A palm-mute, fret-hand-mute, or accent line at Hard ended with an empty twenty-first bar, on both instruments. A sixteenth at 80 is 187.5 ms. The start and the length of each note were rounded apart, so the last note of a bar ended one millisecond into the next, and the line was measured as a bar longer than it is. A note's length is now the distance to where the next one starts (`_chug` in `lib/music/technique_line.dart`).
- **The chord course is back, on guitar.** It was in the app and tested, and no screen opened it. Practice has a Chords page between Scales and Drills: a chip for each grip in teaching order (Em, E, Am, C, G, D, A, Dm, Em7, F#7, Bm, Bm barre), ending on the G · D · Em · C change. Each step now has bars, starting at the first strum, so it has bar lines, a count-in, and a loop. A bass does not get the page, and switching to bass while on it goes to Scales.
- The Home card for Practice names what is there on each instrument.

Noticed and not changed: on the Techniques page, Doubles and Power put the same two notes on the stage. The comment in `technique_line.dart` says a double stop is a third on the next string, and the code gives it the power chord's fifth. It is in `docs/TODOS.md`.

### An account

- **Sign in with an email and a code.** The rail has an account chip under the instrument switch. It opens a dialog: an email, then the six digits Supabase sends to it. There is no password. Signed in, the chip shows the address and the dialog offers Sign out. Nothing in the app needs a login yet. The next two phases do: songs that follow the account, and Create.
- **The login is kept in one file.** `account.json` sits beside the settings. The next launch reads it and is signed in before the window opens, with no call to the network. Signing out deletes it. A file that cannot be read is thrown away and treated as a first launch.
- **One new package: `supabase`.** It is the plain Dart one. The Flutter one keeps the session for you and brings six plugins to do it. Keeping a session is reading and writing one file, so the app does that itself (`lib/account/supabase_account.dart`).
- **Why the client is told "implicit".** The package's default sign-in flow is for a link that leaves the app and comes back, and it refuses to send a code that way without storage for the round trip. A typed code never leaves the app, so the client is made with the other flow.
- **The rest of the app sees five things.** `Account` in `lib/account/account.dart` is the email, send a code, check a code, sign out, and the token. Widget tests use `FakeAccount` and never touch Supabase.
- **Tests.** `test/supabase_account_test.dart` runs the real login code against a stand-in server inside the test: a code signs in, a second launch on the same file is signed in with the same token and asks the server nothing, signing out forgets, a wrong code is refused in plain words, and a damaged file is a first launch. `test/account_dialog_test.dart` is the chip and the dialog.
- **Not checked by me.** A real code from a real email. The owner signs in, closes the app, opens it, and is still signed in. That is first on the test list.

### Songs follow the login

- **A table in the Riffster Supabase project.** `supabase/migrations/0001_songs.sql` makes `songs`: the user, the app's id for the song, and the same JSON the app writes to its library folder. Row security is on with one rule: a login reads and writes only rows that carry its own id. It was applied to the Riffster project and to nothing else. I read the rule back from the database, and tried a write under another user's id and a write with no login. Both were refused, and the trial stored nothing.
- **The machine is still where songs are played from.** Saving never waits on the network. `LibraryStore` keeps an outbox, `pending.json`: the ids saved or removed that the account has not seen. An id with a song is "send this", and an id with no song is "take this off the account".
- **`SongSync` (`lib/account/song_sync.dart`).** It sends the outbox, then fetches any song the account has and the machine lacks. It runs when the app opens, when someone signs in, and after each save or remove. Signed out it does nothing. A send that fails stays in the outbox, and one song the server refuses does not hold up the rest.
- **Removing a song.** Signed in, it leaves the account too. Signed out, the account is not told, so the song comes back at the next sign-in. That is the choice the plan made.
- **Both instruments' songs travel.** Each still shows only on its own side. The Library already filters by the instrument in hand, and a test signs in on each instrument to hold it to that.
- **Two things worth knowing in the code.** Runs go one at a time by chaining each onto the one before (`_last = _last.then(...)`), which is a queue in one line. And a song saved again while its older self is being sent is not marked sent: `markSent` checks the song is still the very one that went up.
- **Tests.** `test/song_sync_test.dart`, 16 of them, against an account that is a map in memory. `test/supabase_account_test.dart` gained one that runs the real table code against a stand-in server and checks each request carries the login.
- **A test rewritten.** `songs and scores are still there when the app opens again` in `test/library_store_test.dart` listed the files in the library folder as the song and `scores.json`. The folder now also holds `pending.json`, so the list has three names, and the test also checks what the outbox says.
- **Not checked by me.** A real sign-in sending a real song. The owner's last test is the one that proves it: delete the library folder, sign in, and see the songs come back.

### The AI goes through the site

- **The key left the app.** `lib/create/claude_create.dart` is gone, and with it the debug-only path that read `RIFFSTER_ANTHROPIC_KEY` from the machine. The app has no key and no model name. `lib/create/riffster_create.dart` sends the words and the player's login token to `https://riffster.xyz/api/generate` and shows what comes back.
- **The route.** `riffster-site/src/app/api/generate/route.ts` takes one generation from the player's month, asks Claude, and answers `{ text, left, retry }`. When Claude fails, declines, or runs out of room, it gives the generation back and answers with a sentence for the player. It adds one fixed system line that pins the job to writing music in the app's reply shape, so the route is no use as a free chat. That line says nothing about which music may be asked for. No new npm package: it is `fetch` twice.
- **The settings are in one file.** `riffster-site/src/lib/generate/settings.ts` names the model (`claude-sonnet-5-5`), the reply limits (16,000 tokens, and 32,000 for a whole song by name), the effort (`medium`), and the system line. The limits cover the model's thinking as well as its reply, which is why they are larger than the notes need. Changing a value there and pushing changes it for every copy of the app already downloaded.
- **The count is in the database.** `supabase/migrations/0002_generations.sql` makes a `generations` table no login can read, and three functions that act for whoever is signed in: take one, give one back, how many are left. The limit, 10 a month, is a function inside the database. The site holds no database secret. It passes the player's own token along, so the database does the counting and a changed app cannot reach it.
- **Two details that make it fair and hard to cheat.** The id of a generation is also the ticket for giving it back, and only the site ever learns it, so a changed app cannot refund itself. And each reply comes with a retry key: the app asks once more when a reply cannot be played, and that one second try rides on the same generation. A player is charged once for one press of Make.
- **Checked without anything real.** In the database, inside a block that always rolls back: ten claims, an eleventh refused, the retry key good once, one player unable to return another's, the table closed to a login, and all of it closed to nobody-signed-in. On the site, `riffster-site/tool/check_generate.mjs` starts the built route with Supabase and Anthropic answered from memory and sends 20 requests through it. In the app, `test/riffster_create_test.dart` runs the real sender against a stand-in site.
- **A test removed, as the plan said.** `a release build does not read the key` in `test/create_riff_test.dart` tested `keyFromEnvironment`, which no longer exists. The app reads no key in any build.
- **Supabase's advisor has two notes, both meant.** `generations` has row security and no rule, which is the point: nothing reads it directly. And a signed-in player can run the three functions, which is how the count is reached at all.
- **Not checked by me.** A real generation. That needs the three settings on Vercel and a login, and both are the owner's.

### Create is open in the download

- **No more Soon.** Create opens in every build. Every area is built now, so `AppArea.readyFor` and the dim "SOON" code in the rail and on Home's cards are gone.
- **It needs a login.** Signed out, the page says so and has a Sign in button that opens the same dialog as the rail's chip. Signed in, it says how many generations are left this month.
- **A Song kind,** at 16 or 32 bars. A lick, a riff, and an exercise stay at 2, 4, or 8.
- **The no-copy paragraph is gone.** The prompt used to tell the AI never to copy a named song. By the owner's decision that is not the app's to police. The prompt now carries the player's words exactly as typed (`playerLine`) and adds one line: if the AI will not write it, it replies `DECLINED` and its reason. The site already turns that into the reason shown as written, with the generation given back.
- **Continue.** In Create, under "With the open song", Continue sends the last eight bars of the song on the stage, with the chords under them, and asks for the next bars at the length and level the form shows. The result is a new song, `<name>, continued`. In Build, a Continue button beside Save asks for four bars and puts them on the end of the lane. A button that cannot be used is dim, and hovering says why: not signed in, no bar lines, or not in four beats.
- **Everything the AI writes is kept.** It is named for what was asked ("Riff in E"), given the first free number when that name is taken ("Riff in E 2"), saved to the Library, and sent to the account like any other song. `LibraryStore.withFreeTitle` picks the name.
- **Where it lives.** `lib/music/song_assist.dart` is everything the AI does with a song that already exists. `askTwice` in `create_riff.dart` is "ask, check, ask once more", written once for every kind of request. The shell's `_askAi` sends one request at a time and keeps a refusal in words. The Create form now only holds the choices.
- **Three things worth knowing in the code.**
  - Two charts cannot be joined as written. A chart shorter than its song starts over, so `E5 | A5` under three bars is really `E5 | A5 | E5`. `chartBars` writes a chart out bar by bar first, and `joined` joins those. Otherwise the new chords start a bar early.
  - Bars put on the end of a lane have to start on a bar line. `toBarLine` adds the rest that reaches it. A lane that stopped halfway through a bar would otherwise have every new note off the beat.
  - `laneFromSong` assumed a song starts half a second in, which is true of a song built on the lane and of nothing else. It now starts at the song's first bar line, and the last note runs to the last bar line. A song from Create can now be edited in Build with its opening rest the right length.
- **A test rewritten, as the plan said.** `the prompt forbids copying a named song` in `test/create_riff_test.dart` checked for the paragraph that was removed. It is now `the prompt carries the player's words as typed, and the AI can decline`.
- **Tests.** `test/song_assist_test.dart` (the continue prompt, joining, the lane) and `test/create_page_test.dart` (signed out, a kept result, a second one numbered, a Song, a refusal shown as written, Continue in Create and in Build). All with canned replies and made-up music.
- **Not checked by me.** What a real reply sounds like, and whether a continuation follows on well. That needs ears.

### Make it easier

- **Easier.** A button under "With the open song" in Create, and one beside Continue in Build. It sends the whole line as riff text, with the feel and chords when the song has a band, and asks for the same bars, key, and chords with fewer notes and no techniques. It costs one generation.
- **Held to two things.** The reply goes through `checkCreateReply` at Easy, so one technique refuses it. And it has to be exactly as many bars as the song, because it is played over the song's own band. That band is carried over untouched. Whatever feel and chords the reply names are not used.
- **The result is its own song.** It opens on the stage as `<name>, easier`, with its own scores. The song it came from, or the lane, is left as it was. A lane with no name comes back as `Untitled, easier`.
- **When it is not offered.** The button is dim, and says why, for a song with chords (riff text is one note at a time), a song longer than 32 bars, and a song that is not in four beats. An imported song that passes those is offered like any other.
- **In the code.** `reworkPrompt` in `lib/music/song_assist.dart` takes the one sentence that says how to rewrite. Harder and Variation, next, are the same function with another sentence. The plan put it in `create_riff.dart`. It is in `song_assist.dart` with the rest of what is done to an open song.
- **Tests.** Six more in `test/song_assist_test.dart` and `test/create_page_test.dart`.

### The other assists

Create's row under "With the open song" now has six buttons: Continue, Easier, Harder, Variation, From the misses, Bass line. Each costs one generation, goes through `checkCreateReply`, and is kept as its own song for the same instrument. A button that cannot apply is dim, and hovering says why.

- **Harder and Variation** are Easier with another sentence, through the same `reworkPrompt`. Harder is held to Hard, whatever the form shows. A variation is held to the level the form shows. Same limits as Easier, same band carried over, same length enforced.
- **From the misses.** After a run with misses, the bars `missedBars()` names go out as riff text, and the AI is asked for an eight-bar exercise on those moves at the song's tempo. A reply that is not eight bars is refused. At most sixteen missed bars are sent. Until a run has missed something the button says "Play the song through first."
- **Bass line.** On a bass, for a song with a chord chart. Only the chart goes out, written a bar at a time for the length of the song. A bass line of exactly that length comes back and is played over the same band. On guitar the button says "This one is for a bass."
- **In the code.** Each is one value of `SongAssist`, one arm of `whyNot`, and one arm of `askForAssist`. The form builds its row from the enum, so it needed no change for the last four. `_askOverTheBand` is the shared half of the rework and the bass line: both write a line of the song's own length to play over the song's own band.
- **Noticed.** The guitar warm-up ends on two notes at once, so Easier, Harder, and Variation are dim on it and say so. That is the rule working. They light up on anything that is one note at a time.
- **Tests.** Twelve more: the prompt and the check for each assist, each reason a button is dim, and in the app itself a run with misses turning into an exercise, and a bass line on bass.
- **Not checked by me.** Whether the exercise drills the right moves, and whether a bass line sits well under the band. Both need ears.

### A song by name

- **By name is a fifth chip beside Lick, Riff, Exercise, and Song.** It asks for the song, the artist, and one choice. On bass the choice is Bass version or Bass part. On guitar it is Guitar version or Guitar part. Level and the line of words stay ("just the chorus", "in a lower key"). Key, tempo, bars, feel, and features are not shown, because those are the song's own. Make is dim until the song has a name.
- **A version is the tune.** It asks for a lead arrangement of the whole song with the instrument in hand carrying the tune: the hook in the intro, the sung tune in the verses and choruses, the solo or break where the record has one, never dropping out to wait for a singer. **A part** is the line that instrument plays on the record. Version is the default. Nothing in the prompt asks the AI to change the tune.
- **The reply says how fast the song is.** It is the same shape as every other reply, plus one line first, `TEMPO 92`. A reply with no tempo, or one outside 40 to 240, is refused.
- **A bass version is folded onto the neck.** A sung tune is written higher than a bass goes. `foldedOntoBass` in `lib/music/melody_on_bass.dart` is the octave code `melodyOnBass` already used, now with a name of its own: it picks the octave that puts the most notes on the neck, then moves any stray by octaves. The note names never change. A bass part and anything on guitar are not folded, so a note off the neck there is a wrong note.
- **The band.** The chords in the reply make the band, as with any generated song. The band's bass stays on the chords and does not double the player.
- **Room for a whole song.** The request carries `wholeSong: true`, and the site gives that reply 32,000 tokens instead of 16,000. The model for it is its own setting, `WHOLE_SONG.model` in `riffster-site/src/lib/generate/settings.ts`. It is `claude-sonnet-5-5`. Changing it to `claude-opus-5-5` and pushing changes it for every copy of the app, with no new zip. A reply that is cut off is refused and given back, and the message says to ask for a part of the song.
- **Saved under what it is:** `<song> — bass version`, `<song> — bass part`, and the same two for guitar. It costs one generation.
- **A refusal now names the note.** When a note is off the neck, the second try used to be told only "is not on the bass neck". It is now told "E4 is not on the bass neck." That helps every kind of request, and a long song most.
- **In the code.** `lib/music/song_by_name.dart` holds the prompt and the request. The form keeps By name as its own switch and does not add a value to `CreateKind`, so a request for a new line can never carry a kind it has no words for. The plan called the prompt a kind in `create_riff.dart`. This is the same thing in its own file.
- **Tests.** Ten more. The song in them is "Made Up Song" by "The Nobodies" and every reply is canned. No real song is named anywhere in the repo.
- **Not checked by me, and this is the big one.** I cannot make a real generation, so I do not know how well Sonnet writes a whole song from its name. The plan's test is the owner's: one song he knows well, as a bass version, judged by ear on the bass. If it is not close, change `WHOLE_SONG.model` to Opus and try the same song. If neither is close, the By name chip comes off the form and the rest of Create stays.

### Shipped

- The source was pushed to `main`, which deploys the site with the generate route.
- The Windows zip was rebuilt from a release build and packed with Python: 14 December 2026, 18 MB, 58 files. It is the first download with bass, and with everything above. The release build was started once and opened its window.
- Checked before the push: `dart analyze` clean, 407 tests passing, and in `riffster-site` `npx tsc --noEmit`, `npm run lint`, `npm run build`, and `node tool/check_generate.mjs` (20 requests).
- Not checked: the live route. Nothing was sent to `riffster.xyz/api/generate`. It answers "Create is not set up on the site yet" until the three Vercel settings are in.

## 2026-12-14 — Bass is offered again

The owner has a bass again. `offeredInstruments` in `lib/models/instrument.dart` holds bass and guitar, which is the list that decides what can be chosen. A first launch with nothing saved asks Guitar or Bass. The switch is back on the rail. A Guitar Pro bass part, seen while guitar is selected, says to switch to Bass to play it. A saved choice of guitar stays guitar, and a saved choice of bass opens as bass again.

Checked: `dart analyze` is clean and all 259 tests pass. Three tests described bass as hidden and were rewritten to the new rule: the first launch, the part picker's line about a bass part, and the saved instrument. Not checked: a bass plugged in. The Windows zip was not rebuilt, so the download still offers guitar only.

Build for bass is still not started. On bass, Build stays marked Soon, because that book is guitar shapes. Practice, Songs, import, and the Library already knew how to be a bass.

## 2026-12-07 — Windows first, songs in a new Supabase project

Decided, not built. Finish the Windows download before iOS. What that download has to prove: free practice (already in), import (already saves on the machine), a builder that keeps the song, and paid generation. A login is required so a song they built or paid for is still there after they delete the app. That login is a new Supabase project in the paid organization the owner already has. It is not a set of tables inside the other app. A second project is its own database and its own users, and Supabase bills another compute instance for it, about $10 a month on the default size, on top of the plan. The owner created that project on 2026-12-07. This workspace points Cursor at it through `.cursor/mcp.json` (read only, no key in the file). The app does not call Supabase yet.

## 2026-12-07 — One purchase, iOS and Windows

Decided, not built. The app ships on iOS and on Windows. One purchase covers both: buy on iOS and Windows is included, buy on Windows and iOS is included. One login is the account on either platform, and the songs and the generated content are there after signing in. The auth and the database have to be designed for both from the start. Android stays later.

## 2026-12-07 — Their songs belong to the login

Decided, not built. A song someone built, a song they paid to generate, and a Guitar Pro file they imported are kept with their account on `riffster.xyz`. Delete the app, install it again, sign in, and those songs are still there. The Library folder on the machine stays, so a song opens without waiting on the network, and the account is the copy that survives. Practice scores stay in the local score file. Playing the songs that ship does not require a login. The price is not settled. Nothing in the app or on the site changed for this.

## 2026-12-03 — Techniques, on the note and on every screen

A note can now say how it is played: hammer-on, pull-off, tap, slide, bend, vibrato, tremolo picking, accent, palm mute, and a fret-hand mute. A Guitar Pro file can also bring let ring, staccato, a ghost note, a harmonic, or a trill. A note with none of that still draws, plays, saves, and scores exactly as it did.

The mark lives on the note (`lib/models/technique.dart`) and nowhere else. A saved song grows an optional seventh field, so an older file still opens. Riff text uses the same short codes after `@`, such as `A2:.5@h` or `D3:1@b2~`.

- **The stage** draws the usual tab signs: H, P, T, a slide line, a bend arrow, a wavy vibrato, tremolo slashes, a palm-mute line, an X for a muted fret, and an accent. The picture is `build/stage_previews/guitar_techniques.png`.
- **A Guitar Pro file** sends the technique through `assets/gp_reader/reader.js`. The names were checked against the alphaTab copy in that folder. An unknown code is dropped and the note is kept.
- **Scoring** does not change Hit, Early, Late, or Miss. A technique the guitar can prove gets its own line on the end card, such as "Bends 6 of 8". Proved: hammer-on, pull-off, legato slide, bend, vibrato, tremolo. Timing only, so a right note is never marked wrong: tap, palm mute, accent, shift slide, chords, double stops, power chords, and a fret-hand mute. The pass marks are first guesses and have not been tuned: a bend within 0.35 semitones, a vibrato wider than 0.2, and 4 picks inside a tremolo note (`lib/music/technique_score.dart`). The detector already knew a pitch change with no attack. It now says so. That is a flag on the pluck it already made, not a new object per sample. It was not timed.
- **Practice** has a Techniques page beside Scales, Drills, and Find. Thirteen lessons, one or several mixed a bar at a time, Easy, Medium, or Hard. Each is about a minute, up the neck and back. There is no key to pick.
- **The songs that ship** are written once, at Hard. The marks are attached after the frets are chosen. A hammer written in the text can only be placed when the note before it landed on a string that can also play the next pitch, and the placer is the one that picks the string. Iron Horse is palm muted. A ballad or a melody gets one bend and vibrato. Funk slides where two notes landed on one string. A rock line hammers and pulls on the small moves. Medium keeps the hammer, the pull, the slide, the palm mute, and the accent. Easy is plain notes. A bend that comes off becomes the note it was bending to. The song screen has an Easy / Medium / Hard switch. The Library keeps a best score for each level. A score saved before this is the hard one, because hard still uses the old id.
- **Build** has a Chords / Notes switch. Chords is the book, unchanged. Notes is a neck, frets 0 to 12. A click drops that note. Quarter, eighth, and sixteenth follow the lane tempo, and a rest can be dropped too. The chips on a selected note offer only what that note can do: no hammer on the first note, no bend on an open string.
- **Create** is a form, in a debug build only. It asks for a lick, a riff, or an exercise, then a key, a tempo, a level, a length, a feel, which techniques to feature, and a line about the sound. Claude replies in the same riff text, plus a chord chart, so the reply goes through the same reader and gets a band. The app checks that the bars add up, every note is on the neck, and every technique is playable. A bad reply is asked for once more, then refused in plain words. The prompt says to write original material and never a named song's melody or signature part. The key is the environment variable `RIFFSTER_ANTHROPIC_KEY` on this machine. A release build does not read it, and the download's rail still says Soon.

Checked: `dart analyze` is clean and 259 tests pass. The technique preview was looked at: hammer, pull, slide, a full bend, vibrato, tremolo with a palm mute, an X, and a tap all show. The Windows release build finished with warnings as errors, in 27 seconds. A CMake note from the web view plugin was already there and is not from this work.

Not checked, because it needs a guitar and ears: whether a bend, a hammer, and a vibrato are judged fairly, whether the signs read well while a song scrolls, and whether a Create reply is worth playing. The pass marks stay first guesses until these clips exist. Record them with the debug clip button, one each: a picked note, a hammer-on, a pull-off, a legato slide, a half bend, a full bend, vibrato, tremolo picking, a palm-muted chug, and a fret-hand mute.

The Windows zip was rebuilt the same day, 4 December 2026, 18 MB. It also carries the neck-length scales.

## 2026-12-03 — Scales run the whole neck

A scale was one octave up and back, about 11 seconds, and a different one for every key. Practice now has one of each shape. Major shapes are in G and minor shapes are in A. A few notes on each string, then the hand moves up and does it again, out to the 12th fret, and back down the same way. A pentatonic is two notes a string. A major or minor scale is three. The 12th fret is the octave, so the patterns past it are these patterns again. The root chips are gone from the scale page. Drills still have a key and a short length.

The frets are written out in `practiceLine`. The placer looks for the smallest hand move, and this exercise is the long moves up a string.

Checked: the scale tests and the Practice widget test. A guitar's A minor pentatonic is over 40 seconds.

Shipped in the 4 December 2026 download.

## 2026-12-03 — The band, and bass put away

**The band.** Every song that ships, the warm-up, and every scale and drill now has a band behind it: drums, bass, and a second guitar. A file you open is still just your part. Find the note is silent. The stage has a Band button under the neck, and on guitar a Rhythm / Lead switch next to it. You pick the part you are playing and the band plays the other one. Both are remembered.

- **What the band plays is notes, worked out from a chord chart.** A song now carries a `BandChart` (`lib/models/band_chart.dart`): a feel and a row of chords, such as rock over `E5 | E5 G5 | C5 G5 | A5 B5 E5 E5`. `bandFor` in `lib/music/band.dart` turns that into kick, snare, hi-hat, bass, strummed chords, and short lead fills. There are 13 feels. Each one is a few rows of text, one character a step, so a groove can be read and changed without touching the code around it. Riffs get a bass that doubles the line an octave down. Melodies get a bass on the chord roots. A practice line gets the chord its scale belongs to.
- **What it sounds like is 22 short recordings**, in `assets/band/`, all given to the public domain (CC0) by their makers: Big Rusty Drums and Emilyguitar from Karoryfer Samples, and Finger Bass YR from FreePats. `assets/band/CREDITS.txt` names them and ships with the app. `tool/make_band_samples.py` rebuilds the folder from the sources. A pitched note plays the nearest recording a little faster or slower. The plan was to record the guitar notes on the owner's guitar. These stand in until that happens.
- **Where it is mixed.** On the audio thread that already makes the click and passes the guitar through, in `windows/runner/band_mixer.h`. It starts each note on the exact frame it is due, at any speed, and wraps a loop on the exact frame too.
- **Two clocks, and which one leads.** The screen counts frames of picture and the speaker counts frames of sound. Left alone they drift apart. While the band plays, the band's clock leads: the audio thread reports where it is after each buffer, and `BandPlayer` (`lib/audio/band_player.dart`) stretches or squeezes each screen frame to close a tenth of the gap. `PracticeRun` was left as it was. The count-in clicks come from the band too, so the click and the first note share one clock.
- **Where it is silent.** The band only sounds when a guitar cable or an iRig is open on its own, which is the low-delay path. On the room mic it stays silent, because the mic would hear the speakers. With nothing plugged in, or on the shared Windows path, it is silent too, and the stage says which. With the band off or silent, everything runs exactly as it did before.

**Bass is put away.** The owner no longer has one. `offeredInstruments` in `lib/models/instrument.dart` lists guitar only. With one instrument on offer the first-launch question is skipped, the switch is gone from the rail, a saved "bass" opens as guitar, and the part picker says "A bass part" without telling you to switch. All the bass code and its tests stay. Adding bass back to that list brings back every way of choosing it. The website still talks about bass and was left alone.

Checked: 236 tests pass and the analyzer is clean. The Windows release builds with warnings as errors, and the built app opened, ran for 12 seconds, and closed cleanly. Every song was rendered through the real mixer off-line: notes land within one frame of sound (about 0.02 ms) at full speed, at 70 and 50 percent, and after 33 passes of a loop, and the loudest moment of the loudest song is 0.68 of full.

Still to check, because it needs ears and a cable: how the band sounds, whether the levels are right, and whether the stage and the band stay together on the real cable. The levels were set by measuring loudness, with nobody listening.

The Windows zip was rebuilt the same day, 3 December 2026, 18 MB. It also carries Find the note, trouble spots, days on Home, and the guitar copies of the songs, which had been waiting since 15 November.

## 2026-12-03 — Guitar gets the songs

The Library was empty on guitar. Every song that ships was a bass line. Each of those lines now also ships one octave higher, placed on the guitar neck by the same placer. The pitch is 12 higher because that is one octave, and a guitar's low E is a bass's low E raised by that much. Practice already followed the selected instrument, so scales and drills were left as they are.

Checked: the originals tests, including that every guitar pitch is the matching bass pitch plus 12.

## 2026-12-03 — The bass was sold

The owner sold the bass and is not coming back to it. Bass stays in the app. Nothing bass-only gets built, and nothing is treated as checked because a guitar played the same fret. Those four strings are the same note names one octave higher, and the score wants the exact pitch.

Guitar is the instrument we build and test from here. Stage 6, Build for bass, stays paused. The open "play this on the bass" items in `TODOS.md` are closed.

## 2026-11-15 — Stage 5: trouble spots, and days on Home

The end-of-run card has a Trouble spots button when any bar was missed. One press loops from the first missed bar through the last, at 70 percent, and starts playing. A pass is clean when every note in the loop was played. Early and late still count. Three clean passes raise the speed one tenth, up to full. A miss starts that count over. Changing the speed or the loop yourself ends the ladder. The check waits until the loop has wrapped, because the last note's miss is only known once its window has closed.

Home shows days in a row and minutes played, under the greeting. A day counts when something is actually playing, not when the app is open. Yesterday's streak still shows, because the day is not missed until it ends. Two days without playing reads as none until you play again. The minutes are the total, and a stalled frame is capped at one second so waking the machine cannot add an hour. Both live in the settings file with the instrument and the wood.

Checked: the trouble-spot test, the settings tests, and the Home and end-of-run widget tests pass. The analyzer is clean on the files this touches.

Shipped in the 3 December 2026 download.

## 2026-11-15 — Stage 5: Find the note

Practice has a third page, Find, next to Scales and Drills. The app names a note. Anywhere, any octave of that name counts, on any string. This octave wants that exact pitch, spelled the same way the Heard box spells it (`E1`, `F#2`). A sound with no pitch is ignored, so a scratch does not fail the note. A miss stays on the question and says what was heard. A hit asks for a different note and counts how many have been found. There is no scrolling song on this page, and the play keys stay quiet.

The sitting is `FindNote` in `lib/music/find_note.dart`. The page is `FindNoteView`. It is not saved to the Library.

Checked: the find-note tests and the Practice widget tests pass, and the analyzer is clean on the files this touches.

Shipped in the 3 December 2026 download.

## 2026-11-14 — Stage 5: drills

Practice has a second page, Drills, next to Scales. Six exercises, each with the same four knobs: key, length (2, 4, or 8 bars), note value (quarter, eighth, sixteenth), and difficulty.

- **Where a drill is built.** `practiceDrill` in `lib/music/drill_line.dart`. It returns an ordinary song, so the stage, the score, and the speed dock are unchanged. A drill is not saved to the Library.
- **Two of them name the string and the fret.** A finger warm-up is 1-2-3-4 up the strings and back down, starting at the root's fret. Easy is that shape, medium starts two frets higher, hard plays the shape and then the next position. String crossing stays on the root's fret and changes string: two strings, then three, then the whole set and back. The placer's job is to avoid extra shifts and crossings, so giving it these two would let it solve the exercise. The fingers on the warm-up are stored with the note, so the way back down keeps 1-2-3-4.
- **The other four are pitches, and the placer picks the frets.** Octave jumps (root and octave, then from the next scale tone, then every degree of the major scale). Root and fifth (the same idea, a fifth apart). Rhythm on one note: easy is steady, medium is note then rest, hard is two notes, a gap, and a note. The rest is a missing note, and the next one stays on the grid. The scale walk moves one scale tone at a time inside a box: four semitones, then seven, then the octave. The step comes from a fixed sum of the knobs, so the same knobs always build the same line. Playing it again is practice. A new root or a new difficulty is a different line.
- **The page.** `PracticePageSwitch` and `DrillChoices` in `lib/widgets/practice/drill_choices.dart`. The root chips are shared with the scales (`practice_chip.dart`).

Checked: the drill tests and the two Practice widget tests pass, and the analyzer is clean on the files this touches.

The Windows zip was rebuilt the same day, 14 November 2026, 14 MB, so the download has the drills.

## 2026-11-13 — Stage 5 started: scales and arpeggios

Practice opens from the rail. A root, a scale, and an arpeggio put one octave on the stage, up and back down, and the run scores it like a song. The line starts on the lowest root the neck has, so an E scale on bass starts on the open E and a C scale starts a minor third higher. The same placer that sits a melody picks the frets.

Major, minor, both pentatonics, blues, and the five arpeggios (major, minor, 7, maj7, m7). Drills, Find the note, trouble spots, and the streak on Home are still ahead. The drum groove waits for a switch to Claude Fable 5.2, written into the plan and `TODOS.md`. Stage 8 waits for the same switch.

The Windows zip was rebuilt the same day, still 13 November 2026, 14 MB, so the download has Practice.

## 2026-11-13 — The mark stays gold

Tried painting the husky's blue eye into the mark. It broke the drawing: the eye stopped reading as part of the gold line work. The mark, the Windows icon, and the site favicon are back to gold lines and the pink tongue. Both eyes match.

## 2026-11-13 — Stage 4, second half: Library, originals, old tunes

The Library opens from the rail. A part opened from a file is kept there by itself, with a Remove button on its card. A finished run through the whole song keeps a best score for each speed it was played at. Twelve riffs, three melodies, and three old tunes ship with the app for bass.

- **Library store.** `lib/data/library_store.dart`. One small JSON file per song of yours under `<appSupport>/library/`, named from the title and instrument (`libraryIdOf`). Scores for every song live beside them in one `scores.json`. The songs that come with the app are Dart data (`lib/data/originals.dart`), not files on disk, so a user can never delete them by mistake. Saving a song with the same title on the same instrument replaces the file and keeps its scores. A damaged file is skipped, like the settings.
- **When a score counts.** Only a run that judged every note and never went back: `PracticeRun.judgedWholeSong`. The speed it belongs to is `scoredSpeed`, the slowest the song ran during that score. Slowing for one hard bar and speeding up again still counts as the slow speed. A run started partway through, or one that seeks back to redo a stretch, keeps no Library score.
- **The page.** `lib/screens/library_area.dart`. Groups: Your songs, Riffster originals, Old tunes. Cards show tempo, bar count, a one-line about, and up to three best scores (fastest first), or "NOT PLAYED YET". Only the instrument in hand is listed, so guitar opens empty until a guitar part is opened from a file.
- **How the originals are written.** `lib/music/riff_text.dart` reads a line like `E1:.5 G1:.5 A1:1 | ...` into pitches and bars. The same placer that sits a melody on the neck picks the frets. Fractions are for triplets. A bar that does not add up to the beat count is a typing mistake and throws. The old tunes: Ode to Joy, Amazing Grace (3/4), Greensleeves (3/4). Count-in is still four beats even on the 3/4 tunes.

Checked: 186 tests pass and the analyzer is clean. New tests cover the riff text, every built-in song sitting on the bass neck, the store on disk and in memory, scoredSpeed and judgedWholeSong, and the Library page (open a card, keep a score at 70%, skip a mid-song start, remove one of yours). Pictures are in `build/stage_previews/` (`screen_library_bass`, `_lower`, `_guitar`).

Not checked: how the originals feel on the real bass, and the user's own file saved into Your songs from the Open dialog.

The Windows zip was rebuilt the same day, dated 13 November 2026, 14 MB, so the download has the Library, the originals, and melody on bass.

## 2026-11-13 — Stage 4, first half: parts, the placer, melody on bass

Opening a file now sorts its parts by the instrument in hand, and on bass any other part can be played as a melody. The Library, the originals, and the old tunes followed the same day.

- **The reader sends more.** `assets/gp_reader/reader.js` sends each part's tuning: the pitch of every open string, top line first. It used to send only a string count. It also sends every note. Before, a note on a seventh string was dropped, and so was every note of a voice or a keyboard, because those have no string to draw on. They are wanted now for their pitch and time. A note with no string is sent on string 0. Ties are followed through alphaTab's own link from a tied note to the note it lengthens, which also works for a part with no strings.
- **What a part is.** `ImportedTrack.instrument` reads the tuning: four strings near a bass's low E is a bass, six near a guitar's is a guitar, anything else is null. The count alone is not enough, since a ukulele has four strings. A part tuned down a step still counts.
- **The picker.** `lib/import/part_choices.dart` sorts the parts and `lib/widgets/part_picker.dart` shows them in up to three groups. On bass: "Written for bass", then "Play its melody on bass" with a Low and High switch, then "Cannot be played here". On guitar: "Written for guitar", then the rest, each saying why: "A bass part · switch to Bass to play it", "7 strings · not supported yet", "Not a guitar part". A five-string bass part reads "5 strings · not supported yet". It used to open on the six-line staff with guitar string names. A part in another tuning says so: "tuned D1 A1 D2 G2". The picker is skipped only for a file with one part, written for the instrument in hand. A bass part opened while on guitar used to switch the whole app to bass without a word, and now it cannot be chosen.
- **The placer.** `lib/music/place_on_neck.dart` takes pitches and picks a string and fret for each, so the hand moves as little as possible. It weighs every way of playing the whole line and keeps the cheapest: moving the hand costs the most, crossing strings a little, and a small pull toward the nut settles ties. An open string makes a move cheaper, because the hand can travel while it rings. A C major scale comes out in first position with open D and G. An A minor pentatonic comes out as the box at the 5th fret. It works for bass and guitar and stops at fret 20. Scales, drills, and the generator are meant to use it too.
- **Melody on bass.** `lib/music/melody_on_bass.dart`. A chord becomes its top note. The whole line moves by octaves to where the most notes fit the neck, so the key does not change. Low is the lowest octave that fits. High is the octave above, when that loses no notes. A note still off the neck is moved an octave by itself. The result is an ordinary song titled like "Night Drive — Lead guitar on bass": scored, slowed, and looped like any other. Nothing is sent anywhere, and the app only moves notes that are already in the user's file.
- **One switch widget.** The Low and High switch and the Bass and Guitar switch are the same widget now, `lib/widgets/segment_switch.dart`.

Checked: 159 tests pass and the analyzer is clean. New tests cover the placer, the melody rules, how parts are sorted, the picker on both instruments, and the tuning read from the reader's reply. `node tool/check_reader.cjs` runs `reader.js` outside the app against a small made-up score with a guitar, a bass, a five-string, a seven-string, and a keyboard. The test fixture was also read through the real hidden web view in a debug build, and its tuning arrived. Pictures of the picker and of a melody both ways are in `build/stage_previews/`.

Not checked: the picker in the running window with one of the user's own files, and how a placed melody feels on the bass. The placer does not look at how much time there is between notes, so a slow line gets the same fingering as a fast one. That is worth a second look once a real melody has been played.

The Windows zip was rebuilt with the rest of Stage 4 the same day.

## 2026-11-13 — Stage 3: the shell

The app now has a frame around it. A rail runs down the left with the six areas, the instrument switch, and a chip that shows what the app is listening to. The app opens on Home.

- **The rail.** Home, Songs, Practice, Build, Create, Library. Home and Songs open. Build opens on guitar, where it is the chord book. Practice, Create, and Library are listed, dim, and marked SOON, and Build is the same on bass. Which areas open is one function, `AppArea.readyFor` in `lib/widgets/shell/app_area.dart`.
- **Home.** The song on the stage with a gold play button, and four doors: Songs opens a Guitar Pro file, Build opens the chord book on guitar, Practice and Create are marked SOON. A door lifts and its edge turns gold under the pointer. The chooser's two cards did that already, and both now use one widget, `lib/widgets/lift_card.dart`.
- **Songs and Build.** Songs is the stage as it was. Build is the chord book above the stage, as it was. The Chords and Song buttons are gone, because the rail does that job. Open sits beside the song's title. Each keeps its own run, so leaving a song for Home or Build and coming back finds it where it was. Whatever is playing is paused when you leave.
- **The input panel.** The row of input controls that sat under the play controls is gone. Pressing the chip slides a panel out with the same controls: Cable, iRig, Mic, the status line, the level, Look again, the timing check, the debug clip recorder, the volume, and the speaker switch. A click anywhere else puts it away. The chip turns rose and says "No sound" or "No input" when something needs doing, and counts the seconds while a clip records.
- **The tuner.** In the input panel. Play an open string and it names the string, a needle shows how far off it is, and the words say "12 cents flat", "In tune" (within 5 cents), or "Over a semitone flat". It measures against the instrument's open strings and not against the nearest note name. A D string that has slipped 60 cents is nearer to C sharp than to D, and a tuner that says "C sharp, a little sharp" sends you the wrong way. The pitch comes from the listener that already scores notes: `PluckDetector.ringingHertz`.
- **Moving about.** An area fades in and rises a few pixels as the last one fades out. The panel slides in from the rail.
- **The chord book** keeps its layout and every behaviour. Its text now uses the named styles in the theme file.

The stage screen has more room. The top bar and the input row are gone, so nothing on Songs is near the bottom edge.

Space, R, L, minus, and plus do nothing on Home, which has no stage.

Checked: 128 tests pass and the analyzer is clean. New tests cover the rail, Home, leaving a playing song, switching to bass inside the chord book, the panel opening and closing, the tuner's words, and the pitch the tuner reads. The debug window was opened on the real cable: Home, Songs, and the panel all came up, and the cable opened in exclusive mode. Pictures are in `build/stage_previews/`.

**The tuner's first dial was wrong, fixed the same night.** The user tuned E, A, and G with it and said the needle did not move on D. The dial only reached 50 cents each way, the D string was 57 flat, and a needle with no sound rested at the left stop. So a D that was being heard correctly put the needle exactly where it sits when nothing is heard. The listener was not at fault: run over the open-strings clip, it gives the tuner the D's pitch for the whole time the string rings, and a made-up tone sliding across the border between C sharp and D keeps a reading the whole way. The dial now reaches a semitone each way, and with no sound there is no needle at all, so a needle anywhere means a string is heard.

Not checked: the new dial on the real D string.

The Windows zip was rebuilt the same night, dated 13 November 2026, so the download has the shell, the tuner, and the silent-input fix. The clips on the marketing page still show the old top bar. `tool/site_clips_test.dart` was changed to find its way through the rail and has not been run.

## 2026-11-13 — Four bass clips, and a D string that was flat

The four takes asked for in Stage 2 are in `test/clips/`. In order: the open strings, the 12th fret on each, the warm-up played slowly, and the warm-up played fast with the notes touching.

**Corrected the same day.** This entry first said the listener named the D string a semitone flat. That was wrong. The pitch in the clips was measured a second way, outside the app, and the D string itself was 57 to 61 cents flat on every take: the open D rang at 71.04 Hz where a D in tune is 73.42. The E, A, and G strings were within 13 cents. An E at the 12th fret of the E string read E2, and the same E on the D string read D#2, which is the string and not the listener. A note that far off sits almost on the border between two names, so it flickered between them.

The answer files now say what sounded. A note on the D string is written as the note a semitone under the one fretted, and each file says so in a comment. The recorder had also copied the warm-up into the first two files, which were open strings and the 12th fret.

Scored against those answers, and that score is the bar in `test/clips/best.json`. A later change to the listener may lower a number and may not raise one.

- Open strings: all four found, plus one extra, the flat D flickering to the name above.
- 12th fret: all four found, plus three extras. The D string flickered again, and the E was counted twice.
- Slow warm-up: all 11 notes found, plus 2 extras. One is an F#1 heard just before the G1.
- Fast warm-up: all 11 found, plus 18 extras. Ringing notes were counted again, and the last open E was counted several times over.

So the listener's real faults in these clips are a ringing note counted again and the 12th-fret E counted twice. The D string needs tuning up, and the tuner in the input panel will show it. Takes recorded after that would be a steadier test, because these four have notes sitting on a border.

The download does not have these clips. They live in the project, for the listener test.

## 2026-11-12 — An input that sends no sound is noticed

A whole warm-up was played on the bass and the card said "Nothing was heard on this run". The clip saved from that take was 44 bytes: a header and no sound.

What was measured in that window: the cable was open, the status line had no "· exclusive", and the listener had received zero samples since launch. Windows listed Riffster's hold on the cable as idle, and no other program had it open by then. Pressing Look again opened the cable in exclusive mode and sound flowed at once.

So the fast path was refused when the window opened, the fallback opened and stayed silent, and the app never tried again. It only reopened an input when the list of devices changed. What refused the fast path at launch is not known. Another program holding the cable at that moment would do it, and so would a second Riffster window. Why the fallback gave no sound is not known either.

The fix is in `lib/audio/silence_watch.dart`. An open input sends chunks of sound all the time, even in a quiet room, so none at all means it is dead. The app already looks at the devices every two seconds. Two looks in a row with no chunks now close the input and open it again, and that repeats until sound arrives. While it lasts the status line says "No sound is arriving. Close any other app using this input."

Checked: the rule has its own tests, and the status line has one. A fresh debug window opened the cable in exclusive mode and was left alone, with sound arriving without a gap for the 20 seconds it was watched. The silent case itself has not happened again, so the reopen has not been seen working on the real cable.

The empty clip was deleted. The earlier clip that did not match its answer is in `build/held-clips/`, outside the tests.

The zip was rebuilt on 2026-11-13, so the download has this fix.

## 2026-11-12 — The red X waits until the note has gone

A wrong sound near an upcoming note was marked on that note at once, so the rose X flashed on as the circle met the line. Playing the right note a moment later wiped it, which felt strict. A wrong sound is now only an extra note. The X is drawn when the note's window closes with nothing having saved it, which is after the circle has left the line.

## 2026-11-12 — One timing, the circle

Played on the bass, the circle window felt right, so Easy, Medium, and Hard are gone. There is one on-time window, 120 ms of song time: strike as the gold line touches the circle, or while the line is anywhere on it. The Timing buttons are off the practice screen, and a saved choice from before is ignored.

## 2026-11-12 — The circle is the on-time window

A perfect run at 50% speed was still told it was about 62 ms early. The window was 120 real milliseconds, so slowing the song shrank it on screen: at half speed only the middle of the circle counted, and striking as the line touched the circle was early.

On time is now song time, the clock the notes scroll on. Medium is the circle. Striking as the gold line touches it is on time, and so is striking while the line is anywhere on it. Easy reaches past the circle and Hard asks for the middle, same as before. The gold band stays the width of that window when the speed changes, and the line before Play says to play as the line touches the note.

The timing gauge says "On the beat" for any strike inside the window. The number it shows past that is how far beyond the circle, not how far from the centre. The end-of-run card does the same, so a run that hit every note is not told to let the note come to the line.

## 2026-11-12 — A clip shows that it is recording

Record clip only changed its words to Save clip, so after Restart it was unclear whether the tape was still rolling. Restart and Play only move the song. While a clip is open, the status line is now rose and counts the seconds, and it says restart does not stop it. Save clip is a rose button for that same stretch. This is the debug window only. The download has no recorder, so the zip is unchanged.

## 2026-11-12 — Riffster has a face

The brand mark is a line drawing of the owner's dog: pointed ears, cheek fluff, two eyebrow dots, a grin, and a pink tongue. It is drawn in the app's gold on a dark brown tile. The tongue is the only other color.

Where it is used:

- The Windows icon: the `.exe`, the taskbar, and the window's corner (`windows/runner/resources/app_icon.ico`).
- Inside the app, beside the name on the chooser and at the top of the practice screen. Both use one widget, `lib/widgets/wordmark.dart`.
- On the site: the browser tab icon, above the name on the homepage, and beside the name in the `/preview` header (`src/components/brand-mark.tsx`).

There are two drawings of the same dog in `tool/brand/`. The detailed one is the mark. The simple one has the same outline with solid eyes and a solid nose, and it is used for the 16, 24, and 32 pixel icons, where fine lines blur into a smudge. `tool/brand/make_brand.py` turns the two drawings into every file above. It cuts the dog off its tile, so the mark can sit on any dark background, and it thickens the lines for the small sizes. Run it again if the artwork changes. The command is at the top of that file.

The Windows zip was rebuilt and pushed with this change, so the download carries the icon.

Not done: the footer on `/preview` and the browser build in `web/` still have no dog. A picture for link previews is still open in `TODOS.md`, and the mark is the obvious thing to put on it.

## 2026-11-12 — Easy, Medium, and Hard timing

A real run on the new build was 82% on time, with the misses at zero and the early notes about 88 ms ahead. That is fair, and it still felt strict. Timing now has three settings, saved with the wood and the instrument. They sit at the bottom of the practice screen, next to the woods.

- Easy is 200 ms each side of the beat. A loose pluck still counts.
- Medium is 120 ms. This is the default, and it is the ring on the playhead: a note touching the gold line at full speed is a hit.
- Hard is 70 ms. The note has to be near the middle of the ring.

The gold band around the playhead and the green part of the timing gauge both use the chosen window, so the picture and the score stay the same thing. A note past 250 ms is still a miss on every setting, because that sound belongs to a different beat. Changing the setting marks the notes that follow. Notes already marked stay as they were.

## 2026-11-12 — The download includes the rings

The Windows zip on the site was still the build from before the timing change, so downloading it again showed the old playhead. `riffster-site/public/Riffster-windows.zip` is now the current build: 120 ms on time, the Heard box only reports a note that counted, and a gold ring on each string at the playhead.

From here, a change to the app goes into that zip in the same push. A push of the source alone updates the site and leaves the download on the old program.

## 2026-11-12 — Fairer timing, and a Heard box that only reports notes

First report from a real bass: sound works and the notes are detected well. Two things were off.

**Timing was too strict on early.** On time was 80 ms each side of the beat. A bass note is drawn 40 pixels wide and the warm-up scrolls at 170 pixels a second, so the circle first touches the gold line 118 ms before the beat. A pluck on that leading edge looked right and was marked early. On time is now 120 ms each side (`onTimeMs` in `lib/music/score_note.dart`). At full speed, a note that is touching the gold line is on time, on bass and on guitar, for any song. A test holds the note size, the scroll speed, and the window together. The band drawn around the playhead and the green part of the timing gauge follow the same number, so both are wider. Early and late still run out to 250 ms.

**The Heard box said "Miss" on a run with no missed notes.** The box reported every sound, and called any sound that matched no note a miss. An extra sound is not a missed note. During a run the box, its pill, and the timing gauge now change only when a note counts: on time, early, or late. While paused the box still names whatever it hears, with no verdict, so the cable can be checked.

**When to pluck was a guess.** Every string now has a ring where it crosses the gold line. The ring is the size of a note at the moment the note is due, so the rule can be read off the screen: play the note as it fills its ring. The line shown before Play says the same thing. The playhead and its band were made a little taller so the outer rings sit inside them. It is drawn in `_paintTargets` in `lib/widgets/stage/stage_painter.dart`.

Not changed, and worth knowing:

- None of this had been played on the bass when it was written. The user then played the older download: about 99 ms early on average, no misses, and 33 extra sounds. The timing check had not been run, so the cable delay was still a guess.
- Where the extra sounds come from is not confirmed. The likely source is a ringing bass string being read a second time, an octave up. That would also fit the box showing a name like G2. It needs recorded clips from the bass to prove and fix (Stage 2).
- Extra sounds are still counted for the end-of-run card ("sounds were wrong or extra notes"). That line may overstate for the same reason.
- At a slowed speed the window is still 120 real milliseconds, while the note crosses the line more slowly. At 50% a pluck on the leading edge is still early.
- The clips on the shelved marketing page were filmed with the 80 ms rule. One note in them is marked late at 118 ms, which is now on time. The filming script is updated, and the clips are not filmed again yet.
- The Windows download was updated later the same day. See the entry above.

## 2026-11-12 — The download is a real zip

The file at `riffster-site/public/Riffster-windows.zip` was a tar archive with a `.zip` name. `tar -a` does not write the zip format Windows Explorer opens, so the download from the site would not unzip. It is the same Windows build, repacked as a zip. The page now says 15 MB.

## 2026-11-12 — The marketing page is shelved

The product is not ready to be sold that way, so the public homepage is a short note: the app is still in development, with the Windows download under it. None of the marketing page was deleted. It lives at `/preview`, which search engines are told to skip, and it is not linked from the homepage. Putting it back is one change in `src/app/page.tsx`: import `LandingPage` again.

## 2026-11-12 — The site is a marketing page, with the app on film

The site now sells the app. It has the app's own finish: the smoked-glass panels, the gold with a lit top edge, the lamp-lit room, the two typefaces.

What is on the page, top to bottom:

- A headline and the download, over a clip of the whole app counting in, playing the bass warm-up, and showing its result card. The window leans back and stands up as you scroll.
- Scoring: a close clip of the playhead showing a hit, an early, a late, and a miss, with the timing gauge moving beside it.
- Bass first: a neck across the whole page whose four strings can be plucked with the pointer. They swing and die away, and pluck themselves quietly when left alone. There is no sound.
- The three woods: buttons for ebony, rosewood, and maple that swap the board under the same run without the phrase starting over.
- Practice tools: the count-in, speed, bar loop, Guitar Pro files, the timing check, and the result card, with the five keys under them.
- Guitar: a clip of chord changes on rosewood, and the first row of the chord book.
- Platforms: Windows is out now. iPhone and Android are marked "In the works", with no date. The phones show the Windows play area, and the page says so.
- The download again, with the three first-run steps.

The clips are the real app. `tool/site_clips_test.dart` runs the app's own widgets one frame at a time, 60 frames a second, with the notes played by a script, and pipes each frame to ffmpeg. So the film cannot drift from the app: film it again and it matches. Nothing was plugged in. The script tells the run "this note was played, 12 ms early", which is the same call the listener makes.

Sections fade up as they are scrolled to, and a clip plays only while it is on screen. Someone who has asked their device for less movement gets stills with a play button, still strings, and no fades.

`riffster-site/public/media` holds six clips and their stills, about 7.5 MB together.

Not done, and worth knowing:

- The clips show notes being scored. That part of the app has still not been heard on a real bass (see Stage 2 below).
- The phone layouts do not exist yet. The page promises iPhone and Android without a date.

## 2026-11-12 — The download page looks like a product

The page is no longer one centered column. It now has a headline, a still picture of the play area, three short points, three steps, and the download. The picture is drawn in CSS with the app's own finger colors (cream for an open string, green for the middle finger, gold for the ring). It is not a screenshot and not another product's board.

The shape is borrowed from a practice-app site: one claim, the product under it, then a few cards. The colors, the type, and the words stay Riffster's. Nothing on the page promises a feature the app does not have yet.

## 2026-11-12 — A download page, in its own folder

`riffster-site/` is a Next.js app for the download page. It does not change the Flutter app. Flutter never reads that folder.

The page says what Riffster is, and offers a Windows download. The file is `riffster-site/public/Riffster-windows.zip`, a release build of the whole app (the program plus the files that have to sit beside it). It is about 35 MB. The zip is committed, so a push carries the download. `.vercelignore` leaves it out of the ignore list on purpose, so a Vercel upload from that folder still carries it too.

It is live at https://riffster-site.vercel.app, on the Pace Projects team (the Vercel name for that team is `storm-chain`). `riffster.xyz` is attached to that project, and Namecheap now points the name at Vercel. The GitHub repo is connected, and Vercel's root directory is `riffster-site`, so a push builds the site and leaves the Flutter app alone. The first connection built the repo root, which is the Flutter app, and that deploy failed. The Windows zip is in the site folder, so a push carries the download too.

## 2026-11-11 — Stage 2: the bass is heard (built, not yet played on a real bass)

The code for Stage 2 is in. None of it has been heard with a real instrument yet, so the stage is not finished. The list of what is unchecked is at the bottom of this entry.

What you see:

- The low strings of a bass are now in range. The listener covers each instrument's own range: on bass, two semitones under the open E up to fret 24 on the G string.
- A TIMING gauge in the strip at the top right. A dot shows how many milliseconds early or late the last note was, with a green band as wide as "on time".
- The count-in clicks: a higher tick on beat one, then three lower ones. It sounds only when a guitar cable input is open. With the room mic there is no click, because the mic would hear it. There is no switch to turn the click off yet.
- A Timing check button appears in the input row once an input is open. It plays four clicks to get ready and eight to measure, you play one note on each, and it shows "Your notes arrive N ms after the click." Use it saves that number for that input, and the button then reads "Timing N ms". From then on scoring uses the measured number and not the guess of 20, 35, or 50 ms. With the room mic the button is greyed out.
- In a debug build started from the project folder, a Record clip button saves what the cable heard to `test/clips/` as a WAV, with a text file of the notes on the stage beside it. This is a tool for tuning the listener. It is not in a release build.

What changed underneath:

- `lib/audio/pluck_detector.dart` is the new listener, used by both instruments. It answers two questions apart. When was the string plucked: the moment the level jumps. What note was it: the pitch, read a few cycles later once the wave has settled. The score uses the pluck time, so a low note that takes longer to name is not called late. A pitch that changes with no silence (a hammer-on, or a fast line) is a new note, and the detector searches for the exact sample where the old note gave way. A strum with no single pitch is reported at once with no pitch, and counts only toward a chord.
- `lib/audio/pitch.dart` finds how long one cycle of the wave is (the YIN method) and returns nothing when the window is too short to be sure, where the old code guessed.
- `lib/audio/sample_clock.dart` turns "sample number 48,213" into a time on the app's clock. Chunks of sound reach the app late but never early, so the quickest recent arrival is the honest one.
- The exclusive cable path sends sound to the app every 5 ms (it was 20 ms).
- The click is made on the native audio thread in exclusive mode, in `windows/runner/guitar_monitor.cpp`, because that thread owns the speakers there. On the shared path it is a tiny sound loaded into the speaker engine.
- `lib/music/timing_check.dart` works out the delay: each click is paired with its nearest note, and the answer is the middle value, so one fumbled note does not move it. Too few notes, or notes spread too widely, give no answer.
- `lib/data/settings_store.dart` keeps the measured delay per input route (device name plus the way Windows opened it).
- `test/bass_clips_test.dart` scores the listener against every clip in `test/clips/` and keeps the best score each clip has had in `test/clips/best.json`. A change that hears a clip worse fails the test.

One thing done differently from the plan, on purpose:

- The plan said the detector would run off the screen thread. It runs on the main thread. Measured on made-up audio, it costs between 1 and 20 ms of work per second of sound, which is small next to the 16 ms a frame has 60 times a second. A second thread would add a hand-off delay to every note and more code to keep right. If the performance overlay shows dropped frames on a real bass, this is the first thing to move.

Checked:

- 106 automated tests pass, and the analyzer is clean. The listener's tests use made-up string sounds: every open bass string and its 12th fret, a low E under a louder overtone, two notes with no gap, the same note plucked three times, a fast line with no gaps, a hammer-on, a strummed chord, and the guitar's range. Pluck times land within 5 ms, hammer-ons within 10 ms.
- The Windows app builds with the new native click and runs. With the room mic on, real sound flowed through the new listener to the HEARD box with no errors.

Not checked yet, said plainly:

- No bass or guitar was plugged in. The right note names on a real bass, the pluck times, and the two thresholds (how loud counts as a note, how sharp a jump counts as a pluck) are first guesses until clips exist.
- The click has never been heard. It compiles and the code path is tested, and that is all. Neither the exclusive click nor the shared one has sounded out of a speaker.
- The timing check has only been run by test code with made-up notes. Its number includes the time the click takes to leave the speakers, so it is right for a player following the count-in click by ear. For a player following the screen alone it may over-correct by a few milliseconds in exclusive mode, and by more on the shared path.
- The clip test has no clips, so its real-instrument case is skipped.
- Smoothness with the performance overlay is still unmeasured.

## 2026-11-11 — Stage 1: the play area is rebuilt, and bass comes first

The direction changed: Riffster is now built for a 4-string bass first, then guitar. The plan has nine stages and this is the first. The look is waiting on approval before it spreads to the rest of the app.

What you see:

- The first launch asks "What are you playing?", Bass or Guitar. The answer and the wood are saved, and a switch at the top changes instrument at any time. Bass opens on its own three-bar warm-up.
- The stage is a fretboard: wood with grain drawn in code, a bone nut with the string names, metal strings that get thicker toward the low string, and bar lines that look like fret wire with bar numbers. It is taller, and the strings and notes are larger. Ebony, Rosewood, and Maple are still the choices.
- Notes are glass discs in the finger colors, with a slim tail for how long to hold. Open strings are still rings. Chord chips and the barre outline are kept.
- A song no longer starts on its first note. The clock rests one bar early, and Play counts 4, 3, 2, 1 at the song's tempo. Pausing and playing again backs up one bar and counts in. A loop counts in only before its first pass.
- The playhead is gold, sits a fifth of the way in, and has a band around it exactly as wide as "on time" (80 ms each side).
- Playing a note: it swells as it arrives, a hit bursts a green ring and shakes the string, early or late shows the word in gold, and a miss dims. The count of notes in a row bounces, and the playhead glows warmer at 10, 25, and 50.
- A strip at the top right shows the note heard, how it was judged, notes in a row, and the share on time.
- The dock under the stage: Restart, Play, Loop with a range of bars, speed from 50 to 100 percent, the position slider, and the clock. Slow practice is still judged in real milliseconds.
- Keys: Space plays and pauses, R restarts, L loops, minus and plus change the speed.
- When a run ends, a card slides up: percent on time, counts of on time, early, late, and missed, wrong or extra notes counted apart from timing, whether you lean early or late, and which bars held the misses. Dragging the slider back after a run keeps the marks on the notes, so the run can be looked over. Play clears them from that spot forward.
- Every control that was on the screen is still there: Open, Chords, Song, Loop, Play, the slider, Cable, iRig, Mic, Look again, the level bar, volume, Speaker, and the wood. The chord book and lane work as before. Chords is hidden on bass, because the book is guitar shapes.

What changed underneath:

- `lib/music/practice_run.dart` owns the clock, the marks, the loop, the speed, and the streak. It has no timer of its own, so tests move the clock by hand.
- `lib/music/song_timeline.dart` sorts a song once and finds notes with a binary search, so a long file costs the same per frame as a short one.
- The stage is two layers in `lib/widgets/stage/`: the board, painted once, and the notes, painted every frame. A frame no longer rebuilds the screen. The level meter does not either.
- `lib/theme/riffster_theme.dart` holds every color, text style, and timing. Instrument Serif and Instrument Sans ship in the app under the SIL Open Font License.
- `lib/data/settings_store.dart` keeps the instrument and wood in a small JSON file in the app's data folder.
- The Guitar Pro reader now sends bar times and each part's string count. A four-string part opens as a bass. These two were pulled forward from Stage 4, because bar lines and the bar loop need them.
- `flutter test tool/stage_previews_test.dart` saves pictures of the stage and the whole screen into `build/stage_previews/`.

Not checked yet, said plainly:

- No instrument was plugged in for this stage. Hits, early, late, and the string shake were driven by test code, not by a real pluck.
- The low bass notes are still not heard. The pitch detector's floor is above them until Stage 2.
- Smoothness was not measured with the performance overlay.
- The Space key was tested in code. In the running app I only confirmed the Play button.

## 2026-11-09 — Cable, iRig, and mic are separate switches

The practice screen has three switches: Cable, iRig, and Mic. One of them is listened to at a time. The Rocksmith cable is chosen when it is plugged in, and an iRig is chosen when the cable is absent. The room mic starts off, and plugging a guitar in turns it off. Turning a switch off leaves it off until you turn it on or unplug it and plug it back in. The mic can be turned on for scoring, and it is still never played through the speakers.

## 2026-11-09 — The chord book is grouped

Chords still opens a grid of cards you drag onto the lane. The book is no longer one pile. Open, Barre, Sevenths, Sus, Power, and More are chips, and the grid shows that group. Barre has a second row for the shape (E or A) and a third for the quality (major, minor, 7, m7, maj7), twelve roots at a time. Sevenths split into 7, m7, and maj7. Power splits into the low E string and the A string. A barre that shares a name with an open chord keeps the shape in the label, so the lane can show Bm and Bm E-shape. Every card was checked against the chord's notes before it shipped. There is still no Next button.

## 2026-11-09 — Chord cards instead of fret numbers

Chords opens every grip at once, as a grid of charts. There is no Next button and no shelf that hides the rest. Low E is the left string. O is an open string, X is muted, and the number in the dot is the finger, in the same colors as the staff. A shape that fits in four frets is drawn from the nut. A higher shape, such as the barre Bm, starts at its lowest fret so the dots stay large. The note letters sit under the strings. Open cards are warm paper, the barre card is blue, and the sevenths are green. Drag a card onto the lane under the grid. The wood picker hides on this screen.

## 2026-11-09 — Build a chord lane on the practice screen

Build sits next to the chord course. Open, Barre, and Sevenths are shelves of the same chord book. A block shows the name and the fret numbers from the low E. Dropping it on the lane or the staff adds that grip as ordinary notes. Dropping it on a chord already in the lane puts it in front. Dragging a name moves that chord. Dragging the gold edge changes how long it rings, and the next chord starts when this one ends. Loop plays the lane again. A finger that is already on the fret the next shape needs is marked "stays". A clickable neck, and marks for a bend or a vibrato, are not in this slice.

## 2026-11-06 — A volume slider for the monitor

The practice screen has a gold slider beside the level bar. Full is the four-times speaker copy. Dragging it down scales only what the speakers play. Pitch and the level bar stay on the raw cable. The choice lasts for this window. Speaker on and off is still the separate button.

## 2026-11-06 — The monitor is four times louder

Exclusive mode copies the cable straight to the speakers and skips the Windows recording level, so a strum that filled the green bar was only about a fifth of full scale on the way out. The speaker copy is now multiplied by four. Anything past full scale is flattened, so a hard hit does not wrap into fuzz. Pitch and the level bar still hear the raw cable.

## 2026-11-06 — Exclusive mode for the guitar cable

The cable is opened so Windows steps out of the way, and each short buffer is copied straight to the speakers on an audio thread. Dart hears a copy only for the pitch and the level bar, so scoring is not part of the delay. The speakers are taken over too when they accept it, which quiets other apps while the cable is the input. Speaker off writes silence and keeps the cable. If Windows refuses exclusive mode, the app falls back to the shared recorder. The status line says "exclusive" when the short path is the one open. The first build took the cable and scored the note, then never gave the speakers a second buffer, so the guitar was silent. Exclusive playback now submits the next whole buffer when the device asks, instead of waiting for the previous one to look empty. A 3 ms buffer then crackled, because the speaker asked before the cable had a full buffer. The buffer is 10 ms, and a buffer is submitted only when the speaker asks for one. That still stayed silent: the cable's signal and the speaker's request were ready together, and the wait always served the cable, so the speaker never got its turn. The speaker is now served first, and it is started with guitar already in the first buffer. The scoring guess on that path is 20 ms when the speakers were taken too, and 35 ms when playback stayed shared. The shared path stays at 50 ms. Both guesses still need a real strum.

## 2026-11-06 — Shorter delay from the string to the speaker

The gap was a queue. Windows' recorder holds a chunk of the guitar before it hands the bytes over, and the speaker holds another chunk so a gap does not click. The published recorder does not offer a short capture buffer, so `third_party/record_windows` is that package with one change: Media Foundation is asked for low latency, which keeps about one device period instead of a long pile. The speaker mix is 256 frames (about 5 ms at 48 kHz), it waits 5 ms before the first sound, and a pile past about 40 ms is dropped. A hardware jack or the Gibson app can still be shorter, because those talk to the device more directly. The 50 ms scoring guess is unchanged until a real strum shows whether notes land early. After this change the delay was smaller and still audible. The cable was plugged into a USB dock on the laptop. A dock adds a hub hop of a couple of milliseconds, not the remaining gap. The rest is still the shared Windows path: one device period in, the trip through the app, and one period back out the speakers. A port on the laptop itself is the check. Going shorter than that means taking the cable over in exclusive mode, which is not built yet.

## 2026-11-06 — The Rocksmith cable is a guitar input

The Real Tone cable shows up in Windows as Rocksmith USB Guitar Adapter. The app listens to that recording device and plays it out the PC speakers, because the cable has no headphone jack. A cable plugged in after the window opens is noticed within a couple of seconds. The first device list is taken at startup and does not update on its own. A room mic is still never played back. An iRig input is used only when that cable is absent. Rocksmith's song files stay closed.

## 2026-11-06 — Songwriting, written down only

Decided, not built. Riffster stays a practice app and also becomes a songwriter. Generator mode asks for a feel, chords that must appear, and beginner, intermediate, or advanced. Claude returns an original note list, not a copy of the named song. Builder mode is local: drag chords into order, set the time signature, and drop single notes or a riff. Both practice on the same staff, with a hit streak in the local score file. Neither is built ahead of a fair iRig score.

## 2026-11-04 — The iRig speaker is not the guitar input

Windows can start Speakers (iRig USB) while the recording side of that same device stays off. The app only listens to recording devices, so it used to say the iRig was missing. It now says the speaker is connected and the guitar input never started. That input needs IK's iRig USB ASIO driver for Windows. The same iRig works on an iPad, so the hardware is fine. The serial for registration was only on the card in the box, not on the device and not in the USB id. IK support gives that driver without the card. The firmware updater is a different tool and does not see this device. The generic USB audio driver on this PC did not start the guitar input.

## 2026-11-04 — The PC mic is not played back

Playing the laptop microphone out the speakers made it hear itself. The playback buffer was allowed to fill, so the voice returned later and later, then the loop howled. The speaker now opens only when the input is an iRig. If that guitar buffer starts to pile up, the old audio is dropped and the newest chunk is kept.

## 2026-11-04 — The guitar comes out the speaker, and misses show on the staff

The iRig jack plays audio the computer sends to that device. Listening alone never moved the speaker. The same guitar bytes are now played back there, with voice effects still off. A level bar jumps when a string sends a signal. If Windows has no live device named iRig, the line says the iRig is not connected and lists the inputs it did find. Look again rescans after the cable is plugged in. On this machine the remembered iRig USB was present in Windows but not connected.

A pluck still judges the nearest written notes. The result is drawn on the note: a green ring is a hit, gold is early or late, and a rose ring with a slash is a miss. Silence has no pitch, so a note that passes the playhead by more than 250 ms with no pluck is marked missed by the clock. A late right note can still replace that miss. Speaker can be turned off if the iRig is already monitoring and the two copies slap.

## 2026-11-04 — The app listens to the guitar

The input stream is 16-bit mono. Echo cancel, noise suppression, and auto gain stay off, because those are voice effects and they bend a fretted note. A window of samples is turned into a MIDI note by finding the first repeating period, so a loud octave overtone does not replace the note that was fretted. The pitch is shown under the finger colors. While Play is running, that pitch is scored against the nearest written notes. The buffer arrives late, so the score looks 50 ms earlier than the playhead. That guess needs a real guitar before it is trusted. The iRig headphone jack is still how the player hears themselves.

## 2026-11-04 — Scoring rules, before the iRig

The playhead can judge one sound. A single note hits when the MIDI pitch matches and the attack is within 80 ms. The same pitch on another string counts, because the mic cannot see the fret. Early and late stay inside 250 ms. Farther away is a miss. Two or more notes at the same moment are a chord, and only the strum time is checked. No audio input is wired, so the practice screen does not show a score yet.

## 2026-11-04 — Paid song generator, written down only

Decided, not built. A player will pick parameters and describe a feel ("now make a song that sounds like this song"). Claude returns an original note list, and the staff plays it. The named song is inspiration, not a chart to copy. `riffster.xyz` will hold the Anthropic key in a server-only setting. The Windows app calls the site. The key does not go in the page or the `.exe`. Parameter list, price, and accounts wait. This stays behind the iRig scorer.

## 2026-11-03 — Project start

Scaffolded the Windows Flutter app and the first sideways tab.

- Note list model (`TabNote`, `TabSong`) is what a Guitar Pro file will become.
- The practice screen scrolls a short original warm-up into a playhead. Checked in Chrome and with a widget test.
- The staff is a fixed short band. An earlier version stretched the six strings to the window height.
- Fretted notes are filled circles colored by finger: index blue, middle green, ring gold, pinky rose. Open strings stay hollow. The finger is stored on the note.
- A `web` folder exists so the same screen can be previewed in a browser. Shipping target is still Windows.
- Import, iRig scoring, and hearing yourself in the mix are not built yet.
- Flutter SDK installed at `C:\Users\blaha\flutter`. Visual Studio C++ is still required to launch the Windows window.
- End-to-end checklist added in `docs/TODOS.md`.
- `riffster.xyz` is registered at Namecheap. It is the future download page, not a hosted version of the practice app.
- The download page will be Next.js on Vercel. Flutter stays the desktop app.
- Added `C:\Users\blaha\flutter\bin` to the user PATH so new terminals can run `flutter`.
- Installed Visual Studio Build Tools 2022 with the C++ workload. `flutter run -d windows` builds `riffster.exe` and opens the warm-up. Android tooling is still missing, and that waits until the phone step.
- Guitar Pro import works in the Windows window. Open hands the file to alphaTab inside a hidden web view. The staff still only receives a note list. `test/fixtures/import_check.gp5` played through: two parts, 100 bpm, pinky and index colors, open strings hollow, the tie was not a second dot. Developer Mode is on so Flutter can link that plugin.
- Hotel California, Track 1, is the fingering trust check. The file stays in the user's Documents folder and is not a project fixture. The 7 / 9 / 10 / 11 passage was checked in the window after the hand stopped reserving a quiet fret.
- An open D is index on the G string, middle on the high e, and ring on the B string. The two 2nd-fret notes no longer share the index finger. A chord like the repeated 3-2-3 shape gives the low E the middle finger and the high e the ring finger, because one finger cannot hold both. A wide lowest fret is still an index barre.
- A chord book now supplies those fingers, and the name, when a stack matches a known grip. The written 3-2-3 shape is named G even though the tab left the open strings out. A grip with only two fretted notes, such as Em, still has to have its open strings written down, so a fragment is not labeled as the whole chord. A finger stored in the file still wins.
- Chords on the practice screen walks that same book, one grip at a time, starting at Em. Song returns to the loaded file at the spot you left. The last step is an original change, G D Em C. Nothing in the course is someone else's song. Hearing a strum still waits for the iRig.
- The staff can look like a neck. Ebony is the dark board it already had. Rosewood is a red-brown board with cream strings. Maple is blonde, so the strings, open notes, and string names flip to dark ink. The finger colors stay the same on every neck. The choice lasts until the window closes.
- A slider under the staff moves to any moment in the song. Play starts from wherever the slider is. A named chord is drawn as a gold chip so it reads as the chord, not as another fret. An index-finger barre is a blue outline around that finger and the notes inside its reach. The other fingers in the chord keep their own colors.
- Unnamed Guitar Pro parts are no longer listed as Track 1, Track 2, and so on. A name written in the file is kept. A part called Track 1 is described from its notes: single notes, chords, two notes at a time, or a harmony (the same timing as another part, different pitches). An unnamed part that copies another part exactly is left out. The other parts stay, because any of them might be the one the player wants.
- Files that leave fingers blank now get a hand position. A chord still counts one finger per fret from the lowest, and the same fret is shared only as a barre. A melody packs the frets that are actually played, so an empty fret is a small reach for the next finger instead of pushing the pinky onto the note above the middle finger. A fast hop across strings on one fret gives each string its own finger. A stored finger is kept. A shape wider than the hand stays hollow. Notes that sound together are named only when their pitches match a chord exactly, including a slash when the lowest note is not the root. Anything else stays unlabeled. The warm-up is not run through this.
