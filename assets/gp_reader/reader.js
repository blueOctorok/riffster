// Turns an alphaTab score into the note list the Flutter staff already draws.
// This file never draws notation. alphaTab is only the file reader.

const quarterTicks = 960;

function riffsterRead(base64File) {
  try {
    const binary = atob(base64File);
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
    const settings = new alphaTab.Settings();
    const score = alphaTab.importer.ScoreLoader.loadScoreFromBytes(bytes, settings);
    return riffsterReadScore(score);
  } catch (error) {
    const message = error && error.message ? error.message : String(error);
    return { error: message };
  }
}

function riffsterReadScore(score) {
  const firstTempo = score.masterBars[0] && score.masterBars[0].tempoAutomations[0];
  const tempoBpm = Math.round(
    firstTempo && firstTempo.value > 0 ? firstTempo.value : score.tempo || 120,
  );

  const tracks = [];
  for (const track of score.tracks) {
    if (track.isPercussion) continue;
    const notes = notesForTrack(score, track);
    if (notes.length === 0) continue;
    tracks.push({
      name: plainSpaces(track.name) || "Guitar",
      // The pitch of each open string, from the top line of the staff
      // down. Its length is the string count, and its lowest pitch tells
      // a bass from a ukulele. Empty for a voice or a keyboard.
      tuning: tuningOf(track.staves[0]),
      notes,
    });
  }

  return {
    title: plainSpaces(score.title),
    tempoBpm,
    bars: barsOf(score),
    tracks,
  };
}

// alphaTab's MusicXML reader swaps every space in a title for a
// non-breaking one. It looks the same and is a different letter, so a
// song would be saved under a name nobody can type.
function plainSpaces(text) {
  return (text || "").replace(/\u00a0/g, " ");
}

function tuningOf(staff) {
  return staff && staff.tuning ? Array.from(staff.tuning) : [];
}

// Where each bar starts and ends in milliseconds, and how many beats it
// holds. The stage draws its bar lines from this, and a loop snaps to it.
function barsOf(score) {
  return score.masterBars.map((bar) => ({
    startMs: millisUntil(score, bar.start),
    endMs: millisUntil(score, bar.start + barSpanTicks(bar)),
    beats: bar.timeSignatureNumerator || 4,
  }));
}

function notesForTrack(score, track) {
  const staff = track.staves[0];
  if (!staff) return [];

  // alphaTab numbers 1 as the lowest string. The staff numbers 1 as the
  // top line, which is the highest string. A 6-string guitar flips 1 <-> 6.
  const stringCount = tuningOf(staff).length;
  const pending = [];
  // The entry each written note became, so a tie can find the note it
  // lengthens. A tie onto a tie reaches the same entry.
  const sounding = new Map();

  for (const bar of staff.bars) {
    for (const voice of bar.voices) {
      for (const beat of voice.beats) {
        if (beat.isRest) continue;
        for (const note of beat.notes) {
          if (note.isTieDestination) {
            // A tie is the same note still ringing, not a second pluck.
            const held = sounding.get(note.tieOrigin);
            if (held) {
              held.durationTicks += beat.playbackDuration;
              sounding.set(note, held);
            }
            continue;
          }
          // Every note is sent, whatever it was written for. A voice or
          // a keyboard has no strings, so its notes sit on string 0. The
          // app only draws a part whose strings it has a staff for. The
          // rest are wanted for their pitch and their time.
          const onString = note.isStringed;
          const entry = {
            tick: beat.absolutePlaybackStart,
            durationTicks: beat.playbackDuration,
            string: onString ? stringCount - note.string + 1 : 0,
            fret: onString ? Math.round(note.fret) : 0,
            midi: Math.round(note.realValue),
            finger: onString ? frettingFinger(note) : null,
            // The same codes a song file stores. Null is a plain note.
            technique: onString ? techniqueOf(note, beat) : null,
          };
          sounding.set(note, entry);
          pending.push(entry);
        }
      }
    }
  }

  pending.sort((a, b) => a.tick - b.tick || a.string - b.string);

  return pending.map((note) => {
    const timeMs = millisUntil(score, note.tick);
    const endMs = millisUntil(score, note.tick + note.durationTicks);
    return {
      timeMs,
      durationMs: Math.max(1, endMs - timeMs),
      string: note.string,
      fret: note.fret,
      midi: note.midi,
      finger: note.finger,
      technique: note.technique,
    };
  });
}

