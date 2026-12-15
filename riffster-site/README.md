# Riffster site

The homepage is the full page: what the app does, with clips and stills of the real app, and the Windows download. `src/app/page.tsx` only shows `src/components/landing-page.tsx`, which lists the sections, one per file. The Windows app stays in the folder above this one.

```bash
npm run dev
```

If a change to `src/app/globals.css` does not show up, stop the dev server and start it again. It has served an old copy of the styles before.

## The download

The download file is `public/Riffster-windows.zip`. It is committed so a push updates the download. A change to the app is not in that download until this zip is rebuilt and pushed. Rebuild it from the project root, then change the date and size in `src/lib/release.ts`:

```bash
flutter build windows --release
python - << 'PY'
import os, zipfile
root = "build/windows/x64/runner/Release"
out = "riffster-site/public/Riffster-windows.zip"
with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_DEFLATED) as archive:
    for folder, _, names in os.walk(root):
        for name in names:
            full = os.path.join(folder, name)
            archive.write(full, os.path.relpath(full, root).replace(os.sep, "/"))
PY
```

Pack it with Python. `tar -a` writes a tar archive and only borrows the `.zip` name, and Windows will not open that.

## The clips

The videos and the stills in `public/media` are the real app, filmed by `tool/site_clips_test.dart` in the project above. Film them again when the app's look changes. It needs an ffmpeg program, and takes about seven minutes. A clip whose shape changes needs its new `width` and `height` in the section that shows it:

```bash
npm install --prefix build/ffmpeg ffmpeg-static
FFMPEG=build/ffmpeg/node_modules/ffmpeg-static/ffmpeg.exe flutter test tool/site_clips_test.dart
```

## The generate route

`src/app/api/generate/route.ts` is where the app's Create page sends a request for the AI to write music. The app sends its words and the player's login token. The route takes one generation from that player's month, asks Claude, and gives the generation back when there is no music to show for it.

It needs three settings on Vercel (Project, Settings, Environment Variables). Without one, the route answers with a sentence that names the one that is missing.

- `ANTHROPIC_API_KEY` is the secret. It lives only here. It is never in the app, in a reply, or in git.
- `SUPABASE_URL` is `https://zhhxskavcfyaduabmwrv.supabase.co`.
- `SUPABASE_PUBLISHABLE_KEY` is the `sb_publishable_...` key. Never the secret key: the route does not need it.

The models, the reply limits, and the fixed system line are in `src/lib/generate/settings.ts`. To try Opus on a song by name, change `WHOLE_SONG.model` there and push. The count of generations is in the database, in `supabase/migrations/0002_generations.sql` in the folder above.

To check the route with nothing real behind it:

```bash
npm run build
node tool/check_generate.mjs
```

It starts the built site with `tool/fake_services.mjs` loaded first, which answers Supabase and Anthropic from memory. No network, no key, and no account.

## Going live

A push to `main` deploys it. The Vercel project root is `riffster-site`.
