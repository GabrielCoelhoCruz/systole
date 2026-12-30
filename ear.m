// What must run on macOS's own sound threads, where nothing may wait or ask for memory: hearing what plays, for the
// visualizer, and the equalizer. ear.blood says what is wanted; everything about how it looks is in Blood.
//
// Songs on this Mac and from Audius pass through `on_song`, inside our own player. Spotify's songs come out of Soloist,
// another process, so a Core Audio process tap hears them: `on_tap` gets them, and with the equalizer on, `on_speaker`
// plays them again while macOS keeps Soloist's own sound back.
//
// Without permission a tap hears silence and says nothing of it. So Soloist is never kept back before a sound of it was
// heard, and it is let go again when it plays and nothing comes. If we crash, macOS lets it go by itself.
#include <AudioToolbox/AudioToolbox.h>
#include <AVFoundation/AVFoundation.h>
#include <CoreAudio/AudioHardwareTapping.h>
#include <CoreAudio/CATapDescription.h>
#include <CoreAudio/CoreAudio.h>
#include <MediaToolbox/MediaToolbox.h>
#include <libproc.h>
#include <math.h>
#include <objc/runtime.h>
#include <stdatomic.h>
#include <time.h>

#define BANDS 10
#define HEARD (1u << 13) // the last samples heard, for the pictures; a power of two
#define PIPE (1u << 16)  // frames on their way from the tap to the speaker; a power of two
#define MOST 16          // processes in one tap
#define SECOND 1000000000ull

static uint64_t now_ns(void) { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW); }

// ---- What was heard last, left and right in one.

// One for each sound thread, as two can run at once while one song gives way to another: our own player, the tap, and what
// leaves through our speaker, which only the tests listen to.
enum { SONG, TAP, SPOKEN };
static struct heard {
    _Atomic float all[HEARD];
    _Atomic uint64_t n, at;
    _Atomic uint32_t rate;
} heard[3];

// `step` is 2 when left and right lie in one buffer. A silent block isn't written: another player may be the one that plays.
static bool hear(int who, const float *left, const float *right, uint32_t step, uint32_t n, double rate) {
    struct heard *h = &heard[who];
    bool sound = false;
    for (uint32_t i = 0; i < n && !sound; i++) sound = left[i * step] != 0 || right[i * step] != 0;
    if (!sound) return false;
    uint64_t at = atomic_load_explicit(&h->n, memory_order_relaxed);
    for (uint32_t i = 0; i < n; i++)
        atomic_store_explicit(&h->all[(at + i) % HEARD], (left[i * step] + right[i * step]) / 2, memory_order_relaxed);
    atomic_store_explicit(&h->n, at + n, memory_order_release);
    atomic_store_explicit(&h->rate, (uint32_t)rate, memory_order_relaxed);
    atomic_store_explicit(&h->at, now_ns(), memory_order_relaxed);
    return true;
}

// The last `n` samples, oldest first, and their rate; 0 when nothing was heard for a tenth of a second.
static uint32_t last_heard(struct heard *h, float *out, size_t n) {
    uint64_t end = atomic_load_explicit(&h->n, memory_order_acquire), at = atomic_load(&h->at);
    if (n > HEARD / 2 || end < n || !at || now_ns() > at + SECOND / 10) return 0;
    for (size_t i = 0; i < n; i++) out[i] = atomic_load_explicit(&h->all[(end - n + i) % HEARD], memory_order_relaxed);
    return atomic_load(&h->rate);
}
// From whichever player made the last sound.
uint32_t systole_ear_heard(float *out, size_t n) {
    return last_heard(&heard[atomic_load(&heard[TAP].at) > atomic_load(&heard[SONG].at) ? TAP : SONG], out, n);
}
// Only the test driver asks for it, so the linker is told to keep it.
__attribute__((used)) uint32_t systole_ear_spoken(float *out, size_t n) { return last_heard(&heard[SPOKEN], out, n); }

// ---- The equalizer: ten bells an octave apart, and a limiter so that nothing clips.

static _Atomic float wanted[BANDS]; // in dB
static _Atomic bool shaping;

struct shape {
    float gain[BANDS], room;
    double rate;
    float b0[BANDS], b1[BANDS], b2[BANDS], a1[BANDS], a2[BANDS];
    float z1[BANDS][2], z2[BANDS][2];
    float hold; // the limiter's
    bool flat;
};