// alphaTab's names, checked against assets/gp_reader/alphatab.min.js.
// Bend values are quarter-semitones: 4 is one semitone, a half bend.
// BendType: Bend 2, Release 3, BendRelease 4, Hold 5, Prebend 6,
// PrebendBend 7, PrebendRelease 8.
// SlideOutType: Shift 1, Legato 2.
// HarmonicType: Natural 1, Artificial 2, Pinch 3, Tap 4, Semi 5, Feedback 6.
function techniqueOf(note, beat) {
  const parts = [];
  let attack = null;
  if (note.isLeftHandTapped) attack = "t";
  else if (note.slideOrigin) {
    const kind = note.slideOrigin.slideOutType;
    if (kind === 2) attack = "ls";
    else if (kind === 1) attack = "ss";
  }
  if (!attack && note.isHammerPullDestination && note.hammerPullOrigin) {
    attack = note.hammerPullOrigin.fret < note.fret ? "h" : "p";
  }
  if (attack) parts.push(attack);

  if (note.hasBend && note.maxBendPoint) {
    const semis = note.maxBendPoint.value / 4;
    const reach = semis >= 2.5 ? 3 : semis >= 1.5 ? 2 : 1;
    const shape = note.bendType === 8
      ? "pr"
      : note.bendType === 6 || note.bendType === 7
        ? "p"
        : note.bendType === 3 || note.bendType === 4
          ? "r"
          : "";
    parts.push("b" + reach + shape);
  }
  if (note.vibrato) parts.push("~");
  if (beat.isTremolo) parts.push("tp");
  if (note.accentuated) parts.push(">");
  if (note.isPalmMute) parts.push("pm");
  if (note.isDead) parts.push("x");
  if (note.isLetRing) parts.push("lr");
  if (note.isStaccato) parts.push("st");
  if (note.isGhost) parts.push("gh");
  if (note.harmonicType === 2 || note.harmonicType === 3 || note.harmonicType === 6) {
    parts.push("ph");
  } else if (note.harmonicType) {
    parts.push("nh");
  }
  if (note.isTrill) parts.push("tr");
  return parts.length === 0 ? null : parts.join(",");
}

// Index 1, middle 2, ring 3, pinky 4. Thumb and "unknown" stay hollow.
// An open string is hollow even if the file names a finger.
function frettingFinger(note) {
  if (note.fret === 0 || !note.isFingering) return null;
  const finger = note.leftHandFinger;
  if (finger >= 1 && finger <= 4) return finger;
  return null;
}

// alphaTab stores time as MIDI ticks (960 ticks is one quarter note), not
// milliseconds. Walk the tempo marks and convert. One bpm number is not
// enough: a song can change speed at a bar line.
function millisUntil(score, tick) {
  let millis = 0;
  let bpm = score.tempo > 0 ? score.tempo : 120;
  let covered = 0;

  for (const bar of score.masterBars) {
    const barStart = bar.start;
    const barEnd = barStart + barSpanTicks(bar);
    if (tick <= barStart) break;

    const automations = bar.tempoAutomations || [];
    const points = automations.length === 0
      ? [{ value: bpm, ratioPosition: 0 }]
      : automations.slice().sort((a, b) => a.ratioPosition - b.ratioPosition);
    const span = barEnd - barStart;

    for (let i = 0; i < points.length; i++) {
      if (points[i].value > 0) bpm = points[i].value;
      const from = barStart + points[i].ratioPosition * span;
      const to = i + 1 < points.length
        ? barStart + points[i + 1].ratioPosition * span
        : barEnd;
      if (tick <= from) return Math.round(millis);

      const segmentEnd = Math.min(tick, to);
      const segmentStart = Math.max(covered, from);
      if (segmentEnd > segmentStart) {
        millis += ((segmentEnd - segmentStart) * 60000) / (bpm * quarterTicks);
        covered = segmentEnd;
      }
      if (tick <= to) return Math.round(millis);
    }
  }

  if (tick > covered) {
    millis += ((tick - covered) * 60000) / (bpm * quarterTicks);
  }
  return Math.round(millis);
}

function barSpanTicks(bar) {
  if (bar.nextMasterBar) return bar.nextMasterBar.start - bar.start;
  const numerator = bar.timeSignatureNumerator || 4;
  const denominator = bar.timeSignatureDenominator || 4;
  return numerator * ((quarterTicks * 4) / denominator);
}
