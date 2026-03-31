#import "AudioEngine.h"
#import <AVFoundation/AVFoundation.h>
#include <stdatomic.h>
#include <math.h>

#define BB_SFX_VOICES 8
#define BB_SFX_RING 64

typedef struct {
    double sampleRate;
    double phase;
    double phaseHarm;
    double phaseBass;
    double env;
    double bassEnv;
    double noteFreq;
    double bassFreq;
    double noteDecay;
    double bassDecay;
    uint32_t samplesPerStep;
    uint32_t sampleInStep;
    uint32_t stepIndex;
    int difficulty;
    _Atomic int running;
} BBMusicState;

typedef struct {
    int active;
    int type;
    double phase;
    double freq;
    double freqEnd;
    double env;
    double decay;
    int samplesLeft;
    int totalSamples;
    uint32_t noise;
} BBSFXVoice;

typedef struct {
    _Atomic uint32_t head;
    _Atomic uint32_t tail;
    int events[BB_SFX_RING];
} BBAudioShared;

static void BBRenderMusic(BBMusicState *st, float *left, float *right, int frames) {
    for (int i = 0; i < frames; i++) {
        left[i] = 0.0f;
        right[i] = 0.0f;
    }
    if (!atomic_load_explicit(&st->running, memory_order_acquire)) return;

    static const int easyScale[5] = {0, 2, 4, 7, 9};
    static const int medScale[5] = {0, 3, 5, 7, 10};
    static const int hardScale[7] = {0, 2, 3, 5, 7, 8, 11};
    static const int bassSteps[4] = {0, -3, 2, -5};

    if (st->samplesPerStep == 0) {
        int bpm = st->difficulty == 0 ? 92 : (st->difficulty == 1 ? 112 : 140);
        st->samplesPerStep = (uint32_t)(st->sampleRate * 60.0 / bpm / 2.0);
        st->noteDecay = exp(-5.0 / (double)st->samplesPerStep);
        st->bassDecay = exp(-2.0 / ((double)st->samplesPerStep * 8.0));
    }

    int count = st->difficulty == 2 ? 7 : 5;
    const int *scale = st->difficulty == 0 ? easyScale : (st->difficulty == 1 ? medScale : hardScale);
    int rootMIDI = st->difficulty == 0 ? 60 : (st->difficulty == 1 ? 57 : 50);

    for (int i = 0; i < frames; i++) {
        if (st->sampleInStep == 0) {
            uint32_t h = st->stepIndex * 2654435761u + (uint32_t)st->difficulty * 97u;
            h ^= h >> 15;
            h *= 2246822519u;
            h ^= h >> 13;
            int degree = (int)(h % (uint32_t)count);
            int octave = ((h >> 8) % 5u == 0u) ? 12 : 0;
            int rest = ((h >> 4) % 13u) == 0u;
            double midi = rootMIDI + scale[degree] + octave;
            st->noteFreq = rest ? 0.0 : 440.0 * pow(2.0, (midi - 69.0) / 12.0);
            st->env = rest ? 0.0 : 1.0;

            if (st->stepIndex % 8u == 0u) {
                uint32_t bh = (st->stepIndex / 8u) * 40503u + 17u;
                int bd = bassSteps[(bh >> 3) & 3u];
                double bmidi = rootMIDI - 24 + bd;
                st->bassFreq = 440.0 * pow(2.0, (bmidi - 69.0) / 12.0);
                st->bassEnv = 1.0;
            }
        }

        double sample = 0.0;

        if (st->noteFreq > 0 && st->env > 0.0004) {
            st->phase += st->noteFreq / st->sampleRate;
            if (st->phase >= 1.0) st->phase -= 1.0;
            double osc = sin(st->phase * 2.0 * M_PI);
            double harm = 0.0;
            if (st->difficulty >= 1) {
                st->phaseHarm += (st->noteFreq * 2.0) / st->sampleRate;
                if (st->phaseHarm >= 1.0) st->phaseHarm -= 1.0;
                harm = 0.22 * sin(st->phaseHarm * 2.0 * M_PI);
            }
            sample += (osc + harm) * st->env * 0.16;
            st->env *= st->noteDecay;
        }

        if (st->bassEnv > 0.0004) {
            st->phaseBass += st->bassFreq / st->sampleRate;
            if (st->phaseBass >= 1.0) st->phaseBass -= 1.0;
            sample += sin(st->phaseBass * 2.0 * M_PI) * st->bassEnv * 0.13;
            st->bassEnv *= st->bassDecay;
        }

        float f = (float)sample;
        left[i] += f;
        right[i] += f;

        st->sampleInStep++;
        if (st->sampleInStep >= st->samplesPerStep) {
            st->sampleInStep = 0;
            st->stepIndex++;
        }
    }
}