static void bend(struct shape *s, int i) {
    double f = 31.25 * (1 << i), a = pow(10, s->gain[i] / 40);
    if (f > s->rate * 0.45) f = s->rate * 0.45;
    double w = 2 * M_PI * f / s->rate, al = sin(w) / (2 * 1.41), a0 = 1 + al / a;
    s->b0[i] = (1 + al * a) / a0;
    s->b1[i] = s->a1[i] = -2 * cos(w) / a0;
    s->b2[i] = (1 - al * a) / a0;
    s->a2[i] = (1 - al / a) / a0;
}

// Goes a part of the way to what is wanted with every block, so that a slider makes no clicks.
static void glide(struct shape *s, double rate, uint32_t n) {
    bool fresh = s->rate != rate, on = atomic_load_explicit(&shaping, memory_order_relaxed);
    if (fresh) {
        memset(s, 0, sizeof *s);
        s->rate = rate;
        s->hold = 1;
    }
    float part = 1 - expf(-(float)n / (0.04f * (float)rate)), top = 0;
    s->flat = true;
    for (int i = 0; i < BANDS; i++) {
        float to = on ? atomic_load_explicit(&wanted[i], memory_order_relaxed) : 0, g = s->gain[i];
        g = fabsf(to - g) < 0.01f ? to : g + (to - g) * part;
        if (g != s->gain[i] || fresh) { s->gain[i] = g; bend(s, i); }
        if (g != 0) s->flat = false;
        if (g > top) top = g;
    }
    // As much quieter as the loudest band is louder: what is left over is the limiter's.
    s->room = powf(10, -top / 20);
}

static void shape(struct shape *s, float *left, float *right, uint32_t step, uint32_t n, double rate) {
    glide(s, rate, n);
    if (s->flat) return; // not one bit is changed
    float back = 1 - expf(-1 / (0.2f * (float)rate));
    for (uint32_t i = 0; i < n; i++) {
        float x[2] = {left[i * step] * s->room, right[i * step] * s->room};
        for (int b = 0; b < BANDS; b++) {
            if (s->gain[b] == 0) continue;
            for (int c = 0; c < 2; c++) {
                float y = s->b0[b] * x[c] + s->z1[b][c];
                s->z1[b][c] = s->b1[b] * x[c] - s->a1[b] * y + s->z2[b][c];
                s->z2[b][c] = s->b2[b] * x[c] - s->a2[b] * y;
                x[c] = y;
            }
        }
        float peak = fmaxf(fabsf(x[0]), fabsf(x[1]));
        s->hold += (1 - s->hold) * back;
        if (peak * s->hold > 0.98f) s->hold = 0.98f / peak;
        left[i * step] = x[0] * s->hold;
        right[i * step] = x[1] * s->hold;
    }
}

// The sound jumps to another place: what still rings from the old one goes, and the curve stays.
static void forget_sound(struct shape *s) {
    memset(s->z1, 0, sizeof s->z1);
    memset(s->z2, 0, sizeof s->z2);
    s->hold = 1;
}

void systole_ear_curve(const float *db, size_t n, bool on) {
    for (size_t i = 0; i < n && i < BANDS; i++) atomic_store(&wanted[i], fmaxf(-12, fminf(12, db[i])));
    atomic_store(&shaping, on);
}

// The equalizer without a device, for the tests: `n` samples, left and right in turn. `again` goes on from the last call.
void systole_ear_try(float *both, size_t n, double rate, bool again) {
    static struct shape s;
    if (!again) memset(&s, 0, sizeof s);
    for (size_t at = 0; at + 1 < n; at += 1024) shape(&s, both + at, both + at + 1, 2, (uint32_t)(n - at < 1024 ? n - at : 1024) / 2, rate);
}

// ---- Songs in our own player.

struct song { struct shape shape; double rate; bool ours; };

