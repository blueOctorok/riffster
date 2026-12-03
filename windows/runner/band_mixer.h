#ifndef RUNNER_BAND_MIXER_H_
#define RUNNER_BAND_MIXER_H_

#include <algorithm>
#include <atomic>
#include <cstddef>
#include <mutex>
#include <utility>
#include <vector>

// The backing band. It holds recorded notes ("samples") and a list of
// when to start each one, and it adds their sound to the speaker buffer.
//
// The band keeps its own song clock. Every frame of sound it writes moves
// that clock on by one frame's worth of song. Slowing the song down makes
// the clock crawl, so the notes start further apart. The recordings
// themselves always play at their own speed, which is why a slowed band
// does not sound stretched or low.
//
// Nothing here is Windows code, so this file can be built and run alone
// to check what the band plays.

// One note to start. Times are song milliseconds.
struct BandEvent {
  double time_ms = 0;
  int sample = 0;
  // 1 plays the recording as it was made. 2 is an octave up.
  float rate = 1.f;
  float gain = 1.f;
  // When the song reaches this the note is let go. Below zero means it
  // rings until the recording ends, which is how a drum is played.
  double off_ms = -1;
};

// Where the band was when it finished writing a buffer.
struct BandState {
  int serial = 0;
  double position_ms = 0;
  bool playing = false;
};

class BandMixer {
 public:
  // The calls down to Render come from the app's own thread. Each holds
  // the lock only long enough to swap a list in.

  void SetSample(int index, int rate, std::vector<float> sound) {
    if (index < 0 || index >= kMaxSamples || rate <= 0) return;
    std::lock_guard<std::mutex> lock(lock_);
    if (static_cast<int>(samples_.size()) <= index) samples_.resize(static_cast<size_t>(index) + 1);
    // A voice may be halfway through the old recording.
    for (auto& voice : voices_) {
      if (voice.sample == index) voice.active = false;
    }
    samples_[static_cast<size_t>(index)].rate = rate;
    samples_[static_cast<size_t>(index)].sound.swap(sound);
  }

  // The song's notes, in time order.
  void SetEvents(std::vector<BandEvent> events) {
    std::lock_guard<std::mutex> lock(lock_);
    events_.swap(events);
    cursor_ = FirstAtOrAfter(position_ms_);
  }

  // Plays from [position_ms]. Notes before [audible_from_ms] are skipped,
  // which keeps the band quiet through the count-in. [once] is played one
  // time and is not part of the loop: the count-in clicks. [serial] comes
  // back in every BandState, so the app can tell a report made before
  // this call from one made after.
  void Start(int serial, double position_ms, double audible_from_ms, double speed,
             double loop_start_ms, double loop_end_ms, std::vector<BandEvent> once) {
    std::lock_guard<std::mutex> lock(lock_);
    serial_ = serial;
    position_ms_ = position_ms;
    audible_from_ms_ = audible_from_ms;
    speed_ = ClampSpeed(speed);
    loop_start_ms_ = loop_start_ms;
    loop_end_ms_ = loop_end_ms;
    once_.swap(once);
    once_cursor_ = 0;
    cursor_ = FirstAtOrAfter(position_ms);
    LetGoOfEverything(kStopFadeMs);
    playing_ = true;
    sounding_.store(true);
  }

  void Stop() {
    std::lock_guard<std::mutex> lock(lock_);
    playing_ = false;
    LetGoOfEverything(kStopFadeMs);
  }

  void SetSpeed(double speed) {
    std::lock_guard<std::mutex> lock(lock_);
    speed_ = ClampSpeed(speed);
  }

  // An end at or before the start means no loop.
  void SetLoop(double start_ms, double end_ms) {
    std::lock_guard<std::mutex> lock(lock_);
    loop_start_ms_ = start_ms;
    loop_end_ms_ = end_ms;
  }

  // True while the band is playing or a last note is still dying away.
  bool Sounding() const { return sounding_.load(); }

  // Audio thread. Adds [frames] of band to [out], which plays at [rate]
  // frames a second.
  BandState Render(float* out, int frames, int rate) {
    std::lock_guard<std::mutex> lock(lock_);
    if (rate <= 0) return {serial_, position_ms_, playing_};
    const double frame_ms = 1000.0 / rate;
    for (int i = 0; i < frames; i++) {
      if (playing_) Advance(frame_ms, rate);
      float mixed = 0.f;
      for (auto& voice : voices_) {
        if (voice.active) mixed += NextSample(voice);
      }
      out[i] += mixed;
    }
    bool ringing = false;
    for (const auto& voice : voices_) ringing = ringing || voice.active;
    sounding_.store(playing_ || ringing);
    return {serial_, position_ms_, playing_};
  }

 private:
  struct Sample {
    int rate = 0;
    std::vector<float> sound;
  };