static void BBConfigureVoice(BBSFXVoice *v, int type, double sr) {
    v->type = type;
    v->phase = 0;
    v->env = 1.0;
    v->noise = 0x9E3779B9u;
    switch (type) {
        case BBSFXShoot:
            v->freq = 1300; v->freqEnd = 520; v->totalSamples = (int)(sr * 0.09);
            v->decay = exp(-6.0 / v->totalSamples);
            break;
        case BBSFXSplit:
            v->freq = 660; v->freqEnd = 990; v->totalSamples = (int)(sr * 0.13);
            v->decay = exp(-5.0 / v->totalSamples);
            break;
        case BBSFXPop:
            v->freq = 420; v->freqEnd = 1500; v->totalSamples = (int)(sr * 0.16);
            v->decay = exp(-6.5 / v->totalSamples);
            break;
        case BBSFXHurt:
            v->freq = 240; v->freqEnd = 70; v->totalSamples = (int)(sr * 0.38);
            v->decay = exp(-4.0 / v->totalSamples);
            break;
        case BBSFXWin:
            v->freq = 660; v->freqEnd = 1320; v->totalSamples = (int)(sr * 0.5);
            v->decay = exp(-2.5 / v->totalSamples);
            break;
        case BBSFXLose:
            v->freq = 330; v->freqEnd = 90; v->totalSamples = (int)(sr * 0.7);
            v->decay = exp(-2.5 / v->totalSamples);
            break;
        case BBSFXSelect:
            v->freq = 880; v->freqEnd = 880; v->totalSamples = (int)(sr * 0.05);
            v->decay = exp(-8.0 / v->totalSamples);
            break;
        case BBSFXBack:
        default:
            v->freq = 440; v->freqEnd = 300; v->totalSamples = (int)(sr * 0.09);
            v->decay = exp(-7.0 / v->totalSamples);
            break;
    }
    v->samplesLeft = v->totalSamples;
    v->active = 1;
}

static void BBRenderSFX(BBSFXVoice *voices, BBAudioShared *shared, double sr,
                        float *left, float *right, int frames) {
    uint32_t tail = atomic_load_explicit(&shared->tail, memory_order_acquire);
    uint32_t head = atomic_load_explicit(&shared->head, memory_order_acquire);
    while (tail != head) {
        int type = shared->events[tail % BB_SFX_RING];
        tail++;
        for (int v = 0; v < BB_SFX_VOICES; v++) {
            if (!voices[v].active) {
                BBConfigureVoice(&voices[v], type, sr);
                break;
            }
        }
    }
    atomic_store_explicit(&shared->tail, tail, memory_order_release);

    for (int i = 0; i < frames; i++) {
        left[i] = 0.0f;
        right[i] = 0.0f;
    }

    for (int v = 0; v < BB_SFX_VOICES; v++) {
        BBSFXVoice *vo = &voices[v];
        if (!vo->active) continue;
        for (int i = 0; i < frames; i++) {
            double t = 1.0 - (double)vo->samplesLeft / (double)vo->totalSamples;
            double f = vo->freq + (vo->freqEnd - vo->freq) * t;
            vo->phase += f / sr;
            if (vo->phase >= 1.0) vo->phase -= 1.0;
            double osc;
            switch (vo->type) {
                case BBSFXShoot:
                    osc = sin(vo->phase * 2.0 * M_PI) >= 0 ? 0.6 : -0.6;
                    break;
                case BBSFXPop: {
                    vo->noise = vo->noise * 1664525u + 1013904223u;
                    double n = (double)(vo->noise >> 9) / (double)(1u << 23) - 1.0;
                    osc = 0.6 * sin(vo->phase * 2.0 * M_PI) + 0.4 * n;
                    break;
                }
                case BBSFXHurt:
                case BBSFXLose:
                    osc = 0.5 * sin(vo->phase * 2.0 * M_PI) + 0.25 * sin(vo->phase * 4.0 * M_PI);
                    break;
                default:
                    osc = sin(vo->phase * 2.0 * M_PI);
                    break;
            }
            float s = (float)(osc * vo->env * 0.22);
            left[i] += s;
            right[i] += s;
            vo->env *= vo->decay;
            vo->samplesLeft--;
            if (vo->samplesLeft <= 0 || vo->env < 0.0005) {
                vo->active = 0;
                break;
            }
        }
    }
}