static void song_new(MTAudioProcessingTapRef tap, void *info, void **mine) { (void)tap; (void)info; *mine = calloc(1, sizeof(struct song)); }
static void song_gone(MTAudioProcessingTapRef tap) { free(MTAudioProcessingTapGetStorage(tap)); }
static void song_ready(MTAudioProcessingTapRef tap, CMItemCount most, const AudioStreamBasicDescription *f) {
    (void)most;
    struct song *s = MTAudioProcessingTapGetStorage(tap);
    s->rate = f->mSampleRate;
    s->ours = f->mFormatID == kAudioFormatLinearPCM && (f->mFormatFlags & kAudioFormatFlagIsFloat) && f->mBitsPerChannel == 32 && f->mSampleRate >= 8000;
}
static void on_song(MTAudioProcessingTapRef tap, CMItemCount n, MTAudioProcessingTapFlags flags, AudioBufferList *list, CMItemCount *out, MTAudioProcessingTapFlags *said) {
    struct song *s = MTAudioProcessingTapGetStorage(tap);
    if (MTAudioProcessingTapGetSourceAudio(tap, n, list, said, NULL, out) || !s->ours || !list->mNumberBuffers) return;
    if ((*said | flags) & kMTAudioProcessingTapFlag_StartOfStream) forget_sound(&s->shape);
    uint32_t step = list->mBuffers[0].mNumberChannels, frames = (uint32_t)*out;
    float *left = list->mBuffers[0].mData, *right = step > 1 ? left + 1 : list->mNumberBuffers > 1 ? list->mBuffers[1].mData : left;
    if (!left || !right || !step || frames > list->mBuffers[0].mDataByteSize / 4 / step) return;
    if (left == right) { // one channel: shaped once, not twice
        float other[512];
        for (uint32_t at = 0; at < frames; at += 512) {
            uint32_t some = frames - at < 512 ? frames - at : 512;
            memcpy(other, left + at, some * 4);
            shape(&s->shape, left + at, other, 1, some, s->rate);
        }
    } else shape(&s->shape, left, right, step, frames, s->rate);
    hear(SONG, left, right, step, frames, s->rate);
}

static void pass(AVPlayerItem *one, AVAssetTrack *track) {
    // Filled in one by one: Apple packs this struct so tightly that the linker refuses a ready-made one.
    volatile MTAudioProcessingTapCallbacks calls;
    calls.version = kMTAudioProcessingTapCallbacksVersion_0;
    calls.clientInfo = NULL;
    calls.init = song_new;
    calls.finalize = song_gone;
    calls.prepare = song_ready;
    calls.unprepare = NULL;
    calls.process = on_song;
    MTAudioProcessingTapRef tap = NULL;
    if (MTAudioProcessingTapCreate(kCFAllocatorDefault, (const MTAudioProcessingTapCallbacks *)&calls, kMTAudioProcessingTapCreationFlag_PostEffects, &tap) || !tap) return;
    AVMutableAudioMixInputParameters *all = [AVMutableAudioMixInputParameters audioMixInputParametersWithTrack:track];
    all.audioTapProcessor = tap;
    CFRelease(tap);
    AVMutableAudioMix *mix = [AVMutableAudioMix audioMix];
    mix.inputParameters = @[all];
    one.audioMix = mix;
}
// Lets this song pass through us, as soon as its track is known.
void systole_ear_song(void *item) {
    AVPlayerItem *one = item;
    static char asked;
    if (!one || objc_getAssociatedObject(one, &asked)) return;
    objc_setAssociatedObject(one, &asked, @YES, OBJC_ASSOCIATION_RETAIN);
    AVAsset *asset = one.asset;
    [asset loadTracksWithMediaType:AVMediaTypeAudio completionHandler:^(NSArray<AVAssetTrack *> *tracks, NSError *error) {
        AVAssetTrack *track = tracks.firstObject;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (track) pass(one, track);
            // It couldn't be read this time: the next question tries again.
            else if (error) objc_setAssociatedObject(one, &asked, nil, OBJC_ASSOCIATION_RETAIN);
        });
    }];
}

// ---- Soloist's songs.

// What is wanted, set by the app; the queue below reads it.
static _Atomic int32_t want_pid;
static _Atomic bool want_hear, want_shape, want_plays;
static _Atomic(CFStringRef) want_uid; // the output that was chosen, or NULL for the Mac's own

// The rest is the queue's, but for what the two sound threads share.
static dispatch_queue_t queue;
static bool stepping;
static AudioObjectID tap, device, inside[MOST], speaker_id;
static uint32_t inside_n;
static AudioDeviceIOProcID proc;
static AudioUnit speaker;
static double rate;
static uint64_t opened, plain_until;
static bool through, proved;
static _Atomic int32_t state;
static _Atomic uint64_t tap_heard_at, spoke_at; // when the tap last heard something, and when the speaker last took something