  struct Voice {
    bool active = false;
    int sample = 0;
    // How far into the recording, in its own frames, and how far one
    // output frame moves that.
    double at = 0;
    double step = 1;
    float gain = 0.f;
    double off_ms = -1;
    // 1 until the note is let go, then down to 0 by [fade_step] a frame.
    float fade = 1.f;
    float fade_step = 0.f;
    // Counts up, so the oldest voice can be found when all are busy.
    unsigned started = 0;
  };

  static constexpr int kMaxSamples = 64;
  static constexpr int kVoices = 32;
  // A let-go note fades this long, so it ends like a damped string and
  // not like a switch.
  static constexpr double kReleaseFadeMs = 60;
  static constexpr double kStopFadeMs = 15;

  static double ClampSpeed(double speed) { return std::clamp(speed, 0.1, 2.0); }

  size_t FirstAtOrAfter(double time_ms) const {
    const auto found = std::lower_bound(
        events_.begin(), events_.end(), time_ms,
        [](const BandEvent& event, double time) { return event.time_ms < time; });
    return static_cast<size_t>(found - events_.begin());
  }

  // One frame of song time. Starts what is due, lets go of what is over,
  // and wraps the loop.
  void Advance(double frame_ms, int rate) {
    while (once_cursor_ < once_.size() && once_[once_cursor_].time_ms <= position_ms_) {
      Strike(once_[once_cursor_++], rate);
    }
    while (cursor_ < events_.size() && events_[cursor_].time_ms <= position_ms_) {
      const BandEvent& event = events_[cursor_++];
      if (event.time_ms >= audible_from_ms_) Strike(event, rate);
    }
    for (auto& voice : voices_) {
      if (voice.active && voice.fade_step == 0.f && voice.off_ms >= 0 && position_ms_ >= voice.off_ms) {
        LetGo(voice, kReleaseFadeMs, rate);
      }
    }
    position_ms_ += frame_ms * speed_;
    if (loop_end_ms_ > loop_start_ms_ && position_ms_ >= loop_end_ms_) {
      position_ms_ -= loop_end_ms_ - loop_start_ms_;
      cursor_ = FirstAtOrAfter(loop_start_ms_);
      // The count-in is only before the first pass.
      audible_from_ms_ = loop_start_ms_;
      // A held note's end is in the pass that just finished.
      for (auto& voice : voices_) {
        if (voice.active && voice.fade_step == 0.f && voice.off_ms >= 0) {
          LetGo(voice, kReleaseFadeMs, rate);
        }
      }
    }
  }

  void Strike(const BandEvent& event, int rate) {
    if (event.sample < 0 || event.sample >= static_cast<int>(samples_.size())) return;
    const Sample& sample = samples_[static_cast<size_t>(event.sample)];
    if (sample.sound.size() < 2) return;
    Voice* chosen = &voices_[0];
    for (auto& voice : voices_) {
      if (!voice.active) {
        chosen = &voice;
        break;
      }
      if (voice.started < chosen->started) chosen = &voice;
    }
    chosen->active = true;
    chosen->sample = event.sample;
    chosen->at = 0;
    chosen->step = static_cast<double>(event.rate) * sample.rate / rate;
    chosen->gain = event.gain;
    chosen->off_ms = event.off_ms;
    chosen->fade = 1.f;
    chosen->fade_step = 0.f;
    chosen->started = ++strikes_;
    last_rate_ = rate;
  }

  static void LetGo(Voice& voice, double fade_ms, int rate) {
    voice.fade_step = static_cast<float>(1000.0 / (fade_ms * rate));
  }

  void LetGoOfEverything(double fade_ms) {
    for (auto& voice : voices_) {
      if (voice.active) LetGo(voice, fade_ms, last_rate_);
    }
  }

  // The voice's next frame. The spot it has reached usually falls between
  // two recorded frames, so the answer is the straight line between them.
  float NextSample(Voice& voice) {
    const std::vector<float>& sound = samples_[static_cast<size_t>(voice.sample)].sound;
    const size_t index = static_cast<size_t>(voice.at);
    if (index + 1 >= sound.size()) {
      voice.active = false;
      return 0.f;
    }
    const float between = static_cast<float>(voice.at - static_cast<double>(index));
    const float value = sound[index] + (sound[index + 1] - sound[index]) * between;
    voice.at += voice.step;
    const float heard = value * voice.gain * voice.fade;
    if (voice.fade_step > 0.f) {
      voice.fade -= voice.fade_step;
      if (voice.fade <= 0.f) voice.active = false;
    }
    return heard;
  }

  std::mutex lock_;
  std::vector<Sample> samples_;
  std::vector<BandEvent> events_;
  std::vector<BandEvent> once_;
  size_t cursor_ = 0;
  size_t once_cursor_ = 0;
  Voice voices_[kVoices];
  unsigned strikes_ = 0;
  int last_rate_ = 48000;

  int serial_ = 0;
  bool playing_ = false;
  double position_ms_ = 0;
  double audible_from_ms_ = 0;
  double speed_ = 1;
  double loop_start_ms_ = 0;
  double loop_end_ms_ = 0;
  std::atomic<bool> sounding_{false};
};

#endif  // RUNNER_BAND_MIXER_H_