@interface AudioEngine ()
@property (nonatomic, strong) AVAudioEngine *engine;
@property (nonatomic, strong) AVAudioSourceNode *musicNode;
@property (nonatomic, strong) AVAudioSourceNode *sfxNode;
@property (nonatomic, strong) AVAudioMixerNode *musicMixer;
@property (nonatomic, strong) AVAudioMixerNode *sfxMixer;
@end

@implementation AudioEngine {
    BBMusicState *_musicState;
    BBSFXVoice *_voices;
    BBAudioShared *_shared;
    float _musicVolume;
    float _sfxVolume;
    BOOL _musicMuted;
}

+ (instancetype)shared {
    static AudioEngine *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        shared = [AudioEngine new];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _musicVolume = 0.55f;
        _sfxVolume = 0.8f;
        _musicState = calloc(1, sizeof(BBMusicState));
        _voices = calloc(BB_SFX_VOICES, sizeof(BBSFXVoice));
        _shared = calloc(1, sizeof(BBAudioShared));
        _musicState->sampleRate = 44100.0;
        [self setupEngine];
    }
    return self;
}

- (void)setupEngine {
    AVAudioEngine *engine = [AVAudioEngine new];
    AVAudioFormat *format = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:44100.0 channels:2];

    BBMusicState *ms = _musicState;
    self.musicNode = [[AVAudioSourceNode alloc] initWithFormat:format
        renderBlock:^OSStatus(BOOL *isSilence, const AudioTimeStamp *timestamp, AVAudioFrameCount frameCount, AudioBufferList *outputData) {
            AudioBufferList *abl = outputData;
            if (abl->mNumberBuffers >= 2) {
                BBRenderMusic(ms, (float *)abl->mBuffers[0].mData, (float *)abl->mBuffers[1].mData, (int)frameCount);
            } else if (abl->mNumberBuffers == 1) {
                float *interleaved = (float *)abl->mBuffers[0].mData;
                float tmpL[1024], tmpR[1024];
                AVAudioFrameCount done = 0;
                while (done < frameCount) {
                    AVAudioFrameCount chunk = MIN((AVAudioFrameCount)1024, frameCount - done);
                    BBRenderMusic(ms, tmpL, tmpR, (int)chunk);
                    for (AVAudioFrameCount i = 0; i < chunk; i++) {
                        interleaved[(done + i) * 2] = tmpL[i];
                        interleaved[(done + i) * 2 + 1] = tmpR[i];
                    }
                    done += chunk;
                }
            }
            if (isSilence) *isSilence = NO;
            return noErr;
        }];

    BBSFXVoice *voices = _voices;
    BBAudioShared *shared = _shared;
    self.sfxNode = [[AVAudioSourceNode alloc] initWithFormat:format
        renderBlock:^OSStatus(BOOL *isSilence, const AudioTimeStamp *timestamp, AVAudioFrameCount frameCount, AudioBufferList *outputData) {
            AudioBufferList *abl = outputData;
            if (abl->mNumberBuffers >= 2) {
                BBRenderSFX(voices, shared, 44100.0, (float *)abl->mBuffers[0].mData, (float *)abl->mBuffers[1].mData, (int)frameCount);
            } else if (abl->mNumberBuffers == 1) {
                float *interleaved = (float *)abl->mBuffers[0].mData;
                float tmpL[1024], tmpR[1024];
                AVAudioFrameCount done = 0;
                while (done < frameCount) {
                    AVAudioFrameCount chunk = MIN((AVAudioFrameCount)1024, frameCount - done);
                    BBRenderSFX(voices, shared, 44100.0, tmpL, tmpR, (int)chunk);
                    for (AVAudioFrameCount i = 0; i < chunk; i++) {
                        interleaved[(done + i) * 2] = tmpL[i];
                        interleaved[(done + i) * 2 + 1] = tmpR[i];
                    }
                    done += chunk;
                }
            }
            if (isSilence) *isSilence = NO;
            return noErr;
        }];

    self.musicMixer = [AVAudioMixerNode new];
    self.sfxMixer = [AVAudioMixerNode new];

    [engine attachNode:self.musicNode];
    [engine attachNode:self.sfxNode];
    [engine attachNode:self.musicMixer];
    [engine attachNode:self.sfxMixer];

    [engine connect:self.musicNode to:self.musicMixer format:format];
    [engine connect:self.sfxNode to:self.sfxMixer format:format];
    [engine connect:self.musicMixer to:engine.mainMixerNode format:format];
    [engine connect:self.sfxMixer to:engine.mainMixerNode format:format];

    self.musicMixer.volume = _musicVolume * 0.7f;
    self.sfxMixer.volume = _sfxVolume * 0.9f;

    [engine prepare];
    NSError *error = nil;
    if (![engine startAndReturnError:&error]) {
        NSLog(@"Bubble Break: audio engine failed to start: %@", error);
        return;
    }
    self.engine = engine;
}