static float pipe_[2 * PIPE];
static _Alignas(128) _Atomic uint64_t pipe_in;
static _Alignas(128) _Atomic uint64_t pipe_out;
static _Atomic bool piping, hushed;
static bool filling;
static struct shape tap_shape;

static OSStatus on_tap(AudioObjectID d, const AudioTimeStamp *now, const AudioBufferList *in, const AudioTimeStamp *at, AudioBufferList *out, const AudioTimeStamp *due, void *context) {
    (void)d; (void)now; (void)at; (void)out; (void)due; (void)context;
    if (!in->mNumberBuffers || in->mBuffers[0].mNumberChannels != 2 || !in->mBuffers[0].mData) return noErr;
    const float *from = in->mBuffers[0].mData;
    uint32_t n = in->mBuffers[0].mDataByteSize / 8;
    if (hear(TAP, from, from + 1, 2, n, rate)) atomic_store_explicit(&tap_heard_at, now_ns(), memory_order_relaxed);
    if (!atomic_load(&piping)) return noErr;
    uint64_t w = atomic_load_explicit(&pipe_in, memory_order_relaxed), room = PIPE - (w - atomic_load_explicit(&pipe_out, memory_order_acquire));
    if (n > room) n = (uint32_t)room;
    for (uint32_t i = 0; i < n; i++) {
        pipe_[2 * ((w + i) % PIPE)] = from[2 * i];
        pipe_[2 * ((w + i) % PIPE) + 1] = from[2 * i + 1];
    }
    atomic_store_explicit(&pipe_in, w + n, memory_order_release);
    return noErr;
}

static OSStatus on_speaker(void *context, AudioUnitRenderActionFlags *flags, const AudioTimeStamp *at, UInt32 bus, UInt32 n, AudioBufferList *list) {
    (void)context; (void)flags; (void)at; (void)bus;
    float *to = list->mBuffers[0].mData;
    if (atomic_load(&hushed)) { memset(to, 0, n * 8); return noErr; }
    uint64_t r = atomic_load_explicit(&pipe_out, memory_order_relaxed), ready = atomic_load_explicit(&pipe_in, memory_order_acquire) - r;
    // Two rounds and a little lie ready, about 40 ms, and never more than the pipe can hold.
    uint64_t enough = (uint64_t)n * 2 + 1024;
    if (enough > PIPE / 2) enough = PIPE / 2;
    if (filling && ready >= enough) filling = false;
    // After a stall far too much lies there: it is left out at once, or everything would be heard late from then on.
    if (ready > enough * 4 || ready > PIPE - n) { r += ready - enough; ready = enough; }
    // The clocks of the two devices drift apart by a hair. One frame more or less in a round makes up for it, and nobody hears that.
    int hair = filling ? 0 : ready > enough * 2 ? 1 : ready < enough / 2 && ready >= n && n > 1 ? -1 : 0;
    uint32_t some = filling ? 0 : ready < n ? (uint32_t)ready : n;
    if (some < n) filling = true;
    for (uint32_t i = 0; i < some; i++) {
        uint64_t from = r + (hair < 0 && i == n - 1 ? i - 1 : i);
        to[2 * i] = pipe_[2 * (from % PIPE)];
        to[2 * i + 1] = pipe_[2 * (from % PIPE) + 1];
    }
    memset(to + 2 * some, 0, (n - some) * 8);
    atomic_store_explicit(&pipe_out, r + some + (some == n ? hair : 0), memory_order_release);
    if (some) atomic_store_explicit(&spoke_at, now_ns(), memory_order_relaxed);
    shape(&tap_shape, to, to + 1, 2, n, rate);
    hear(SPOKEN, to, to + 1, 2, n, rate);
    return noErr;
}

static OSStatus get(AudioObjectID o, AudioObjectPropertySelector what, UInt32 asked, const void *question, void *out, UInt32 size) {
    AudioObjectPropertyAddress a = {what, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain};
    return AudioObjectGetPropertyData(o, &a, asked, question, &size, out);
}

// Core Audio's objects for this process and those it started. A process has one once it has touched sound.
static uint32_t find(pid_t pid, AudioObjectID *out, uint32_t n, int depth) {
    AudioObjectID o = 0;
    if (pid <= 1) return 0; // the children of these are every program there is
    if (n < MOST && !get(kAudioObjectSystemObject, kAudioHardwarePropertyTranslatePIDToProcessObject, sizeof pid, &pid, &o, sizeof o) && o) out[n++] = o;
    pid_t below[64];
    int many = depth < 3 ? proc_listchildpids(pid, below, sizeof below) : 0;
    for (int i = 0; i < many && i < 64; i++) n = find(below[i], out, n, depth + 1);
    return n;
}

static AudioObjectID chosen_output(void) {
    AudioObjectID o = 0;
    CFStringRef uid = atomic_load(&want_uid);
    if (uid) get(kAudioObjectSystemObject, kAudioHardwarePropertyTranslateUIDToDevice, sizeof uid, &uid, &o, sizeof o);
    if (!o) get(kAudioObjectSystemObject, kAudioHardwarePropertyDefaultOutputDevice, 0, NULL, &o, sizeof o);
    return o;
}

static void shut(void) {
    // Ours falls silent before the tap goes and Soloist is heard by itself: a gap of a moment, and no echo.
    atomic_store(&hushed, true);
    if (proc) { AudioDeviceStop(device, proc); AudioDeviceDestroyIOProcID(device, proc); }
    if (device) AudioHardwareDestroyAggregateDevice(device);
    if (tap) AudioHardwareDestroyProcessTap(tap);
    if (speaker) { AudioOutputUnitStop(speaker); AudioUnitUninitialize(speaker); AudioComponentInstanceDispose(speaker); }
    atomic_store(&piping, false);
    proc = NULL;
    device = tap = speaker_id = 0;
    speaker = NULL;
    inside_n = 0;
    through = proved = false;
}

static OSStatus open_speaker(AudioObjectID to) {
    AudioComponentDescription what = {kAudioUnitType_Output, kAudioUnitSubType_HALOutput, kAudioUnitManufacturer_Apple, 0, 0};
    AudioComponent c = AudioComponentFindNext(NULL, &what);
    OSStatus e = c ? AudioComponentInstanceNew(c, &speaker) : -1;
    AudioStreamBasicDescription f = {rate, kAudioFormatLinearPCM, kAudioFormatFlagsNativeFloatPacked, 8, 1, 8, 2, 32, 0};
    AURenderCallbackStruct call = {on_speaker, NULL};
    if (!e) e = AudioUnitSetProperty(speaker, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &to, sizeof to);
    if (!e) e = AudioUnitSetProperty(speaker, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0, &f, sizeof f);
    if (!e) e = AudioUnitSetProperty(speaker, kAudioUnitProperty_SetRenderCallback, kAudioUnitScope_Input, 0, &call, sizeof call);
    if (!e) e = AudioUnitInitialize(speaker);
    filling = true;
    atomic_store(&hushed, false);
    memset(&tap_shape, 0, sizeof tap_shape);
    atomic_store(&pipe_out, atomic_load(&pipe_in));
    if (!e) e = AudioOutputUnitStart(speaker);
    speaker_id = to;
    return e;
}

static OSStatus open_tap(const AudioObjectID *objects, uint32_t n, bool play) {
    NSMutableArray *list = [NSMutableArray array];
    for (uint32_t i = 0; i < n; i++) [list addObject:@(objects[i])];
    CATapDescription *d = [[[CATapDescription alloc] initStereoMixdownOfProcesses:list] autorelease];
    d.name = @"Systole";
    d.privateTap = YES;
    d.muteBehavior = play ? CATapMutedWhenTapped : CATapUnmuted;
    OSStatus e = AudioHardwareCreateProcessTap(d, &tap);
    AudioStreamBasicDescription f = {0};
    if (!e) e = get(tap, kAudioTapPropertyFormat, 0, NULL, &f, sizeof f);
    if (!e && (f.mChannelsPerFrame != 2 || f.mBytesPerFrame != 8 || !(f.mFormatFlags & kAudioFormatFlagIsFloat) || f.mSampleRate < 8000)) e = kAudioFormatUnsupportedDataFormatError;
    if (e) return e;
    rate = f.mSampleRate;
    // A device of nothing but the tap. With the speaker inside it, macOS would open the microphone of a headset as well.
    NSDictionary *what = @{
        @kAudioAggregateDeviceNameKey: @"Systole", @kAudioAggregateDeviceUIDKey: NSUUID.UUID.UUIDString, @kAudioAggregateDeviceIsPrivateKey: @YES,
        @kAudioAggregateDeviceTapListKey: @[@{@kAudioSubTapUIDKey: d.UUID.UUIDString}],
    };
    if ((e = AudioHardwareCreateAggregateDevice((CFDictionaryRef)what, &device))) return e;
    if ((e = AudioDeviceCreateIOProcID(device, on_tap, NULL, &proc))) return e;
    if (play && (e = open_speaker(chosen_output()))) return e;
    atomic_store(&piping, play);
    through = play;
    memcpy(inside, objects, n * sizeof *objects);
    inside_n = n;
    opened = now_ns();
    return AudioDeviceStart(device, proc);
}