- (void)startMusicForDifficulty:(BBDifficulty)difficulty {
    if (!self.engine) return;
    atomic_store_explicit(&_musicState->running, 0, memory_order_release);
    _musicState->difficulty = (int)difficulty;
    _musicState->samplesPerStep = 0;
    _musicState->sampleInStep = 0;
    _musicState->stepIndex = 0;
    _musicState->phase = 0;
    _musicState->phaseHarm = 0;
    _musicState->phaseBass = 0;
    _musicState->env = 0;
    _musicState->bassEnv = 0;
    _musicState->noteFreq = 0;
    _musicState->bassFreq = 0;
    atomic_store_explicit(&_musicState->running, 1, memory_order_release);
}

- (void)stopMusic {
    if (_musicState) {
        atomic_store_explicit(&_musicState->running, 0, memory_order_release);
    }
}

- (void)applyMusicVolume {
    self.musicMixer.volume = _musicVolume * 0.7f * (_musicMuted ? 0.0f : 1.0f);
}

- (void)setMusicVolume:(float)volume {
    _musicVolume = volume;
    [self applyMusicVolume];
}

- (void)setMusicMuted:(BOOL)muted {
    _musicMuted = muted;
    [self applyMusicVolume];
}

- (void)setSFXVolume:(float)volume {
    _sfxVolume = volume;
    self.sfxMixer.volume = volume * 0.9f;
}

- (void)playSFX:(BBSFXType)type {
    if (!self.engine || !_shared) return;
    uint32_t head = atomic_load_explicit(&_shared->head, memory_order_relaxed);
    uint32_t tail = atomic_load_explicit(&_shared->tail, memory_order_acquire);
    if (head - tail >= BB_SFX_RING) return;
    _shared->events[head % BB_SFX_RING] = (int)type;
    atomic_store_explicit(&_shared->head, head + 1, memory_order_release);
}

@end