// Looks at what is wanted and what is there, and does what is due. Answers in how many ms to look again; 0 ends it.
static int look(void) {
    // Read once: the app can change it at any moment.
    bool shapes = want_shape;
    pid_t pid = want_pid;
    if (pid <= 1 || !(want_hear || shapes)) {
        shut();
        atomic_store(&state, 0);
        return 0;
    }
    uint64_t now = now_ns(), last = atomic_load(&tap_heard_at), spoke = atomic_load(&spoke_at);
    AudioObjectID objects[MOST];
    uint32_t n = find(pid, objects, 0, 0);
    if (!n) {
        shut();
        atomic_store(&state, 1);
        return 250;
    }
    if (device && last > opened) proved = true;
    // A pause is silent too, and the next song takes a moment to load. So the wait starts when it plays again.
    static bool played;
    static uint64_t plays_from;
    bool plays = want_plays;
    if (plays && !played) plays_from = now;
    played = plays;
    // It plays, and for seconds nothing came: permission is gone, or another program holds it. Better plain than silent.
    if (through && plays && now > opened + 3 * SECOND && now > last + 3 * SECOND && now > plays_from + 3 * SECOND) proved = false;
    // Sound comes in, but the speaker takes none of it. Soloist plays by itself for a while before we try again.
    if (through && last > opened && now > opened + SECOND && now < last + SECOND / 2 && now > spoke + SECOND) plain_until = now + 10 * SECOND;
    bool play = shapes && proved && now > plain_until;
    AudioStreamBasicDescription f = {0};
    bool same = device && n == inside_n && !memcmp(objects, inside, n * sizeof *objects) && !get(tap, kAudioTapPropertyFormat, 0, NULL, &f, sizeof f) && f.mSampleRate == rate;
    if (!same || play != through || (through && speaker_id != chosen_output())) {
        // Only a tap that is heard at this moment may give way to one that keeps Soloist back. Any other has to show first that it hears.
        bool sure = play && same && !through;
        shut();
        OSStatus e = open_tap(objects, n, sure);
        if (e) {
            shut();
            if (sure) plain_until = now + 10 * SECOND;
            atomic_store(&state, e > 0 ? -e : e);
            return sure ? 20 : 2000; // not over and over
        }
        proved = sure;
    }
    atomic_store(&state, through ? 3 : proved ? 2 : 1);
    return 250;
}
static void step(void) {
    int ms;
    @autoreleasepool { ms = look(); }
    stepping = ms > 0;
    if (ms) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, ms * (int64_t)1000000), queue, ^{ step(); });
}

// Who plays Spotify's songs, or 0; whether the pictures or the equalizer need them; whether a song plays now, and where to.
void systole_ear_want(int32_t pid, bool pictures, bool shapes, bool plays, void *uid) {
    want_hear = pictures;
    want_shape = shapes;
    want_plays = plays;
    want_pid = pid;
    CFStringRef old = atomic_load(&want_uid);
    if (old != uid && !(old && uid && CFEqual(old, uid))) {
        atomic_store(&want_uid, uid ? CFStringCreateCopy(NULL, uid) : NULL);
        // The queue may be reading the old name: it goes after what is under way there.
        if (old && queue) dispatch_async(queue, ^{ CFRelease(old); });
        else if (old) CFRelease(old);
    }
    if (!queue && !(pid && (pictures || shapes))) return;
    if (!queue) queue = dispatch_queue_create("systole.ear", DISPATCH_QUEUE_SERIAL);
    dispatch_async(queue, ^{ if (!stepping) step(); });
}
// 0 off, 1 nothing heard yet, 2 it hears, 3 it plays through the equalizer; less than 0 is Core Audio's error.
int32_t systole_ear_state(void) { return atomic_load(&state); }
